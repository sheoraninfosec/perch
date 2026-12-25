# Tasks: Privacy Page

**Input**: Design documents from `/specs/001-privacy-page/`

Ticked means the code is written. Anything that needs a Mac is a separate, open task.

## Phase 1: Setup

- [x] T001 Register the privacy tile, line and mark in Sources/Perch/Layout.swift and Sources/Perch/Plugins/Parts.swift

## Phase 2: Foundational

- [x] T002 Add signal, finding and parser types in Sources/Perch/Services/PrivacyState.swift
- [x] T003 Add the monitor in Sources/Perch/Services/PrivacyMonitor.swift
- [x] T004 [P] Write parser, snapshot and layout tests in Tests/PerchTests/PrivacyTests.swift
- [ ] T005 Build on a Mac and pass `swift test`, fixing Sources/Perch as needed

## Phase 3: User Story 1 - See what's in use by hovering (P1) 🎯 MVP

- [x] T006 [US1] Add the hover line in Sources/Perch/Views/PrivacyViews.swift and both glances in Sources/Perch/Preferences.swift
- [x] T007 [US1] Show the line under open activities in Sources/Perch/Views/NotchRootView.swift
- [ ] T008 [US1] Check on screen with a microphone, a camera and a browser call, idle and with music playing; record results in specs/001-privacy-page/verification.md

## Phase 4: User Story 2 - Notice without hovering (P2)

- [x] T009 [US2] Place the mark live in Sources/Perch/Canvas.swift and Sources/Perch/IslandState.swift
- [x] T010 [US2] Keep only the mark while the screen is shared in Sources/Perch/IslandState.swift and Sources/Perch/NotchController.swift
- [ ] T011 [US2] Show the mark while a Live Activity fills the closed notch, in Sources/Perch/Views/NotchRootView.swift (gap found while writing the spec)
- [ ] T012 [US2] Check on screen during a screen recording; record results in specs/001-privacy-page/verification.md

## Phase 5: User Story 3 - Check the Mac's protections (P3)

- [x] T013 [US3] Add the page in Sources/Perch/Views/PrivacyViews.swift
- [ ] T014 [US3] Compare every line with System Settings; record results in specs/001-privacy-page/verification.md

## Phase 6: Polish

- [x] T015 [P] Add settings, search index, docs/ARCHITECTURE.md and CHANGELOG.md entries
- [x] T016 [P] Turn off automatic update checks by default in Sources/Perch/Services/UpdateService.swift
- [ ] T017 Measure CPU at rest before and after; record results in specs/001-privacy-page/verification.md
- [ ] T018 Run /speckit-converge until it reports nothing left

## Dependencies & Execution Order

T005 blocks every on-screen check. T008, T012 and T014 are independent of each other. T018 is last.
