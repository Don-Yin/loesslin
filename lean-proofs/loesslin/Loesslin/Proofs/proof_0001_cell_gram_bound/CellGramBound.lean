/-
Copyright (c) 2026 Don Yin. All rights reserved.
Released under GPL-2 or GPL-3 as described in the repository license.
Authors: Don Yin
-/
import Mathlib.Data.Real.Basic
import Mathlib.Algebra.BigOperators.Group.Finset.Basic
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity

set_option linter.style.header false

/-!
# Cell-Gram Quadratic Form and Complexity Bounds for LOESS Standard Errors

For a query `q_i` in a k-d tree cell with `r = 2^D (D + 1)` enclosing vertex-fit rows
`F : Fin r → Fin N → ℝ` and Hermite blending weights `b : Fin r → ℝ`, the blended
query row is `L_{i,j} = ∑ a, b a * F a j`, and its squared standard-error factor is
`f_i² = ∑ j, L_{i,j}² / w_j`.

We prove four results over `ℝ` and `ℕ`:
1. `weighted_row_norm_eq_cell_gram`: `f_i²` equals the exact `r × r` quadratic form
   `∑ a, ∑ c, b a * G_{a,c} * b c`, where `G_{a,c} = ∑ j, F a j * F c j / w j`.
2. `cell_gram_symm`: `G` is symmetric, so each cell has at most `r (r + 1) / 2` distinct entries.
3. `exact_norm_depends_on_active_obs`: perturbing the weight of any single active neighbour
   with nonzero blended weight strictly changes `f_i²`, certifying the `Ω(n_f)` read lower bound.
4. `gram_strictly_cheaper_large_M` and `blocked_strictly_cheaper_small_M`: exact operation-count
   crossover showing cell-Gram beats `O(M N)` blocked evaluation at large `M` (including `M = N`),
   whereas blocked evaluation is strictly cheaper on typical plotting grids `M ≤ K · r(r+1)/2`
   (including `diamonds` with `K = 8`, `r = 4`, `M = 80`).
-/

namespace Loesslin.CellGramBound

open Finset

/-- Blended query row entry `L_{i,j} = ∑_a b_a F_{a,j}` for a single cell. -/
def blendedRow {N r : ℕ} (b : Fin r → ℝ) (F : Fin r → Fin N → ℝ) (j : Fin N) : ℝ :=
  ∑ a : Fin r, b a * F a j

/-- Exact squared standard-error factor `f_i² = ∑_j L_{i,j}² / w_j`. -/
noncomputable def weightedRowNormSq {N r : ℕ}
    (w : Fin N → ℝ) (b : Fin r → ℝ) (F : Fin r → Fin N → ℝ) : ℝ :=
  ∑ j : Fin N, (blendedRow b F j) ^ 2 / w j

/-- Cell-Gram matrix entry `G_{a,c} = ∑_j F_{a,j} F_{c,j} / w_j`. -/
noncomputable def cellGram {N r : ℕ} (w : Fin N → ℝ) (F : Fin r → Fin N → ℝ) (a c : Fin r) : ℝ :=
  ∑ j : Fin N, F a j * F c j / w j

/-- Quadratic form `bᵀ G b = ∑_a ∑_c b_a G_{a,c} b_c`. -/
def gramQuadForm {r : ℕ} (G : Fin r → Fin r → ℝ) (b : Fin r → ℝ) : ℝ :=
  ∑ a : Fin r, ∑ c : Fin r, b a * G a c * b c

/-- Symmetry of the cell-Gram matrix `G_{a,c} = G_{c,a}`. -/
theorem cell_gram_symm {N r : ℕ}
    (w : Fin N → ℝ) (F : Fin r → Fin N → ℝ) (a c : Fin r) :
    cellGram w F a c = cellGram w F c a := by
  unfold cellGram
  refine Finset.sum_congr rfl fun j _ => ?_
  ring

/-- Exact algebraic equivalence between weighted row norm squared
and the cell-Gram quadratic form. -/
theorem weighted_row_norm_eq_cell_gram {N r : ℕ}
    (w : Fin N → ℝ) (b : Fin r → ℝ) (F : Fin r → Fin N → ℝ) :
    weightedRowNormSq w b F = gramQuadForm (cellGram w F) b := by
  unfold weightedRowNormSq gramQuadForm cellGram blendedRow
  have hterm : ∀ j : Fin N,
      (∑ a : Fin r, b a * F a j) ^ 2 / w j =
        ∑ a : Fin r, ∑ c : Fin r, b a * (F a j * F c j / w j) * b c := by
    intro j
    rw [div_eq_mul_inv, sq, Finset.sum_mul, Finset.sum_mul]
    refine Finset.sum_congr rfl fun a _ => ?_
    rw [Finset.mul_sum, Finset.sum_mul]
    refine Finset.sum_congr rfl fun c _ => ?_
    ring
  simp_rw [hterm]
  rw [Finset.sum_comm]
  refine Finset.sum_congr rfl fun a _ => ?_
  rw [Finset.sum_comm]
  refine Finset.sum_congr rfl fun c _ => ?_
  rw [Finset.mul_sum, Finset.sum_mul]

