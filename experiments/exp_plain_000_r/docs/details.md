# Readable R method

## purpose and scope

- These are teaching implementations, not bit-identical replacements for R's native interface.
- `src/method.R` handles one or two predictors; `src/one-predictor.R` is an independent one-predictor version.
- Both methods return the standard-error factor: `predict(fit, queries, se=TRUE)$se.fit / fit$s`.
- Inputs have already been divided by `fit$divisor`, matching the coordinates seen by R's native routine.
- The method files are unchanged from the checked 2026-11-18 readable rewrites.
- Method dependencies are base R only; the harness also uses the project's `jsonlite` package and BLAS probe.

## run

```bash
Rscript experiments/exp_plain_000_r/run.R
Rscript experiments/exp_plain_000_r/run.R --checks-only --no-profile
Rscript experiments/exp_plain_000_r/run.R --memory-only --no-profile
```

- The default run checks all cases, then measures time and memory separately at every standard size.
- The entry starts a fresh R worker with arithmetic-library thread limits set before R loads BLAS.
- `.results/json/run.json` records R 4.5.2, OpenBLAS 0.3.33 and one queried BLAS thread.
- Profiling is on by default at `.results/profile/run.Rprof`; `--no-profile` is the sole opt-out.
- Sourcing `run.R` defines its entry without running or profiling the experiment.

## reference inputs

- The producer freezes shared inputs at `../../shared/artifacts/plain-inputs-v1/` relative to this document.
- The artifact's `index.tsv` names every upstream input and producer command; its manifest declares each payload.
- The original nine-case generator is promoted in place to `shared/plain/inputs.R` at the project root.
- Binary payloads use little-endian doubles and column-major matrices, with no decimal conversion.
- All nine cases' input and answer binaries match the original isolated fixtures byte for byte.
- The standard growth answers come from the existing frozen `r-growth/predictions.rds` artifact.
- No consumer reads another experiment's private `.results/` tree; frozen payloads are never overwritten.

## numerical checks

`d` counts predictors, `n` counts training rows, and `deg` gives the local polynomial degree.

`span` sets the neighborhood fraction; `cell` sets the tree-cell size parameter.

| case | full: maximum absolute error | one predictor: maximum absolute error |
| --- | ---: | ---: |
| d1-n100-deg2 | 2.38697950294409e-15 | 2.38697950294409e-15 |
| d1-n1000-deg2 | 2.63677968348475e-16 | 2.63677968348475e-16 |
| d1-n20000-deg2 | 2.49800180540660e-16 | 2.49800180540660e-16 |
| d1-n3000-cell05 | 2.22044604925031e-16 | 2.22044604925031e-16 |
| d1-n3000-deg1 | 1.31838984174237e-16 | 1.31838984174237e-16 |
| d1-n3000-span75 | 4.99600361081320e-16 | 4.99600361081320e-16 |
| d2-n2000-deg1 | 1.94289029309402e-16 | not applicable |
| d2-n2000-deg2 | 7.35522753814166e-16 | not applicable |
| d2-n4000-cell05 | 5.41233724504764e-16 | not applicable |

- Source: `.results/tables/checks.csv`; compared values are retained under `.results/values/`.
- All applicable checks are finite and below the explicit numerical-check threshold of `1e-9`.
- None of the full-output comparisons is bit-identical to R; this is numerical agreement, not exact equivalence.
- Direct singular-value decomposition and the order of influence mixing differ from native R's arithmetic.
- The full method checks all nine cases; the one-predictor method checks only the six applicable cases.

## growth measurements

| at 45,000 training rows | full | one predictor | saved R native |
| --- | ---: | ---: | ---: |
| elapsed median, seconds | 1.203 | 1.198 | 22.8786976969568 |
| elapsed minimum, seconds | 0.691 | 0.784 | 20.9181164010079 |
| elapsed maximum, seconds | 2.023 | 2.439 | 23.0376369440346 |
| user CPU median, seconds | 0.584 | 0.617 | not recorded |
| measured calls | 9 | 9 | 5 |

- Source: `.results/tables/growth.csv`; individual calls are in `.results/tables/growth-rounds.csv`.
- R baseline source: `experiments/shared/artifacts/r-growth/growth.csv` at the project root.
- The twelve sizes are the protocol's `as.integer(10^seq(2, log10(45000), length.out=12))`.
- Input: one predictor, 80 queries, span 0.5, degree 2, cell 0.2, and the established seed 20261105.
- Times cover the complete teaching call, including tree construction and every query; method order alternates.
- Input loading, garbage collection and comparison are outside each clock; the default profiler remains on.
- The saved R baseline times public `predict(se=TRUE)` calls and excludes fitting, as the protocol specifies.
- R baseline and teaching-method runs were separate; system load and BLAS differences limit speed-ratio claims.
- Both elapsed and user CPU times are saved; the figure shows elapsed medians, as the protocol requires.

