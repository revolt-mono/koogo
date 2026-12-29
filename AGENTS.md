## repository rules

- follow [airbnb swift style](https://github.com/airbnb/swift), including rules beyond formatter coverage.
- remove obsolete paths directly; add no compatibility layers, fallbacks, or migrations.
- group files in a module by capability, not layer: views sit beside the state shown, and tests mirror the tree.
- keep public pull requests, commits, generated files, and docs free of private names, internal context, customer data, and ai attribution.

## checks

- use xcode beta for every `swift` command.
- unless docs-only, run ci tests, then lint. reproduce headless ci with `sandbox-exec -p '(version 1)(allow default)(deny mach-lookup (global-name-regex #"windowserver"))' swift test --disable-sandbox`.
- run desktop tests (`KOOGO_DESKTOP_TESTS=1`, never in ci):
  - memory after summary animation changes.
  - exited app and agent scan after changing what quick actions stop.
- check popover clicks with `verify_popovers.swift`. never automate clicks inside quick actions.

## ui

- use swiftui primitives unless appkit offers the only clean solution. build custom components only on request.
- keep settings native. reserve glass for controls.
- separate content with whitespace before dividers, fills, or outlines.
- spacing and padding: 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32. insets that clear an element follow its size.

## mouse input

- ask before changing which wheel events to drop.
- no smoothing, momentum, acceleration, or gesture phases. per-app overrides limited to user's line-by-line app list.

## usage pipeline

- verify with `--report`, not screenshots.
- compare instructions and footprint across release `--benchmark <home copy>` runs (same copy and day, `MallocSpaceEfficient=1`). expect digest changes only for intended snapshot changes.
