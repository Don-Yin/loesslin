from dataclasses import dataclass

import numpy as np


@dataclass
class Cell:
    first: int
    stop: int
    corners: list
    axis: int = -1
    split: float = 0
    low: int = 0
    high: int = 0


def bounding_vertices(x):
    # Return slightly expanded box corners so the interpolation encloses the data.
    lower = x.min(axis=0)
    upper = x.max(axis=0)
    padding = 0.005 * np.maximum(upper - lower, 1e-10 * np.maximum(abs(lower), abs(upper)) + 1e-30)
    sides = (np.arange(2**x.shape[1])[:, None] >> np.arange(x.shape[1])) & 1
    return np.where(sides, upper + padding, lower - padding)


def partition_cell(x, cell, order, vertices):
    # Return the widest-axis median split; on tied gaps R takes the upper one.
    indices = order[cell.first:cell.stop]
    axis = int(np.argmax(np.ptp(x[indices], axis=0)))
    indices = indices[np.argsort(x[indices, axis])]
    gaps = np.flatnonzero(np.diff(x[indices, axis]))
    if not len(gaps):
        return None
    middle = (len(indices) - 1) // 2
    middle = int(min(gaps, key=lambda gap: (abs(gap - middle), gap < middle)))
    split = x[indices[middle], axis]
    if split in (vertices[cell.corners[0]][axis], vertices[cell.corners[-1]][axis]):
        return None
    order[cell.first:cell.stop] = indices
    return axis, split, cell.first + middle + 1


def split_corners(corners, axis, split, vertices, vertex_ids):
    # Return both child corner lists, sharing vertices where neighboring cells meet.
    low = corners.copy()
    high = corners.copy()
    axis_bit = 1 << axis
    for corner in range(len(corners)):
        if corner & axis_bit:
            continue
        coordinate = list(vertices[corners[corner]])
        coordinate[axis] = split
        coordinate = tuple(coordinate)
        vertex = vertex_ids.setdefault(coordinate, len(vertices))
        if vertex == len(vertices):
            vertices.append(coordinate)
        low[corner | axis_bit] = vertex
        high[corner] = vertex
    return low, high


def build_tree(x, span, cell):
    # Return vertices and R's breadth-first median cells, stopping at its size limits.
    vertices = list(map(tuple, bounding_vertices(x)))
    vertex_ids = {vertex: index for index, vertex in enumerate(vertices)}
    cells = [Cell(0, len(x), list(range(len(vertices))))]
    order = np.arange(len(x))
    capacity = max(200, len(x))
    threshold = int(len(x) * (span * cell))
    for parent in cells:
        if (parent.stop - parent.first <= threshold or len(cells) + 2 > capacity
                or len(vertices) + 2**(x.shape[1] - 1) > capacity):
            continue
        partition = partition_cell(x, parent, order, vertices)
        if partition is None:
            continue
        parent.axis, parent.split, boundary = partition
        low, high = split_corners(parent.corners, parent.axis, parent.split, vertices, vertex_ids)
        parent.low = len(cells)
        parent.high = len(cells) + 1
        cells.extend([Cell(parent.first, boundary, low), Cell(boundary, parent.stop, high)])
    return np.asarray(vertices), cells


def find_cell(query, cells, start=0):
    # Return the enclosing cell's path, needed to find neighbors across its edges.
    path = [start]
    while cells[path[-1]].axis >= 0:
        cell = cells[path[-1]]
        path.append(cell.low if query[cell.axis] <= cell.split else cell.high)
    return path


def hermite(position, lower, upper):
    # Return cubic coefficients for endpoint values and slopes, to interpolate each edge.
    width = upper - lower
    fraction = (position - lower) / width
    values = np.array([(1 - fraction)**2 * (1 + 2 * fraction),
                       fraction**2 * (3 - 2 * fraction)])
    slopes = width * np.array([fraction * (1 - fraction)**2, fraction**2 * (fraction - 1)])
    return values, slopes


def edge_corners(corners, normal, side):
    # Return ordered edge endpoints; rows are south/north and columns are west/east.
    grid = np.asarray(corners).reshape(2, 2)
    return grid[:, side] if normal == 0 else grid[side]


