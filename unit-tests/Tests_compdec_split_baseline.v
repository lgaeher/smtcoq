(**************************************************************************)
(*                                                                        *)
(*     SMTCoq                                                             *)
(*                                                                        *)
(*   Baseline tests for CompDec split migration                           *)
(*                                                                        *)
(**************************************************************************)

Require Import SMTCoq.
From Stdlib Require Import ZArith.

Local Open Scope Z_scope.

Section Baseline.

  Goal forall (A : Type) (x y : A) (f : A -> A), y = x -> f x = f y.
  Proof using.
    intros A x y f Hxy.
    Fail smt.
  Abort.

  Goal forall (A : Type) `{CompDec A} (x y : A) (f : A -> A), y = x -> f x = f y.
  Proof using.
    smt.
  Qed.

  Import FArray.
  Local Open Scope farray_scope.

  Goal forall (a : farray Z Z) i j, i = j -> a[i] = a[j].
  Proof using.
    smt.
  Qed.

End Baseline.
