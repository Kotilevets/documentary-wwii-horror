"""Failure-mode checks for the verification scripts. Uses in-memory copies only."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import validate_narrative as story  # noqa: E402
import verify  # noqa: E402


class Logs(unittest.TestCase):
    def test_bad_runs(self):
        for code, text in [(0, "0 passed, 0 failed"), (0, "2 passed, 1 failed"),
                           (0, "SCRIPT ERROR: bad\n1 passed, 0 failed"), (0, "SKIP"),
                           ("timeout", "1 passed, 0 failed"), (1, "1 passed, 0 failed"),
                           (0, "1 passed, 0 failed\nWARNING: invalid UID: uid://bad")]:
            with self.subTest(text=text, code=code), self.assertRaises(ValueError):
                verify.check_log("test", code, text)

    def test_positive_count(self):
        self.assertEqual(verify.check_log("test", 0, "12 passed, 0 failed\r\n"), "12 passed, 0 failed")

    def test_integrity(self):
        text = ("SCENE a.tscn | saved local shadows 0\n"
                + "".join(f"SAVES {key} | positions 3\n" for key in story.BOOKS)
                + "".join(f"PACKED ROOM {room} | active local shadows 1\n"
                          for room in ["Barn", "OfficeScene", "IzbaA", "IzbaB"])
                + "".join(f"ROOM {room} | active local shadows 3\n"
                          for room in ["home", "school", "neighbors", "night"])
                + "INTEGRITY scenes=1 rooms=4 failures=0\n")
        verify.check_log("integrity", 0, text, ["a.tscn"])
        for bad in (text.replace("shadows 3", "shadows 5"), text.replace("a.tscn", "b.tscn"),
                    text.replace("SAVES", "SKIP"), text.replace("failures=0", "failures=1")):
            with self.assertRaises(ValueError):
                verify.check_log("integrity", 0, bad, ["a.tscn"])


class Branches(unittest.TestCase):
    def setUp(self):
        self.book = story.read("path78", story.ASSETS)
        self.voice = story.read("path78_voice", story.ASSETS)
        self.legs = self.book["episodes"]

    def reject(self, error):
        with self.assertRaisesRegex(ValueError, error):
            story.check_book("path78", self.book, self.voice)

    def test_scrap_has_no_site(self):
        self.legs[5]["steps"][1]["other"]["place"] = 3
        self.reject("no free site")

    def test_alternative_without_game(self):
        self.legs[0]["steps"][5]["other"].pop("game")
        self.reject("missing game")

    def test_future_choice(self):
        self.legs[0]["steps"][5]["condition"] = 1
        self.reject("not taken yet")

    def test_unknown_reference(self):
        self.legs[0]["source"] = "missing"
        self.reject("unknown reference")

    def test_empty_voice(self):
        self.voice[self.legs[0]["steps"][0]["clip"]] = []
        self.reject("levels for")


if __name__ == "__main__":
    unittest.main()
