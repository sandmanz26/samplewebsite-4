# ClipFast for iPhone

The iOS companion to the macOS clipboard manager. Native Swift + SwiftUI with a
share extension, so everything is editable in Xcode.

```
open iphone/ClipFast.xcodeproj
```

Pick the **ClipFast** scheme and press ⌘R. Requires iOS 17 or later and Xcode 15
or later. It builds and runs with no set-up; see *App Group* below for the one
capability worth turning on.

## What it does

### 1. Clipboard management

History and a snippet library, both stored as JSON in a shared container and
both searchable. History entries can be pinned (pinned entries survive Clear and
the size limit), swiped to delete, or swiped the other way to become a snippet.

**iOS is not macOS here, and it matters:** the system never gives a background
app access to the pasteboard, and reading `UIPasteboard` directly raises the
"… wants to paste from …" banner every time. So ClipFast does not poll. Text
gets in three ways instead:

- the **Paste** button on the History tab — SwiftUI's `PasteButton`, which grants
  access on tap without any prompt;
- the **share extension** (below);
- the **Shortcuts** intents (below).

When the app comes to the front it checks `UIPasteboard.hasStrings` — which is
not a read and raises no banner — and offers a one-tap Paste banner if something
is waiting. That check can be turned off in Settings.

### 2. Share extension — the iOS equivalent of the right-click menu

iOS has no third-party contextual menu, but the share sheet is the system-wide
action surface and it is reachable from the text-selection menu in every app.
`ClipFastShare` registers there: **select text ▸ Share ▸ ClipFast**, then choose
whether it lands in History or becomes a titled, tagged snippet.

The extension activates on selected text, links and web pages
(`NSExtensionActivationRule` in `ClipFastShare/Info.plist`). It runs in its own
process, so it appends to the file on disk rather than writing a stale snapshot
(`ClipboardStore.appendFromExtension`).

### 3. Snippet management

Snippets have a title, content and comma-separated tags, with a tag filter strip
across the top of the list, full-text search, and a use counter that drives the
Shortcuts suggestions. Create one with **+**, edit by swiping, or promote a
history entry with a left swipe.

### 4. Shortcuts, Siri and keyboard

Three App Intents in `ClipFast/Intents/`:

| Intent | What it does |
| --- | --- |
| Copy Snippet | Puts a chosen snippet on the clipboard and returns it |
| Save to ClipFast | Saves given text as a snippet |
| Save Clipboard to ClipFast | Files whatever is on the clipboard |

`SnippetEntity` exposes the library to the Shortcuts parameter picker, so
"Copy Snippet ▸ Email signature" is selectable in the Shortcuts app. Because they
are App Intents they can be driven by the **Action Button**, **Back Tap**, a Home
Screen icon, a widget, or a Siri phrase — that is the closest thing iOS has to a
global hotkey.

`ClipFastShortcuts` registers Copy Snippet and Save Clipboard as ready-made
shortcuts, so they appear with no set-up.

With a hardware keyboard: ⌘N for a new snippet, ⌘↩ to save the open one.

## App Group

The app and the extension share `group.com.clipfast.shared`. That capability
needs a provisioning profile that carries it, so:

1. Select the **ClipFast** target ▸ Signing & Capabilities, set your team.
2. Add **App Groups** and tick (or add) `group.com.clipfast.shared`.
3. Do the same for the **ClipFastShare** target.

Until you do, `AppGroup.swift` falls back to the app's own container: the app
works fully on its own, and the extension's saves simply stay separate. The
Settings tab shows which state you are in.

## Layout

```
iphone/
  ClipFast.xcodeproj/           the project Xcode opens (two targets)
  ClipFast/
    ClipFastApp.swift           @main
    Models/ClipItem.swift       ClipItem and Snippet          (shared target)
    Store/AppGroup.swift        shared container, with fallback (shared target)
    Store/Persistence.swift     JSON load/save                (shared target)
    Store/ClipboardStore.swift  history + snippets            (shared target)
    Store/Preferences.swift     settings in group defaults    (shared target)
    Intents/                    App Intents + the Shortcuts provider
    UI/                         tabs, rows, snippet editor, settings
    Info.plist, ClipFast.entitlements
  ClipFastShare/
    ShareViewController.swift   the share sheet form
    Info.plist                  NSExtension + activation rule
    ClipFastShare.entitlements
  Tools/generate_xcodeproj.py   regenerates the project from the folder layout
```

The five files marked *shared target* are compiled into both the app and the
extension; `SHARED_SOURCES` in the generator script is what decides that.

## Signing

Both targets use automatic signing with no team set, so the project opens and
builds out of the box. Set your team under Signing & Capabilities before running
on a device.
