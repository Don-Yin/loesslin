# prototype details

```bash
Rscript experiments/exp_002_baseline_prototype/run.R
Rscript shared/harness/growth-worker.R --experiments=002
```

- 275/275 shared checks are identical to R.
- source lines against R: +2,160 / −38.
- ordinary CPU time is 0.08–0.89 of the cache build's.
- workspace is 479,184 B at N=500 (R: 2,554,600 B) and 178,433,184 B at N=200,000.
- with several predictors, workspace is 0.06–1.9 of the cache build's.
- tables are written to `.results/tables/`.
