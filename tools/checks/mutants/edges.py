"""Breakages of «Край карты и падение» (docs/ARCHITECTURE.md, «Уровни: общий класс»; 09.12.2026, the tester's
feedback of 03.12.2026, item 10 of the plan in docs/playtest/AUTHOR_NOTES.md, its first step): Act I's four invisible
edge walls, the ground going on behind them as a picture, the forest zone reaching the north wall, and the fall net
of LevelBase. Each must fail _test_map_edge, _test_fall_back or _test_failure_log."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_map_edge,_test_fall_back,_test_failure_log"],
       "timeout": 900}

ACT1 = 'src/scenes/act1_village/act1_village.tscn'
LB = 'src/scenes/level_base.gd'
GUARD = '\tif player.is_hidden or player.is_seated or player.seized:\n\t\treturn\n\tif player.global_position.y < FALL_Y:'
BACK = 'var back: Vector3 = _ground_prev if _ground_prev != Vector3.INF else _ground_last'
FADE = '\t_ground_clock = 0.0\n\tfade_from_black()\n'

MUTANTS = [
    {"name": 'E1 west wall left out at the old map edge',
     "edits": [(ACT1, 'position = Vector3(-32, 3, -11.5)', 'position = Vector3(-60, 3, -11.5)')]},
    {"name": 'E2 west wall on the world layer too (would stop sight, moonlight and sound)',
     "edits": [(ACT1, 'position = Vector3(-32, 3, -11.5)\ncollision_layer = 32\n',
                'position = Vector3(-32, 3, -11.5)\ncollision_layer = 33\n')]},
    {"name": 'E3 north wall without its shape',
     "edits": [(ACT1, '[node name="Shape" type="CollisionShape3D" parent="Edges/North"]\n'
                      'shape = SubResource("Shape_edge_end")\n', '')]},
    {"name": 'E4 south wall drawn',
     "edits": [(ACT1, '[node name="Shape" type="CollisionShape3D" parent="Edges/South"]\n',
                '[node name="Box" type="MeshInstance3D" parent="Edges/South"]\nmesh = SubResource("Mesh_far_ground")\n\n'
                '[node name="Shape" type="CollisionShape3D" parent="Edges/South"]\n')]},
    {"name": 'E5 side walls too short: open corners north and south',
     "edits": [(ACT1, 'size = Vector3(1, 6, 74)', 'size = Vector3(1, 6, 30)')]},
    {"name": 'E6 forest zone left at its old size',
     "edits": [(ACT1, 'size = Vector3(63, 4, 16.5)', 'size = Vector3(44, 4, 8)')]},
    {"name": 'E7 forest zone as deep as the walls but as narrow as before',
     "edits": [(ACT1, 'size = Vector3(63, 4, 16.5)', 'size = Vector3(44, 4, 16.5)')]},
    {"name": 'E8 forest zone not moved north (reaches into the field, not to the wall)',
     "edits": [(ACT1, '[node name="Shape" type="CollisionShape3D" parent="ForestEdge"]\nposition = Vector3(0, 0, -4.25)\n',
                '[node name="Shape" type="CollisionShape3D" parent="ForestEdge"]\n')]},
    {"name": 'E9 far ground above the real ground',
     "edits": [(ACT1, 'position = Vector3(0, -0.05, -10)', 'position = Vector3(0, 0.02, -10)')]},
    {"name": 'E10 far ground no bigger than the real one (the void shows)',
     "edits": [(ACT1, 'size = Vector2(240, 240)', 'size = Vector2(90, 90)')]},
    {"name": 'E11 a patrol point beyond the west wall',
     "edits": [(ACT1, '[node name="P1" type="Marker3D" parent="PatrolForest"]\nposition = Vector3(-14, 0, -23)',
                '[node name="P1" type="Marker3D" parent="PatrolForest"]\nposition = Vector3(-35, 0, -23)')]},
    {"name": 'E12 fall net never runs',
     "edits": [(LB, '\t_watch_fall(delta)\n\t_check_checkpoints()\n', '\t_check_checkpoints()\n')]},
    {"name": 'E13 back to the last place (the lip he fell from) instead of the one before',
     "edits": [(LB, BACK, 'var back: Vector3 = _ground_last')]},
    {"name": 'E14 no fallback when there is no earlier place',
     "edits": [(LB, BACK, 'var back: Vector3 = _ground_prev if _ground_prev != Vector3.INF else Vector3.ZERO')]},
    {"name": 'E15 the net moves a hidden boy',
     "edits": [(LB, GUARD, GUARD.replace('player.is_hidden or ', ''))]},
    {"name": 'E16 the net moves a seated boy',
     "edits": [(LB, GUARD, GUARD.replace(' or player.is_seated', ''))]},
    {"name": 'E17 the net moves a seized boy',
     "edits": [(LB, GUARD, GUARD.replace(' or player.seized', ''))]},
    {"name": 'E18 the return in plain sight (a teleport the camera shows)',
     "edits": [(LB, FADE, '\t_ground_clock = 0.0\n')]},
    {"name": 'E19 a fall ends the level like a capture',
     "edits": [(LB, FADE, '\t_ground_clock = 0.0\n\t_ending = true\n\tfade_from_black()\n')]},
    {"name": 'E20 fall line above the floor',
     "edits": [(LB, 'const FALL_Y := -2.0', 'const FALL_Y := 0.5')]},
    {"name": 'E21 a fall writes no line',
     "edits": [(LB, '\t_log_failure("fell", "-")\n', '')]},
    {"name": 'E22 the start does not reset the remembered places',
     "edits": [(LB, '\t_reset_ground()\n\t_apply_debug_args.call_deferred()', '\t_apply_debug_args.call_deferred()')]},
    {"name": 'E23 a reset keeps the place from before the move',
     "edits": [(LB, 'func _reset_ground() -> void:\n\t_ground_last = player.global_position\n\t_ground_prev = Vector3.INF\n',
                'func _reset_ground() -> void:\n\t_ground_last = player.global_position\n')]},
]
