# Tasks: Chrome Site Privacy

**Input**: Design documents from `/specs/002-chrome-site-privacy/`

**Prerequisites**: Feature 001 through T005 (builds on a Mac)

**Tests**: Included, as the constitution requires them for pure logic.

## Phase 1: Setup

- [ ] T001 Create Extensions/Chrome/manifest.json with a fixed key and the permissions in plan.md
- [ ] T002 [P] Add the tracker list and Public Suffix List with their licences in Extensions/Chrome/data/
- [ ] T003 [P] Copy Extensions/Chrome into the app bundle in build.sh

## Phase 2: Foundational

- [ ] T004 [P] Write failing tests for message checks, sizes and bad input in Tests/PerchTests/SiteReportTests.swift
- [ ] T005 Add the types and checks in Sources/Perch/Services/SiteReport.swift, enforcing data-model.md SiteReport.site, SiteReport.trackers, SiteReport.otherHosts, SiteReport.ownCookies, SiteReport.otherCookies, TrackerCount.company and TrackerCount.requests
- [ ] T006 Add relay mode in Sources/Perch/Services/ChromeRelay.swift, entered in Sources/Perch/main.swift before the app starts
- [ ] T007 Add the socket and data-model.md LinkState in Sources/Perch/Services/ChromeLink.swift

## Phase 3: User Story 1 - See this site's trackers and cookies (P1) 🎯 MVP

**Independent Test**: quickstart.md steps 4 to 6, with the connection file written by hand

- [ ] T008 [P] [US1] Write failing tests for domains, matching and counting in Extensions/Chrome/tests/
- [ ] T009 [P] [US1] Add registrable domains in Extensions/Chrome/lib/domains.js
- [ ] T010 [P] [US1] Add tracker matching in Extensions/Chrome/lib/trackers.js
- [ ] T011 [US1] Build the report, including data-model.md SiteReport.partial, in Extensions/Chrome/lib/report.js
- [ ] T012 [US1] Connect Chrome's events and the native port in Extensions/Chrome/background.js
- [ ] T013 [US1] Show the site while Chrome is in front in PrivacyLine, Sources/Perch/Views/PrivacyViews.swift

## Phase 4: User Story 2 - See who is tracking (P2)

**Independent Test**: The page names a known tracker's company on a site that uses it

- [ ] T014 [US2] Add a This Site section to PrivacyTile in Sources/Perch/Views/PrivacyViews.swift, with its size
- [ ] T015 [US2] Cover its layout in Tests/PerchTests/PrivacyTests.swift

## Phase 5: User Story 3 - Connect Chrome (P3)

**Independent Test**: quickstart.md steps 2, 3 and 9

- [ ] T016 [US3] Write and remove the connection file in Sources/Perch/Services/ChromeSetup.swift
- [ ] T017 [US3] Add Connect and Disconnect with the steps in Sources/Perch/Views/SettingsView.swift, and rebuild the search index

## Phase 6: Polish

- [ ] T018 [P] Update docs/ARCHITECTURE.md and CHANGELOG.md
- [ ] T019 Run quickstart.md on a Mac and record results in specs/002-chrome-site-privacy/verification.md
- [ ] T020 Run /speckit-converge until it reports nothing left

## Dependencies & Execution Order

- Setup, then Foundational, then US1. US2 needs US1's report. US3 needs only Foundational.
- T006 and T007 follow T005. T011 follows T009 and T010; T012 follows T011.

## Parallel Example: User Story 1

T009 and T010 are separate files and can be done together once T008 is written.

## Implementation Strategy

Finish US1 and check it with the connection file written by hand. Add names (US2), then setup (US3).
