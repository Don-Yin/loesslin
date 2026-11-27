# actual-vertex details

```bash
Rscript experiments/exp_001_actual_vertices/run.R
Rscript shared/harness/growth-worker.R --experiments=001
Rscript shared/harness/lines.R
```

- 275/275 shared checks and 9/9 ordinary timing outputs are identical to R.
- source lines against R: +176 / −82.
- the standard input uses 17 tree vertices of 45,000 reserved.
- when every reserved vertex is needed (4 predictors, 256 observations), workspace is 2,506,840 B against R's 2,244,696 B.
- not a general linear-memory solution: storage stays quadratic as the tree grows.
- tables are written to `.results/tables/`.
