# Feature Specification: Chrome Site Privacy

**Feature Branch**: `privacy-page`

**Created**: 2026-12-25

**Status**: Draft

**Input**: User description: "Hover on the notch and see the cookies and trackers being used, starting with Chrome, the browser I use most."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See this site's trackers and cookies (Priority: P1)

While Chrome is in front, hovering shows the current site, how many trackers it has contacted
and how many cookies are in use.

**Why this priority**: It completes the original goal.

**Independent Test**: Open a news site, hover, and compare with Chrome's own developer tools.

**Acceptance Scenarios**:

1. **Given** a site has contacted known trackers, **When** the user hovers, **Then** the site name and both counts show.
2. **Given** the user switches tab or follows a link to another site, **When** they hover, **Then** the counts belong to the new site.
3. **Given** another app is in front, **When** the user hovers, **Then** no site line is shown.

---

### User Story 2 - See who is tracking (Priority: P2)

The Privacy page lists the companies behind the trackers and splits cookies into the site's own
and other companies'.

**Why this priority**: A count says little without names.

**Independent Test**: Open the page on a site with a known tracker and find its company in the list.

**Acceptance Scenarios**:

1. **Given** trackers from three companies, **When** the page is open, **Then** each company is named once with its count.
2. **Given** a contacted address isn't on the tracker list, **When** the page is open, **Then** it counts as "other outside address", not as a tracker.

---

### User Story 3 - Connect Chrome (Priority: P3)

Settings has a Connect Chrome button with short steps, and shows whether the link is working.

**Why this priority**: Needed once. Until then the setup can be done by hand.

**Independent Test**: Follow the steps on a Chrome profile without the extension until it says connected.

**Acceptance Scenarios**:

1. **Given** Chrome isn't connected, **When** the user hovers, **Then** cookies and trackers show as not connected, never as zero.
2. **Given** Chrome is connected, **When** the user chooses Disconnect, **Then** the link's files are removed.

### Edge Cases

- Incognito windows: nothing is reported unless the user allows the extension there in Chrome.
- Chrome's own pages and the Web Store: shown as "can't check this page".
- The extension starts after a page has loaded: counts say they are partial until a reload.
- Perch quits or restarts: the link comes back without the user doing anything.
- Several Chrome windows or profiles: the front window counts; each profile needs the extension.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST show the front tab's site, tracker count and cookie count on hover.
- **FR-002**: The system MUST reset the counts when the tab moves to another site.
- **FR-003**: The system MUST name tracker companies from a list kept on the Mac.
- **FR-004**: The system MUST separate the site's own cookies from other companies' cookies.
- **FR-005**: The system MUST tell "not connected", "can't check" and "none" apart.
- **FR-006**: Cookie values, full addresses and page contents MUST NOT leave Chrome or be stored.
- **FR-007**: The system MUST NOT block or change any page, request or cookie.
- **FR-008**: The link to Chrome MUST be set up only when the user asks, and be removable.
- **FR-009**: Only this extension, running as this user, may report to Perch.

### Key Entities

- **Site report**: the site's name, tracker companies with counts, cookie counts, whether it is complete.
- **Tracker entry**: an address pattern and the company it belongs to.
- **Link state**: not set up, waiting, connected.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The right site shows within 1 second of switching tabs.
- **SC-002**: On 10 popular sites, cookie counts match Chrome's developer tools to within 2.
- **SC-003**: No cookie value or full address is found in anything passed to Perch during a test session.
- **SC-004**: Setup takes under 3 minutes.
- **SC-005**: Page loads are not noticeably slower, and Perch stays at or below 1% CPU at rest.

## Assumptions

- Show only; blocking is a separate decision for later.
- One Mac and one user, with the extension installed by hand rather than from the Web Store.
- Safari, Firefox and traffic from other apps are out of scope.
- Feature 001 is built and working first.
