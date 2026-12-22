## repository rules

- follow [airbnb swift style](https://github.com/airbnb/swift), including rules beyond formatter coverage.
- remove obsolete paths directly; add no compatibility layers, fallbacks, or migrations.
- group files in a module by capability, not layer: views sit beside the state shown, and tests mirror the tree.
- keep public pull requests, commits, generated files, and docs free of private names, internal context, customer data, and ai attribution.

## commands and tests

- prefix `swift` with `DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer`. never use `Xcode.app`.
- check every change: `swift test --explicit-target-dependency-import-check error`, then `script/format.sh --lint`.
- ci skips two checks. after summary animation changes: `KOOGO_MEMORY_TESTS=1 swift test --filter UsageSummaryMemoryTests`. after popover click changes: `swift script/verify_popovers.swift`.
- never automate clicks inside quick actions; "stop agents" can kill the agent running the script.
- use exit tests for process-wide state reads (cpu time, allocations); other tests share the process.

## ui

- default to swiftui primitives. appkit only when swiftui lacks a clean solution. hand-roll ui components only on request.
- keep the settings window native; panel styling stops at the panel.
- separate content with whitespace first, then dividers, fills, and outlines. glass only on controls.
- spacing and padding steps: 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32. insets that clear an element follow its size.
- user-facing text in `<Slice>Formatting.swift` if tested or shared by views, else the view file. `LocalizedError` descriptions stay with the error.
- outcomes that must outlive their initiating view belong in model state, not return values.

## mouse input

- only tighten wheel event drop rules.
- no smoothing, momentum, acceleration, or gesture phases. per-app overrides limited to user's line-by-line app list.

## usage pipeline

- verify behavior with `--report`, not screenshots.
- benchmark changes with `--benchmark`: same logs and day, repeated release runs, `MallocSpaceEfficient=1` as in the app bundle. compare instructions and footprint; the digest changes only when the snapshot should.
