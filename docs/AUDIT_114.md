# Candidate 114 — independent QA response

Based on clean local 113 commit 87ff48821f05c34f56cb5bcc21fe67d5685a3129. No change to story, gameplay rules, assets, audio, save schema, publication or commercial rights.

## QA-01 transition

A root-owned, dark, high-contrast loading card is drawn before resource loading begins and persists across removal of the menu. ResourceLoader's threaded request is polled on the process loop; phase labels reflect actual resource loading and scene preparation, not estimated progress. Input is consumed while the overlay is visible to prevent accidental underlying menu/chapter actions. After actual scene change and a rendered frame, the overlay is removed. Failure returns to the menu without starting a new save. Existing direct menu routes are unchanged. The actual chapter instantiation is still synchronous and can block UI animation; this is feedback improvement, not a proven speedup. Exact packed 720p trace: overlay shown/preparing 14:27:42, chapter ready 14:27:52, approximately 10 seconds, leg 0 step 0 preserved. Both actual phase screenshots captured. Existing complete/skip prologue paths: 31/31 regression checks.

## QA-02 contrast

MenuStyle DIM .50 -> .76 (RGB neutral warm grey), disabled OFF .26 -> .49; fixed controls/header use readable DIM. Font sizes and original layout preserved. Exact PCK screenshots 1280x720 and 1920x1080 show complete control table. Indicative same-region luminance contrast (98th grayscale percentile versus median surrounding background, not formal WCAG): prior screenshot rows 3.68/3.69/3.60 -> 114 source screenshot 7.68/7.81/7.53 for action/key/pad columns. Disabled text remains visually distinct. No guarantee for all displays or calibration preferences.

## QA-03 reveal hint

Small bottom-center hint fades in only when preview controls fade away; on reveal it disappears. Placement below subtitles, no interactive hit target. Existing hidden-click / confirm guard remains; stick motion above a dead zone also reveals controls. Existing intentional chapter navigation remains unchanged. Exact 720p PCK film screenshot shows the hint without covering the subtitle; first hidden click revealed controls and did not skip.

## QA evidence

Clean import; full verify passed: 234 integrity, 179 world, 69 continuity, 20 save I/O, 8 UI lifecycle, 6 QA114 headless, 87 photo album, 41 tape album, 41 before/archive, 14 Python. Additional prologue regression 31/31. Actual Vulkan Forward+ RTX 4060 Laptop GPU: source 720p 10/10; exact PCK 720p 11/11 and 1080p controls 2/2; screenshots and logs in build/qa114-pack-* and build/qa114-source-screens. No manual complete playthrough or physical controller validation. Final PCK pack audit 3235 paths, 0 problems, dedicated launcher/profile and stamp. Main source and old packs untouched. Independent QA follow-up recommended before next release.
