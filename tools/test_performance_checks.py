"""Exercise the timing checker against captured numbers. No emulator or chips required."""
from copy import deepcopy
import json
from pathlib import Path
import unittest

from test_performance import check, parse, MODES


class TimingChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        data = json.loads(Path("docs/PERFORMANCE.json").read_text())
        cls.rows = {(r["mode"],r["scenario"]):r for r in data["cases"]}

    def test_reference(self):
        for mode in MODES:
            for case in ("drive","tour"):
                with self.subTest(mode=mode, scenario=case):
                    check(self.rows[mode,case], self.rows["original",case])

    def test_corrupt_observations(self):
        # A seeded setup or healthy average must never hide a late frame,
        # missed edge, changed input latency, missing stage or lost byte.
        for case, path, value in [
            ("drive", ("events","main_late"), 1),
            ("drive", ("events","phase_error"), 1),
            ("drive", ("events","swap_irregular"), 1),
            ("drive", ("events","road_gap"), 4),
            ("drive", ("times_us","sub","max"), 33400),
            ("drive", ("times_us","main","mean"), 20000),
            ("drive", ("inputs",0,4), 8),
            ("drive", ("inputs",), []),
            ("drive", ("events","busy"), 0),
            ("drive", ("events","recovered"), 0),
            ("tour", ("stages",4,1), 16),
            ("tour", ("events","cap_15"), 0),
            ("tour", ("events","wrong_byte"), 1),
            ("tour", ("events","received"), 0),
            ("tour", ("events","fifo_overwrite"), 1),
            ("tour", ("times_us","command_wait","max"), 350000),
            ("tour", ("times_us","audio_gap","max"), 20000),
            ("tour", ("events","missed_slots"), 29),
        ]:
            with self.subTest(path=path):
                row = deepcopy(self.rows["unlimited",case])
                target = row
                for key in path[:-1]:
                    target = target[key]
                target[path[-1]] = value
                with self.assertRaises(ValueError):
                    check(row, self.rows["original",case])

    def test_bad_log(self):
        marker = "complete\tclassic\tdrive\t11\n"
        for log in ("", marker*2, marker+"LUA ERROR", marker+"unexpected\t42"):
            with self.subTest(log=log), self.assertRaises(ValueError):
                parse(log, "classic", "drive")


if __name__ == "__main__":
    unittest.main()
