# 0001 · Cell-Gram quadratic form and complexity bounds

## Claim

For a query `q_i` in a k-d tree cell with `r = 2^D (D + 1)` vertex-fit rows `F` and Hermite weights `b`:

- `weighted_row_norm_eq_cell_gram`: `∑_j (∑_a b_a F_{a,j})² / w_j = ∑_a ∑_c b_a G_{a,c} b_c`.
- `cell_gram_symm`: `G_{a,c} = G_{c,a}` (`r(r+1)/2` distinct entries per cell).
- `exact_norm_depends_on_active_obs`: perturbing any active neighbour weight changes `f_i²` (`Ω(n_f)` read bound).
- `gram_strictly_cheaper_large_M`: cell-Gram beats `O(MN)` when `M > K r(r+1)/2` and `N` amortises `M r²`.
- `blocked_strictly_cheaper_small_M`: blocked evaluation is strictly cheaper whenever `0 < M ≤ K r(r+1)/2`.
- `diamonds_blocked_strictly_cheaper`: on `diamonds` (`K = 8`, `r = 4`, `M = 80`, `N = 53940`), `4,315,200 < 4,316,480`.

## Verification

Built cleanly with Lean `v4.33.1` + Mathlib `v4.33.1` (`lake build Loesslin`, zero `sorry`s, standard axioms only).
