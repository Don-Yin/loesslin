# Python port details

```bash
micromamba run -n r-loess-linear python experiments/exp_008_python_skmisc/run.py \
  --sizes 100 174 303 529 922 1606 2800 4879 8503 14818 25823 45000 --rounds 3
Rscript shared/harness/growth-worker.R --experiments=008
```

| N=45,000 | scikit-misc | cache | cache + actual vertices |
| --- | ---: | ---: | ---: |
| seconds | 21.355 | 0.164 | 0.090 |
| workspace, bytes | 20,254,860,600 | 20,257,920,600 | 15,570,600 |
| lines changed | — | +57 / −20 | +161 / −75 |

| N | scikit-misc and cache | cache + actual vertices | R |
| ---: | --- | --- | --- |
| 46,336 | succeed | 16,032,856 B | succeeds |
| 46,337 | crash (SIGSEGV) | 16,033,012 B | workspace error |
| 100,000 | crash (SIGSEGV) | 34,600,600 B in 0.217 s | workspace error |

- scikit-misc 0.5.3 against R revision 90840; degree 2, span 0.5, cell 0.2, exact trace.
- the Python builds agree with each other bit for bit (1,520 comparisons).
- against R the largest difference is 1.059e-14 in fits and 2.776e-16 in standard errors (552 comparisons).
- the Fortran statements match R's after comment removal and one renamed routine.
- the C allocation and error code needed a port.
- one regular predictor only: ties, several predictors, weights and robust families are untested.
- distribution terms are in [licences](../../../docs/licences.md#python-port).
- tables are written to `.results/tables/`.
