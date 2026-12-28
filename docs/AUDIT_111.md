# Internal local candidate 111

Base: candidate 110 / 6086ebbc006dd7766c5d74f02a5ca7b81d3837cc. No scenario, dialogue, audio, archived historical text, world mechanics or release rights changed. Candidate launcher `tools/launch_audit111.cmd` uses its own profile in `build/audit111-profile`.

## Save continuity

Format remains v3; the existing route layout tag remains the v109 contract. For each of the four narrative books, new saves include an optional `checkpoint_id`: unique primary clip identifier or terminal sentinel. The clip is used purely as the existing content key; no audio changes. Position-only v109/v110 saves remain readable. A tagged save can recover a unique step moved within its original chapter, provided the existing choice/scrap semantics still validate. Missing, duplicate, cross-chapter or incompatible markers and moved completed checkpoints fail closed. Campaign progress is protected from overwrite, including the backup; a protected return bookmark cannot be replaced. No nearest-step guessing. Released positional ordering remains frozen by the validator; arbitrary chapter or decision reorder and renamed clip IDs require explicit migration and new contract, and are not implemented. If content structure is changed deliberately, preserve IDs and add legacy fixtures before updating the contract.

## Accessibility and orientation

Pause returns to the exact field/intro/end screen whether the player chooses Resume or Back; it no longer bypasses chapter cards. Interaction prompts display the actual configured keyboard key, alongside A. The intro includes menu input help. No story skip or content removed.

## QA and restrictions

See release_111.json for verified checks/artifact. Full human playthrough, real gamepad and target hardware metrics, accessibility feedback, historical/source and rights reviews remain pending. Internal noncommercial local testing only. Do not publish or use real player profiles for candidate testing.

Packed headless launch returned exit 0 on all repetitions; two rapid-exit 111 runs emitted an intermittent ObjectDB warning. Comparable 110 runs did not reproduce that warning, while verbose shutdown on both candidates reported the same orphan StringName. Cause/regression unconfirmed; not classified as fixed. Full runtime/shutdown profiling pending.
