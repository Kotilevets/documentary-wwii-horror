"""Breakages of the figure at the edge of the view staying off a real enemy's side (docs/ARCHITECTURE.md, «Фигура
краем глаза», «Не в стороне настоящего врага», 09.12.2026): src/props/phantom_figure.gd. Each must fail
_test_phantom_figures."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_phantom_figures"], "timeout": 600}

MUTANTS = [
    {"name": 'F1 no side rule when it would come',
     "edits": [('src/props/phantom_figure.gd', 'if d < near or d > far or enemy_side(cam) or in_view(cam):',
                'if d < near or d > far or in_view(cam):')]},
    {"name": 'F2 the bearing ignored, only the place\'s surroundings',
     "edits": [('src/props/phantom_figure.gd',
                'if to_enemy.length() <= enemy_range and to_place.angle_to(to_enemy) < limit and _sees(cam, e):',
                'if false:')]},
    {"name": 'F3 no clearance around the place',
     "edits": [('src/props/phantom_figure.gd',
                '\t\tif ((e.global_position - global_position) * flat).length() < enemy_clear:\n\t\t\treturn true\n', '')]},
    {"name": 'F4 enemies at any range',
     "edits": [('src/props/phantom_figure.gd', 'to_enemy.length() <= enemy_range and ', '')]},
    {"name": 'F5 enemies out of the scene count',
     "edits": [('src/props/phantom_figure.gd', 'if e == null or not e.is_visible_in_tree():', 'if e == null:')]},
    {"name": 'F6 the side 30 degrees wide',
     "edits": [('src/props/phantom_figure.gd', '@export var enemy_side_deg: float = 60.0', '@export var enemy_side_deg: float = 30.0')]},
    {"name": 'F7 the side 90 degrees wide',
     "edits": [('src/props/phantom_figure.gd', '@export var enemy_side_deg: float = 60.0', '@export var enemy_side_deg: float = 90.0')]},
    {"name": 'F8 a standing figure ignores an enemy coming to its side',
     "edits": [('src/props/phantom_figure.gd', 'elif (not _holds() or enemy_side(cam)) and not in_view(cam):',
                'elif not _holds() and not in_view(cam):')]},
    {"name": 'F9 the figure vanishes before his eyes when an enemy comes',
     "edits": [('src/props/phantom_figure.gd', 'elif (not _holds() or enemy_side(cam)) and not in_view(cam):',
                'elif not _holds() and not in_view(cam) or enemy_side(cam):')]},
    {"name": 'F10 the clearance 20 m',
     "edits": [('src/props/phantom_figure.gd', '@export var enemy_clear: float = 8.0', '@export var enemy_clear: float = 20.0')]},
    {"name": 'F11 enemies hidden from him close the side (a figure would tell where nobody hides)',
     "edits": [('src/props/phantom_figure.gd', ' < limit and _sees(cam, e):', ' < limit:')]},
    {"name": 'F12 the clearance only for enemies he could see',
     "edits": [('src/props/phantom_figure.gd', '.length() < enemy_clear:', '.length() < enemy_clear and _sees(cam, e):')]},
    {"name": 'F13 the clearance measured from the boy, not from the place',
     "edits": [('src/props/phantom_figure.gd', 'if ((e.global_position - global_position) * flat).length() < enemy_clear:',
                'if ((e.global_position - eye) * flat).length() < enemy_clear:')]},
    {"name": 'F14 seen only by the middle of his body, not by the head fear draws',
     "edits": [('src/props/phantom_figure.gd', 'for h: float in [0.5 * e.eye_height, e.eye_height]:',
                'for h: float in [0.5 * e.eye_height]:')]},
]
