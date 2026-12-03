"""Read and validate the R-owned frozen input artifact without decimal conversion."""
from __future__ import annotations

import csv
import json
from pathlib import Path

import numpy as np

OWNER = Path(__file__).resolve().parents[2]
ROOT = OWNER.parent.parent
RESULTS = OWNER / ".results"
ARTIFACT = ROOT / "experiments/shared/artifacts/plain-inputs-v1"
BASELINE = ROOT / "experiments/shared/artifacts/r-growth"


def standard_sizes() -> list[int]:
    """Use the established R grid rather than re-rounding a NumPy logarithmic sequence."""
    path = BASELINE / "growth.csv"
    try:
        with path.open(newline="") as stream:
            return [int(row["N"]) for row in csv.DictReader(stream)]
    except (OSError, KeyError, ValueError) as error:
        raise ValueError(f"invalid standard grid in {path}: {error}") from error


def read_json(path: Path) -> dict:
    """Name the input path when a frozen manifest or case record cannot be decoded."""
    try:
        return json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as error:
        raise ValueError(f"cannot read frozen JSON {path}: {error}") from error


def validate_artifact() -> dict:
    """Require the declared frozen artifact and every correctly sized binary payload."""
    path = ARTIFACT / "manifest.json"
    if not path.is_file():
        raise FileNotFoundError(f"missing frozen inputs: {path}; run exp_plain_000_r/run.R first")
    manifest = read_json(path)
    if (manifest["schema_version"] != 1 or manifest["artifact_id"] != "plain-inputs-v1"
            or manifest["producer_experiment"] != "exp_plain_000_r"
            or manifest["case_count"] != 9 or manifest["growth_sizes"] != standard_sizes()):
        raise ValueError(f"invalid frozen input manifest: {path}")
    files = manifest["files"]
    paths = [record["path"] for record in files]
    if not files or len(paths) != len(set(paths)) or any(record["storage"] != "git" for record in files):
        raise ValueError(f"invalid frozen file inventory: {path}")
    for name in paths:
        if not (ARTIFACT / name).is_file():
            raise FileNotFoundError(f"missing frozen payload: {ARTIFACT / name}")
    for group, count in (("checks", 9), ("growth", 12)):
        cases = sorted((ARTIFACT / group).glob("*/case.json"))
        if len(cases) != count:
            raise ValueError(f"wrong {group} case count in {ARTIFACT}: {len(cases)} != {count}")
        for case in cases:
            spec = read_json(case)
            lengths = {"x": spec["n"] * spec["d"], "queries": spec["m"] * spec["d"],
                       "expected": spec["m"]}
            for name, length in lengths.items():
                binary = case.parent / f"{name}.bin"
                if binary.stat().st_size != 8 * length:
                    raise ValueError(f"invalid binary length: {binary}, expected {8 * length} bytes")
    return manifest


def read_input(directory: Path) -> dict:
    """Load column-major x/queries and the normalized reference standard errors."""
    spec = read_json(directory / "case.json")
    arrays = {name: np.fromfile(directory / f"{name}.bin", dtype="<f8")
              for name in ("x", "queries", "expected")}
    arrays["x"] = arrays["x"].reshape((spec["n"], spec["d"]), order="F")
    arrays["queries"] = arrays["queries"].reshape((spec["m"], spec["d"]), order="F")
    if any(not np.isfinite(array).all() for array in arrays.values()):
        raise ValueError(f"nonfinite input in {directory}")
    return {"spec": spec, **arrays}


def write_csv(path: Path, rows: list[dict]) -> None:
    """Write a nonempty result table under its owning experiment."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