def shared_edge(query, vertices, cells, path, normal, side):
    # Return the overlap with a neighboring cell, so unequal cell edges join continuously.
    corners = cells[path[-1]].corners
    edge = edge_corners(corners, normal, side)
    boundary = vertices[corners[-1 if side else 0], normal]
    tangent = 1 - normal
    for ancestor in reversed(path[:-1]):
        cell = cells[ancestor]
        if cell.axis != normal or cell.split != boundary:
            continue
        neighbor = cell.high if side else cell.low
        adjacent = cells[find_cell(query, cells, neighbor)[-1]].corners
        opposite = edge_corners(adjacent, normal, 1 - side)
        inward = (vertices[opposite, tangent] - vertices[edge, tangent]) * [1, -1] > 0
        return np.where(inward, opposite, edge)
    return edge


def tensor_coefficients(values, slopes):
    # Return the corner contribution to subtract when the two edge interpolants are added.
    return -np.column_stack([np.outer(values[:, 1], values[:, 0]).ravel(),
                             np.outer(values[:, 1], slopes[:, 0]).ravel(),
                             np.outer(slopes[:, 1], values[:, 0]).ravel()])


def blend_coefficients(query, vertices, cells, path):
    # Return coefficients on vertex values/slopes, including the neighboring edge corrections.
    corners = cells[path[-1]].corners
    lower, upper = vertices[corners[0]], vertices[corners[-1]]
    values, slopes = hermite(query, lower, upper)
    coefficients = np.zeros((len(vertices), len(query) + 1))
    if len(query) == 1:
        coefficients[corners] = np.column_stack((values[:, 0], slopes[:, 0]))
        return coefficients
    coefficients[corners] = tensor_coefficients(values, slopes)
    for normal in range(2):
        tangent = 1 - normal
        for side in range(2):
            edge = shared_edge(query, vertices, cells, path, normal, side)
            edge_values, edge_slopes = hermite(query[tangent], vertices[edge[0], tangent],
                                               vertices[edge[1], tangent])
            coefficients[edge, 0] += values[side, normal] * edge_values
            coefficients[edge, tangent + 1] += values[side, normal] * edge_slopes
            coefficients[edge, normal + 1] += slopes[side, normal] * edge_values
    return coefficients


def local_influence(x, vertex, coefficient, span, degree):
    # Return one vertex's weighted contribution through the local least-squares fit.
    count = min(len(x), int(len(x) * span + 1e-5))
    offsets = x - vertex
    distances = np.sum(offsets * offsets, axis=1)
    neighbourhood = np.argpartition(distances, count - 1)[:count]
    radius = distances[neighbourhood].max() * max(1, span)
    weights = np.sqrt((1 - np.sqrt(distances[neighbourhood] / radius)**3)**3)
    local = offsets[neighbourhood]
    columns = [np.ones(count), *local.T]
    if degree == 2:
        columns.extend(local[:, first] * local[:, second]
                       for first in range(x.shape[1]) for second in range(first, x.shape[1]))
    design = np.column_stack(columns) * weights[:, None]
    scales = np.linalg.norm(design, axis=0)
    scales[scales == 0] = 1
    functional = np.pad(coefficient, (0, design.shape[1] - len(vertex) - 1)) / scales
    inverse = np.linalg.pinv(design / scales, rcond=100 * np.finfo(float).eps)
    return neighbourhood, (functional @ inverse) * weights


def fit_vertices(x, vertices, coefficients, span, degree):
    # Yield only the needed vertex contributions, never retaining all local fits at once.
    for vertex in np.flatnonzero(np.any(coefficients != 0, axis=1)):
        yield local_influence(x, vertices[vertex], coefficients[vertex], span, degree)


def blend(fits, sample_count):
    # Return the standard-error factor after combining overlapping neighborhood influences.
    influence = np.zeros(sample_count)
    for neighbourhood, weights in fits:
        influence[neighbourhood] += weights
    return np.linalg.norm(influence)


def loess_se(x, queries, span=0.75, degree=2, cell=0.2):
    # Return standard-error factors: build the tree, locate, fit needed vertices, then blend.
    vertices, cells = build_tree(x, span, cell)
    result = np.empty(len(queries))
    for index, query in enumerate(queries):
        path = find_cell(query, cells)
        coefficients = blend_coefficients(query, vertices, cells, path)
        fits = fit_vertices(x, vertices, coefficients, span, degree)
        result[index] = blend(fits, len(x))
    return result
