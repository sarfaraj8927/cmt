import RequestProject.Adaptive
import RequestProject.DegreeDiameter

/-!
# How much of the device has to be protected?

`RequestProject/Channels.lean` shows that a channel supported off the depth-`L` causal cone of
the readout acts as the identity on the readout.  This file turns that into the engineering
statement it is meant to support: a *budget*.

* `CMT.Cone.runInstrs_filter_eq` — **off-cone instructions can be deleted from anywhere in the
  circuit**, not only from its end: if every instruction of a circuit either acts inside the cone
  or misses it entirely, then running the circuit gives literally the same operator as running
  only the in-cone instructions.  Consequently the loss (`trace_runInstrs_filter_eq`) and every
  gradient (`heisGrad_runInstrs_filter_eq`) of the noisy device coincide *exactly* with those of
  the device in which all off-cone noise has been switched off.
* `CMT.Cone.card_protected_le` — in a topology of maximum degree `d`, the set of qubits that must
  be protected has at most `|A| · (d+1)^L` elements, independently of the register size `n`;
* `CMT.Cone.card_unprotected_ge`, `CMT.Cone.unprotected_fraction_ge` — hence at least
  `n − |A|(d+1)^L` qubits, a fraction `1 − |A|(d+1)^L / n` of the device, can be left completely
  unprotected without changing the training dynamics by anything at all.

The picture is that error-correction resources may be allocated *non-uniformly*: full distance
inside the cone, none outside, with the cone size controlled by the topology's degree and the
circuit depth rather than by the number of qubits.
-/

open scoped BigOperators
open Matrix

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### Deleting off-cone instructions -/

/-- **Off-cone noise can be deleted from anywhere in the circuit.**  If every instruction either
acts inside the region `S` or misses `S` altogether, then the Heisenberg image of an observable
supported in `S` is exactly the image produced by the in-region instructions alone. -/
theorem runInstrs_filter_eq {S : Finset (Fin n)} :
    ∀ (C : List (Instr n)), (∀ c ∈ C, c.supp ⊆ S ∨ Disjoint S c.supp) →
      ∀ {O : Op n}, O ∈ pauliAlg S →
        runInstrs C O = runInstrs (C.filter (fun c => decide (c.supp ⊆ S))) O := by
  classical
  intro C
  induction C with
  | nil => intro _ O _; rfl
  | cons c cs ih =>
      intro h O hO
      by_cases hsub : c.supp ⊆ S
      · have hmem : c.adj O ∈ pauliAlg S := by
          have hu : S ∪ c.supp = S := Finset.union_eq_left.mpr hsub
          have := c.adj_mem hO
          rwa [hu] at this
        rw [List.filter_cons_of_pos (by simpa using hsub), runInstrs_cons, runInstrs_cons]
        exact ih (fun d hd => h d (by simp [hd])) hmem
      · have hdisj : Disjoint S c.supp := by
          rcases h c (by simp) with hc | hc
          · exact absurd hc hsub
          · exact hc
        rw [List.filter_cons_of_neg (by simpa using hsub), runInstrs_cons,
          c.adj_eq_self_of_disjoint hdisj hO]
        exact ih (fun d hd => h d (by simp [hd])) hO

/-- The loss of the device with off-cone noise equals the loss of the device without it. -/
theorem trace_runInstrs_filter_eq {S : Finset (Fin n)} (C : List (Instr n))
    (hC : ∀ c ∈ C, c.supp ⊆ S ∨ Disjoint S c.supp) (rho : Op n) {O : Op n}
    (hO : O ∈ pauliAlg S) :
    (rho * runInstrs C O).trace
      = (rho * runInstrs (C.filter (fun c => decide (c.supp ⊆ S))) O).trace := by
  classical
  rw [runInstrs_filter_eq C hC hO]

/-- Every gradient of the device with off-cone noise equals the corresponding gradient of the
device without it. -/
theorem heisGrad_runInstrs_filter_eq {S : Finset (Fin n)} (C : List (Instr n))
    (hC : ∀ c ∈ C, c.supp ⊆ S ∨ Disjoint S c.supp) (rho G : Op n) {O : Op n}
    (hO : O ∈ pauliAlg S) :
    heisGrad rho G (runInstrs C O)
      = heisGrad rho G (runInstrs (C.filter (fun c => decide (c.supp ⊆ S))) O) := by
  classical
  rw [runInstrs_filter_eq C hC hO]

