# Implementation Plan: Content Desk Page

**Branch**: `content-desk` | **Date**: 2026-12-26 | **Spec**: [spec.md](./spec.md)

## Summary

Pure parsing and wording in one file, reading in a second, the page in a third. It joins the
island through the existing tile and feature registries.

## Technical Context

Swift 5.9 or later, SwiftUI and AppKit, macOS 14 or later, no new packages. An .xlsx is a zip, so
`/usr/bin/unzip` prints its sheet and `XMLParser` reads it. Settings are five UserDefaults keys;
nothing read is stored.

`Info.plist` gains `NSAllowsLocalNetworking`, for plain http to this Mac only, and the reason shown
if macOS asks about the Documents folder.

## Constitution Check

| Principle | Result |
|---|---|
| Never claim more than we know | Pass: a late draft says "not marked posted"; each failure has its own words |
| Watch without collecting | Pass: memory only, ephemeral session |
| Quiet and light | Pass in design: reads on open. CPU not measured |
| The user decides | Pass: read-only; user chooses the files |
| Verified before called done | Open: needs a Mac |

The constitution itself is on the `privacy-page` branch.

## Structure

```text
Sources/Perch/Services/ContentDesk.swift        # log, ledger and radar parsing; ranking; wording
Sources/Perch/Services/ContentDeskStore.swift   # chosen files, reading, the local request
Sources/Perch/Views/ContentDeskPage.swift       # page and its Settings row
Tests/PerchTests/ContentDeskTests.swift
```
