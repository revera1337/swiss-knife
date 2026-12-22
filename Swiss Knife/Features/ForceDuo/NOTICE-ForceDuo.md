# Force Duo — NOTICE

This feature is ported from **ForceDuoApp** by **34306**.

- Upstream: https://github.com/34306/ForceDuoApp
- Author: 34306 (https://github.com/34306)
- License: **GPL-3.0**

## What was ported

- `FDEngine.{h,m}` — the LaunchServices `CoreServicesStore` (v2 `.csstore`) parser
  and patcher that rewrites the recorded SDK version of installed apps, plus backup,
  verification and "reload without restart" logic. Copied essentially verbatim
  (one forward declaration added for strict-warning builds).
- `FDLog.h` — logging macros.
- `ForceDuoModel.swift` — the app catalogue / state model, ported from the original
  `Model.swift` + `IconStore.swift`, adapted to `ObservableObject` (iOS 15 deployment
  target) and Russian-first `L(...)` strings.
- `ForceDuoView.swift` — a new SwiftUI front-end in Swiss Knife's plain-`List` style
  (the original used iOS 26 `glassEffect` / `NavigationSplitView`).

## What was NOT copied (to avoid duplicate symbols)

ForceDuoApp ships its own copies of `worse_query`, `hotd0g` (`Hotd0gShim`),
`FDHotdog` and a WebKit respring. Swiss Knife already bundles `worse_query`
(`Exploits/WorseQuery`) and `hotd0g` (`Exploits/Hotd0g`), so instead of duplicating
them, `FDSandbox.{h,m}` was rewritten to:

1. try a plain `open()` first (works on unsandboxed / no-sandbox installs),
2. fall back to Swiss Knife's `hotd0g` shim (`hd_connect` / `hd_photos_grant` / …),
3. fall back to Swiss Knife's `worse_query` via the resolved App Group.

Respring uses Swiss Knife's own `SwissKnifeManager.respring()`.

## Underlying sandbox escapes

Force Duo's write access depends on, and credits, the GPL-3.0 projects already in
Swiss Knife:

- **worse_query** — Taj C (forcequit), https://github.com/forcequitOS/worse_query
- **hotd0g** — Simon Münch (lostfnm)

Both are GPL-3.0; this ported feature is therefore distributed under GPL-3.0 as part
of Swiss Knife (which is AGPL-3.0 overall — compatible for conveyed binaries).
