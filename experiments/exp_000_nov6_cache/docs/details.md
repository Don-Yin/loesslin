# cache details

```bash
Rscript experiments/exp_000_nov6_cache/run.R
Rscript shared/harness/growth-worker.R --experiments=000
Rscript shared/harness/lines.R
```

- 275/275 shared checks and 9/9 ordinary timing outputs are identical to R.
- source lines against R: +74 / −27.
- coefficient capacity and the cache stay quadratic in the worst case.
- tables are written to `.results/tables/`.
