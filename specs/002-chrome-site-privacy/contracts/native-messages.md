# Contract: messages between the extension and Perch

JSON over Chrome native messaging: a 32-bit length in native byte order, then UTF-8 text. Perch
refuses messages over 64 KB, unknown types, unknown versions and any value outside
[data-model.md](../data-model.md), and closes the connection.

## Extension to Perch

```json
{"v": 1, "type": "report", "report": {"site": "example.com",
  "trackers": [{"company": "Example Ads", "requests": 4}],
  "otherHosts": 3, "ownCookies": 6, "otherCookies": 2, "partial": false}}
```

`{"v": 1, "type": "none"}`: no ordinary page is in front.

Sent when the front tab or its counts change, at most twice a second.

## Perch to extension

`{"v": 1, "type": "hello"}`: connected; send the current report. Nothing else is ever sent, so
Perch can't make the extension act.

## Who may connect

- Chrome: the connection file lists this extension's ID only.
- Relay: starts only when Chrome passes that same ID.
- Socket: in a folder only this user can open, and Perch checks the caller is the same user.
