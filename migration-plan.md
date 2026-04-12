# Migration Plan: Split `typ_compdec` into Eq-Only + Array-Capable Records

## Goal

Make array-related requirements (`OrdType` / `Comparable`) required **only** when array theory is actually used, while keeping non-array SMTCoq usage (EUF/LIA/BV without arrays) lighter.

## Target Design

- Introduce two records:
  - `typ_eqdec`: minimal payload for general uninterpreted sorts.
  - `typ_compdec` (or `typ_arraydec`): stronger payload for array operations.
- Use `typ_eqdec` as the default type environment for `Tindex`.
- Require/derive `typ_compdec` only at array interpretation points (`select`, `store`, `diff`).

## Revised Strategy (After Checkpoint Experiments)

- Keep runtime checker semantics unchanged until equivalence is proved end-to-end.
  - Do **not** change core `Tindex` runtime equality away from `eqb_of_compdec` yet.
  - Do **not** change `typ_compdec` record shape yet (it caused significant tactic slowdown/timeouts).
- Introduce eq-only APIs and compatibility lemmas first (`eqcast` bridge), then migrate call sites under proof.
- Only switch runtime semantics after:
  1. Coq proof of equivalence for migrated paths,
  2. OCaml reconstruction alignment,
  3. regression suite passes (including baseline and array paths).
- Treat OCaml eq-table plumbing as preparatory only until Coq-side migration is complete.

---

## Phase 0 — Baseline and Safety Nets

1. Add regression tests that capture current behavior:
   - Non-array uninterpreted type goal (currently requiring full `CompDec`).
   - Array goal using `FArray.select/store/diff`.
2. Record expected current failures/successes.
3. Keep these tests to validate behavior changes.

Deliverable: reproducible baseline before refactor.

---

## Phase 1 — Define Split Records in Coq Classes

Files:
- `src/classes/SMT_classes.v`
- `src/classes/SMT_classes_instances.v` (if needed)

Steps:
1. Introduce `typ_eqdec` record:
   - `te_carrier : Type`
   - equality/decidable equality payload needed by non-array checker paths.
2. Keep existing `typ_compdec` (or rename to clarify “array-capable”).
3. Provide coercion/conversion:
   - `typ_compdec -> typ_eqdec` (forgetful projection).
4. Add helper accessors and lemmas mirroring existing style.

Deliverable: both records coexist; old code still compiles via compatibility layer.

---

## Phase 2 — Refactor `SMT_terms.v` Core Interpretation to Eq-Only

File:
- `src/SMT_terms.v`

Steps:
1. Keep `t_i : PArray.array typ_compdec` as runtime source of truth in this phase.
2. Introduce eq-only interfaces and bridge functions in `SMT_terms.v` (e.g. `i_eqb_with` + carrier compatibility proof obligations).
3. Prove compatibility lemmas for non-array equality paths without changing checker runtime behavior.
4. Keep array operator interpretation paths unchanged.

Exit criteria:
- New eq-only bridge API exists and compiles.
- Baseline tests still pass with no performance regression.
- No change to runtime `Tindex` semantics yet.

Hotspots:
- `Tindex` interpretation.
- `eqb`/cast/type equality helpers.
- checker interpretation contexts that currently assume full `CompDec`.

Deliverable: non-array checker logic no longer depends on ordering/comparison structures.

---

## Phase 3 — Localize Strong Requirements to Array Operators

Files:
- `src/SMT_terms.v`
- `src/array/Array_checker.v` (and adjacent array proof files)

Steps:
1. Migrate non-array checker proofs to consume eq-only bridge lemmas (still sourced from compdec table).
2. Isolate strong requirements (`OrdType`/`Comparable`) to array-specific operators/proofs.
3. Keep `FArray` semantics unchanged in this phase.
4. Update array checker lemmas/signatures only after non-array migration is stable.

Deliverable: ordering/comparison assumptions are confined to array theory code paths.

---

## Phase 4 — OCaml Reification Split (`smtBtype` / `smtAtom`)

Files:
- `src/trace/smtBtype.ml`
- `src/trace/smtAtom.ml`
- `src/trace/coqTerms.ml` (if constants/signatures need updates)

Steps:
1. Keep existing compdec-based reconstruction semantics as default.
2. Maintain eq-table generation/plumbing as auxiliary data only.
3. Switch OCaml reconstruction (`smtAtom`/checker calls) to eq-only constants only after Coq equivalence lemmas are in place.
4. Detect array usage during reification (`select`/`store`/`diff`, `TFArray`).
5. Require/build strong payload only when arrays are present.
6. Produce explicit user-facing errors when arrays are used but strong instances are missing.

Deliverable: users not using arrays are no longer blocked by missing `Comparable`.

---

## Phase 5 — Tactic and Checker Integration

Files:
- `src/trace/smtCommands.ml`
- solver frontends (`src/verit/verit.ml`, `src/lfsc/lfsc.ml`) only as needed

Steps:
1. Introduce checker/tactic signature changes only after Phases 2–4 equivalence milestones.
2. Roll out integration in small steps (one checker entrypoint at a time), measuring performance after each.
2. Preserve existing command/tactic user interface.
3. Ensure solver logic gating remains unchanged (`LArrays` behavior still explicit).

Safety rule:
- If a step changes SMT semantics, require explicit regression confirmation before merging.

Deliverable: tactics continue to work, now with reduced obligations for non-array goals.

---

## Phase 6 — Cleanup and Compatibility

Steps:
1. Remove transitional wrappers once all call sites are migrated.
2. Keep deprecation aliases if external users depend on old names.
3. Update docs:
   - explain when eq-only vs strong instances are required.
4. Add migration note in changelog.

Deliverable: stable split architecture with clear user guidance.

---

## Validation Matrix

1. **Non-array, uninterpreted-sort goals**
   - should succeed with eq-only instances.
2. **Array goals with full instances**
   - should continue to pass unchanged.
3. **Array goals missing strong instances**
   - should fail with clear, non-anomalous error.
4. `make` + existing test suite.
5. No new timeout regressions on `unit-tests/Tests_compdec_split_baseline.v`.
6. No spurious SAT models introduced by semantic refactors.

---

## Risk Areas

- `src/SMT_terms.v` typing ripple effects (largest Coq proof churn risk).
- `src/array/Array_checker.v` signature coupling to existing `CompDec`.
- OCaml/Coq boundary (`smtBtype.ml` + `coqTerms.ml`) if constants/types drift.

Mitigation:
- keep compatibility wrappers through Phases 2–4,
- migrate incrementally with compile checkpoints,
- avoid semantic changes to `FArray` in this effort.

---

## Recommended Implementation Order (Small, Safe Commits)

1. Add records + conversions (no behavior change).
2. Eq-only refactor in `SMT_terms.v` non-array path.
3. Array-path localization in `SMT_terms.v` + array checker.
4. OCaml reification split and error messages.
5. Cleanup and docs.

---

## Out of Scope (for this migration)

- Replacing `FArray` representation itself.
- Changing SMT-LIB array encoding.
- Altering solver certificate formats.