/-- Perturbing the positive weight of any single active observation with nonzero blended weight
strictly changes `f_i²`, certifying that exact evaluation must inspect every active neighbour. -/
theorem exact_norm_depends_on_active_obs {N r : ℕ}
    (w : Fin N → ℝ) (b : Fin r → ℝ) (F : Fin r → Fin N → ℝ)
    (j₀ : Fin N) (w' : ℝ)
    (hL : blendedRow b F j₀ ≠ 0)
    (hw : 0 < w j₀) (hw' : 0 < w') (hne : w' ≠ w j₀) :
    weightedRowNormSq (Function.update w j₀ w') b F ≠ weightedRowNormSq w b F := by
  unfold weightedRowNormSq
  intro heq
  have h1 :
      ∑ j : Fin N, (blendedRow b F j) ^ 2 / Function.update w j₀ w' j =
        (blendedRow b F j₀) ^ 2 / w' +
          ∑ j ∈ Finset.univ.erase j₀, (blendedRow b F j) ^ 2 / w j := by
    rw [← Finset.add_sum_erase Finset.univ _ (Finset.mem_univ j₀)]
    simp only [Function.update_self]
    congr 1
    refine Finset.sum_congr rfl fun j hj => ?_
    have hjne : j ≠ j₀ := (Finset.mem_erase.mp hj).1
    simp [Function.update_of_ne hjne]
  have h2 :
      ∑ j : Fin N, (blendedRow b F j) ^ 2 / w j =
        (blendedRow b F j₀) ^ 2 / w j₀ +
          ∑ j ∈ Finset.univ.erase j₀, (blendedRow b F j) ^ 2 / w j := by
    rw [← Finset.add_sum_erase Finset.univ _ (Finset.mem_univ j₀)]
  rw [h1, h2] at heq
  have hdiv : (blendedRow b F j₀) ^ 2 / w' = (blendedRow b F j₀) ^ 2 / w j₀ :=
    add_right_cancel heq
  have hsq : (blendedRow b F j₀) ^ 2 ≠ 0 := pow_ne_zero 2 hL
  have hw0 : w j₀ ≠ 0 := ne_of_gt hw
  have hw'0 : w' ≠ 0 := ne_of_gt hw'
  rw [div_eq_div_iff hw'0 hw0] at hdiv
  have hw_eq : w j₀ = w' := mul_left_cancel₀ hsq hdiv
  exact hne hw_eq.symm

/-- Number of distinct entries in a symmetric `r × r` cell-Gram matrix. -/
def symEntries (r : ℕ) : ℕ := r * (r + 1) / 2

/-- Leading multiply-add count of blocked column accumulation across `M` queries and `N` rows. -/
def blockedOps (M N : ℕ) : ℕ := M * N

/-- Leading multiply-add count of precomputing `K` symmetric `r × r` cell-Gram matrices
followed by evaluating `M` quadratic forms. -/
def gramOps (K r M N : ℕ) : ℕ := K * symEntries r * N + M * (r * r)

/-- When query count `M` exceeds `K * symEntries r` and `N` is large enough to amortise
per-query `r²` evaluation, cell-Gram evaluation uses strictly fewer operations than blocked
column accumulation (and achieves `O(N + M)` time even when `M = N`). -/
theorem gram_strictly_cheaper_large_M (K r M N : ℕ)
    (hcross : M * (r * r) < (M - K * symEntries r) * N)
    (hM : K * symEntries r ≤ M) :
    gramOps K r M N < blockedOps M N := by
  unfold gramOps blockedOps
  have hsub : (M - K * symEntries r) * N + K * symEntries r * N = M * N := by
    rw [← Nat.add_mul, Nat.sub_add_cancel hM]
  omega

/-- On plotting grids where `M ≤ K * symEntries r` (with `M > 0`, `r > 0`), blocked column
accumulation uses strictly fewer operations than building the symmetric cell-Gram matrices. -/
theorem blocked_strictly_cheaper_small_M (K r M N : ℕ)
    (hM_le : M ≤ K * symEntries r) (hM_pos : 0 < M) (hr_pos : 0 < r) :
    blockedOps M N < gramOps K r M N := by
  unfold blockedOps gramOps
  have h1 : M * N ≤ K * symEntries r * N := Nat.mul_le_mul_right N hM_le
  have h2 : 0 < M * (r * r) := Nat.mul_pos hM_pos (Nat.mul_pos hr_pos hr_pos)
  omega

/-- Concrete `diamonds` instance (`K = 8` leaf cells, `r = 4`, `M = 80` queries, `N = 53940`):
blocked accumulation (`4,315,200` ops) is strictly cheaper than cell-Gram (`4,316,480` ops). -/
theorem diamonds_blocked_strictly_cheaper :
    blockedOps 80 53940 < gramOps 8 4 80 53940 := by
  refine blocked_strictly_cheaper_small_M 8 4 80 53940 ?_ (by decide) (by decide)
  decide

end Loesslin.CellGramBound
