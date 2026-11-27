# reduction details

```bash
Rscript experiments/exp_003_reductions/run.R
Rscript shared/harness/growth-worker.R --experiments=003
```

| variant | lines against R | extra checks | verdict |
| --- | ---: | ---: | --- |
| `block_buffer_by_vertex_count` | +2,160 / −38 | — | keep |
| `source_defaults` | +2,160 / −38 | — | keep |
| `probes_out_of_production` | +2,178 / −38 | 419/419 | keep |
| `trimmed_qr` | +1,727 / −38 | 75/75 | keep |
| `single_plan_path` | +2,074 / −38 | 6/6 | drop |
| `no_instrumented_ehg128` | +1,763 / −38 | 19/19 | keep |
| `single_vertex_fit` | +2,006 / −60 | 491/491 | keep |
| `zero_radius_retained_first` | +2,191 / −38 | 565/565 | keep |

- every variant passes the 275 shared checks.
- `block_buffer_by_vertex_count` requests 15,701,128 B on the ordinary large case; the others 38,732,424 B.
- the dropped variant takes 1.8–4.3× the kept builds' time with one predictor.
- `no_instrumented_ehg128` needs 130 vertices instead of 10 at a flagged point.
- tables are written to `.results/tables/`.
