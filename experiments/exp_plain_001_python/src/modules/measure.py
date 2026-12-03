"""Check and measure unchanged NumPy teaching methods against R's frozen answers."""
from __future__ import annotations

import gc
import json
import logging
import os
import platform
import resource
import time
import tracemalloc

import numpy as np

from src.loess_se import loess_se as full_method
from src.loess_se_1d import loess_se as one_predictor_method
from src.utils.inputs import (
    ARTIFACT,
    OWNER,
    RESULTS,
    read_input,
    validate_artifact,
    write_csv,
)

logger = logging.getLogger(__name__)
METHODS = {"full": full_method, "one_predictor": one_predictor_method}


def comparison(value: np.ndarray, expected: np.ndarray, label: str) -> dict:
    """Keep numerical agreement and exact identity separate without modifying answers."""
    if value.shape != expected.shape or not np.isfinite(value).all():
        raise ValueError(f"invalid output for {label}: shape {value.shape}, expected {expected.shape}")
    error = float(np.max(np.abs(value - expected)))
    if error > 1e-9:
        raise ValueError(f"numerical check failed for {label}: maximum absolute error={error}")
    return {"max_abs_error": error, "bitwise_equal": value.tobytes() == expected.tobytes(),
            "comparisons": len(value)}


def measured_call(method, case: dict) -> tuple[np.ndarray, dict]:
    """Time one complete method call, excluding input loading, collection and comparison."""
    spec = case["spec"]
    gc.collect()
    before = resource.getrusage(resource.RUSAGE_SELF)
    start = time.perf_counter()
    value = method(case["x"], case["queries"], spec["span"], spec["degree"], spec["cell"])
    elapsed = time.perf_counter() - start
    after = resource.getrusage(resource.RUSAGE_SELF)
    return value, {"elapsed_seconds": elapsed, "user_seconds": after.ru_utime - before.ru_utime,
                   "system_seconds": after.ru_stime - before.ru_stime}


def array_row(name: str, case: dict) -> dict:
    """Audit named array payloads, not total allocation, native workspace or peak RSS."""
    spec = case["spec"]
    neighbours = min(spec["n"], int(spec["n"] * spec["span"] + 1e-5))
    d = spec["d"]
    columns = d + 1 if spec["degree"] == 1 else (d + 1) * (d + 2) // 2
    return {"build": name, "case": spec["id"], "N": spec["n"], "predictors": d,
            "neighbourhood_rows": neighbours, "design_columns": columns,
            "local_matrix_bytes": 8 * neighbours * columns,
            "input_matrix_bytes": 8 * spec["n"] * d, "operator_bytes": 8 * spec["n"],
            "blend_matrix_bytes": 8 * (d + 1) * spec["vertices"] if name == "full" else 32,
            "memory_method": "named_array_payload_formula"}


def source_rows() -> list[dict]:
    """Report physical source lines as well as the original reports' code-only count."""
    rows = []
    for name, filename in (("full", "loess_se.py"), ("one_predictor", "loess_se_1d.py")):
        text = (OWNER / "src" / filename).read_text().splitlines()
        code = [line for line in text if line.strip() and not line.lstrip().startswith("#")]
        rows.append({"build": name, "path": f"src/{filename}", "physical_lines": len(text),
                     "code_lines": len(code), "widest_code_line": max(map(len, code))})
    return rows


def check_cases() -> None:
    """Check nine full-method and six one-predictor cases, retaining actual outputs."""
    rows, arrays = [], []
    cases = sorted((ARTIFACT / "checks").iterdir())
    values = RESULTS / "values"
    values.mkdir(parents=True, exist_ok=True)
    for index, directory in enumerate(cases, 1):
        case = read_input(directory)
        spec = case["spec"]
        logger.info("[%d/%d] checking %s", index, len(cases), spec["id"])
        for name, method in METHODS.items():
            if name == "one_predictor" and spec["d"] != 1:
                continue
            value, clock = measured_call(method, case)
            checked = comparison(value, case["expected"], f"{name} {spec['id']}")
            rows.append({"build": name, "case": spec["id"], "predictors": spec["d"], **checked, **clock})
            arrays.append(array_row(name, case))
            np.savez(values / f"{name}-{spec['id']}.npz", actual=value, expected=case["expected"])
    write_csv(RESULTS / "tables/checks.csv", rows)
    write_csv(RESULTS / "tables/case-arrays.csv", arrays)


