"""Display code for loess-walkthrough.ipynb: inputs, source excerpts, paired plots, checks."""

import inspect
import io
import json
import sys
from difflib import SequenceMatcher
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from IPython.display import Image as DisplayImage, display
from matplotlib import font_manager
from matplotlib.patches import Rectangle
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent))
import src.loess_se_1d as ours  # noqa: E402
import src.original_1d as r_scheme  # noqa: E402

trace = json.loads((HERE / "trace.json").read_text())
r = trace["native_r"]
x, y, queries = (np.array(trace[key]) for key in ("x", "y", "queries"))
span, degree, cell, focus = (trace[key] for key in ("span", "degree", "cell", "query_index"))
n, m, q = len(x), len(queries), queries[focus]
order = x.argsort()

MODULES = (r_scheme, ours)
SIDES = ("original", "ours")
COLORS = ("#cc6677", "#4477aa")
QUERY = "#dd6b20"
TOL = 1e-12


def changed_lines():
    """List, per source file, the line numbers that the other file does not have."""
    texts = [inspect.getsource(module).splitlines() for module in MODULES]
    changed = (set(), set())
    for tag, a, b, c, d in SequenceMatcher(None, *texts, autojunk=False).get_opcodes():
        if tag != "equal":
            changed[0].update(range(a + 1, b + 1))
            changed[1].update(range(c + 1, d + 1))
    return dict(zip(MODULES, changed, strict=True))


CHANGED = changed_lines()
FONT_REG = ImageFont.truetype(font_manager.findfont("DejaVu Sans"), 28)
FONT_BOLD = ImageFont.truetype(font_manager.findfont("DejaVu Sans:weight=bold"), 28)
FONT_HEAD = ImageFont.truetype(font_manager.findfont("DejaVu Sans:weight=bold"), 34)