## allocation measurements

| at 45,000 rows | bytes | what the number counts |
| --- | ---: | --- |
| full | 1,528,433,104 | total R heap allocations with a byte count |
| one predictor | 1,345,260,968 | total R heap allocations with a byte count |
| R native | 20,254,860,600 | native workspace requested by `predict(se=TRUE)` |

- Sources: `.results/tables/memory.csv` and `experiments/shared/artifacts/r-growth/growth.csv`.
- `Rprofmem()` traces one warmed method call per size and build, at threshold zero.
- The sum includes allocations freed during the call and excludes any unpriced heap-page events.
- Input loading, warm-up, garbage collection and comparison run outside the trace.
- The trace excludes native allocations outside R's heap; the measurements do not quantify peak live memory.
- The figure shares a byte axis with R's workspace request; the different scopes rule out a direct memory ratio.
- `.results/json/memory-run.json` records the scope and runtime; `.results/logs/memory.log` records execution.
- `--memory-only` reruns these traces without overwriting the saved timings or check tables.

## source and array sizes

| method | physical source lines | code-only lines | widest code line |
| --- | ---: | ---: | ---: |
| full | 206 | 183 | 99 |
| one predictor | 92 | 81 | 98 |

- Source: `.results/tables/source-lines.csv`; the figure counts physical lines, including comments and blanks.
- The native R reference has 3,186 physical lines, from `r-growth/manifest.json`; `register.c` is excluded.
- Native R provides a broader interface, so this is a source-scope comparison, not an equal-feature reduction.
- The two teaching versions are kept because their generality versus readability is the experiment's comparison.
- Let `nf` count neighborhood rows and `p` count polynomial columns; one local matrix holds `8 * nf * p` bytes.
- At 45,000 rows, `nf=22,500`, `p=3`, and one design or thin decomposition matrix holds 540,000 bytes.
- The current operator has 45,000 doubles: 360,000 bytes; neither method retains all query influence rows.
- Full mixing coefficients hold 272 bytes on the standard grid; the one-predictor coefficients hold 32 bytes.
- Sources: `.results/tables/growth.csv` and `.results/tables/case-arrays.csv`.
- Those array sizes are a separate audit; the figure uses the allocation totals above.
- For fixed predictor count and degree, storage is linear in observations, queries, vertices and cells.

## figure and retained outputs

- The standard result builder is `docs/figures/result/standard.py` with `LOESS_FIGURE_EXPERIMENT=plain_000`.
- The right panels enlarge the orange boxes; all axes are linear and `GB` means one billion bytes.
- Marker `0` identifies this experiment; filled denotes the full method and outlined denotes one predictor.
- Source bars count physical lines; the reference code has a broader scope than the teaching methods.
- `.results/00-result.png` is the reviewed figure; `docs/assets/exp_plain_000-result.png` is its README copy.
- The checker bundle is `docs/figures/.bundles/plain-000-standard/` at the project root.
- Tables, checked values, runtime records, execution logs and profiles stay in purpose-specific `.results/` folders.
- Private BLAS-probe build products belong in `.intermediates/`; they are not shared inputs.

## verification and figure rebuild

```bash
Rscript tests/plain-harness.R
```

- The regression check covers frozen inputs, error semantics, array scope, argument validation and source safety.
- A separate real `--no-profile --checks-only` run completed without touching the saved profile.
- `tests.log` and `no-profile-check.log` in `.results/logs/` retain the execution evidence.

```bash
S="$HOME/system-macos/active-work/skills"
export PYTHONPATH="$S/slice-zoom/references"
export LOESS_FIGURE_EXPERIMENT=plain_000
bash "$S/python-plotting-convention/scripts/checker.sh" \
  docs/figures/result/standard.py 16 --outdir docs/figures/.bundles/plain-000-standard
```

- The 16 cm figure passes; see `checker-report.json` in its bundle for the exact findings and layout metrics.

## limits

- Checks cover the specified finite, in-range, unit-weight one- and two-predictor inputs, not the full R API.
- Warnings, errors, missing-value handling, formula parsing, robust families and extrapolation are not reproduced.
- Tied or nearly singular inputs outside these nine cases are not validated here.
- No method was optimized or changed for these measurements; the purpose is an explainable implementation.
