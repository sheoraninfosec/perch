# Feature Specification: Privacy Page

**Feature Branch**: `privacy-page`

**Created**: 2026-12-25

**Status**: Implemented, not yet built or checked on a Mac

**Input**: User description: "At all times the user should be able to hover on the notch and see exactly which privacy features are currently being used by the Mac, such as mic, camera, cookies, trackers and other things."

Written after the first code, to bring it under Spec Kit. Cookies and trackers are feature 002.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See what's in use by hovering (Priority: P1)

Resting the pointer on the notch shows whether the microphone, camera or screen is being used,
and by which app when the Mac says.

**Why this priority**: It is the goal of the project.

**Independent Test**: Start a recording in Voice Memos, hover, and read the app's name.

**Acceptance Scenarios**:

1. **Given** an app is using the microphone, **When** the user hovers, **Then** the line names that app.
2. **Given** the camera is on, **When** the user hovers, **Then** the line shows the camera in use, without guessing the app.
3. **Given** nothing is in use, **When** the user hovers, **Then** the line says so.
4. **Given** music or a timer is on the island, **When** the user hovers, **Then** the line is still shown.

---

### User Story 2 - Notice without hovering (Priority: P2)

The closed notch shows an icon while something is in use, and while the screen is shared.

**Why this priority**: People need to know when they aren't looking.

**Independent Test**: Open Photo Booth, see the camera icon appear, quit it, see it go.

**Acceptance Scenarios**:

1. **Given** the notch is closed, **When** the camera or microphone starts, **Then** its icon appears within 2 seconds.
2. **Given** the screen is being shared, **When** the rest of the island steps aside, **Then** only the privacy mark stays.
3. **Given** a protection was on, **When** it goes off, **Then** a warning shield shows until the page is viewed or it is back on.

---

### User Story 3 - Check the Mac's protections (Priority: P3)

A Privacy page lists disk encryption, firewall, app checks, VPN, DNS and other protections.

**Why this priority**: It turns the guide's advice into something checkable at a glance.

**Independent Test**: Compare each line with System Settings.

**Acceptance Scenarios**:

1. **Given** the page is open, **When** a protection is on, off or unreadable, **Then** each shows with a different symbol and word.
2. **Given** a VPN connects or drops, **When** the network settles, **Then** the page updates without being reopened.

### Edge Cases

- Several apps use the microphone: the line names the first and counts the rest.
- Perch's own visualizer reads system sound: it is not reported as microphone use.
- Another app that records system sound may be listed under Microphone. Known limit.
- The Mac goes offline: this is not reported as the VPN dropping.
- A system tool changes its wording: that line shows "Can't check".

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST show microphone, camera and screen use on hover.
- **FR-002**: The system MUST name the app using the microphone, and MUST say when an app can't be named.
- **FR-003**: The system MUST show "can't check" for any reading it could not make.
- **FR-004**: The closed notch MUST mark active use, and MUST keep doing so during screen sharing unless turned off.
- **FR-005**: The system MUST list the state of at least FileVault, firewall, Gatekeeper, system integrity and VPN.
- **FR-006**: The system MUST mark a watched protection that goes from on to off.
- **FR-007**: The page, the mark and the mark during sharing MUST each have a setting.
- **FR-008**: Nothing observed may be written to disk or sent anywhere.
- **FR-009**: Updates from the original app MUST NOT be offered unless the user turns them on.

### Key Entities

- **Signal**: microphone, camera or screen; its state and any app names.
- **Protection**: a named check with a result of good, attention, information or can't check.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The user can tell what is in use within 2 seconds of hovering.
- **SC-002**: A start or stop shows within 2 seconds for microphone and camera, and 5 seconds for the screen.
- **SC-003**: Every protection line matches System Settings or says "Can't check".
- **SC-004**: Perch stays at or below 1% CPU at rest.

## Assumptions

- The app runs only on the owner's Mac, with macOS 14 or later.
- macOS offers no supported way to name the camera's or screen recorder's app, or to see live location use.
