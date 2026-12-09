"""Breakages of «Нюхает и скулит» and «Сигнальная ракета» (docs/ARCHITECTURE.md; 09.12.2026, the tester's feedback
of 03.12.2026, item 10 of the plan in docs/playtest/AUTHOR_NOTES.md, its sound part): each must fail _test_trail_cues
or _test_flare_sounds. Sound mutants rebake the placeholders; S13 and F12 change the synthesizer without rebaking
and must fail _test_sound_bank. F1 must fail _test_invasion as well. P1 is caught by the existing phantom check of
_test_spotted: the new cues cannot become a lie of fear."""

RUN = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_trail_cues,_test_flare_sounds"], "timeout": 600}
BANK = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_sound_bank,_test_trail_cues,_test_flare_sounds"],
        "timeout": 600}
INVASION = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_invasion"], "timeout": 600}
SPOTTED = {"args": ["res://tests/test_runner.tscn", "--", "--only=_test_spotted"], "timeout": 600}

DOG = 'src/ai/dog.gd'
FLARE = 'src/props/signal_flare.gd'
SFX = 'src/audio/sfx.gd'
SNIFF_PLAY = '\t\t\tSfx.play_at("dog_sniff", global_position + Vector3.UP * NOSE, 1.0, self)\n'
WHINE_PLAY = '\t\tSfx.play_at("dog_whine", global_position + Vector3.UP * THROAT, 1.0, self)\n'
AFTER_BARK = '\t_sniff_in = maxf(_sniff_in, SNIFF_AFTER_BARK)  # no sniff into the bark\n'
LOOK_AHEAD = 'var clear := _trail_bark > SNIFF_LEN and ('
POP_PLAY = '\tSfx.play_at("flare_launch", global_position + Vector3.UP * LAUNCH_HEIGHT)\n'
HISS_PLAY = '\t_hiss = Sfx.play_at("flare_burn", star.global_position, 1.0, star)\n'
HISS_FADE = '\t\t\t_hiss.volume_db = Sfx.volume_of("flare_burn") + linear_to_db(maxf(1.0 - k, 0.01))\n'

