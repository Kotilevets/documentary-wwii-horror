# Candidate 113 / technical pre-playtest acceptance

Separate local candidate based on 112 `23bebf4fa21c7991c98898035b0316ad754c5879`. No game rules, story, music/audio assets or mix, archived sources, save schema, or rights changed. Only shutdown lifecycle releases existing player references. No public release authorized.

## Photo album geometry

Baseline diagnostic reproduced both failures. The index column was nominally 632 logical pixels but expanded to 679, driven by the four-button footer's combined minimum width. The marked bookmark label alone required 244 pixels; the actual print was already 792 x 528 and the right page 822 x 836. Changed the Russian bookmark button to a compact action + page number, and retained the full explanation in a tooltip. The layout keeps the original print and pages rather than squeezing the image or clipping controls. Both original assertions are preserved; an additional regression verifies the footer minimum and index width do not exceed 632.

## Actual rendered scene comparison

Windows desktop, Intel Core i9-13900H, NVIDIA GeForce RTX 4060 Laptop GPU. Godot 4.7.2, 1280x720 window, graphics quality 1, vsync disabled, uncapped. Three alternating independent processes per candidate, isolated synthetic profiles. Each process uses the same fixed scene order, seed 93, and no movement: menu; childhood village; childhood river; homecoming initial presentation. Each renders first frame, discards 35 frames, then samples 90 `RenderingServer.frame_post_draw` intervals. Transition times: change_scene_to_file request to scene_changed (ready), then first frame_post_draw. Values below are medians of three independent runs; frame-cycle average FPS is not independent GPU execution time or a full moving playthrough. Actual draw counts show the two childhood 3D fields were rendered; the homecoming initial presentation is not an equivalent full 3D workload. Raw records: `docs/benchmark_113.json`; script: `tools/benchmark_scenes113.py`.

| Screen | Avg observed FPS 112 -> 113 | Median frame ms | p95 frame ms | Ready sec | First rendered sec | Draw calls |
|---|---:|---:|---:|---:|---:|---:|
| Menu | 1034.9 -> 984.2 | .43 -> .47 | 1.78 -> 1.89 | 3.02 -> 3.11 | 3.04 -> 3.12 | 6 |
| Childhood village | 310.2 -> 319.3 | 2.67 -> 2.63 | 4.96 -> 3.95 | 4.32 -> 4.39 | 8.70 -> 9.21 | 255 |
| Childhood river | 380.0 -> 378.1 | 2.44 -> 2.52 | 3.91 -> 3.99 | 2.73 -> 2.75 | 2.75 -> 2.78 | 266 |
| Homecoming initial presentation | 635.7 -> 628.3 | 1.46 -> 1.53 | 2.12 -> 1.90 | 3.89 -> 3.50 | 4.75 -> 4.37 | 11 |

No clear scene rendering regression or claimed speedup; game visual/render rules did not change. First village scene transition is the significant pre-playtest risk: 112 first-render range 8.37-16.33 seconds, 113 range 8.02-9.60 seconds. Shader/cache effects and current machine load may explain some variation; this is not isolated profiling of the cause. The sample is stationary at 720p, not a 1080p target-hardware acceptance or a full human playthrough. All six graphical processes ran without logged warnings. Measurements were taken on 113 before the subsequent shutdown-only change; the final package was separately launched and closed graphically. A loading-progress/async scene preparation follow-up should be evaluated separately.

## QA and shutdown investigation

Repeated the original photo suite headless: 87/87 (two previous failures fixed, one new assertion), and graphical RTX/Vulkan at 1280x720: 88/88 including exact GPU image readback. Full final source verification after shutdown change passed: 234 scene, 179 world, 69 continuity, 20 save I/O, 8 UI lifecycle, 87 photo album, 41 tape album, 41 before/archive and 14 Python.

Intermittent ObjectDB warning reproduced in both existing 112 and the first diagnostic 113 pack. Three forced exits and three regular menu exits per pack: 112 warnings 2/3 forced and 2/3 regular; diagnostic 113 1/3 forced and 1/3 regular; all exit 0. Verbose runs identified exactly two AudioStreamWAV and two AudioStreamPlaybackWAV instances. Their unsigned IDs match the signed instance IDs of the two existing scene-owned continuous players (modulo 2^64). Causal paired probe on the diagnostic 113 pack: regular quit without intervention 1/4 warning; stop those two players, clear stream references and wait 150 ms solely at shutdown 0/4. No change to music, sound content, mix or assets.

Final GameState shutdown uses a single idempotent request for both menu Quit and OS window-close. When those players exist it stops them, clears references, and waits 150 ms before process exit; otherwise exits immediately. Final pack: 6/6 ordinary menu quits and 3/3 synthetic WM_CLOSE notifications exit 0, no ObjectDB warnings or script errors. Also launched actual Vulkan RTX window and sent WM_CLOSE to precisely its owned process/handle: `quit (window closed)` logged, exit 0 without warning. The identified normal-quit leak is corrected in tested paths; this is not a guarantee of zero leaks in every later scene or forced engine termination (`--quit-after` bypasses normal shutdown). Evidence and matching IDs: `docs/shutdown_113.json`. Probe scripts in `tools/probe_shutdown113.*`.

Final `113-final` pack has a dedicated directory and stamp, preserving the initial 113 diagnostic pack and all earlier builds. The first repeated graphical smoke using the older long profile path emitted 69 shader-cache directory errors, although it returned exit 0. Launcher now uses a short, dedicated `%LOCALAPPDATA%/WWII-Witness-Audit113/` root with distinct `player`, `graphical-smoke`, `headless-smoke`. Two consecutive graphical launcher reruns with the same new profile and one headless run exited 0 without cache errors or warnings; default isolated player profile was not created. Do not copy or migrate existing saves into this candidate automatically.

Removed our temporary benchmark/diagnostic profiles under candidate build only (1,064 files / 321,002,604 bytes). Both PCKs, raw logs and verified short smoke profiles remain. Real gamepad, full route and additional graphics settings remain out of scope of this acceptance. Commercial/historical clearance remains unchanged. See release_113.json for exact final artifact.
