"""Focused regression checks for frozen inputs, comparison semantics and entry safety."""
from __future__ import annotations

import runpy
import subprocess
import sys
import unittest
from pathlib import Path

import numpy as np
from src.loess_se import Cell, partition_cell
from src.loess_se_1d import split_position
from src.modules.measure import METHODS, array_row, comparison, memory_call
from src.utils.inputs import ARTIFACT, read_input, validate_artifact

OWNER = Path(__file__).resolve().parents[1]


class PlainHarnessTests(unittest.TestCase):
    """Keep numerical teaching agreement distinct from exact native equivalence."""

    def test_frozen_inputs(self):
        """Verify the producer identity and all binary payload lengths."""
        manifest = validate_artifact()
        self.assertEqual(manifest["case_count"], 9)
        self.assertEqual(len(manifest["growth_sizes"]), 12)

    def test_methods_and_payload_scope(self):
        """Check one real fixture and distinguish a local matrix from total workspace."""
        case = read_input(ARTIFACT / "checks/d1-n100-deg2")
        spec = case["spec"]
        outputs = [method(case["x"], case["queries"], spec["span"], spec["degree"], spec["cell"])
                   for method in METHODS.values()]
        self.assertTrue(np.array_equal(outputs[0], outputs[1]))
        for value in outputs:
            checked = comparison(value, case["expected"], spec["id"])
            self.assertLess(checked["max_abs_error"], 3e-15)
            self.assertFalse(checked["bitwise_equal"])
        self.assertEqual(array_row("full", case)["local_matrix_bytes"], 1200)
        self.assertEqual(array_row("one_predictor", case)["blend_matrix_bytes"], 32)

    def test_tied_median_takes_upper_gap(self):
        """Split tied data where R's ehg124 does: the upper of two equally near gaps."""
        values = np.array([1.0, 2, 3, 3, 4, 5])
        self.assertEqual(split_position(values, 0, len(values)), 3)
        cell = Cell(0, 6, [0, 1])
        split = partition_cell(values[:, None], cell, np.arange(6), [(0.0,), (6.0,)])
        self.assertEqual(split, (0, 3.0, 4))

    def test_bad_values_name_the_case(self):
        """Reject nonfinite values, wrong shape and an excessive numeric difference."""
        for actual in (np.array([np.nan]), np.array([1, 2]), np.array([2.0])):
            with self.assertRaisesRegex(ValueError, "regression-case"):
                comparison(actual, np.array([1.0]), "regression-case")

    def test_memory_trace_counts_numpy_buffers(self):
        """Confirm that the peak includes a NumPy data allocation, not just Python objects."""
        case = read_input(ARTIFACT / "checks/d1-n100-deg2")

        def allocate_buffer(*_args):
            return np.zeros(131_072, dtype=np.float64)[:case["spec"]["m"]]

        case["expected"] = np.zeros_like(case["expected"])
        result = memory_call(allocate_buffer, case, "NumPy buffer probe")
        self.assertEqual(result["memory_method"], "tracemalloc_peak")
        self.assertGreaterEqual(result["peak_traced_bytes"], 1_048_576)
        self.assertTrue(result["bitwise_equal"])

    def test_import_and_cli_failure(self):
        """Import starts no profile, and invalid arguments propagate a nonzero process exit."""
        profile = OWNER / ".results/profile/run.html"
        before = profile.stat().st_mtime_ns
        runpy.run_path(str(OWNER / "run.py"), run_name="plain_import_test")
        self.assertEqual(profile.stat().st_mtime_ns, before)
        completed = subprocess.run([sys.executable, str(OWNER / "run.py"), "--sizes", "0"],
                                   capture_output=True, text=True, check=False)
        self.assertNotEqual(completed.returncode, 0)
        self.assertIn("[0]", completed.stderr)
        self.assertEqual(profile.stat().st_mtime_ns, before)


if __name__ == "__main__":
    unittest.main()
