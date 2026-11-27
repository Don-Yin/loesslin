# worst-case details

```bash
Rscript experiments/exp_004_worst_case/run.R
Rscript shared/harness/growth-worker.R --experiments=004
```

- 275/275 shared checks at each retention cap: 64 MiB, 1 MiB, 64 KiB and zero.
- stress 21/21, depth 4/4, tied 15/15 and control 6/6 checks are identical.
- over the cap, time is 0.54–0.77 of the cache build's.
- over the cap at N=4,096, workspace is 85–102 MB against the cache build's 219–253 MB.
- over the cap at N=1,024, it is 36–51 MB against 14–16 MB.
- the deepest tree has depth 20 at N=524,289.

a zero-radius vertex has coincident observations throughout its neighbourhood. these inputs leave some unretained:

| case | not retained | fits redone | time / cache |
| --- | ---: | ---: | ---: |
| repeated-grid-3-8192 | 44 | 11,264 | 15.1 |
| repeated-grid-4-4096 | 53 | 6,784 | 7.1 |
| repeated-grid-4-8192 | 95 | 24,320 | 15.1 |
| grid-cloud-2-8192 | 186 | 47,616 | 34.0 |
| grid-cloud-3-8192 | 49 | 12,544 | 38.3 |

- the other tied inputs run at 0.47–0.75 of cache time, and the last grid at 1.30.
- tables are written to `.results/tables/`.
