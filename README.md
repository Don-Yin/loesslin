<p align="center"><img src="docs/figures/logo/banner.png" alt="" width="100%"></p>

# loesslin

exact standard errors for R's `loess`, with memory that grows linearly with observations.

<a href="docs/assets/diamonds-growth.png"><img alt="R and loesslin on diamonds (linear and log-log scales)" src="docs/assets/diamonds-growth.png" width="680"></a>

on `ggplot2::diamonds` at N = 37,833 (R's 32-bit limit): over 400× faster than R with over 2,100× less workspace, bit for bit; all 53,940 rows finish in about 40 ms (~14.2 MB).

## install

```r
# from GitHub
remotes::install_github("Don-Yin/loesslin")
# or locally from source
# R CMD INSTALL .
```

## use

```r
x <- runif(2000, -3, 3); y <- sin(x) + rnorm(2000, sd = 0.35)
newdata <- data.frame(x = seq(-2.5, 2.5, length.out = 80))
fit <- loess(y ~ x, span = 0.5)

a <- predict(fit, newdata, se = TRUE)
b <- loesslin::predict_se(fit, newdata)
identical(a, b)
#> [1] TRUE
```

with `ggplot2`:

```r
library(ggplot2)
ggplot(diamonds, aes(carat, price)) +
  geom_point(alpha = 0.1) +
  loesslin::geom_smooth_loesslin()
```

[licences](docs/licences.md): GPL-2 or GPL-3.

| Read more | |
| --- | --- |
| [Context](docs/000-context.md) | Why R's `loess` uses quadratic memory and what `loesslin` changes |
| [Results](docs/004-results.md) | Workspace, timing, and tied-grid comparisons against R |
| [Experiments](experiments/README.md) | Reproducible benchmarks, plain R/Python ports, and step-by-step walkthrough |
| [Lean 4 proofs](lean-proofs/README.md) | Machine-checked cell-Gram identity, lower bound, and crossover proofs |
| [Notebook](docs/005-compare.ipynb) | Interactive R vs `loesslin` comparison notebook |
| [Decisions](docs/001-decisions.md) | Design choices and licence/source boundaries |
| [Open questions](docs/002-open-questions.md) | Remaining design and asymptotic questions |
| [Protocol](docs/003-experiment-protocol.md) | Measurement and verification rules |
