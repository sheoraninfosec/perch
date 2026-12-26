# Implementation Plan: Privacy Page

**Branch**: `privacy-page` | **Date**: 2026-12-25 | **Spec**: [spec.md](./spec.md)

Records the design already written in commit 20faf23.

## Summary

One monitor watches the Mac's own signals and publishes a small snapshot. A tile, a hover line
and a closed-notch mark draw it. Pure types and parsers are separate so they can be tested.

## Technical Context

**Language/Version**: Swift 5.9 toolchain or later

**Primary Dependencies**: SwiftUI, AppKit, CoreAudio, CoreMediaIO, SystemConfiguration

**Storage**: Three on/off settings in UserDefaults. No observations are stored.

**Testing**: Swift Testing (`swift test`)

**Target Platform**: macOS 14 or later

**Project Type**: Desktop app

**Performance Goals**: At or below 1% CPU at rest

**Constraints**: No Full Disk Access; private calls looked up at runtime

**Scale/Scope**: One user, one Mac

## Constitution Check

| Principle | Result |
|---|---|
| I. Never claim more than we know | Pass: `.unknown` is a separate case in every type, and is tested |
| II. Watch without collecting | Pass: memory only |
| III. Always one hover away | Pass in design: both glances, open activities and the sharing state carry the line |
| IV. Quiet and light | Open: events plus QuietWatch's existing timer; CPU not measured yet |
| V. The user decides | Pass: read-only checks |
| VI. Verified before called done | Open: not yet built or viewed on a Mac |

## Project Structure

### Documentation (this feature)

```text
specs/001-privacy-page/
├── spec.md
├── plan.md
├── tasks.md
└── checklists/requirements.md
```

Research is in the project's technique map; the types are in `PrivacyState.swift`. No external
interface, so there are no contracts.

### Source Code (repository root)

```text
Sources/Perch/Services/PrivacyState.swift     # pure types and parsers
Sources/Perch/Services/PrivacyMonitor.swift   # system signals and checks
Sources/Perch/Views/PrivacyViews.swift        # page, hover line, mark
Sources/Perch/IslandState.swift, Canvas.swift # placement, and the sharing exception
Tests/PerchTests/PrivacyTests.swift
```

**Structure Decision**: Follows Vitals: engine, monitor and views apart, added through the
existing tile and part registries.

## Complexity Tracking

No violations to justify.
