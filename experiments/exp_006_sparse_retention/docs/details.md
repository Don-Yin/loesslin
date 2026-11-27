# sparse-retention details

```bash
Rscript experiments/exp_006_sparse_retention/run.R
Rscript shared/harness/growth-worker.R --experiments=006
```

- 275/275 shared checks at the default cap and at 0, 4,096 and 65,536 B.
- 15/15 tied comparisons are identical.
- source lines against R: +1,312 / −60 (package: +1,253 / −59).
- ordinary workspace is 0.75–0.90 of the package's.
- ordinary time is 1.00–2.42× the package's.
- that range is not a stable cost: the two-predictor case times at about 9.5 or 22 ms in either build.
- tied inputs run at 0.42–0.79 of cache time; memory still exceeds R's by 1.8–7.5× on 4 of them.
- the candidate remains outside the package.

package before, candidate after:

| tied case | vertices needed | retained | MB | CPU seconds |
| --- | ---: | ---: | ---: | ---: |
| spike-cloud-2-4096 | 775 | 682 → 775 | 69.5 → 20.2 | 0.090 → 0.083 |
| spike-cloud-2-8192 | 786 | 341 → 786 | 70.0 → 39.1 | 0.193 → 0.162 |
| spike-cloud-3-4096 | 1,357 | 512 → 1,357 | 74.3 → 47.2 | 0.299 → 0.221 |
| spike-cloud-3-8192 | 1,338 | 256 → 1,138 | 75.0 → 75.0 | 0.600 → 0.462 |
| spike-cloud-4-4096 | 2,747 | 409 → 1,862 | 91.4 → 91.5 | 1.141 → 0.920 |
| spike-cloud-4-8192 | 2,570 | 204 → 931 | 91.1 → 91.4 | 2.139 → 1.885 |
| repeated-grid-2-4096 | 289 | 289 → 289 | 29.6 → 1.4 | 0.039 → 0.036 |
| repeated-grid-2-8192 | 289 | 289 → 289 | 58.5 → 2.0 | 0.068 → 0.065 |
| repeated-grid-3-4096 | 343 | 343 → 343 | 47.2 → 2.4 | 0.056 → 0.053 |
| repeated-grid-3-8192 | 343 | 256 → 343 | 70.0 → 3.3 | 0.096 → 0.088 |
| repeated-grid-4-4096 | 625 | 409 → 625 | 73.1 → 6.5 | 0.147 → 0.128 |
| repeated-grid-4-8192 | 625 | 204 → 625 | 73.8 → 7.8 | 0.254 → 0.212 |
| grid-cloud-2-8192 | 2,611 | 341 → 2,611 | 77.8 → 11.9 | 0.391 → 0.313 |
| grid-cloud-3-8192 | 3,212 | 256 → 3,212 | 87.0 → 21.7 | 0.638 → 0.605 |
| grid-cloud-4-8192 | 5,699 | 204 → 5,699 | 116.8 → 53.7 | 1.415 → 0.808 |

- tables are written to `.results/tables/`.
