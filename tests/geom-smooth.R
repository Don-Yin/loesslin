library(loesslin)

if (requireNamespace("ggplot2", quietly = TRUE)) {
    set.seed(20261206)
    x <- seq(-2, 2, length.out = 200)
    df <- data.frame(x = x, y = sin(x) + rnorm(200, sd = 0.25),
                     w = runif(200, 0.5, 2))

    check_layer <- function(p_ref, p_new) {
        d_ref <- ggplot2::ggplot_build(p_ref)$data[[1L]]
        d_new <- ggplot2::ggplot_build(p_new)$data[[1L]]
        stopifnot(identical(d_ref, d_new, num.eq = FALSE, single.NA = FALSE))
    }

    base <- ggplot2::ggplot(df, ggplot2::aes(x, y))
    check_layer(
        base + ggplot2::geom_smooth(method = "loess", formula = y ~ x),
        base + geom_smooth_loesslin()
    )
    # Positional mapping and data forwarded through ...
    check_layer(
        ggplot2::ggplot() +
            ggplot2::geom_smooth(ggplot2::aes(x, y), df, method = "loess",
                                 formula = y ~ x, span = 0.45),
        ggplot2::ggplot() +
            geom_smooth_loesslin(ggplot2::aes(x, y), df, span = 0.45)
    )
    check_layer(
        base + ggplot2::geom_smooth(method = "loess", formula = y ~ x, span = 0.6,
                                    level = 0.90, n = 50,
                                    method.args = list(degree = 1, family = "symmetric")),
        base + geom_smooth_loesslin(span = 0.6, level = 0.90, n = 50,
                                    method.args = list(degree = 1, family = "symmetric"))
    )
    check_layer(
        ggplot2::ggplot(df, ggplot2::aes(x, y, weight = w)) +
            ggplot2::geom_smooth(method = "loess", formula = y ~ x, span = 0.55),
        ggplot2::ggplot(df, ggplot2::aes(x, y, weight = w)) +
            geom_smooth_loesslin(span = 0.55)
    )
    check_layer(
        base + ggplot2::geom_smooth(method = "loess", formula = y ~ x, se = FALSE),
        base + geom_smooth_loesslin(se = FALSE)
    )
    df_grp <- rbind(
        transform(df, grp = "a"),
        transform(df, y = cos(x) + rnorm(nrow(df), sd = 0.25), grp = "b")
    )
    check_layer(
        ggplot2::ggplot(df_grp, ggplot2::aes(x, y, colour = grp)) +
            ggplot2::geom_smooth(method = "loess", formula = y ~ x, span = 0.5),
        ggplot2::ggplot(df_grp, ggplot2::aes(x, y, colour = grp)) +
            geom_smooth_loesslin(span = 0.5)
    )
    check_layer(
        ggplot2::ggplot(df_grp, ggplot2::aes(x, y)) +
            ggplot2::geom_smooth(method = "loess", formula = y ~ x, span = 0.5) +
            ggplot2::facet_wrap(~ grp),
        ggplot2::ggplot(df_grp, ggplot2::aes(x, y)) +
            geom_smooth_loesslin(span = 0.5) +
            ggplot2::facet_wrap(~ grp)
    )

    # Large dataset above base R's 37,833-row workspace limit (53,940 diamonds)
    p_big <- ggplot2::ggplot(ggplot2::diamonds, ggplot2::aes(carat, price)) +
        geom_smooth_loesslin(
            method.args = list(control = stats::loess.control(trace.hat = "approximate"))
        )
    b_big <- ggplot2::ggplot_build(p_big)$data[[1L]]
    stopifnot(nrow(b_big) == 80L,
              all(is.finite(b_big$y)),
              all(is.finite(b_big$se)),
              all(b_big$se > 0),
              all(b_big$ymax > b_big$y),
              all(b_big$ymin < b_big$y))
    cat("geom_smooth_loesslin checks passed (including N = 53,940 diamonds)\n")
}
