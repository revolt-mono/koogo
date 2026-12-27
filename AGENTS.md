## repository rules

- follow [airbnb swift style](https://github.com/airbnb/swift), including rules beyond formatter coverage.
- remove obsolete paths directly; add no compatibility layers, fallbacks, or migrations.
- group files in a module by capability, not layer: views sit beside the state shown, and tests mirror the tree.
- keep public pull requests, commits, generated files, and docs free of private names, internal context, customer data, and ai attribution.

## checks

- use xcode beta for every `swift` command.
- run ci tests, then lint, unless only docs changed.
- ci has no gui. reproduce with `sandbox-exec -p '(version 1)(allow default)(deny mach-lookup (global-name-regex #"windowserver"))' swift test --disable-sandbox`.
- ci never runs the desktop tests, which need `KOOGO_DESKTOP_TESTS=1`: run the memory test after summary animation changes, and the exited app and agent scan tests after changing what quick actions stop.
- check popover clicks with `verify_popovers.swift`.
- never automate clicks inside quick actions.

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
- compare instructions and footprint across repeated release runs of `--benchmark <home copy>` with the same copy, day, and `MallocSpaceEfficient=1`. expect a stable digest unless the snapshot should change.
