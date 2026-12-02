"""Breakages of the enemies' look per act (docs/ARCHITECTURE.md, «Искажённое восприятие», «Искажение по актам»;
02.12.2026): distortion = IllusionFactor x max(the act's floor, panic), 0 while a document is inspected; each level
sets its floor and IllusionFactor right after the reset, before the story starts. Each must fail _test_perception or
_test_perception_acts, or the Act III resume where a mutant says so. Not mutated: the shaders (headless runs execute
none; the frames in docs/ARCHITECTURE.md, «Проверка», show them) and PhantomFigure.drawn_distortion (it already
reads Perception.distortion; the figure's shader takes the floor from g_distortion)."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_perception,_test_perception_acts"],
       "timeout": 600}
RESUME = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_act3_resume"], "timeout": 600}

P = "src/rendering/perception.gd"
LB = "src/scenes/level_base.gd"
A1 = "src/scenes/act1_village/act1_village.tscn"
NIGHT = "src/scenes/interlude_night/night_dream.tscn"
A2 = "src/scenes/act2_road/act2_road.tscn"
A3 = "src/scenes/act3_garrison/act3_garrison.tscn"
INT = "src/act3/interrogation.gd"
EN = "src/ai/enemy.gd"

FORMULA = "\treturn clampf(illusion_factor * maxf(distortion_floor, PanicSystem.level), 0.0, 1.0)\n"
APPLY = "\tPerception.set_act(distortion_floor, illusion_factor)\n"
STORY = "\t_start_story(play_intro and not resume and not OS.get_cmdline_user_args().has(\"--skip-intro\"))\n"

MUTANTS = [
    {"name": "V1 the old formula: no floor, a calm boy sees people in every act",
     "edits": [(P, FORMULA, "\treturn clampf(PanicSystem.level * illusion_factor, 0.0, 1.0)\n")]},
    {"name": "V2 IllusionFactor does not scale the floor",
     "edits": [(P, FORMULA, "\treturn clampf(maxf(distortion_floor, illusion_factor * PanicSystem.level), 0.0, 1.0)\n")]},
    {"name": "V3 the floor adds to panic instead of holding it up",
     "edits": [(P, FORMULA, "\treturn clampf(illusion_factor * (distortion_floor + PanicSystem.level), 0.0, 1.0)\n")]},
    {"name": "V4 a document in his hands leaves the floor",
     "edits": [(P, "\tif is_suppressed():\n\t\treturn 0.0\n\treturn clampf(illusion_factor",
                "\tif is_suppressed():\n\t\treturn clampf(illusion_factor * distortion_floor, 0.0, 1.0)\n"
                "\treturn clampf(illusion_factor")]},
    {"name": "V5 the act's look grows from zero on load",
     "edits": [(P, "\tdistortion = target_distortion()\n\tRenderingServer.global_shader_parameter_set(\"g_distortion\", distortion)\n",
                "\tRenderingServer.global_shader_parameter_set(\"g_distortion\", distortion)\n")]},
    {"name": "V6 a new act lets the old reveal run on",
     "edits": [(P, "\tset_illusion_factor(illusion)\n\tdistortion_floor", "\tillusion_factor = clampf(illusion, 0.0, 1.0)\n\tdistortion_floor")]},
    {"name": "V7 reset lets the old reveal run on",
     "edits": [(P, "\tif _illusion_tween != null:\n\t\t_illusion_tween.kill()\n\t\t_illusion_tween = null\n\tillusion_factor = 1.0\n",
                "\tillusion_factor = 1.0\n")]},
    {"name": "V8 reset keeps the last act's floor",
     "edits": [(P, "\tillusion_factor = 1.0\n\tdistortion_floor = 0.0\n", "\tillusion_factor = 1.0\n")]},
    {"name": "V9 the level never sets its act's look",
     "edits": [(LB, APPLY, "")]},
    {"name": "V10 the level sets its act's look after the story started (the resumed interrogation)",
     "edits": [(LB, APPLY, ""), (LB, STORY, STORY + APPLY)],
     "run": RESUME},
    {"name": "V11 Act I loses its floor",
     "edits": [(A1, "distortion_floor = 0.55\n", "")]},
    {"name": "V12 the dream loses its floor",
     "edits": [(NIGHT, "distortion_floor = 0.55\n", "")]},
    {"name": "V13 Act II as grotesque as Act I",
     "edits": [(A2, "distortion_floor = 0.4\n", "distortion_floor = 0.55\n")]},
    {"name": "V14 the garrison as monstrous as the village (IllusionFactor 1)",
     "edits": [(A3, "illusion_factor = 0.5\n", "")]},
    {"name": "V15 the interrogation starts at the garrison's IllusionFactor",
     "edits": [(INT, "\tPerception.set_illusion_factor(1.0)\n", "")],
     "run": RESUME},
    {"name": "V16 the captor's face follows panic alone, not what the boy sees",
     "edits": [(EN, "\tvar d := minf(clampf(Perception.distortion * grotesque, 0.0, 1.0), stretch_cap)\n",
                "\tvar d := minf(clampf(PanicSystem.level * grotesque, 0.0, 1.0), stretch_cap)\n")],
     "note": "02.12.2026: the line gained the ceiling limit (stretch_cap, «Под потолком фигура в него упирается»); "
             "the breakage is the same"},
]
