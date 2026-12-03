import numpy as np


def split_position(x, first, stop):
    # Return the untied gap nearest the median, the upper one on a tie as in R.
    gaps = np.flatnonzero(np.diff(x[first:stop]))
    if not len(gaps):
        return None
    middle = (stop - first - 1) // 2
    return first + int(min(gaps, key=lambda gap: (abs(gap - middle), gap < middle)))


def build_tree(x, span, cell):
    # Return sorted interval endpoints; in one dimension these replace the whole tree.
    ordered = np.sort(x)
    lower, upper = ordered[0], ordered[-1]
    padding = 0.005 * max(upper - lower, 1e-10 * max(abs(lower), abs(upper)) + 1e-30)
    lower, upper = lower - padding, upper + padding
    vertices = [lower, upper]
    cells = [(0, len(x), lower, upper)]
    threshold = int(len(x) * (span * cell))
    capacity = max(200, len(x))
    for first, stop, lower, upper in cells:
        if (stop - first <= threshold or len(cells) + 2 > capacity
                or len(vertices) + 1 > capacity):
            continue
        middle = split_position(ordered, first, stop)
        if middle is None or ordered[middle] in (lower, upper):
            continue
        split = ordered[middle]
        vertices.append(split)
        cells.extend([(first, middle + 1, lower, split), (middle + 1, stop, split, upper)])
    return np.sort(vertices)


def find_cell(query, vertices):
    # Return a slice of the two vertex indices, choosing the lower cell at a boundary.
    right = np.clip(np.searchsorted(vertices, query, side="left"), 1, len(vertices) - 1)
    return slice(right - 1, right + 1)


def hermite(position, lower, upper):
    # Return coefficients on endpoint values/slopes for cubic interpolation of the interval.
    width = upper - lower
    fraction = (position - lower) / width
    values = [(1 - fraction)**2 * (1 + 2 * fraction), fraction**2 * (3 - 2 * fraction)]
    slopes = width * np.array([fraction * (1 - fraction)**2, fraction**2 * (fraction - 1)])
    return np.column_stack((values, slopes))


def local_influence(x, vertex, span, degree):
    # Return one endpoint's value and slope rows from a single local polynomial fit.
    count = min(len(x), int(len(x) * span + 1e-5))
    offsets = x - vertex
    distances = offsets**2
    neighbourhood = np.argpartition(distances, count - 1)[:count]
    radius = distances[neighbourhood].max() * max(1, span)
    weights = np.sqrt((1 - np.sqrt(distances[neighbourhood] / radius)**3)**3)
    columns = [offsets[neighbourhood]**power for power in range(degree + 1)]
    design = np.column_stack(columns) * weights[:, None]
    scales = np.linalg.norm(design, axis=0)
    scales[scales == 0] = 1
    inverse = np.linalg.pinv(design / scales, rcond=100 * np.finfo(float).eps)
    return neighbourhood, (inverse[:2] / scales[:2, None]) * weights


def fit_vertices(x, vertices, span, degree):
    # Store one value row and one slope row for every vertex.
    fits = np.zeros((len(vertices), 2, len(x)))
    for index, vertex in enumerate(vertices):
        neighbourhood, rows = local_influence(x, vertex, span, degree)
        fits[index][:, neighbourhood] = rows
    return fits


def blend(fits, coefficients):
    # Return one query's influence row using the two vertices' stored rows.
    return np.sum(coefficients[:, :, None] * fits, axis=(0, 1))


def loess_se(x, queries, span=0.75, degree=2, cell=0.2):
    # Return standard-error factors: fit all vertices, mix all queries, then take lengths.
    x = np.asarray(x).ravel()
    vertices = build_tree(x, span, cell)
    fits = fit_vertices(x, vertices, span, degree)
    operator = np.empty((np.size(queries), len(x)))
    for index, query in enumerate(np.ravel(queries)):
        endpoints = find_cell(query, vertices)
        coefficients = hermite(query, *vertices[endpoints])
        operator[index] = blend(fits[endpoints], coefficients)
    return np.linalg.norm(operator, axis=1)
