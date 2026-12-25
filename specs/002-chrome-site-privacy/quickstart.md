# Quickstart: checking Chrome Site Privacy

**Needs**: a Mac with feature 001 built, Chrome, Node for the extension's tests.

1. `swift test` and `node --test Extensions/Chrome/tests/`: all pass.
2. Before connecting, hover with Chrome in front. Expect "Chrome not connected", not zero.
3. Settings › Alerts › Privacy › Connect Chrome, and follow the steps. Expect "Connected".
4. Open a news site and hover. Expect its name and counts within 1 second; compare the cookie count with Chrome's developer tools.
5. Switch tabs, then to another app. Expect the new site, then no site line.
6. Open `chrome://settings`. Expect "Can't check this page".
7. Quit and reopen Perch, then Chrome. Expect the link to return each time.
8. In a Debug build, capture the messages for a session. Expect no cookie value, path or full address.
9. Disconnect. Expect the connection file to be gone.
