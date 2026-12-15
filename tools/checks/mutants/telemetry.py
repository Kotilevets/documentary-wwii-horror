"""Breakages of the local playtest notes (docs/ARCHITECTURE.md, «Заметки плейтеста»).

The notes stay off until the player turns them on. A death written while they are
off fails _test_telemetry.
"""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_telemetry"], "timeout": 120}

TEL = "src/core/telemetry.gd"

MUTANTS = [
    {"name": "T1 a death is written even though the player has not agreed",
     "edits": [(TEL, "func note_death(cause: String) -> void:\n\tif not _active():\n\t\treturn\n",
                "func note_death(cause: String) -> void:\n")]},
]
