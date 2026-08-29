# ClipFast for macOS

A menu-bar clipboard manager for fast copy/paste. Native Swift + SwiftUI, so
everything is editable in Xcode.

```
open macos/ClipFast.xcodeproj
```

Then pick the **ClipFast** scheme and press ⌘R. Requires macOS 14 or later and
Xcode 15 or later.

## What it does

### 1. Clipboard management

`ClipboardMonitor` polls `NSPasteboard.general` every 0.4 s (AppKit has no
change notification) and files whatever appears — text, links, images, file
paths — into `ClipboardStore`. Entries carry the app they came from and a
timestamp, and re-copying something that is already in the list floats it back
to the top instead of duplicating it.

- History size is capped (50 – 1000 entries, configurable). Pinned entries are
  never trimmed.
- Payloads flagged `org.nspasteboard.ConcealedType` — what password managers
  set — are skipped, and you can add further bundle identifiers to an ignore
  list in Settings ▸ Integration.
- Everything is stored as readable JSON in
  `~/Library/Application Support/ClipFast/`.

### 2. Right-click (contextual menu)

macOS exposes third-party actions in the right-click menu through **Services**.
`Info.plist` declares three, handled by `ServicesProvider`:

| Service | What it does |
| --- | --- |
| Add to ClipFast | Files the selected text into the history |
| Save as ClipFast Snippet | Adds the selection to the snippet library |
| Paste Latest from ClipFast | Replaces the selection with the newest entry |

Select text in any app, right-click, and open the **Services** submenu. If the
items do not show up, enable them in System Settings ▸ Keyboard ▸ Keyboard
Shortcuts ▸ Services ▸ Text — there is a button for that in
Settings ▸ Integration.

### 3. Add to management (snippets)

Snippets are the entries you keep on purpose: a title, the content, and
comma-separated tags. Add one from the right-click Service, from `⌘D` inside
the quick-paste panel, from the row context menu, or from the toolbar of the
manager window. The manager window (menu bar ▸ *Clipboard Manager…*) has a
sidebar for History / Pinned / Snippets / individual tags, a list, and an
editor pane.

### 4. Shortcuts

Global hotkeys are registered with Carbon's `RegisterEventHotKey`, which is
still the only public API that fires while another app is frontmost without
needing Accessibility permission. All three are rebindable in
Settings ▸ Shortcuts.

| Default | Action |
| --- | --- |
| ⌘⇧V | Open the quick-paste panel on History |
| ⌘⌥⇧S | Open it on Snippets |
| ⌘⌥⇧C | Copy the current selection and save it as a snippet |

Inside the panel:

| Key | Action |
| --- | --- |
| type | Filter the list |
| ↑ ↓ | Move the highlight |
| ↩ | Paste the highlighted entry |
| ⌘1 – ⌘9 | Paste that row straight away |
| ⇥ | Switch between History and Snippets |
| ⌘P | Pin / unpin |
| ⌘D | Save the entry as a snippet |
| ⌘⌫ | Delete the entry |
| ⎋ | Close |

## Permissions

Picking an entry always puts it on the clipboard. To also press ⌘V for you,
ClipFast posts a synthetic key event, which macOS gates behind **Accessibility**
permission (System Settings ▸ Privacy & Security ▸ Accessibility). Settings ▸
Integration shows the current state and can raise the system prompt. Without it
the app still works — you just paste yourself.

The App Sandbox is deliberately off (`ClipFast.entitlements`): continuous
pasteboard reads and synthetic events are not possible inside it. The app can
ship with Developer ID, but not through the Mac App Store.

## Layout

```
macos/
  ClipFast.xcodeproj/          the project Xcode opens
  ClipFast/
    ClipFastApp.swift          @main, MenuBarExtra + Window + Settings scenes
    AppDelegate.swift          starts the monitor, hotkeys, Services provider
    Models/ClipItem.swift      ClipItem and Snippet
    Store/                     ClipboardStore, ClipboardMonitor, PasteEngine,
                               Persistence, Preferences
    Hotkeys/                   KeyCombo, HotkeyManager (Carbon), ShortcutRecorder
    ServicesKit/               the NSServices handlers behind the right-click menu
    UI/                        menu bar popover, quick-paste panel, manager, settings
    Info.plist                 LSUIElement + the NSServices declarations
    ClipFast.entitlements
  Tools/generate_xcodeproj.py  regenerates the project from the folder layout
```

Adding files from inside Xcode works normally. `Tools/generate_xcodeproj.py`
is only needed if you want to re-derive the whole project file after moving
things around on disk.

## Signing

The target uses automatic signing with no team set, so it builds and runs
locally out of the box. Set your team under Signing & Capabilities before
distributing.
