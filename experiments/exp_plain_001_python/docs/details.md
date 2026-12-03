# Readable NumPy method

## purpose and scope

- These teaching implementations explain R's standard-error factors without reproducing its native interface.
- `src/loess_se.py` handles one or two predictors; `src/loess_se_1d.py` is independent and handles one predictor.
- Both return `predict(fit, queries, se=TRUE)$se.fit / fit$s` from coordinates divided by `fit$divisor`.
- The method files are unchanged from the checked 2026-11-18 readable rewrites.
- NumPy is the sole numerical dependency; the full method also uses Python's standard-library `dataclasses`.

## one-predictor walkthrough

- [Open the notebook](loess-walkthrough.ipynb) from this `docs/` folder. Run all cells with `Python 3` in `r-loess-linear`.
- The notebook uses Jupyter and Matplotlib from the local environment. It does not need R at run time.
- `../src/original_1d.py` is a Python version of R's storage scheme, kept for this comparison.
- `walkthrough.py` holds the notebook's display code: the source excerpts, the plots and the check.
- The source excerpts are screenshots of the two files in JupyterLab's editor, kept in `code-shots/`.
- Run `code-shots/capture.mjs` again when a line number changes.
- A tint marks each line that the other file lacks; `difflib` finds those lines when the notebook runs.
- [trace.json](trace.json) keeps the inputs. Its `native_r` block holds the numbers from R 4.5.2 that each step is checked against.
- R's fitted tree gives the vertices, values and slopes; a unit value or slope at one vertex gives its cubic weight.
- Setting each response to one in turn, with the others zero, gives the observation weights from native R.

```bash
cd experiments/exp_plain_001_python/docs
micromamba run -n r-loess-linear jupyter nbconvert --to html --execute \
  --no-input loess-walkthrough.ipynb --output-dir ../.results/review
```

## run

```bash
micromamba run -n r-loess-linear python experiments/exp_plain_001_python/run.py
micromamba run -n r-loess-linear python experiments/exp_plain_001_python/run.py --checks-only
micromamba run -n r-loess-linear python experiments/exp_plain_001_python/run.py --memory-only --no-profile
```

- Run the plain R producer once first: `Rscript experiments/exp_plain_000_r/run.R`.
- `environment.yml` declares the existing `r-loess-linear` environment: Python 3.12, NumPy 2.5.0, pyinstrument 5.1.2.
- Profiling is on by default at `.results/profile/run.html`; `--no-profile` is the sole opt-out.
- Importing `run.py` defines the entry without output, numerical work or profiling.
- The entry sets all arithmetic-library thread limits to 1 before importing NumPy.
- `.results/json/run.json` records Python 3.12.16, NumPy 2.5.0 and the macOS Accelerate backend.
- The run records environment limits, not a queried Accelerate thread count; no such count was measured here.

## shared inputs

- The experiment reads only the frozen `plain-inputs-v1` artifact, never the R experiment's private results.
- Its project path is `experiments/shared/artifacts/plain-inputs-v1/`.
- The manifest declares payloads; `index.tsv` names each upstream input and producer command.
- `shared/plain/inputs.R` preserves the nine-case generator and promotes its checked reference answers.
- Every original case input and answer binary matches the isolated fixture byte for byte.
- Growth answers come from `r-growth/predictions.rds`; the producer never overwrites a frozen payload.
- NumPy reads little-endian doubles and column-major matrices directly, without decimal conversion.

## numerical checks

`d` counts predictors, `n` counts training rows, and `deg` gives the local polynomial degree.

`span` sets the neighborhood fraction; `cell` sets the tree-cell size parameter.

| case | full: maximum absolute error | one predictor: maximum absolute error |
| --- | ---: | ---: |
| d1-n100-deg2 | 2.4424906541753444e-15 | 2.4424906541753444e-15 |
| d1-n1000-deg2 | 1.8041124150158794e-16 | 1.8041124150158794e-16 |
| d1-n20000-deg2 | 2.3592239273284576e-16 | 2.3592239273284576e-16 |
| d1-n3000-cell05 | 2.3592239273284576e-16 | 2.3592239273284576e-16 |
| d1-n3000-deg1 | 1.5265566588595902e-16 | 1.5265566588595902e-16 |
| d1-n3000-span75 | 6.175615574477433e-16 | 6.175615574477433e-16 |
| d2-n2000-deg1 | 1.942890293094024e-16 | not applicable |
| d2-n2000-deg2 | 3.0531133177191805e-16 | not applicable |
| d2-n4000-cell05 | 4.85722573273506e-16 | not applicable |

- Source: `.results/tables/checks.csv`; `.results/values/` holds each actual and reference output.
- All applicable outputs are finite and below the explicit numerical-check threshold of `1e-9`.
- No full-output comparison is bit-identical to R; the measured maximum is about `2.44e-15`.
- The full method checks nine cases; the one-predictor method checks only the six applicable cases.
- NumPy's pseudoinverse and the order of influence mixing differ from R's native arithmetic.

## growth measurements

