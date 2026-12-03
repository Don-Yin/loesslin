# plain-method inputs, version 1: details

- Upstream: the 2026-11-18 isolated case generator, promoted as `shared/plain/inputs.R`.
- Growth inputs: `shared/harness/common.R:toby_data`.
- Growth answers: frozen `r-growth/predictions.rds`; its timings stay in `r-growth/growth.csv`.
- `index.tsv` lists each payload, its upstream input and producer command.
- Binary layout: little-endian doubles; matrices are column-major; answers are `se.fit / residual.scale`.
- Regenerate only at a new artifact identity; the producer refuses to overwrite this frozen version.
- Initial generation: `Rscript experiments/exp_plain_000_r/run.R`.
