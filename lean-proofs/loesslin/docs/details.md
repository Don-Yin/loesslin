# Loesslin Lean 4 package

Build and verify with the pinned Lean v4.33.1 toolchain (`lean-toolchain`):

```bash
export PATH="$HOME/.elan/bin:$PATH"
cd lean-proofs/loesslin
lake build Loesslin
```

Dependencies come from the prebuilt Mathlib `v4.33.1` cache cloned into `.lake/packages`.
