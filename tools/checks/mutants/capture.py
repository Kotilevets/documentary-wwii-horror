"""Breakages of the face the caught boy sees (docs/ARCHITECTURE.md, «Поимка», «Лицо за стеной и над потолком»;
«Слух сквозь стены», «И по лаю овчарки сквозь стену не ловят»; «Искажённое восприятие», «Под потолком фигура в него
упирается»; 02.12.2026): a soldier the dog led to the far side of a wall does not grab through it, goes round to the
spot's stand_point, and gives up if that ends behind the wall too; under a ceiling the height stretch stops at it -
in the shader, in drawn_point (the face he looks at) and in the cap itself, which follows a new ceiling at a pace.
Each must fail _test_capture or _test_navigation_and_dog. S12-S13: on his way round, a bark about that spot or the boy
heard in it must not set the goal back to the boy (the nearest navmesh point to him is behind the wall again)."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_capture,_test_navigation_and_dog"], "timeout": 600}

EN = "src/ai/enemy.gd"
SH = "src/rendering/shaders/enemy_distort.gdshaderinc"

MUTANTS = [
    {"name": "S1 the dog-led grab through the wall again",
     "edits": [(EN, "\t\tif _can_grab(spot.global_position):\n\t\t\t_catch()\n", "\t\tif true:\n\t\t\t_catch()\n")]},
    {"name": "S2 behind the wall he gives up at once (no going round)",
     "edits": [(EN, "\t\telif _rounding_spot != spot:\n", "\t\telif false:\n")]},
    {"name": "S3 he goes round for ever",
     "edits": [(EN, "\t\t\t_rounding_spot = spot\n\t\t\tlast_known = spot.stand_point()\n",
                "\t\t\tlast_known = spot.stand_point()\n")]},
    {"name": "S4 going round to the spot itself, not its stand point",
     "edits": [(EN, "\t\t\tlast_known = spot.stand_point()\n", "\t\t\tlast_known = spot.global_position\n")]},
    {"name": "S5 no ceiling: the figure grows through it",
     "edits": [(EN, "\tvar want := ceiling_stretch_cap()\n", "\tvar want := 1.0\n")]},
    {"name": "S6 the face he looks at ignores the ceiling",
     "edits": [(EN, "\tvar d := minf(clampf(Perception.distortion * grotesque, 0.0, 1.0), stretch_cap)\n",
                "\tvar d := clampf(Perception.distortion * grotesque, 0.0, 1.0)\n")]},
    {"name": "S7 the shader is not told the cap",
     "edits": [(EN, "\t\tgi.set_instance_shader_parameter(\"stretch_cap\", stretch_cap)\n", "")]},
    {"name": "S8 the shader stretches by the full distortion",
     "edits": [(SH, "\tfloat dv = min(d, stretch_cap);\n", "\tfloat dv = d;\n")]},
    {"name": "S9 the cap reckons a figure of 1.6 m, not its real top",
     "edits": [(EN, "\tvar top := figure_top()\n\tvar grow", "\tvar top := 1.6\n\tvar grow")]},
    {"name": "S10 the cap jumps to a new ceiling",
     "edits": [(EN, "move_toward(stretch_cap, want, STRETCH_CAP_RATE * delta) if _cap_set else want", "want")]},
    {"name": "S11 the figure let 0.3 m into the ceiling",
     "edits": [(EN, "const CEILING_GAP := 0.06\n", "const CEILING_GAP := -0.3\n")]},
    {"name": "S12 a bark about that spot turns him back to the wall",
     "edits": [(EN, "\tif spot != null and spot == _rounding_spot:\n", "\tif false:\n")]},
    {"name": "S13 the boy heard in that spot turns him back to the wall",
     "edits": [(EN, "\t\tlast_known = _rounding_spot.stand_point()\n", "\t\tpass\n")]},
]
