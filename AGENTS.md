## repository rules

- follow [airbnb swift style](https://github.com/airbnb/swift), including rules beyond formatter coverage.
- remove obsolete paths directly; add no compatibility layers, fallbacks, or migrations.
- keep public pull requests, commits, generated files, and docs free of private names, internal context, customer data, and ai attribution.

## commands

all `swift` commands require `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`. never use `Xcode.app`.

- summary animation memory, outside ci: `KOOGO_MEMORY_TESTS=1 swift test --filter UsageSummaryMemoryTests`
- popover clicks: `swift script/verify_popovers.swift` (signed app, panel open)

## architecture and ui

- slice control layout in `Settings`; a slice filling a settings tab owns its sections.
- user-facing text and styling in `Views/`: `<Slice>Formatting.swift` if tested or shared by views, else the view file. `LocalizedError` descriptions stay with the error.
- `KoogoApp` starts models; no launch effects in init.
- outcomes that must outlive their initiating view belong in model state, not return values.
- default to swiftui primitives. appkit only when swiftui lacks a clean solution. hand-roll ui components only on request.
- spacing and padding steps: 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32. insets that clear an element follow its size. typography independent of scale.

## tests

- use exit tests for process-wide state reads (cpu time, allocations).
- `TestExecutable` for mock provider scripts.

## mouse input

- event tap callback: no allocations, locks, lookups, logging, or async work for an input event. a tap-disable notice may hop to the main actor.
- only tighten wheel event drop rules.
- no smoothing, momentum, acceleration, or gesture phases. per-app overrides limited to user's line-by-line app list.

## observability

- verify pipeline behavior with `--report`, not screenshots.
- benchmark pipeline changes: same logs and day, repeated release runs, retired instructions, no allocation tracing. read footprint under `MallocSpaceEfficient=1`, which the app bundle sets. keep digest fixed unless snapshot should change.
- `malformedLines` counts json object lines that break off and known-kind lines with unusable fields. `unpricedModels` lists unpriced models or billed options. log telemetry warnings for both.
