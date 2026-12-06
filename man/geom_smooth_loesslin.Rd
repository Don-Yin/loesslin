\name{geom_smooth_loesslin}
\alias{geom_smooth_loesslin}
\title{Linear-Memory Loess Smoothing for ggplot2}
\description{
A \code{ggplot2::geom_smooth()} layer that fits \code{\link[stats]{loess}}
and computes prediction standard errors and confidence bands with
\code{\link{predict_se}}, using memory linear in the sample size.
}
\usage{
geom_smooth_loesslin(..., formula = y ~ x, span = 0.75,
                     method.args = list())
}
\arguments{
  \item{...}{Arguments passed to \code{ggplot2::geom_smooth()}, such as
  \code{mapping}, \code{data}, \code{se}, \code{level}, \code{n},
  \code{fullrange}, or aesthetic parameters.}
  \item{formula}{Smoothing formula passed to \code{ggplot2::geom_smooth()}.}
  \item{span}{Smoothing span forwarded to \code{method.args$span} unless
  already set there.}
  \item{method.args}{List of extra arguments passed to
  \code{\link[stats]{loess}}, such as \code{degree}, \code{family}, or
  \code{control}.}
}
\details{
Requires the suggested \pkg{ggplot2} package at run time. Fits, standard
errors, and confidence bands match
\code{ggplot2::geom_smooth(method = "loess")} bit for bit while avoiding R's
quadratic workspace allocation.

For very large sample sizes where \code{stats::loess()} fitting itself is
slow, pass
\code{method.args = list(control = stats::loess.control(trace.hat = "approximate"))}
to use R's approximate hat-matrix trace during fitting.
}
\value{
A \pkg{ggplot2} layer returned by \code{ggplot2::geom_smooth()}.
}
\seealso{\code{\link{predict_se}}, \code{\link[stats]{loess}}}
\examples{
if (requireNamespace("ggplot2", quietly = TRUE)) {
  x <- seq(-2, 2, length.out = 100)
  df <- data.frame(x = x, y = sin(x) + cos(7 * x)/10)
  p <- ggplot2::ggplot(df, ggplot2::aes(x, y)) +
    ggplot2::geom_point() +
    geom_smooth_loesslin(span = 0.5)
}
}
\keyword{models}
\keyword{smooth}
