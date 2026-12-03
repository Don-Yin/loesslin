"""Check and measure the readable NumPy teaching methods against R's frozen answers."""
from __future__ import annotations

import argparse
import logging
import os
from pathlib import Path

RESULTS = Path(__file__).resolve().parent / ".results"
logger = logging.getLogger(__name__)


def parse_args() -> argparse.Namespace:
    """Select standard-grid measurements and the sole default-profiling opt-out."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sizes", type=int, nargs="+")
    parser.add_argument("--rounds", type=int, default=3)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--checks-only", action="store_true")
    mode.add_argument("--memory-only", action="store_true")
    parser.add_argument("--no-profile", action="store_true")
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error(f"--rounds must be positive: {args.rounds}")
    return args


def main() -> None:
    """Set arithmetic-library limits before NumPy loads, then profile the real work."""
    args = parse_args()
    for key in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "VECLIB_MAXIMUM_THREADS"):
        os.environ[key] = "1"
    from src.modules.measure import run
    from src.utils.inputs import standard_sizes

    grid = standard_sizes()
    sizes = grid if args.sizes is None else args.sizes
    if len(sizes) != len(set(sizes)) or any(size not in grid for size in sizes):
        raise ValueError(f"--sizes must select unique standard-grid values: {sizes}; grid={grid}")
    profiler = None
    if not args.no_profile:
        from pyinstrument import Profiler

        profiler = Profiler()
        profiler.start()
    try:
        run(sizes, args.rounds, checks_only=args.checks_only, memory_only=args.memory_only)
    finally:
        if profiler is not None:
            profiler.stop()
            out = RESULTS / "profile/run.html"
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(profiler.output_html())
            logger.info("wrote profile to %s", out)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    main()
