import RequestProject.Cone

/-!
# Why a locality-based counting argument cannot bound the algebra

The manuscript's remark *"Where a locality-based counting argument breaks down"* has three parts,
and this file proves all three.

The argument being examined is the natural one: on a graph of bounded degree the operators that a
local ansatz can reach are supported on connected subgraphs of at most `diam(G) + 1` vertices,
there are only

`countingBound n m = ∑_{k ≤ m} C(n,k) · 3 ^ k`

Pauli strings supported on subsets of size at most `m`, and that sum is polynomial in `n` for
fixed `m`.  The three steps proved here are:

* `CMT.Cone.countingBound_le_poly` — the counting step is indeed polynomial in `n` once the
  radius `m` is held fixed: `countingBound n m ≤ (m+1) · (n·3) ^ m`;
* `CMT.Cone.countingBound_full` — but at `m = n`, which is what `diam(G) + 1` is for a chain
  (`CMT.Cone.path_ball_ne_univ`, `CMT.Cone.path_eccentricity_ge`), the same sum is exactly `4 ^ n`,
  so the counting step returns an exponential bound and contradicts nothing;
* `CMT.Cone.card_le_of_maxDegLe_of_ball_eq_univ` and
  `CMT.Cone.not_ball_eq_univ_of_maxDegLe` — the two hypotheses cannot be combined: a graph of
  maximum degree at most `d` in which some vertex reaches every other one within `r` steps has at
  most `(d+1) ^ r` vertices (a Moore-type bound), so for `n > (d+1) ^ r` bounded degree and
  bounded diameter are incompatible.

The consequence for the paper is that no bound on the degree can be substituted for a bound on the
diameter, which is why the criterion of the cluster section is stated in terms of the *sizes of
the connected pieces* and not in terms of the degree.  Everything is combinatorial and uses only
the ball of `Cone.lean`, so the same lemmas also bound the size of a causal cone
(`CMT.Cone.card_ball_le_of_maxDegLe`).
-/

open scoped BigOperators

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### Degrees and balls -/

open Classical in
/-- The neighbourhood of `v` in the (undirected) topology graph. -/
noncomputable def nbhd (E : Fin n → Fin n → Prop) (v : Fin n) : Finset (Fin n) :=
  Finset.univ.filter (fun w => Adj E v w)

open Classical in
lemma mem_nbhd {E : Fin n → Fin n → Prop} {v w : Fin n} : w ∈ nbhd E v ↔ Adj E v w := by
  simp [nbhd]

/-- `E` has maximum degree at most `d`. -/
def MaxDegLe (E : Fin n → Fin n → Prop) (d : ℕ) : Prop := ∀ v, (nbhd E v).card ≤ d

/-- The path topology has maximum degree at most two, in the `MaxDegLe` formulation. -/
theorem pathE_maxDegLe : MaxDegLe (pathE (n := n)) 2 := by
  classical
  intro v
  have hsub : nbhd (pathE (n := n)) v ⊆ Finset.univ.filter (fun k => pathE v k) := by
    intro w hw
    rcases mem_nbhd.mp hw with h | h
    · simp [h]
    · simp only [Finset.mem_filter, Finset.mem_univ, true_and]
      unfold pathE at h ⊢
      omega
  exact le_trans (Finset.card_le_card hsub) (pathE_degree_le_two v)