| at 45,000 training rows | full | one predictor | saved R native |
| --- | ---: | ---: | ---: |
| elapsed median, seconds | 0.6675870839972049 | 0.4571486249915324 | 22.8786976969568 |
| elapsed minimum, seconds | 0.357646208954975 | 0.43582787504419684 | 20.9181164010079 |
| elapsed maximum, seconds | 0.7594196670106612 | 0.7696123329806142 | 23.0376369440346 |
| user CPU median, seconds | 0.313758 | 0.317652 | not recorded |
| measured calls | 3 | 3 | 5 |

- Source: `.results/tables/growth.csv`; `.results/tables/growth-rounds.csv` retains individual measurements.
- R baseline source: `experiments/shared/artifacts/r-growth/growth.csv` at the project root.
- The twelve sample sizes, inputs and query counts follow [the protocol](../../../docs/003-experiment-protocol.md).
- Each call includes tree construction and all 80 queries; method order alternates between repetitions.
- Input loading, garbage collection and comparison are outside the clock; the default profiler remains on.
- Both elapsed and user CPU times are saved; the figure shows elapsed medians.
- R baseline timings exclude fitting; its saved run and BLAS backend differ, so speed ratios are descriptive.

## allocation measurements

| at 45,000 rows | bytes | what the number counts |
| --- | ---: | --- |
| full | 5,443,656 | peak live bytes tracked by `tracemalloc` |
| one predictor | 5,437,818 | peak live bytes tracked by `tracemalloc` |
| R native | 20,254,860,600 | native workspace requested by `predict(se=TRUE)` |

- Sources: `.results/tables/memory.csv` and `experiments/shared/artifacts/r-growth/growth.csv`.
- `tracemalloc` traces one warmed method call per size and build, including NumPy buffers registered with it.
- Input loading, warm-up, garbage collection and comparison run outside the trace.
- The peak excludes inputs allocated before the call and any native allocations not tracked by `tracemalloc`.
- This peak does not measure total resident memory or cumulative allocation.
- The figure shares a byte axis with R's workspace request; the different scopes rule out a direct memory ratio.
- `.results/json/memory-run.json` records the scope and runtime; `.results/logs/memory.log` records execution.
- `--memory-only` reruns these traces without overwriting the saved timings or check tables.

## source and array sizes

| method | physical source lines | code-only lines | widest code line |
| --- | ---: | ---: | ---: |
| full | 201 | 156 | 99 |
| one predictor | 92 | 68 | 91 |

- Source: `.results/tables/source-lines.csv`; code-only counts exclude blank and comment-only lines.
- The figure counts physical lines, including comments and blanks, as the project's protocol requires.
- Native R has 3,186 physical lines in `r-growth/manifest.json`, excluding `register.c`; its scope is broader.
- Both teaching variants remain because their generality versus readability is the experiment's comparison.
- Let `nf` count neighborhood rows and `p` count polynomial columns; one local matrix holds `8 * nf * p` bytes.
- At 45,000 rows, `nf=22,500`, `p=3`, and one design or pseudoinverse matrix holds 540,000 bytes.
- The current influence vector holds 360,000 bytes; neither method stores an observation-by-query matrix.
- Full mixing coefficients hold 272 bytes on this grid; the one-predictor coefficients hold 32 bytes.
- Sources: `.results/tables/growth.csv` and `.results/tables/case-arrays.csv`.
- Those array sizes are a separate audit; the figure uses the measured peaks above.
- With fixed predictor count and degree, array and tree storage grows linearly in the input and query counts.

## figure and outputs

- The standard result builder is `docs/figures/result/standard.py` with `LOESS_FIGURE_EXPERIMENT=plain_001`.
- The right panels enlarge the orange boxes; `GB` and `MB` are billions and millions of bytes.
- Marker `1` identifies this experiment; filled denotes the full method and outlined denotes one predictor.
- `.results/00-result.png` is the reviewed figure; `docs/assets/exp_plain_001-result.png` is its README copy.
- The checker bundle is `docs/figures/.bundles/plain-001-standard/` at the project root.
- Tables, checked values, runtime records, execution logs and profiles stay in purpose-specific `.results/` folders.

## verification and figure rebuild

```bash
micromamba run -n r-loess-linear python -m unittest discover \
  -s experiments/exp_plain_001_python/tests -t experiments/exp_plain_001_python -v
```

- Tests cover frozen inputs, fixture agreement, NumPy buffer tracking, explicit failures and import safety.
- A separate real `--no-profile --checks-only` run completed without touching the saved profile.
- `tests.log` and `no-profile-check.log` in `.results/logs/` retain the execution evidence.

```bash
S="$HOME/system-macos/active-work/skills"
export PYTHONPATH="$S/slice-zoom/references"
export LOESS_FIGURE_EXPERIMENT=plain_001
bash "$S/python-plotting-convention/scripts/checker.sh" \
  docs/figures/result/standard.py 16 --outdir docs/figures/.bundles/plain-001-standard
```

- The 16 cm figure passes; see `checker-report.json` in its bundle for the exact findings and layout metrics.

## limits

- Checks cover only the specified finite, in-range, unit-weight one- and two-predictor inputs.
- R's warnings, errors, formula interface, normalization, missing values and robust families are not reproduced.
- Extrapolation, tied and nearly singular inputs outside these cases remain untested.
- No optimization or method change was made for these measurements; readability is the purpose.
