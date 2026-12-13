# Notes: how I like to work, and what I learned wiring it up

A running list. Add a line whenever a shortcut or habit sticks, or a gotcha bites.

## Ways of working

- Mac muscle memory everywhere: Cmd for app shortcuts, Option for words, Control for system stuff.
- Window tiling from the keyboard, Rectangle-style (Control + Option + arrows/letters).
- Launcher on Cmd+Space: Raycast.
- Dictation on Right Control, hold to talk (Willow Voice).
- Two keyboard layouts, English (US) and Spanish (Spain), switched with Control + Space.

## Gotchas (Windows)

- **Willow Voice won't take a lone modifier** (like Right Ctrl) as its hotkey: "a single-modifier
  shortcut would trigger every time you press that key". So Willow's Dictation Hotkey is **F13**
  (no keyboard has it) and the script turns Right Ctrl into F13. Right Ctrl is no longer a Ctrl.
  Cmd and Caps Lock send *Left* Ctrl, and Windows shortcuts the script fakes use *Right* Win,
  because Willow's Scribe mode listens for Left Win + Left Shift.
- **Willow rewrites its own settings file on start** (`%APPDATA%\willow-voice\electron-app-data.json`),
  so editing the file does nothing. Change hotkeys in Willow > Settings > Shortcuts > Change.
  To record F13 there, run `Send "{F13}"` from a throwaway AutoHotkey script while it waits for keys.
- **Raycast** can't be opened fast by the `raycast://` link (~500 ms). Its own hotkey
  (Ctrl+Shift+Space) opens it in ~15 ms, so Cmd+Space presses that. Raycast's
  "Replace Start Menu" option swallows Win-key shortcuts, so the script avoids the Win key
  where it can: layout switching asks the window directly, region screenshots open
  `ms-screenclip:`.
- **Don't run two key remappers** (e.g. PowerToys Keyboard Manager + AutoHotkey). They fight
  and modifiers get stuck. Everything lives in MacKeys.ahk.
- **AutoHotkey names are case-insensitive**: a parameter named `cmd` hid the function `Cmd()`
  and broke every keypress. Watch for that when editing.
- **Kill switch must be hard to hit by accident.** "Esc three times" fired when closing
  Raycast repeatedly; now it's "hold Esc 3 s".
- **Sleep stopped the script**, and a Startup-folder shortcut didn't always relaunch it. A
  scheduled task (at login + every minute, ignore if already running) keeps it alive.
- **Stuck modifiers (every click became a Ctrl-click)**: other apps that hook the keyboard
  (Willow, Raycast, games) can swallow a key-up, so Windows keeps Ctrl/Alt/Shift held while
  the script thinks it's released. The guard now asks Windows itself (GetAsyncKeyState)
  every 200 ms and releases any modifier nobody is physically holding. Caps Lock is forced
  off for good (`SetCapsLockState "AlwaysOff"`), since it only ever acts as Control.
- **Cmd stuck, the other way round**: the script itself can miss a key release. While an admin
  window (Task Manager, which Cmd+Option+Esc opens, admin terminals, installers), the lock
  screen or a UAC prompt has focus, Windows hides keys from it. Let go of Cmd there and the
  script thinks it's held forever, so the guard keeps Ctrl down too. Fix: a held key keeps
  auto-repeating, so if the keyboard has been silent for 3 s, the script treats every
  modifier as released ("missed release of ..." in the log) until it's really pressed again.
- **Raycast AI Chat** is a separate Raycast window; only the window titled exactly "Raycast" is
  the launcher. Closing Raycast with Esc while Cmd holds Ctrl sends Ctrl+Esc = Start menu, so
  Cmd+Space closes it with Raycast's own toggle hotkey.
- **Cmd+Q in games is a trap**: Cmd is the Alt key, so Cmd+Q is Alt+F4 and closed
  Fortnite mid-game. Cmd+Q now does nothing in apps from game library folders or any
  full-screen app (browsers excepted). Add a folder to `IsGame()` if a game slips through.
- Starting the script from inside another app (e.g. a terminal Claude runs) ties it to that
  app's lifetime. Start it through the task or Explorer.
