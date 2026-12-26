# Feature Specification: Content Desk Page

**Feature Branch**: `content-desk`

**Created**: 2026-12-26

**Status**: Written, not yet built or seen on a Mac

**Input**: "A 'Content desk' page showing today's two post slots, whether each is drafted or posted, and the top story from your AI News Radar." User: "yes add the content desk."

## User Scenarios & Testing

### User Story 1 - See where today's posts stand (Priority: P1)

Opening the page shows the morning and evening posts, each with its hook, time and status from the user's own post log.

**Why this priority**: It answers "do I still owe a post today?" without opening a spreadsheet.

**Independent Test**: Choose a log with rows for today and compare the page with it.

**Acceptance Scenarios**:

1. **Given** a Draft row for this morning, **When** the page opens before 9:00, **Then** it shows the hook, "Drafted" and how long is left.
2. **Given** a Draft row whose time has passed, **When** the page opens, **Then** it says "not marked posted", never "Posted".
3. **Given** no row for a slot, **Then** it says "No draft".
4. **Given** a skipped story and its replacement in one slot, **Then** the replacement shows.

### User Story 2 - Pick the next story (Priority: P2)

The page offers an AI security story from the last day, best first, with Open and Next Story.

**Why this priority**: Finding the story is the slow part of a post, but the page is useful without it.

**Independent Test**: With News Radar running, compare the offered story with its search page.

**Acceptance Scenarios**:

1. **Given** stories already in the log or ledger, **Then** they aren't offered again.
2. **Given** the radar isn't running, **Then** the page says so and offers the command that starts it.

### User Story 3 - Set it up (Priority: P3)

The user chooses the log and the radar's folder, and sets the two times, in Settings › Features or from the page.

**Independent Test**: On a fresh install, reach a working page using only what it offers.

### Edge Cases

- The log is moved, isn't a workbook, or lacks its columns: say which, and offer Choose.
- The log was saved by Excel or Numbers, which store text differently: still read.
- Another program answers on the radar's port: say it can't be read.
- The screen is being shared: drafts are hidden, as other personal widgets are.

## Requirements

- **FR-001**: The page MUST show a status only as the log records it. Perch can't see LinkedIn.
- **FR-002**: Perch MUST NOT write to the log, the ledger or the radar.
- **FR-003**: It MUST read only when the page opens; no timer and no background work.
- **FR-004**: It MUST contact only 127.0.0.1. Story links open only when pressed, and only http(s).
- **FR-005**: No file location may be assumed in the code; the user chooses.
- **FR-006**: Switching the feature off MUST remove the page.
- **FR-007**: Stories planned today in the ledger but missing from the log MUST be mentioned.

## Success Criteria

- **SC-001**: Today's state is readable within a second of opening the page.
- **SC-002**: CPU at rest is unchanged.

## Assumptions

- Two posts a day, 9:00 and 21:00 by default, in the Mac's time zone.
- The log is the first sheet, with Date, Slot (AM or PM) and Status columns.
- News Radar runs on its default port, 8787. Perch doesn't start it.
- "Best" is a fixed points rule, not a judgement: exploited, then severity, then attacks on AI, less age.