def growth(sizes: list[int], rounds: int) -> None:
    """Alternate method order and retain every raw CPU and elapsed measurement."""
    raw, summaries = [], []
    for index, n in enumerate(sizes, 1):
        case = read_input(ARTIFACT / "growth" / f"n{n}")
        logger.info("[%d/%d] measuring N=%d, %d calls per method", index, len(sizes), n, rounds)
        collected = {name: [] for name in METHODS}
        for repetition in range(1, rounds + 1):
            names = list(METHODS) if repetition % 2 else list(reversed(METHODS))
            for name in names:
                value, clock = measured_call(METHODS[name], case)
                checked = comparison(value, case["expected"], f"{name} N={n} round={repetition}")
                row = {"build": name, "N": n, "repetition": repetition, **clock,
                       "max_abs_error": checked["max_abs_error"], "bitwise_equal": checked["bitwise_equal"]}
                collected[name].append(row)
                raw.append(row)
        for name, rows in collected.items():
            seconds = [row["elapsed_seconds"] for row in rows]
            arrays = array_row(name, case)
            summaries.append({"build": name, "N": n, "repetitions": rounds,
                "median_seconds": float(np.median(seconds)), "min_seconds": min(seconds),
                "max_seconds": max(seconds), "sd_seconds": float(np.std(seconds, ddof=1)) if rounds > 1 else None,
                "median_user_seconds": float(np.median([row["user_seconds"] for row in rows])),
                "max_abs_error": max(row["max_abs_error"] for row in rows),
                "bitwise_equal": all(row["bitwise_equal"] for row in rows),
                "local_matrix_bytes": arrays["local_matrix_bytes"],
                "blend_matrix_bytes": arrays["blend_matrix_bytes"], "memory_method": arrays["memory_method"]})
        write_csv(RESULTS / "tables/growth-rounds.csv", raw)
        write_csv(RESULTS / "tables/growth.csv", summaries)


def memory_call(method, case: dict, label: str) -> dict:
    """Trace the peak live bytes of one call; untracked native workspaces are not counted."""
    spec = case["spec"]
    args = (case["x"], case["queries"], spec["span"], spec["degree"], spec["cell"])
    gc.collect()
    if tracemalloc.is_tracing():
        raise RuntimeError(f"tracemalloc already active before {label}")
    tracemalloc.start()
    try:
        value = method(*args)
        _, peak = tracemalloc.get_traced_memory()
    finally:
        tracemalloc.stop()
    if peak <= 0:
        raise RuntimeError(f"no allocation trace for {label}")
    return {"peak_traced_bytes": peak, "memory_method": "tracemalloc_peak",
            **comparison(value, case["expected"], label)}


def memory(sizes: list[int], runtime: dict) -> None:
    """Trace each size and method separately without overwriting elapsed measurements."""
    warm = read_input(ARTIFACT / "growth/n100")
    for method in METHODS.values():
        method(warm["x"], warm["queries"], 0.5, 2, 0.2)
    rows = []
    for index, n in enumerate(sizes, 1):
        case = read_input(ARTIFACT / "growth" / f"n{n}")
        logger.info("[%d/%d] tracing NumPy allocation peak at N=%d", index, len(sizes), n)
        for name, method in METHODS.items():
            rows.append({"build": name, "N": n, **memory_call(method, case, f"{name} N={n}")})
    write_csv(RESULTS / "tables/memory.csv", rows)
    write_json("memory-run", {**runtime, "sizes": sizes, "repetitions": 1, "method": "tracemalloc_peak",
        "input": "plain-inputs-v1",
        "scope": "peak live Python and NumPy tracked bytes during one method call; includes the returned factor vector",
        "exclusions": "already-live input arrays and untracked native workspaces; not cumulative allocation or peak RSS",
        "baseline": "r-growth/growth.csv: native workspace request, not tracemalloc peak"})


def write_json(stem: str, record: dict) -> None:
    """Keep the timing and allocation provenance in separate files."""
    path = RESULTS / "json" / f"{stem}.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(record, indent=2) + "\n")


def run(sizes: list[int], rounds: int, *, checks_only: bool, memory_only: bool) -> None:
    """Validate shared inputs and run the selected checks, timing and memory stages."""
    validate_artifact()
    runtime = {"python": platform.python_version(), "numpy": np.__version__, "platform": platform.platform(),
        "blas": np.__config__.CONFIG["Build Dependencies"]["blas"],
        "thread_limits": {key: os.environ[key] for key in
                          ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "VECLIB_MAXIMUM_THREADS")},
        "thread_count_method": "environment limits set before NumPy import; Accelerate has no queried thread count here"}
    if not memory_only:
        check_cases()
        write_csv(RESULTS / "tables/source-lines.csv", source_rows())
        if not checks_only:
            growth(sizes, rounds)
    if not checks_only:
        memory(sizes, runtime)
    if memory_only:
        return
    write_json("run", {**runtime, "inputs_artifact": "plain-inputs-v1", "reference_artifact": "r-growth",
        "sizes": sizes, "repetitions": rounds, "checks_only": checks_only, "numerical_check_threshold": 1e-9,
        "interpretation": "readable teaching methods; numerical agreement is not bit identity or native API equivalence",
        "timed_scope": "complete loess_se call including tree and all queries; loading, gc and comparison excluded",
        "baseline_scope": "saved five elapsed R predict(se=TRUE) calls; fit construction excluded; different run and BLAS backend",
        "memory_scope": "separate tracemalloc peak in tables/memory.csv; named matrix payloads in timing table are an audit only"})
