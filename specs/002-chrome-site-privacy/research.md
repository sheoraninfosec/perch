# Research: Chrome Site Privacy

## How Chrome tells Perch

- **Decision**: A Manifest V3 extension talks to Perch through Chrome's native messaging. Chrome starts Perch's own program in a small relay mode, which passes messages to the running Perch over a local socket only this user can open.
- **Rationale**: Chrome [checks which extension may connect](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), and no network port is opened. Chrome starts its own copy of the program, so a relay is needed to reach the Perch already running.
- **Alternatives considered**: A localhost server (any web page or app could try it); a separate helper program (one more thing to build and sign).

## Counting trackers

- **Decision**: Watch requests with `webRequest`, without blocking. Count outside addresses for the front tab and match them against a tracker list in the extension.
- **Rationale**: [Watching without blocking still works in Manifest V3](https://developer.chrome.com/docs/extensions/reference/api/webRequest). Requests answered from Chrome's memory cache are not reported, so counts can be low after a quick reload.
- **Alternatives considered**: A Mac network filter (needs a paid developer account and can't tell tabs apart; stage 3).

## Counting cookies

- **Decision**: Count the cookies Chrome holds that apply to the site, and those held for the outside addresses it contacted, including ones partitioned to this site. Recount when a cookie changes.
- **Rationale**: [Cookie change events](https://developer.chrome.com/docs/extensions/reference/api/cookies) don't say which tab caused them, so they trigger a recount instead of being added up. Chrome gives the extension the values too; they are dropped at once and only counts are kept.
- **Alternatives considered**: Reading Set-Cookie headers (slower, and misses cookies set by scripts).

## Telling "own" from "other"

- **Decision**: Compare registrable domains using the Public Suffix List, bundled as data.
- **Rationale**: Comparing the last two labels is wrong for addresses such as `example.co.in`.
- **Alternatives considered**: A hand-made list of suffixes (goes stale, gets it wrong quietly).

## Which tracker list

- **Decision**: [DuckDuckGo's tracker blocklist](https://github.com/duckduckgo/tracker-blocklists), a fixed copy in the extension with its licence beside it.
- **Rationale**: It names the company behind each address. Its licence is CC BY-NC-SA 4.0, which suits one person's own Mac. **It would not allow a paid Perch to ship it.**
- **Alternatives considered**: [Disconnect's list](https://blog.disconnect.me/were-licensing-our-tracker-protection-list-under-creative-commons/), under the same licence.

## Installing the extension

- **Decision**: Load it by hand from the app's own copy, with a fixed key so its ID never changes.
- **Rationale**: The connection file must name the exact ID; wildcards aren't allowed.
- **Alternatives considered**: The Chrome Web Store (review and publishing, for an app used on one Mac).
