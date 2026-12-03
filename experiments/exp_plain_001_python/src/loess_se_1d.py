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
    # Return the interval endpoints, choosing the lower cell at an internal boundary.
    right = np.clip(np.searchsorted(vertices, query, side="left"), 1, len(vertices) - 1)
    return vertices[right - 1:right + 1]


def hermite(position, lower, upper):
    # Return coefficients on endpoint values/slopes for cubic interpolation of the interval.
    width = upper - lower
    fraction = (position - lower) / width
    values = [(1 - fraction)**2 * (1 + 2 * fraction), fraction**2 * (3 - 2 * fraction)]
    slopes = width * np.array([fraction * (1 - fraction)**2, fraction**2 * (fraction - 1)])
    return np.column_stack((values, slopes))


def local_influence(x, vertex, coefficient, span, degree):
    # Return one endpoint's weighted contribution through its local polynomial fit.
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
    functional = np.pad(coefficient, (0, degree - 1)) / scales
    inverse = np.linalg.pinv(design / scales, rcond=100 * np.finfo(float).eps)
    return neighbourhood, (functional @ inverse) * weights


def fit_vertices(x, endpoints, coefficients, span, degree):
    # Yield the two endpoint contributions without storing a matrix of fitted influences.
    for vertex, coefficient in zip(endpoints, coefficients, strict=True):
        yield local_influence(x, vertex, coefficient, span, degree)


def blend(fits, sample_count):
    # Return the standard-error factor after combining the two endpoint influences.
    influence = np.zeros(sample_count)
    for neighbourhood, weights in fits:
        influence[neighbourhood] += weights
    return np.linalg.norm(influence)


def loess_se(x, queries, span=0.75, degree=2, cell=0.2):
    # Return standard-error factors: build intervals, locate, fit their endpoints, then blend.
    x = np.asarray(x).ravel()
    vertices = build_tree(x, span, cell)
    result = np.empty(np.size(queries))
    for index, query in enumerate(np.ravel(queries)):
        endpoints = find_cell(query, vertices)
        coefficients = hermite(query, *endpoints)
        fits = fit_vertices(x, endpoints, coefficients, span, degree)
        result[index] = blend(fits, len(x))
    return result
