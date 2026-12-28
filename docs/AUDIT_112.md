# Candidate 112 / pre-playtest optimization

Separate local worktree, based on 111 commit `317338f70d23b0e1f7a5c4c48ede94c65f45accf`. No change to story, mechanics, visuals, audio assets, controller rules or save identity. Internal local use only; no commercial permissions claimed. See `release_112.json` for exact build and QA inventory.

## Optimization

The archive and personal-audio panel previously created all controls and audio player at scene startup even when never opened. Archive CanvasLayer remains available for signal connection, but creates its contents exactly once on first document/index open. Closed archive stops input processing. The audio panel creates its nodes on first use and reuses them thereafter. UI layout and controls remain unchanged once open. New tests verify first open, pause/unpause, idle input, return focus and reuse. Existing private test internals updated for intentionally deferred construction; assertions are not dropped. A development-only document tab command handles unopened UI safely. No user audio changed.

## Measurements

Same Windows desktop, Intel Core i9-13900H (14 cores / 20 threads), NVIDIA RTX 4060 Laptop GPU. Three alternating independent processes per version; each process opens/reads/closes the same synthetic menu path four times. First sample per process is cold with respect to Godot's resource cache, not necessarily OS/disk or GPU shader cache. 12 samples per branch per mode. Headless cap 60; graphical actual RTX adapter, 960x540, uncapped, vsync disabled. Other desktop processes and tests were active; these timings are observations, not guaranteed target-game FPS. `tools/benchmark_ui112.py` and `tools/benchmark_ui112.gd` reproduce with isolated profiles; raw results: `docs/benchmark_112.json`.

| Metric (median across 12 per version) | Headless 111 | Headless 112 | Graphical 111 | Graphical 112 |
|---|---:|---:|---:|---:|
| Unopened menu descendant nodes | 311 | 142 | 311 | 142 |
| Instantiate+ready (ms) | 48.804 | 40.046 | 44.088 | 42.293 |
| Engine static memory bytes (not VRAM or total RSS) | 292226586 | 289914520 | 174086889 | 171740503 |
| First archive open (ms) | 6.412 | 21.390 | 4.676 | 14.280 |
| First music UI open (ms) | 3.166 | 8.694 | 2.655 | 6.117 |
| Median process-frame cycle (ms, not GPU renderer time) | 19.477 | 15.938 | 2.515 | 0.555 |

54.3% fewer unopened UI nodes. Overall median ready measurement fell 17.9% headless and 4.1% graphical; three cold graphical ready samples 112.503 -> 99.969 ms. Cold full resource load headless 5839.066 -> 6505.754 ms (slower/noisy); graphical 4372.867 -> 4230.413 ms. No assertion of full startup or gameplay FPS improvement. Static engine memory difference approximately 2.2 MiB. Deferred one-time cost adds roughly 10-15 ms for archive and 3-6 ms for music in all-sample medians; cold graphical archive opening 7.833 -> 48.430 ms. This trade-off is intentional and observable. Full route rendering and transition profiling is pending.

## Cleanup and dependencies

Scanned tracked source, UID/import sidecars, resource/scene paths and named code, JSON, docs, tools and dynamic path loaders; no orphan UID/import found (992 imports, 832 UIDs in baseline). Byte-identical procedural materials have different dynamic surface keys and PBR maps, so they are not safely interchangeable. Byte-identical Fal-review textures belong to different source models/variants and bake inputs; retained. No confirmed redundant source-only files with all dependencies cleared, so zero source files deleted. Existing fallback audio, archived inputs, Dust models, source audio/music, historical data, tests and docs remain unchanged.

Excluded from runtime pack only: `assets/data/articulation83.json` (42,959 source bytes). Its old lip-amplitude table is replaced at runtime by `assets/data/performance84.json`; the old generator/test still use it, so source remains. The pack audit now explicitly rejects this development file and still requires all runtime data. Pack inventory 3,234 -> 3,233 entries; exactly this one removed, zero additions and zero missing/forbidden checks. Total size down 42,728 bytes. Removed our four disposable profiles under the 112 build folder after all their processes finished (446 generated files, 43,222,550 bytes); raw logs and smoke profile retained. Prior builds and real saves untouched.

## QA

Clean import; full final verify passed: 234 scenes, 179 world, 69 continuity, 20 file I/O, 8 UI lifecycle, 41 tape album, 41 before/archive and 14 Python. Separate photo-album regression: exactly 84 pass/2 fail in both 111 and 112, same two fit assertions. These preexisting geometry failures remain open; no weakened assertions. PCK audit passed; separate stamped launcher headless exit 0 with no warning in one run. The intermittent 111 ObjectDB shutdown warning is not established as fixed, and a single clean 112 run is insufficient. Real controller, full graphical route, visual/hardware validation and rights/history reviews remain pending.
