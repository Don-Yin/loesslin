# shorter-source details

```bash
Rscript experiments/exp_007_shorter_source/run.R
Rscript shared/harness/growth-worker.R --experiments=007
```

| source | package | deletions_only | reduced |
| --- | ---: | ---: | ---: |
| physical lines | 3,982 | 2,757 | 2,518 |
| changes against R | +1,333 / −576 | +1,277 / −1,748 | +1,187 / −1,896 |

| seconds | package | deletions_only | reduced | R |
| --- | ---: | ---: | ---: | ---: |
| N=20,000, 80 queries | 0.010 | 0.010 | 0.020 | 4.092 |
| N=2,000, 2,000 queries | 0.008 | 0.007 | 0.030 | 0.119 |
| grid-cloud-4-8192 | 1.431 | 1.461 | 2.357 | 1.672 |

| change tried on top of deletions_only | time / deletions_only |
| --- | ---: |
| `d-unified-plan` | 1.91–3.95 |
| `p-canonical-ifit` | 1.01–1.17 |
| `e-shared-features` | 1.020–1.027 |
| `g-blas-axpy` | 0.993–1.015 |

- both shorter builds pass 275/275 shared checks and 324 package predictions at each cap.
- `reduced` costs 2.00–3.75× the package's time with one predictor.
- the deletions fit the standalone package only: complete R stats still needs its fitter and direct predictor.
- the fused-sum reduction is left out because it changes NaN bit patterns.
- tables are written to `.results/tables/`.
