# Return operator row norms by locating intervals, fitting endpoints, and blending influences.
loess_se_norm <- function(x, queries, span = 0.75, degree = 2L, cell = 0.2) {
    stopifnot(NCOL(x) == 1L, NCOL(queries) == 1L, degree %in% 1:2, span > 0)
    x <- as.numeric(x)
    queries <- as.numeric(queries)
    knots <- loess_knots(x, span, cell)
    result <- numeric(length(queries))
    for (query_id in seq_along(queries)) {
        interval <- findInterval(queries[query_id], knots, left.open = TRUE, all.inside = TRUE)
        vertices <- knots[interval + 0:1]
        weights <- matrix(hermite_weights(queries[query_id], vertices[1L], vertices[2L]),
                          2L, 2L, byrow = TRUE)
        operator <- numeric(length(x))
        for (side in which(colSums(abs(weights)) != 0)) {
            fit <- loess_vertex(x, vertices[side], span, degree)
            operator[fit$neighbourhood] <- operator[fit$neighbourhood] +
                drop(crossprod(weights[, side], fit$influence))
        }
        result[query_id] <- sqrt(sum(operator^2))
    }
    result
}

# Return expanded data limits so training points lie strictly inside the endpoint intervals.
loess_limits <- function(x) {
    limits <- range(x)
    padding <- 0.005 * max(diff(limits), 1e-10 * max(abs(limits)) + 1e-30)
    limits + c(-padding, padding)
}

# Return sorted tree vertices; in one dimension the intervals replace an explicit k-d tree.
loess_knots <- function(x, span, cell) {
    n <- length(x)
    capacity <- max(200L, n)
    knots <- loess_limits(x)
    cells <- list(list(points = sort(x), bounds = knots))
    cell_id <- 1L
    while (cell_id <= length(cells)) {
        current <- cells[[cell_id]]
        cells[[cell_id]]$points <- NULL
        cell_id <- cell_id + 1L
        if (length(current$points) <= floor(n * (span * cell)) ||
            length(cells) + 2L > capacity || length(knots) + 1L > capacity) next
        middle <- loess_median(current$points)
        cut <- current$points[middle]
        if (cut %in% current$bounds) next
        knots <- c(knots, cut)
        cells <- c(cells, list(
            list(points = current$points[seq_len(middle)], bounds = c(current$bounds[1L], cut)),
            list(points = current$points[-seq_len(middle)], bounds = c(cut, current$bounds[2L]))))
    }
    sort(knots)
}

# Return the median cut position, moving past ties in loess's alternating order.
loess_median <- function(values) {
    middle <- ceiling(length(values) / 2L)
    offset <- 0L
    while (middle + offset < length(values) && middle + offset >= 1L) {
        position <- middle + offset
        if (values[position] != values[position + 1L]) return(position)
        offset <- if (offset <= 0L) 1L - offset else -offset
    }
    middle
}

# Return value and slope weights for cubic Hermite interpolation on an interval.
hermite_weights <- function(query, lower, upper) {
    width <- upper - lower
    h <- (query - lower) / width
    c((1 - h)^2 * (1 + 2 * h), h^2 * (3 - 2 * h),
      width * h * (1 - h)^2, width * h^2 * (h - 1))
}

# Return one endpoint's value and slope influences without caching other endpoint fits.
loess_vertex <- function(x, vertex, span, degree) {
    delta <- x - vertex
    distances <- delta^2
    count <- min(length(x), floor(length(x) * span + 1e-5))
    neighbourhood <- order(distances)[seq_len(count)]
    radius <- distances[neighbourhood[count]] * max(1, span)
    tricube <- sqrt((1 - sqrt(distances[neighbourhood] / radius)^3)^3)
    design <- outer(delta[neighbourhood], 0:degree, "^") * tricube
    scales <- sqrt(colSums(design^2))
    scales[scales == 0] <- 1
    decomposition <- svd(sweep(design, 2L, scales, "/"))
    inverse <- ifelse(decomposition$d > 100 * .Machine$double.eps * decomposition$d[1L],
                      1 / decomposition$d, 0)
    coefficients <- sweep(decomposition$v[1:2, , drop = FALSE], 1L, scales[1:2], "/")
    influence <- tcrossprod(sweep(coefficients, 2L, inverse, "*"), decomposition$u)
    list(neighbourhood = neighbourhood, influence = sweep(influence, 2L, tricube, "*"))
}
