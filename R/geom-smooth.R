# Copyright (C) 2026 Don Yin
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 2 of the License, or
# (at your option) any later version.
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See
# https://www.R-project.org/Licenses/ for the full license text.

loess_lin <- function(...)
{
    cl <- match.call()
    cl[[1L]] <- quote(stats::loess)
    structure(list(fit = eval(cl, parent.frame())), class = "loesslin")
}

predict.loesslin <- function(object, newdata = NULL, se.fit = FALSE,
                             interval = "none", level = 0.95, ...)
{
    if (!isTRUE(se.fit))
        return(predict(object$fit, newdata = newdata, se = FALSE))
    pred <- predict_se(object$fit, newdata = newdata)
    y <- as.numeric(pred$fit)
    ci <- as.numeric(pred$se.fit) * qt(level / 2 + 0.5, pred$df)
    pred$fit <- cbind(fit = y, lwr = y - ci, upr = y + ci)
    pred
}

geom_smooth_loesslin <- function(..., formula = y ~ x, span = 0.75,
                                 method.args = list())
{
    if (!requireNamespace("ggplot2", quietly = TRUE))
        stop("package \"ggplot2\" is required for geom_smooth_loesslin()")
    if (is.null(method.args$span))
        method.args$span <- span
    ggplot2::geom_smooth(..., method = loess_lin, formula = formula,
                         method.args = method.args)
}
