"""Breakages of the mid-act save (docs/ARCHITECTURE.md, «Прогресс»).

A checkpoint already stored in an older file must survive the step to version 2.
Finishing the game must clear it. Each mutant fails _test_progress_file.
"""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_progress_file"], "timeout": 180}

GS = "src/core/game_state.gd"

MUTANTS = [
    {"name": "S1 bringing an older file forward wipes the checkpoint it already had",
     "edits": [(GS,
                "\t\tif typeof(out.get(\"run\")) != TYPE_DICTIONARY:\n\t\t\tout[\"run\"] = {}\n",
                "\t\tout[\"run\"] = {}\n")]},
    {"name": "S2 finishing the game leaves the mid-act checkpoint in the file",
     "edits": [(GS, "\treached = ACTS.size()\n\trun = {}\n\tsave()\n",
                "\treached = ACTS.size()\n\tsave()\n")]},
]
