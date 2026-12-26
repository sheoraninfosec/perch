# Perch Privacy Constitution

Governs the privacy features added in this fork. It builds on `docs/RULES.md`, which still
applies in full to every change.

## Core Principles

### I. Never Claim More Than We Know

Every reading MUST be one of: in use, not in use, or can't check. A failed, missing or
unrecognised answer MUST show as "can't check" and MUST NOT look safe. Where macOS or Chrome
doesn't say who is responsible, the interface MUST say so. Rationale: a privacy display that is
wrong in the reassuring direction is worse than none.

### II. Watch Without Collecting

What Perch observes MUST stay on this Mac, in memory only. Cookie values, page addresses and
page contents MUST NOT be stored, logged or passed between components. Only names, counts and
on/off states may be shown. Rationale: the monitor must not become the thing to worry about.

### III. Always One Hover Away

Resting the pointer on the notch MUST show current microphone, camera and screen use in every
island state where hovering works, including while the screen is shared. Rationale: this is the
goal of the project.

### IV. Quiet and Light

Perch MUST stay at or below 1% CPU at rest. Events MUST be preferred to polling; every timer
MUST have a tolerance. The closed notch MUST change only when something is in use or a
protection goes off.

### V. The User Decides

Nothing that changes another app, a system setting or the installed copy of Perch may happen
without the user starting it. Perch reports; it MUST NOT block, disable or delete on its own.
Undocumented system calls MUST be looked up at runtime with a fallback, and recorded in
`docs/ARCHITECTURE.md` section 10.

### VI. Verified Before Called Done

Pure logic MUST have unit tests, including the unrecognised-answer case. A feature is done only
when it is built, tested and looked at on a real Mac. Anything not checked MUST be written down.

## Constraints

- Swift, SwiftUI and AppKit; macOS 14 or later; no third-party Swift packages without a written
  reason in the plan.
- Chrome is the first supported browser. The app is for the owner's own Mac, not distribution.
- Perch is proprietary to Nishant Boora and used with permission. Third-party data or code MUST
  have its licence recorded before it is added; copyleft code MUST NOT be copied in.
- State MUST be readable without colour and by VoiceOver.

## Development Workflow

- Each feature follows specify, plan, tasks, implement, converge, under `specs/NNN-name/`.
- A task is ticked only when its result exists; checks that need a Mac stay open until run there.
- Work happens on a branch. `main` always builds.

## Governance

This document wins over plans and tasks; where it and `docs/RULES.md` differ, the stricter rule
applies. Amendments are commits to this file that state the reason. Versions follow semantic
versioning: major for removing or redefining a principle, minor for adding one, patch for
wording. Every plan MUST include a check against these principles, and exceptions MUST be
justified in its Complexity Tracking table.

**Version**: 1.0.0 | **Ratified**: 2026-12-25 | **Last Amended**: 2026-12-25