def hex_rgb(color):
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def source_lines(module, ranges, color):
    """Return screenshots of the selected source lines, tinting those the other file lacks."""
    name = module.__name__.rsplit(".", 1)[-1]
    rgba_tint = (*hex_rgb(color), round(255 * 0.16))
    shots = []
    for a, b in ranges:
        shot = Image.open(HERE / f"code-shots/{name}-{a}-{b}.png").convert("RGBA")
        overlay = Image.new("RGBA", shot.size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        step = shot.height / (b - a + 1)
        for line in range(a, b + 1):
            if line in CHANGED[module]:
                y0 = round((line - a) * step)
                y1 = round((line - a + 1) * step)
                draw.rectangle([0, y0, shot.width, y1], fill=rgba_tint)
        shots.append(Image.alpha_composite(shot, overlay).convert("RGB"))
    return shots


def show_code(left, right, left_new, right_new):
    """Show both source excerpts side by side as one PNG so Jupyter and GitHub render identically."""
    shot_w = 1205
    pad_x, gap, header_h, footer_h, shot_gap = 18, 28, 62, 62, 16
    box_w = shot_w + 2 * pad_x
    rendered = []
    for module, label, color, lines, keeps in zip(
            MODULES, SIDES, COLORS, (left, right), (left_new, right_new), strict=True):
        body = lines if isinstance(lines, str) else source_lines(module, lines, color)
        body_h = 56 if isinstance(body, str) else (
            sum(im.height for im in body) + shot_gap * max(0, len(body) - 1) + 16)
        rendered.append((label, color, body, keeps, body_h))

    max_body = max(item[4] for item in rendered)
    box_h = header_h + max_body + footer_h
    canvas = Image.new("RGB", (2 * box_w + gap, box_h), "white")
    draw = ImageDraw.Draw(canvas)

    for col, (label, color, body, keeps, _) in enumerate(rendered):
        x0 = col * (box_w + gap)
        x1 = x0 + box_w - 1
        draw.rectangle([x0, 0, x1, box_h - 1], outline="#dddddd", width=2)
        draw.text((x0 + pad_x, 14), label, fill=color, font=FONT_HEAD)
        y = header_h
        if isinstance(body, str):
            draw.text((x0 + pad_x, y + 6), body, fill="#666666", font=FONT_REG)
        else:
            for shot in body:
                canvas.paste(shot, (x0 + pad_x, y))
                y += shot.height + shot_gap
        fy = box_h - footer_h
        draw.line([(x0 + 1, fy), (x1 - 1, fy)], fill="#dddddd", width=2)
        prefix = "new in memory: "
        draw.text((x0 + pad_x, fy + 16), prefix, fill="#000000", font=FONT_BOLD)
        pw = round(draw.textlength(prefix, font=FONT_BOLD))
        draw.text((x0 + pad_x + pw, fy + 16), keeps, fill="#000000", font=FONT_REG)

    buf = io.BytesIO()
    canvas.save(buf, format="PNG", optimize=True)
    display(DisplayImage(data=buf.getvalue(), retina=True))


def check(reference, left, right):
    """Print each side's largest difference from R, and fail above TOL."""
    parts = []
    for name, actual in zip(SIDES, (left, right), strict=True):
        if actual is None:
            parts.append(f"{name} no fit yet")
            continue
        np.testing.assert_allclose(actual, reference, rtol=0, atol=TOL, err_msg=name)
        parts.append(f"{name} {np.max(np.abs(actual - np.asarray(reference))):.1e}")
    print("largest difference from R: " + " · ".join(parts))


def panels(xlabel, ylabel):
    """Return one axis per method, with the same scales and the method's colour."""
    _, axes = plt.subplots(1, 2, figsize=(8, 2.4), dpi=120, sharex=True, sharey=True,
                           layout="constrained")
    for ax, title, color in zip(axes, SIDES, COLORS, strict=True):
        ax.set_title(title, loc="left", color=color, fontweight="bold")
        ax.set_xlabel(xlabel)
        ax.tick_params(labelsize=9)
        ax.spines[["top", "right"]].set_visible(False)
    axes[0].set_ylabel(ylabel)
    return axes


def data_panels(xlabel="predictor"):
    """Return the two axes with the observations drawn in grey."""
    axes = panels(xlabel, "response")
    for ax in axes:
        ax.scatter(x, y, s=10, color="0.7", linewidths=0, zorder=1)
    return axes


def plot_vertices(left, right):
    """Step 01: a vertical line at every vertex."""
    for ax, vertices, color in zip(data_panels(), (left, right), COLORS, strict=True):
        for vertex in vertices:
            ax.axvline(vertex, color=color, alpha=.7, linewidth=1, zorder=0)
    plt.show()


def plot_fits(vertices, values_slopes):
    """Step 02: each vertex's two stored weight rows times y, the fitted value and slope there."""
    axes = data_panels()
    reach = np.array([-.08, .08])
    for vertex, (value, slope) in zip(vertices, values_slopes, strict=True):
        axes[0].plot(vertex + reach, value + slope * reach, color=COLORS[0], linewidth=1.4)
    axes[0].scatter(vertices, values_slopes[:, 0], color=COLORS[0], s=16, zorder=3)
    axes[1].text(.5, .94, "no fits yet", transform=axes[1].transAxes,
                 ha="center", va="top")
    plt.show()


def plot_interval(left, right):
    """Step 03: the interval around the query."""
    axes = data_panels("predictor, near q")
    for ax, ends, color in zip(axes, (left, right), COLORS, strict=True):
        ax.axvspan(*ends, color=color, alpha=.14, zorder=0)
        for end in ends:
            ax.axvline(end, color=color, linewidth=1.3, zorder=2)
        ax.axvline(q, color=QUERY, linewidth=1.5, zorder=3)
        ax.set_xlim(ends[0] - .095, ends[1] + .095)
        ax.set_title(f"q = {q:.5f}", loc="right", color=QUERY, fontsize=10)
    plt.show()


def plot_weights(left, right):
    """Step 04: the four cubic weights at the query."""
    labels = ["left\nvalue", "left\nslope", "right\nvalue", "right\nslope"]
    axes = panels("", "weight in the cubic")
    for ax, weights, color in zip(axes, (left, right), COLORS, strict=True):
        bars = ax.bar(labels, weights.ravel(), width=.56, color=color)
        ax.axhline(0, color="0.4", linewidth=.7)
        ax.bar_label(bars, fmt="%.4f", padding=3, fontsize=9)
        ax.set_ylim(-.13, 1.15)
    plt.show()


def plot_table():
    """Step 05: the rows each side has reserved, with the query's row marked."""
    axes = panels("observation index", "query index")
    axes[0].add_patch(Rectangle((-.5, -.5), n, m, color=COLORS[0], alpha=.2, linewidth=0))
    for ax, color, note in zip(axes, COLORS, (f"{m} rows", "one row"), strict=True):
        ax.axhline(focus, color=color, linewidth=3.5)
        ax.axhline(focus, color=QUERY, linestyle="--", linewidth=1.1)
        ax.set(xlim=(-.5, n - .5), ylim=(-.5, m - .5), yticks=[0, focus, m - 1])
        ax.text(n / 2, m * .77, note, ha="center")
    plt.show()


def plot_rows(ylabel, left, right, labels=(None, None)):
    """Steps 06 and 07: weights over the observations, one curve per row."""
    for ax, rows, color in zip(panels("predictor of each observation", ylabel),
                               (left, right), COLORS, strict=True):
        ax.axhline(0, color="0.7", linewidth=.7, zorder=0)
        ax.axvline(q, color=QUERY, linewidth=1, alpha=.7)
        for row, style, label in zip(np.atleast_2d(rows), ("-", "--"), labels, strict=False):
            ax.plot(x[order], row[order], style, color=color, linewidth=1.6, label=label)
        if labels[0]:
            ax.legend(loc="upper left", frameon=False, fontsize=8)
    plt.show()


def plot_factors(left, right):
    """Step 08: the factor at every query, over R's own in grey."""
    for ax, factors, color in zip(panels("query position", "standard-error factor"),
                                  (left, right), COLORS, strict=True):
        ax.plot(queries, r["factors"], linewidth=3.5, color="0.85", zorder=0)
        ax.plot(queries, factors, color=color, linewidth=1.6)
        ax.axvline(q, color=QUERY, linewidth=1, alpha=.7)
        ax.scatter(q, factors[focus], color=QUERY, s=27, zorder=3)
    plt.show()
