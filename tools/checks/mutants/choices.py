"""Breakages of choice flags (docs/ARCHITECTURE.md, the section on choice flags).
A condition that ignores a bool must fail _test_story_systems."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_story_systems"], "timeout": 180}

MUTANTS = [
    {"name": "K1 a bool in a condition is ignored",
     "edits": [("src/story/story.gd",
                "\t\telif typeof(need) == TYPE_BOOL:\n\t\t\tif bool(have) != need:\n\t\t\t\treturn false\n",
                "\t\telif typeof(need) == TYPE_BOOL:\n\t\t\tif false:\n\t\t\t\treturn false\n")]},
]
