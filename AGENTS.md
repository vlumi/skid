# Skid — agent & contributor guide

A top-down drift racer for Apple platforms; local multiplayer (2–4 on one
device), one thumb per player, static single-screen track. This file is how to
*work on* the repo — for humans and AI agents alike.

The driving is proven and the game is in beta (TestFlight since v0.1). Feel is
still the thing that matters most, and it can't be settled from a spec: game
feel needs device iteration, and every tuning knob belongs in the Tuning panel
where it can be tried.

The repo is fully independent and self-contained: it shares no code or
packages with any other project.

## Where things are documented

One place per concern — don't duplicate, link:

| | |
|---|---|
| **What the system is** | [ARCHITECTURE.md](ARCHITECTURE.md) — the sim, the track model, the piece model, the share code, and a fenced *Planned* chapter |
| **How to work on it** | this file — conventions, toolchain, PR process |
| **What's next, and when** | [ROADMAP.md](ROADMAP.md) |
| **Why a design was chosen** | `docs/*-plan.md`, linked from ARCHITECTURE.md |
| **Hiding unfinished work** | [docs/experimental-features.md](docs/experimental-features.md) — the `SKID_EXPERIMENTAL` build flag, and the rule that it hides controls but never narrows the format |
| **What shipped** | [CHANGELOG.md](CHANGELOG.md) |

When something ships, move it out of ARCHITECTURE.md's *Planned* chapter and
into the prose above it. That chapter exists because the architecture notes
previously blurred built and intended, and drifted into describing a model
that had already been replaced.

## Conventions

- **Toolchain:** Xcode 27.1+ and Swift 6 in the **Swift 6 language mode** (data races
  are compile errors; reach for `@preconcurrency` only for an unannotated Apple
  framework, with the reason beside it), **XcodeGen** (`.xcodeproj` generated,
  gitignored, never committed). The team ID IS committed in `project.yml`
  (it's not a secret, and the release lane's headless automatic signing
  needs it); certs/profiles are fetched by `-allowProvisioningUpdates`.
- **Bundle id:** `fi.misaki.skid` (working). **Universal Purchase** from the
  start if it ships to both platforms. MIT, no monetization.
- **Localization:** English-only for now, but String Catalog + `Text(_,
  bundle:)` / `String(localized:)` from day one — never hardcoded literals.
- **Comments minimal**; determinism for tests (injected RNG, fixed timestep).
- **Lint/format/CI:** pinned SwiftLint + swift-format both
  `--strict`; CI runs lint + core tests (with coverage) + builds. Coverage-
  ignore the view layer; keep testable logic in `SkidCore`.
- **Folding phones:** built with the iOS 27 SDK, a folding iPhone runs the app
  at its own size in every posture. Unfolded it gets the big-screen layouts.
  Folded, the system keeps a **column** beside the safe area for its clock and
  camera — ordinary screen apart from those occlusions (UIKit's reserved
  regions report them). `App/DevicePosture` publishes it, gated on a real hinge
  (`UIHingeInteraction`), not on inset size: other phones' landscape insets
  carry occlusions too. The race map and any control box that sits wholly below
  the occlusions use the column's width; anything that would meet the camera
  keeps to the safe area. The APIs are iOS 27.1 behind `#available`, so the
  deployment floor is unchanged but the SDK floor is 27.1 (CI runs Xcode 27.2).
- **Where data lives:** `SkidStorage.directory` is the only place that
  decides — `Application Support/Skid` for the app, a temporary folder for any
  test process, `SKID_DATA_DIR` when set. Never resolve Application Support
  anywhere else: tests that did rewrote the developer's real track library.
- **Plumbing comes from slipway.** The release lane, the
  generate/build/test/lint/format/clean targets, the App Store listing and
  screenshot sync and the commit-SHA build phase are
  [slipway](https://github.com/vlumi/slipway)'s, carried as a pinned copy in
  `Scripts/slipway/` and configured by `slipway.yml`; its README is the
  reference. **Never edit the copy** — CI fails if it differs from the version
  it records. A fix goes into slipway, gets released there, and comes back with
  `make slipway-update V=vX.Y.Z`. Skid's own plumbing stays in the `Makefile`
  (the build switches `EXPERIMENTAL=1` / `NO_TUNING=1` / `STRICT=1`, running
  the apps, the generated icon and audio, screenshot capture); to extend a
  slipway target, add a prerequisite there, never redefine it.
- **Store screenshots** are captured, not staged by hand: `make shots
  PLATFORM=iphone|duo|ipad|mac` walks `Scripts/asc/shots.json`, where each shot
  carries its own launch arguments (and the folding phone's posture), and
  writes `shots/<platform>/<shot>-<platform>.png` at the store's sizes. Every
  shot starts from a fresh install on the simulator, so it wipes the app's
  data there. The Mac set leaves the real app's data alone: the shots app is
  built under its own bundle id and keeps its files in a throwaway folder;
  it needs Screen Recording and Accessibility permission for the terminal. A new shot is a new entry in that file — add a launch argument
  (`CouchLaunchArguments`) if the screen can't be reached by the existing ones.
- **PRs:** branch off `main`, one focused change; `Co-Authored-By: <model>
  <noreply@anthropic.com>` trailer; a user-facing PR writes its own CHANGELOG
  bullet; wait for Codecov before merging.

## Deliberately out of scope

See [ARCHITECTURE.md](ARCHITECTURE.md#deliberately-out-of-scope) — no ads, IAP,
accounts, server, global leaderboards, or third-party runtime dependencies, and
no performance upgrades ever.
