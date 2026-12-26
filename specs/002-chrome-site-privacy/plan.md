# Implementation Plan: Chrome Site Privacy

**Branch**: `privacy-page` | **Date**: 2026-12-25 | **Spec**: [spec.md](./spec.md)

## Summary

A small Chrome extension counts trackers and cookies for the front tab and passes site name,
company names and counts to Perch, which adds them to the hover line and Privacy page.

## Technical Context

**Language/Version**: Swift 5.9 toolchain or later; plain JavaScript modules, no build step

**Primary Dependencies**: Chrome Manifest V3 (`webRequest`, `cookies`, `tabs`, `storage`, `nativeMessaging`, access to all sites)

**Storage**: Memory only. One connection file in Chrome's folder, written on request

**Testing**: Swift Testing; Node's built-in test runner

**Target Platform**: macOS 14 or later, current Chrome

**Project Type**: Desktop app with a browser extension

**Performance Goals**: Right site within 1 second; at most two messages a second

**Constraints**: No blocking, no network port, no cookie values or addresses passed on

**Scale/Scope**: One user, one Mac

## Constitution Check

| Principle | Before design | After design |
|---|---|---|
| I. Never claim more than we know | Pass | Pass: null, partial and link states are separate from zero |
| II. Watch without collecting | Pass | Pass: the contract has no field for values or addresses |
| III. Always one hover away | Pass | Pass: reuses the hover line |
| IV. Quiet and light | Pass | Pass: event-driven and rate-limited; to be measured |
| V. The user decides | Pass | Pass: connects only on request, removable |
| VI. Verified before called done | Pass | Pass: tests and quickstart checks are tasks |

The licence rule is met by research.md: the tracker list is for non-commercial use only.

## Project Structure

### Documentation (this feature)

```text
specs/002-chrome-site-privacy/
├── spec.md, plan.md, research.md, data-model.md, quickstart.md, tasks.md
├── contracts/native-messages.md
└── checklists/requirements.md
```

### Source Code (repository root)

```text
Extensions/Chrome/
├── manifest.json, background.js   # Chrome events
├── lib/                           # domains, trackers, report: pure and tested
├── data/                          # tracker list, public suffixes, licences
└── tests/
Sources/Perch/Services/SiteReport.swift    # pure types and message checks
Sources/Perch/Services/ChromeLink.swift    # socket and link state
Sources/Perch/Services/ChromeRelay.swift   # relay mode, started by Chrome
Sources/Perch/Services/ChromeSetup.swift   # connection file
Tests/PerchTests/SiteReportTests.swift
```

**Structure Decision**: The extension sits beside the app and is copied into it by `build.sh`.
Perch's own program doubles as the relay, so nothing extra is built or signed.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| A second language (JavaScript) | Chrome extensions require it | None exists |
| Access to all sites | Cookies and requests are only visible for sites the extension may read | Per-site access would leave most sites unchecked |