MUTANTS = [
    {"name": 'S1 the first bark on the frame it takes the trail again',
     "edits": [(DOG, '\t\t\t_first_bark_in = first_bark_delay()\n', '\t\t\t_first_bark_in = 0.0\n')]},
    {"name": 'S2 no sniff on the trail',
     "edits": [(DOG, SNIFF_PLAY, '')]},
    {"name": 'S3 no whine',
     "edits": [(DOG, WHINE_PLAY, '\t\tpass\n')]},
    {"name": 'S4 a whine before every trail bark',
     "edits": [(DOG, '\tif _trail_bark <= 0.0:\n\t\t_trail_bark = trail_bark_interval\n',
                '\tif _trail_bark <= 0.0:\n\t\tSfx.play_at("dog_whine", global_position, 1.0, self)\n'
                '\t\t_trail_bark = trail_bark_interval\n')]},
    {"name": 'S5 the sniff is a noise for enemies',
     "edits": [(DOG, SNIFF_PLAY, SNIFF_PLAY + '\t\t\tStealth.emit_noise(global_position, 0.3, self)\n')]},
    {"name": 'S6 the whine played with the bark\'s sound',
     "edits": [(DOG, 'Sfx.play_at("dog_whine", global_position + Vector3.UP * THROAT',
                'Sfx.play_at("dog_bark", global_position + Vector3.UP * THROAT')]},
    {"name": 'S7 a short trail is never barked',
     "edits": [(DOG, '\tif _first_bark_in < 0.0:\n\t\treturn\n', '\tif _first_bark_in < 0.0 or trail_seq < 0:\n\t\treturn\n')]},
    {"name": 'S8 the alarm leaves the whine and the first bark pending',
     "edits": [(DOG, '\t\t_first_bark_in = -1.0  # it has him: _on_alerted barked, nothing pending\n', '')]},
    {"name": 'S9 a sniff at once after a bark (no SNIFF_AFTER_BARK)',
     "edits": [(DOG, AFTER_BARK, '')]},
    {"name": 'S10 a sniff that runs into the next trail bark (no look-ahead)',
     "edits": [(DOG, LOOK_AHEAD, 'var clear := true and (')]},
    {"name": 'S11 the cues left where they started instead of coming from the dog',
     "edits": [(DOG, 'NOSE, 1.0, self)', 'NOSE)'), (DOG, 'THROAT, 1.0, self)', 'THROAT)')]},
    {"name": 'S12 the whine on the boy\'s body bus', "run": BANK,
     "edits": [('assets/data/sound_bank.json', '"placeholder": "whine",\n', '"placeholder": "whine",\n    "body": true,\n')]},
    {"name": 'S13 the whine synth changed, not rebaked', "run": BANK,
     "edits": [(SFX, 'minf((dur - t) / 0.08, 1.0)', 'minf((dur - t) / 0.05, 1.0)')]},
    {"name": 'S14 the whine pitched high: no longer through a wall', "bake": True,
     "edits": [(SFX, 'var f := 420.0 + 200.0 * sin(', 'var f := 1500.0 + 200.0 * sin(')]},
    {"name": 'S15 the whine calls the men',
     "edits": [(DOG, WHINE_PLAY, WHINE_PLAY + '\t\tif handler != null:\n\t\t\thandler.alert_to(last_known, 0.7)\n')]},
    {"name": 'S16 no room kept for the sniff when the first bark is set shorter',
     "edits": [(DOG, '\treturn maxf(trail_first_bark, WHINE_LEAD + SNIFF_LEN)\n', '\treturn trail_first_bark\n')]},
    {"name": 'S17 taken up again, the first bark is put off and whined again',
     "edits": [(DOG, '\t\tif _first_bark_in < 0.0:\n\t\t\t_first_bark_in = first_bark_delay()\n\t\t\t_sniff_in = 0.0\n',
                '\t\t_first_bark_in = first_bark_delay()\n\t\t_sniff_in = 0.0\n')]},
    {"name": 'S18 no sniff at once: the first comes a second later, into the whine',
     "edits": [(DOG, '\t\t\t_first_bark_in = first_bark_delay()\n\t\t\t_sniff_in = 0.0\n',
                '\t\t\t_first_bark_in = first_bark_delay()\n\t\t\t_sniff_in = trail_sniff_every\n')]},
    {"name": 'S19 SNIFF_LEN shorter than the sniff itself',
     "edits": [(DOG, 'const SNIFF_LEN := 0.7\n', 'const SNIFF_LEN := 0.5\n')]},
    {"name": 'F1 a silent launch', "run": INVASION,
     "edits": [(FLARE, POP_PLAY, '')]},
    {"name": 'F1b a silent launch (its own test)',
     "edits": [(FLARE, POP_PLAY, '')]},
    {"name": 'F2 no hiss',
     "edits": [(FLARE, HISS_PLAY, '\t_hiss = null\n')]},
    {"name": 'F3 the hiss does not fade',
     "edits": [(FLARE, HISS_FADE, '\t\t\tpass\n')]},
    {"name": 'F4 the hiss outlives the star',
     "edits": [(FLARE, '\t\t\tlight.light_energy = 0.0\n\t\t\t_stop_hiss()\n', '\t\t\tlight.light_energy = 0.0\n')]},
    {"name": 'F5 two hisses at once',
     "edits": [(FLARE, '\t_stop_hiss()\n' + POP_PLAY, POP_PLAY)]},
    {"name": 'F6 the hiss left at the launch site',
     "edits": [(FLARE, 'star.global_position, 1.0, star)', 'star.global_position, 1.0, self)')]},
    {"name": 'F7 the pop is a noise for enemies',
     "edits": [(FLARE, POP_PLAY, POP_PLAY + '\tStealth.emit_noise(global_position, 1.0, self)\n')]},
    {"name": 'F8 the pop pitched high: no thud through a wall', "bake": True,
     "edits": [(SFX, 'var v := sin(TAU * (150.0 - 80.0 * t) * t) * exp(-t * 30.0) * 0.9',
                'var v := sin(TAU * 2600.0 * t) * exp(-t * 30.0) * 0.9'),
               (SFX, '* exp(-t * 45.0) * 0.25  # the pop', '* exp(-t * 45.0) * 0.0  # the pop')]},
    {"name": 'F9 the pop rolls on like a far gunshot', "bake": True,
     "edits": [(SFX, 'v += sin(TAU * 140.0 * te) * exp(-te * 40.0) * 0.22  # the slap',
                'v += sin(TAU * 140.0 * te) * exp(-te * 1.5) * 0.5  # the slap')]},
    {"name": 'F10 the hiss lowered: it would come through walls', "bake": True,
     "edits": [(SFX, '\t\t\t\tlp = lerpf(lp, rng.randf_range(-1, 1), 0.45)\n\t\t\t\thp = lerpf(hp, lp, 0.12)\n',
                '\t\t\t\tlp = lerpf(lp, rng.randf_range(-1, 1), 0.03)\n\t\t\t\thp = lerpf(hp, lp, 0.0)\n')]},
    {"name": 'F11 the hiss not a loop in the bank', "run": BANK,
     "edits": [('assets/data/sound_bank.json', '"placeholder": "flareburn",\n    "loop": true,\n',
                '"placeholder": "flareburn",\n')]},
    {"name": 'F12 the hiss synth changed, not rebaked', "run": BANK,
     "edits": [(SFX, 'var waver := 0.8 + 0.2 *', 'var waver := 0.7 + 0.3 *')]},
    {"name": 'F13 the hiss follows the light\'s sway, not its level',
     "edits": [(FLARE, 'linear_to_db(maxf(1.0 - k, 0.01))', 'linear_to_db(maxf(light.light_energy / 6.0, 0.01))')]},
    {"name": 'F14 the pop at the star, not where it is fired',
     "edits": [(FLARE, POP_PLAY, '\tSfx.play_at("flare_launch", star.global_position)\n')]},
    {"name": 'F15 the hiss placeholder not baked as a loop', "run": BANK, "bake": True,
     "edits": [(SFX, '"ragged", "flareburn"]', '"ragged"]')]},
    {"name": 'P1 a whine among the phantoms of panic', "run": SPOTTED,
     "edits": [('src/audio/phantom_sounds.gd', 'id = "dog_bark"     # back down the road',
                'id = "dog_whine"    # back down the road')]},
]