open Classical in
/-- One layer of the ball is contained in the previous one together with its neighbourhoods. -/
lemma ball_succ_subset_biUnion (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    ball E A (r + 1) ⊆ ball E A r ∪ (ball E A r).biUnion (nbhd E) := by
  intro v hv
  rcases mem_ball_succ.mp hv with h | ⟨u, hu, hadj⟩
  · exact Finset.mem_union_left _ h
  · exact Finset.mem_union_right _ (Finset.mem_biUnion.mpr ⟨u, hu, mem_nbhd.mpr hadj⟩)

/-- A ball grows by a factor of at most `d + 1` per layer. -/
lemma card_ball_succ_le_of_maxDegLe {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) (r : ℕ) :
    (ball E A (r + 1)).card ≤ (ball E A r).card * (d + 1) := by
  classical
  have h₁ : (ball E A (r + 1)).card
      ≤ (ball E A r).card + ((ball E A r).biUnion (nbhd E)).card :=
    le_trans (Finset.card_le_card (ball_succ_subset_biUnion E A r)) (Finset.card_union_le _ _)
  have h₂ : ((ball E A r).biUnion (nbhd E)).card ≤ ∑ u ∈ ball E A r, (nbhd E u).card :=
    Finset.card_biUnion_le
  have h₃ : ∑ u ∈ ball E A r, (nbhd E u).card ≤ (ball E A r).card * d := by
    have := Finset.sum_le_sum (fun u (_ : u ∈ ball E A r) => hd u)
    simpa [Finset.sum_const, smul_eq_mul] using this
  calc (ball E A (r + 1)).card ≤ (ball E A r).card + (ball E A r).card * d := by omega
    _ = (ball E A r).card * (d + 1) := by ring

/-- **A Moore-type bound on the causal cone.**  In a graph of maximum degree at most `d`, the ball
of radius `r` around `A` has at most `|A| · (d+1) ^ r` vertices. -/
theorem card_ball_le_of_maxDegLe {E : Fin n → Fin n → Prop} {d : ℕ} (hd : MaxDegLe E d)
    (A : Finset (Fin n)) : ∀ r : ℕ, (ball E A r).card ≤ A.card * (d + 1) ^ r := by
  intro r
  induction r with
  | zero => simp
  | succ r ih =>
    calc (ball E A (r + 1)).card ≤ (ball E A r).card * (d + 1) :=
          card_ball_succ_le_of_maxDegLe hd A r
      _ ≤ A.card * (d + 1) ^ r * (d + 1) := Nat.mul_le_mul_right _ ih
      _ = A.card * (d + 1) ^ (r + 1) := by ring

/-- **Bounded degree and bounded diameter force boundedly many qubits.**  If every vertex has
degree at most `d` and the ball of radius `r` around `A` is already the whole register, then
`n ≤ |A| · (d+1) ^ r`. -/
theorem card_le_of_maxDegLe_of_ball_eq_univ {E : Fin n → Fin n → Prop} {d : ℕ}
    (hd : MaxDegLe E d) {A : Finset (Fin n)} {r : ℕ} (h : ball E A r = Finset.univ) :
    n ≤ A.card * (d + 1) ^ r := by
  have := card_ball_le_of_maxDegLe hd A r
  rw [h] at this
  simpa using this

/-- The contrapositive, which is the form the manuscript uses: on more than `(d+1) ^ r` qubits no
graph of maximum degree at most `d` has a vertex reaching every other one within `r` steps.  A
bounded-degree family therefore cannot have bounded diameter as `n` grows, and the two hypotheses
of the counting argument are never satisfied together. -/
theorem not_ball_eq_univ_of_maxDegLe {E : Fin n → Fin n → Prop} {d r : ℕ} (hd : MaxDegLe E d)
    (hn : (d + 1) ^ r < n) (v : Fin n) : ball E {v} r ≠ Finset.univ := by
  intro h
  have := card_le_of_maxDegLe_of_ball_eq_univ hd h
  simp only [Finset.card_singleton, one_mul] at this
  omega

/-! ### The counting step itself -/

/-- The quantity the locality-based argument counts: the number of Pauli strings supported on some
subset of at most `m` of the `n` qubits, the identity included.  (There are `C(n,k)` subsets of
size `k` and `3 ^ k` Pauli strings with full support on such a subset; the `k = 0` term is the
identity.) -/
def countingBound (n m : ℕ) : ℕ := ∑ k ∈ Finset.range (m + 1), n.choose k * 3 ^ k

/-- With the radius `m` held fixed the counting step is polynomial in the qubit number: this is
the half of the argument that is correct. -/
theorem countingBound_le_poly (hn : 1 ≤ n) (m : ℕ) : countingBound n m ≤ (m + 1) * (n * 3) ^ m := by
  have hterm : ∀ k ∈ Finset.range (m + 1), n.choose k * 3 ^ k ≤ (n * 3) ^ m := by
    intro k hk
    have hk' : k ≤ m := Nat.lt_succ_iff.mp (Finset.mem_range.mp hk)
    calc n.choose k * 3 ^ k ≤ n ^ k * 3 ^ k :=
          Nat.mul_le_mul_right _ (Nat.choose_le_pow n k)
      _ = (n * 3) ^ k := (Nat.mul_pow n 3 k).symm
      _ ≤ (n * 3) ^ m := Nat.pow_le_pow_right (by omega) hk'
  calc countingBound n m ≤ ∑ _k ∈ Finset.range (m + 1), (n * 3) ^ m :=
        Finset.sum_le_sum hterm
    _ = (m + 1) * (n * 3) ^ m := by simp

/-- But at the radius the argument itself dictates for a chain — `diam(G) + 1 = n` — the same sum
is exactly `4 ^ n`.  The counting step then returns an exponential bound, consistent with the fact
that the chain's algebra really is the whole of `su(2ⁿ)`. -/
theorem countingBound_full (n : ℕ) : countingBound n n = 4 ^ n := by
  have h : ((3 : ℕ) + 1) ^ n = ∑ k ∈ Finset.range (n + 1), 3 ^ k * 1 ^ (n - k) * n.choose k :=
    add_pow 3 1 n
  simp only [one_pow, mul_one] at h
  unfold countingBound
  rw [show (4 : ℕ) = 3 + 1 by norm_num, h]
  exact Finset.sum_congr rfl (fun k _ => by ring)

/-! ### The chain has unbounded eccentricity -/

/-- On the chain, the qubit `r + 1` is outside the ball of radius `r` around qubit `0`: the
eccentricity of a chain end is `n - 1`, not a constant. -/
theorem path_ball_ne_univ (hn : 0 < n) {r : ℕ} (hr : r + 1 < n) :
    ball (pathE (n := n)) {⟨0, hn⟩} r ≠ Finset.univ := by
  classical
  intro h
  have hmem : (⟨r + 1, hr⟩ : Fin n) ∈ ball (pathE (n := n)) {⟨0, hn⟩} r := by
    rw [h]; exact Finset.mem_univ _
  have := path_ball_subset hn r hmem
  simp only [Finset.mem_filter, Finset.mem_univ, true_and] at this
  omega

/-- Hence the radius the counting argument would have to use on a chain grows with `n`. -/
theorem path_eccentricity_ge (hn : 0 < n) {r : ℕ}
    (h : ball (pathE (n := n)) {⟨0, hn⟩} r = Finset.univ) : n ≤ r + 1 := by
  by_contra hcon
  exact path_ball_ne_univ hn (by omega) h

end Cone
end CMT
