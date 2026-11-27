# package-source details

```bash
Rscript experiments/exp_005_package_source/run.R
Rscript shared/harness/growth-worker.R --experiments=005
```

- 275/275 shared checks, 15/15 tied comparisons and 6/6 controls are identical.
- source lines against R: +1,253 / −59.
- tied workspace exceeds R's by 6–20× on 9 inputs.

retaining zero-radius vertices first removes the redone fits:

| case | fits redone | CPU seconds | after / cache |
| --- | ---: | ---: | ---: |
| repeated-grid-3-8192 | 11,264 → 0 | 2.37 → 0.10 | 0.66 |
| repeated-grid-4-4096 | 6,784 → 0 | 1.36 → 0.15 | 0.77 |
| repeated-grid-4-8192 | 24,320 → 0 | 5.24 → 0.26 | 0.77 |
| grid-cloud-2-8192 | 47,616 → 0 | 23.32 → 0.39 | 0.57 |
| grid-cloud-3-8192 | 12,544 → 0 | 29.57 → 0.64 | 0.83 |

- the last grid stays slower than the cache build (1.40 against 1.15 s): it retains 204 of the 5,699 vertices it needs.
- tables are written to `.results/tables/`.
