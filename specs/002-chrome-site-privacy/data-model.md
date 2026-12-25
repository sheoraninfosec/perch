# Data Model: Chrome Site Privacy

All of this lives in memory. The extension uses `chrome.storage.session`, which Chrome keeps in
memory, so a restarted service worker can carry on.

## SiteReport

| Field | Type | Rules |
|---|---|---|
| site | text or null | Registrable domain only, up to 253 characters. Never a path or full address. Null when the page can't be read |
| trackers | list of TrackerCount | Up to 50, highest count first |
| otherHosts | whole number | 0 or more; outside addresses not on the list |
| ownCookies | whole number or null | Null means couldn't check |
| otherCookies | whole number or null | Null means couldn't check |
| partial | yes/no | Yes when watching began after the page loaded |

## TrackerCount

| Field | Type | Rules |
|---|---|---|
| company | text | 1 to 80 characters, shown as plain text |
| requests | whole number | 1 or more |

## LinkState

`notSetUp` → `waiting` (file written, nothing heard) → `connected` → `waiting` (Chrome quit or
extension removed) → `notSetUp` (user disconnects).

A report is dropped as soon as the link leaves `connected`, so an old site is never shown as current.