/-! ### The size of the region that must be protected -/

open Classical in
/-- The qubits that must be protected: the depth-`L` causal cone of the readout. -/
noncomputable def protectedSet (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (L : ℕ) :
    Finset (Fin n) := ball E A L

/-- **The protected region is small.**  In a topology of maximum degree at most `d`, the qubits
that must be protected number at most `|A| · (d+1)^L`, regardless of how many qubits the device
has. -/
theorem card_protected_le {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) (L : ℕ) : (protectedSet E A L).card ≤ A.card * (d + 1) ^ L :=
  card_ball_le_of_maxDegLe hd A L

/-- **The unprotected region is large.**  At least `n − |A|(d+1)^L` qubits may be left
unprotected. -/
theorem card_unprotected_ge {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) (L : ℕ) :
    n - A.card * (d + 1) ^ L ≤ ((protectedSet E A L)ᶜ).card := by
  classical
  have hcard : ((protectedSet E A L)ᶜ).card = n - (protectedSet E A L).card := by
    rw [Finset.card_compl]
    simp
  rw [hcard]
  exact Nat.sub_le_sub_left (card_protected_le hd A L) n

/-- The same as a fraction of the device. -/
theorem unprotected_fraction_ge {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) (L : ℕ) (hn : 0 < n) :
    1 - (A.card * (d + 1) ^ L : ℝ) / n ≤ (((protectedSet E A L)ᶜ).card : ℝ) / n := by
  classical
  have hn' : (0 : ℝ) < n := by exact_mod_cast hn
  have hcard : ((protectedSet E A L)ᶜ).card = n - (protectedSet E A L).card := by
    rw [Finset.card_compl]
    simp
  have hle : (protectedSet E A L).card ≤ n := by
    have : (protectedSet E A L).card ≤ (Finset.univ : Finset (Fin n)).card :=
      Finset.card_le_card (Finset.subset_univ _)
    simpa using this
  have hreal : (((protectedSet E A L)ᶜ).card : ℝ) = (n : ℝ) - ((protectedSet E A L).card : ℝ) := by
    rw [hcard, Nat.cast_sub hle]
  rw [hreal, sub_div, div_self (ne_of_gt hn')]
  have hmono : ((protectedSet E A L).card : ℝ) ≤ (A.card * (d + 1) ^ L : ℝ) := by
    exact_mod_cast card_protected_le hd A L
  have hdiv : ((protectedSet E A L).card : ℝ) / n ≤ (A.card * (d + 1) ^ L : ℝ) / n :=
    div_le_div_of_nonneg_right hmono hn'.le
  linarith

/-- **Non-uniform protection, in one statement.**  Fix a readout on `A` and a depth-`L` circuit in
a topology of maximum degree `d`.  Then (i) at most `|A|(d+1)^L` qubits lie in the cone, and
(ii) an arbitrary noise process on the remaining qubits — of any strength, at any point of the
circuit — leaves the loss and every gradient exactly unchanged.  Error-correction resources spent
outside the cone buy nothing that affects training. -/
theorem nonuniform_protection {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) (L : ℕ) :
    (protectedSet E A L).card ≤ A.card * (d + 1) ^ L ∧
      ∀ (Noise : List ((k : ℕ) × (Fin k → Op n))),
        (∀ c ∈ Noise, (∀ i, c.2 i ∈ pauliAlgOff (protectedSet E A L)) ∧ IsTP c.2) →
        ∀ {p : PauliLabel n}, ConeReach E A L p → ∀ rho G : Op n,
          (rho * runAdj Noise (W p)).trace = (rho * W p).trace ∧
            heisGrad rho G (runAdj Noise (W p)) = heisGrad rho G (W p) := by
  refine ⟨card_protected_le hd A L, ?_⟩
  intro Noise hN p hp rho G
  exact cone_noise_irrelevant Noise hN hp rho G

end Cone
end CMT
