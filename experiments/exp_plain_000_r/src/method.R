# Return operator row norms by finding cells, fitting their vertices, and blending influences.
loess_se_norm <- function(x, queries, span = 0.75, degree = 2L, cell = 0.2) {
    x <- as.matrix(x)
    queries <- as.matrix(queries)
    stopifnot(ncol(x) %in% 1:2, ncol(queries) == ncol(x), degree %in% 1:2, span > 0)
    tree <- loess_tree(x, span, cell)
    result <- numeric(nrow(queries))
    for (query_id in seq_len(nrow(queries))) {
        cell <- loess_cell(queries[query_id, ], tree)
        operator <- numeric(nrow(x))
        for (vertex in cell$needed) {
            fit <- loess_vertex(x, tree$vertices[vertex, ], span, degree)
            operator[fit$neighbourhood] <- operator[fit$neighbourhood] +
                drop(crossprod(cell$weights[, vertex], fit$influence))
        }
        result[query_id] <- sqrt(sum(operator^2))
    }
    result
}

# Return a breadth-first median tree with shared corner vertices, as in interpolating loess.
loess_tree <- function(x, span, cell) {
    d <- ncol(x)
    capacity <- max(200L, nrow(x))
    bounds <- apply(x, 2L, range)
    padding <- 0.005 * pmax(bounds[2L, ] - bounds[1L, ],
                            1e-10 * pmax(abs(bounds[1L, ]), abs(bounds[2L, ])) + 1e-30)
    bounds <- rbind(bounds[1L, ] - padding, bounds[2L, ] + padding)
    bits <- as.matrix(expand.grid(rep(list(0:1), d)))
    vertices <- as.matrix(expand.grid(as.data.frame(bounds)))
    cells <- list(list(corners = seq_len(2^d), points = seq_len(nrow(x)), axis = 0L))
    tree <- list(vertices = vertices, cells = cells, bits = bits)
    cell_id <- 1L
    while (cell_id <= length(tree$cells)) {
        large <- length(tree$cells[[cell_id]]$points) > floor(nrow(x) * (span * cell))
        room <- length(tree$cells) + 2L <= capacity &&
            nrow(tree$vertices) + 2^(d - 1L) <= capacity
        if (large && room) tree <- loess_divide(tree, cell_id, x)
        tree$cells[[cell_id]]$points <- NULL
        cell_id <- cell_id + 1L
    }
    tree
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

# Return the tree with one cell split along its widest data coordinate.
loess_divide <- function(tree, cell_id, x) {
    cell <- tree$cells[[cell_id]]
    ranges <- apply(x[cell$points, , drop = FALSE], 2L, range)
    axis <- which.max(ranges[2L, ] - ranges[1L, ])
    points <- cell$points[order(x[cell$points, axis])]
    middle <- loess_median(x[points, axis])
    cut <- x[points[middle], axis]
    if (cut %in% tree$vertices[cell$corners[c(1L, 2^ncol(x))], axis]) return(tree)
    split <- loess_split_corners(tree, cell$corners, axis, cut)
    children <- length(tree$cells) + 1:2
    tree$vertices <- split$vertices
    tree$cells[[cell_id]] <- list(corners = cell$corners, axis = axis,
                                  cut = cut, children = children)
    tree$cells[[children[1L]]] <- list(corners = split$lower,
                                      points = points[seq_len(middle)], axis = 0L)
    tree$cells[[children[2L]]] <- list(corners = split$upper,
                                      points = points[-seq_len(middle)], axis = 0L)
    tree
}

# Return the two child corner sets, reusing vertices where neighbouring cells meet.
loess_split_corners <- function(tree, corners, axis, cut) {
    vertices <- tree$vertices
    lower <- upper <- corners
    for (corner in which(tree$bits[, axis] == 0L)) {
        point <- vertices[corners[corner], ]
        point[axis] <- cut
        vertex <- which(rowSums(sweep(vertices, 2L, point, "!=")) == 0L)
        if (!length(vertex)) {
            vertices <- rbind(vertices, point)
            vertex <- nrow(vertices)
        }
        lower[corner + 2^(axis - 1L)] <- vertex
        upper[corner] <- vertex
    }
    list(vertices = vertices, lower = lower, upper = upper)
}

# Return the descent path; equality belongs to the lower child of a loess split.
loess_path <- function(query, cells, cell_id = 1L) {
    path <- cell_id
    while (cells[[cell_id]]$axis != 0L) {
        cell <- cells[[cell_id]]
        cell_id <- cell$children[1L + (query[cell$axis] > cell$cut)]
        path <- c(path, cell_id)
    }
    path
}

# Return value and slope weights for cubic Hermite interpolation on an interval.
hermite_weights <- function(query, lower, upper) {
    width <- upper - lower
    h <- (query - lower) / width
    c((1 - h)^2 * (1 + 2 * h), h^2 * (3 - 2 * h),
      width * h * (1 - h)^2, width * h^2 * (h - 1))
}

# Return a query's cell stencil, including any vertices needed across a shared edge.
loess_cell <- function(query, tree) {
    d <- ncol(tree$vertices)
    path <- loess_path(query, tree$cells)
    corners <- tree$cells[[path[length(path)]]]$corners
    bounds <- tree$vertices[corners[c(1L, 2^d)], , drop = FALSE]
    basis <- mapply(hermite_weights, query, bounds[1L, ], bounds[2L, ])
    weights <- loess_tensor(corners, basis, tree)
    if (d == 2L) weights <- loess_edges(query, path, basis, tree) - weights
    list(weights = weights, needed = which(colSums(abs(weights)) != 0))
}

# Return tensor-product value and slope weights before correcting two-dimensional edges.
loess_tensor <- function(corners, basis, tree) {
    d <- ncol(basis)
    weights <- matrix(0, d + 1L, nrow(tree$vertices))
    for (corner in seq_len(2^d)) {
        choices <- tree$bits[corner, ] + 1L
        for (component in 0:d) {
            rows <- choices + 2L * (seq_len(d) == component)
            weights[component + 1L, corners[corner]] <- prod(basis[cbind(rows, seq_len(d))])
        }
    }
    weights
}

# Return the sum of edge interpolants so their overlap can be subtracted once.
loess_edges <- function(query, path, basis, tree) {
    weights <- matrix(0, 3L, nrow(tree$vertices))
    for (normal in 1:2) {
        tangent <- 3L - normal
        for (side in 0:1) {
            vertices <- loess_edge_vertices(query, path, normal, side, tree)
            along <- hermite_weights(query[tangent], tree$vertices[vertices[1L], tangent],
                                     tree$vertices[vertices[2L], tangent])
            edge <- matrix(0, 3L, 2L)
            edge[1L, ] <- basis[side + 1L, normal] * along[1:2]
            edge[tangent + 1L, ] <- basis[side + 1L, normal] * along[3:4]
            edge[normal + 1L, ] <- basis[side + 3L, normal] * along[1:2]
            weights[, vertices] <- weights[, vertices] + edge
        }
    }
    weights
}

# Return an edge's endpoints, shortened to the neighbouring cell when its edge is finer.
loess_edge_vertices <- function(query, path, normal, side, tree) {
    tangent <- 3L - normal
    corners <- tree$cells[[path[length(path)]]]$corners
    positions <- 1L + side * 2^(normal - 1L) + c(0L, 2^(tangent - 1L))
    vertices <- corners[positions]
    boundary <- tree$vertices[vertices[1L], normal]
    for (ancestor in rev(path[-length(path)])) {
        cell <- tree$cells[[ancestor]]
        if (cell$axis == normal && cell$cut == boundary) {
            neighbour_path <- loess_path(query, tree$cells, cell$children[side + 1L])
            neighbour <- tree$cells[[neighbour_path[length(neighbour_path)]]]$corners
            opposite <- positions + (1L - 2L * side) * 2^(normal - 1L)
            other <- neighbour[opposite]
            tighter <- c(tree$vertices[other[1L], tangent] > tree$vertices[vertices[1L], tangent],
                         tree$vertices[other[2L], tangent] < tree$vertices[vertices[2L], tangent])
            vertices[tighter] <- other[tighter]
            break
        }
    }
    vertices
}

# Return one vertex's value and slope influences, retaining only this neighbourhood's fit.
loess_vertex <- function(x, vertex, span, degree) {
    distances <- rowSums(sweep(x, 2L, vertex, "-")^2)
    count <- min(nrow(x), floor(nrow(x) * span + 1e-5))
    neighbourhood <- order(distances)[seq_len(count)]
    radius <- distances[neighbourhood[count]] * max(1, span)
    tricube <- sqrt((1 - sqrt(distances[neighbourhood] / radius)^3)^3)
    delta <- sweep(x[neighbourhood, , drop = FALSE], 2L, vertex, "-")
    design <- cbind(1, delta)
    if (degree == 2L) {
        design <- cbind(design, delta[, 1L]^2)
        if (ncol(x) == 2L) design <- cbind(design, delta[, 1L] * delta[, 2L], delta[, 2L]^2)
    }
    design <- design * tricube
    scales <- sqrt(colSums(design^2))
    scales[scales == 0] <- 1
    decomposition <- svd(sweep(design, 2L, scales, "/"))
    inverse <- ifelse(decomposition$d > 100 * .Machine$double.eps * decomposition$d[1L],
                      1 / decomposition$d, 0)
    components <- seq_len(ncol(x) + 1L)
    coefficients <- sweep(decomposition$v[components, , drop = FALSE], 1L, scales[components], "/")
    influence <- tcrossprod(sweep(coefficients, 2L, inverse, "*"), decomposition$u)
    list(neighbourhood = neighbourhood, influence = sweep(influence, 2L, tricube, "*"))
}
