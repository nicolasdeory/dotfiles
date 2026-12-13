; ============================================================================
;  MacKeys: macOS-style keyboard + Rectangle window shortcuts for Windows
;  Keychron in WINDOWS mode. Bottom-left row is treated as:
;     [Ctrl] = Control     [Win] = Option     [Alt] = Command
;  Edit this file, then right-click the tray icon > Reload Script.
; ============================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
InstallKeybdHook()
SetWinDelay -1
SetKeyDelay -1
A_MenuMaskKey := "vkE8"
; Held keys auto-repeat ~30x/s and every repeat counts as a hotkey. The default
; limit (70 per 2 s) pops a "71 hotkeys have been received" dialog and freezes
; the keyboard, so the limit is set far above anything fingers can produce.
A_HotkeyInterval := 2000
A_MaxHotkeysPerInterval := 100000
A_IconTip := "MacKeys (Mac keys + Rectangle)"
; Per-monitor DPI awareness so window math is right on mixed-DPI monitors
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")

global cmdTabbing := false

; ---- Safety: log, kill switch, stuck-key guard -----------------------------
global LogFile := A_ScriptDir "\MacKeys.log"
Log(msg) {
    try FileAppend FormatTime(, "HH:mm:ss") "." A_MSec "  " msg "`n", LogFile
}
Log("=== started ===")

; Errors go to MacKeys.log instead of popping up windows
OnError(LogError)
LogError(e, mode) {
    Log("ERROR: " e.Message " | line " e.Line " | " e.What " | " e.Extra)
    return 1
}

; Always let go of every modifier when the script stops
OnExit(ReleaseAll)
ReleaseAll(reason, code) {
    Send "{Blind}{LCtrl up}{RCtrl up}{LAlt up}{RAlt up}{LWin up}{RWin up}{LShift up}{RShift up}{F13 up}"
    Log("=== exited (" reason ", code " code ") ===")
}

; KILL SWITCH: HOLD Esc for 3 seconds -> script exits, keyboard back to normal
; (Tapping Esc, even many times, does nothing special.)
~*Esc:: {
    if !KeyWait("Esc", "T3") {
        Log("kill switch")
        ExitApp
    }
}

; Caps Lock is Control here, so it can never turn on all-caps. This also turns
; Caps Lock off if it got switched on while the script wasn't running.
SetCapsLockState "AlwaysOff"

; STUCK-KEY GUARD, every 200 ms.
; Asks WINDOWS (not this script) which modifiers are down. Other apps that
; intercept keys (Willow Voice, Raycast, games) can swallow a key-up, leaving
; Windows thinking Ctrl/Alt/Shift/Win is still held -> every click becomes a
; Ctrl-click. If a modifier is down in Windows but nothing should be holding it
; for two checks in a row, release it.
global stuckSeen := Map()
SetTimer StuckGuard, 200
StuckGuard() {
    global cmdTabbing
    if cmdTabbing && !Cmd() {
        Log("stuck Cmd+Tab released")
        cmdTabbing := false
        Send "{Blind}{LAlt up}{LCtrl up}"
    }
    ; This script can MISS a key release: while an admin window (Task Manager,
    ; admin terminal, installer), the lock screen or a UAC prompt has focus,
    ; Windows hides keys from it. Then it believes Cmd is still held forever.
    ; But a key that is really held keeps auto-repeating, so if the keyboard
    ; has been silent for 3 s (8 s in the Cmd+Tab switcher), nothing is held.
    if A_TimeIdleKeyboard > (cmdTabbing ? 8000 : 3000) {
        for key in ["LAlt", "RAlt", "LWin", "RWin", "CapsLock", "LCtrl", "LShift", "RShift"] {
            if GetKeyState(key, "P") && !stale.Has(key) {
                stale[key] := true
                Log("missed release of " key ", treating it as up")
            }
        }
    }
    ; key name, virtual-key code, should it be down right now?
    CheckKey("LCtrl",  0xA2, Cmd() || Held("CapsLock") || Held("LCtrl"))
    CheckKey("RCtrl",  0xA3, false)
    CheckKey("F13",    0x7C, GetKeyState("RCtrl", "P"))   ; Willow dictation
    CheckKey("LAlt",   0xA4, Opt() || cmdTabbing)
    CheckKey("RAlt",   0xA5, false)
    CheckKey("LShift", 0xA0, Held("LShift"))
    CheckKey("RShift", 0xA1, Held("RShift"))
    CheckKey("LWin",   0x5B, false)
    CheckKey("RWin",   0x5C, false)
}

CheckKey(name, vk, expected) {
    down := DllCall("GetAsyncKeyState", "int", vk, "short") & 0x8000
    if !down || expected {
        stuckSeen[name] := 0
        return
    }
    stuckSeen[name] := (stuckSeen.Has(name) ? stuckSeen[name] : 0) + 1
    if stuckSeen[name] < 2
        return
    stuckSeen[name] := 0
    Log("stuck " name " released")
    if name ~= "Alt|Win"
        Send "{Blind}{vkE8}{" name " up}"   ; masked so no menu / Start opens
    else
        Send "{Blind}{" name " up}"
}

; ---- Physical modifier state (what your fingers are holding) --------------
; "stale" = keys whose release was missed (see StuckGuard). A key is fresh
; again the moment it's really pressed (Fresh() in its key-down handler).
global stale := Map()
Held(key) => GetKeyState(key, "P") && !stale.Has(key)
Fresh(keys*) {
    for k in keys
        if stale.Has(k)
            stale.Delete(k)
}
Cmd() => Held("LAlt") || Held("RAlt")
Opt() => Held("LWin") || Held("RWin")
Ctl() => Held("LCtrl") || Held("CapsLock")
Shf() => Held("LShift") || Held("RShift")
~*LCtrl::Fresh("LCtrl")
~*LShift::Fresh("LShift")
~*RShift::Fresh("RShift")
Mods(wantCmd, wantOpt, wantCtl) => (Cmd() ? 1 : 0) = wantCmd && (Opt() ? 1 : 0) = wantOpt && (Ctl() ? 1 : 0) = wantCtl

; ---- Base remaps -----------------------------------------------------------
; Cmd and Caps Lock both send LEFT Ctrl. The RIGHT Ctrl key is never sent or
; remapped by this script: it belongs to Willow Voice (hold it to dictate).

; Command (Alt key) -> Ctrl, so Cmd+C/V/X/Z/A/S/T/W/F/L/R/N... all just work
*LAlt::CmdDown()
*LAlt up::CmdUp()
*RAlt::CmdDown()
*RAlt up::CmdUp()

; Caps Lock -> Control
*CapsLock::Fresh("CapsLock"), Send("{Blind}{LCtrl DownR}")
*CapsLock up::Send "{Blind}{LCtrl up}"

; The real left Ctrl key is left alone and acts as Control too.

; Right Ctrl -> F13 = Willow Voice dictation (hold to talk). Willow refuses a
; lone modifier as a hotkey, so its Dictation Hotkey is set to F13 (a key no
; keyboard has) and Right Ctrl just holds F13. Right Ctrl is no longer a Ctrl.
; Holding a key makes Windows repeat the press; only the first one is sent, or
; Willow reads the repeats as a double-tap and locks dictation on.
global willowHeld := false
*RCtrl:: {
    global willowHeld
    if willowHeld
        return
    willowHeld := true
    Send "{Blind}{F13 down}"
}
*RCtrl up:: {
    global willowHeld
    willowHeld := false
    Send "{Blind}{F13 up}"
}

; Option (Win key) -> Alt, without the Start menu or menu-bar flashing
*LWin::Fresh("LWin", "RWin"), Send("{Blind}{LAlt DownR}")
*LWin up::Send "{Blind}{vkE8}{LAlt up}"
*RWin::Fresh("LWin", "RWin"), Send("{Blind}{LAlt DownR}")
*RWin up::Send "{Blind}{vkE8}{LAlt up}"

CmdDown() {
    Fresh("LAlt", "RAlt")
    if cmdTabbing   ; ignore key auto-repeat while the app switcher is open
        return
    Send "{Blind}{LCtrl DownR}"
}

CmdUp() {
    global cmdTabbing
    if cmdTabbing {
        cmdTabbing := false
        Send "{Blind}{LAlt up}"
    }
    Send "{Blind}{LCtrl up}"
}

; Cmd+Tab -> Alt+Tab that stays open while Cmd is held (Shift = reverse)
CmdTab() {
    global cmdTabbing := true
    Send "{Blind}{LCtrl up}{LAlt down}{Tab}"
}


; ============================================================================
;  RECTANGLE  (Ctrl + Option + key)
; ============================================================================
#HotIf Mods(0, 1, 1)
*Left::Snap("left")        ; repeat to cycle 1/2 -> 2/3 -> 1/3
*Right::Snap("right")
*Up::Snap(Shf() ? "maxh" : "top")   ; +Shift = maximize height
*Down::Snap("bottom")
*u::Snap("tl")
*i::Snap("tr")
*j::Snap("bl")
*k::Snap("br")
*d::Snap("third1")
*f::Snap("third2")
*g::Snap("third3")
*e::Snap("twothirds1")
*t::Snap("twothirds2")
*Enter::Snap("max")
*c::Snap("center")
*Backspace::Snap("restore")
*=::Snap("larger")
*-::Snap("smaller")

; Ctrl + Option + Cmd + Left/Right = previous / next display
#HotIf Mods(1, 1, 1)
*Left::MoveDisplay(-1)
*Right::MoveDisplay(1)

; ============================================================================
;  CONTROL (physical Ctrl): Spaces / Mission Control
; ============================================================================
#HotIf Mods(0, 0, 1) && !Shf()
*Left::WinSend("^{Left}")    ; previous desktop
*Right::WinSend("^{Right}")  ; next desktop
*Up::WinSend("{Tab}")        ; Mission Control -> Task View
*Space::SwitchLayout()       ; switch keyboard layout (English <-> Spanish)

; Cmd + Ctrl + Shift + 3/4/5: screenshot straight to the clipboard (as on Mac)
#HotIf Mods(1, 0, 1) && Shf()
*3::WinSend("{PrintScreen}")
*4::Run("ms-screenclip:")
*5::Run("ms-screenclip:")

; Ctrl + Cmd combos
#HotIf Mods(1, 0, 1)
*q::DllCall("LockWorkStation")   ; lock screen
*f::Send "{F11}"                 ; full screen
*Space::WinSend(".")               ; emoji picker

; ============================================================================
;  COMMAND + OPTION
; ============================================================================
#HotIf Mods(1, 1, 0)
*Esc::Send "^+{Esc}"       ; Force Quit -> Task Manager
*Left::Send "^{PgUp}"      ; previous tab
*Right::Send "^{PgDn}"     ; next tab
*i::Send "^+i"             ; dev tools
*j::Send "^+j"             ; JS console

; ============================================================================
;  COMMAND
; ============================================================================
; File Explorer acts like Finder
#HotIf Mods(1, 0, 0) && !cmdTabbing && WinActive("ahk_class CabinetWClass")
*Backspace::Send "{Delete}"   ; move to Recycle Bin
*Up::Send "!{Up}"             ; parent folder
*Down::Send "{Enter}"         ; open

#HotIf Mods(1, 0, 0) && !cmdTabbing && Shf()
*3::WinSend("{PrintScreen}") ; full screenshot -> Pictures\Screenshots
*4::Run("ms-screenclip:")            ; region screenshot
*5::Run("ms-screenclip:")
*[::Send "^{PgUp}"         ; previous tab
*]::Send "^{PgDn}"         ; next tab

#HotIf Mods(1, 0, 0) && !cmdTabbing
*Tab::CmdTab()
*Space::ToggleRaycast()    ; Spotlight -> Raycast
*q::QuitApp()              ; quit (does nothing in games)
*m::WinMinimize "A"
*h::WinMinimize "A"
*`::CycleAppWindows()      ; next window of the same app
*Left::Send Shf() ? "+{Home}" : "{Home}"
*Right::Send Shf() ? "+{End}" : "{End}"
*Up::Send Shf() ? "^+{Home}" : "^{Home}"
*Down::Send Shf() ? "^+{End}" : "^{End}"
*Backspace::Send "+{Home}{Backspace}"   ; delete to start of line

; ============================================================================
;  OPTION: word-wise editing
; ============================================================================
#HotIf Mods(0, 1, 0)
*Left::Send Shf() ? "^+{Left}" : "^{Left}"
*Right::Send Shf() ? "^+{Right}" : "^{Right}"
*Backspace::Send "^{Backspace}"
*Delete::Send "^{Delete}"

#HotIf

; ============================================================================
;  Window management
; ============================================================================
global snapState := Map()     ; hwnd -> {action, step, rect}
global restoreState := Map()  ; hwnd -> rect before first snap

Snap(action) {
    hwnd := WinExist("A")
    if !hwnd || IsShell(hwnd)
        return
    if WinGetMinMax(hwnd) != 0
        WinRestore hwnd
    wa := WorkArea(hwnd)
    cur := Frame(hwnd)
    aw := wa.r - wa.x, ah := wa.b - wa.y

    if action = "restore" {
        if restoreState.Has(hwnd) {
            SetFrame(hwnd, restoreState[hwnd])
            restoreState.Delete(hwnd)
        }
        if snapState.Has(hwnd)
            snapState.Delete(hwnd)
        return
    }

    prev := snapState.Has(hwnd) ? snapState[hwnd] : 0
    ours := prev && SameRect(prev.rect, cur)
    if !ours
        restoreState[hwnd] := cur
    step := (ours && prev.action = action) ? Mod(prev.step + 1, 3) : 0
    frac := [1/2, 2/3, 1/3][step + 1]

    switch action {
        case "left":       rc := {x: wa.x, y: wa.y, w: aw*frac, h: ah}
        case "right":      rc := {x: wa.r - aw*frac, y: wa.y, w: aw*frac, h: ah}
        case "top":        rc := {x: wa.x, y: wa.y, w: aw, h: ah*frac}
        case "bottom":     rc := {x: wa.x, y: wa.b - ah*frac, w: aw, h: ah*frac}
        case "tl":         rc := {x: wa.x, y: wa.y, w: aw/2, h: ah/2}
        case "tr":         rc := {x: wa.x + aw/2, y: wa.y, w: aw/2, h: ah/2}
        case "bl":         rc := {x: wa.x, y: wa.y + ah/2, w: aw/2, h: ah/2}
        case "br":         rc := {x: wa.x + aw/2, y: wa.y + ah/2, w: aw/2, h: ah/2}
        case "third1":     rc := {x: wa.x, y: wa.y, w: aw/3, h: ah}
        case "third2":     rc := {x: wa.x + aw/3, y: wa.y, w: aw/3, h: ah}
        case "third3":     rc := {x: wa.x + 2*aw/3, y: wa.y, w: aw/3, h: ah}
        case "twothirds1": rc := {x: wa.x, y: wa.y, w: 2*aw/3, h: ah}
        case "twothirds2": rc := {x: wa.x + aw/3, y: wa.y, w: 2*aw/3, h: ah}
        case "max":        rc := {x: wa.x, y: wa.y, w: aw, h: ah}
        case "maxh":       rc := {x: cur.x, y: wa.y, w: cur.w, h: ah}
        case "center":
            cw := Min(cur.w, aw), ch := Min(cur.h, ah)
            rc := {x: wa.x + (aw - cw)/2, y: wa.y + (ah - ch)/2, w: cw, h: ch}
        case "larger":
            rc := ClampRect({x: cur.x - 30, y: cur.y - 30, w: cur.w + 60, h: cur.h + 60}, wa)
        case "smaller":
            cw := Max(cur.w - 60, 300), ch := Max(cur.h - 60, 200)
            rc := {x: cur.x + (cur.w - cw)/2, y: cur.y + (cur.h - ch)/2, w: cw, h: ch}
        default:
            return
    }
    SetFrame(hwnd, RoundRect(rc))
    snapState[hwnd] := {action: action, step: step, rect: Frame(hwnd)}
}

MoveDisplay(dir) {
    hwnd := WinExist("A")
    if !hwnd || IsShell(hwnd)
        return
    n := MonitorGetCount()
    if n < 2
        return
    ; monitors sorted left -> right
    mons := []
    loop n {
        MonitorGetWorkArea A_Index, &l, &t, &r, &b
        mons.Push({x: l, y: t, r: r, b: b})
    }
    loop mons.Length - 1 {
        i := A_Index
        loop mons.Length - i {
            j := A_Index
            if mons[j].x > mons[j + 1].x {
                tmp := mons[j], mons[j] := mons[j + 1], mons[j + 1] := tmp
            }
        }
    }
    wasMax := WinGetMinMax(hwnd) = 1
    if wasMax
        WinRestore hwnd
    wa := WorkArea(hwnd)
    pos := 1
    for i, m in mons
        if m.x = wa.x && m.y = wa.y
            pos := i
    dst := mons[Mod(pos - 1 + dir + n, n) + 1]

    f := Frame(hwnd)
    sw := wa.r - wa.x, sh := wa.b - wa.y
    dw := dst.r - dst.x, dh := dst.b - dst.y
    rc := RoundRect({x: dst.x + (f.x - wa.x) * dw / sw, y: dst.y + (f.y - wa.y) * dh / sh
                   , w: f.w * dw / sw, h: f.h * dh / sh})
    SetFrame(hwnd, rc)
    SetFrame(hwnd, rc)   ; second pass in case the DPI change resized it
    if wasMax
        WinMaximize hwnd
    if snapState.Has(hwnd)
        snapState.Delete(hwnd)
}

; Windows shortcuts are sent with the RIGHT Win key: Willow Voice's command
; mode listens for Left Win + Left Shift, so these never trigger it.
WinSend(keys) {
    Send "{RWin down}" keys "{RWin up}"
}

; Cmd+Q -> Alt+F4, except in games, where one slip would close the game.
QuitApp() {
    if IsGame() {
        try Log("Cmd+Q ignored in game: " WinGetProcessName("A"))
        return
    }
    Send "!{F4}"
}

; A "game" is anything run from a game library folder, or any app other than
; a browser / File Explorer that fills the whole screen.
IsGame() {
    try path := WinGetProcessPath("A")
    catch
        return false
    if path ~= "i)\\(steamapps\\common|Epic Games|Riot Games|XboxGames|Battle\.net|EA Games|Ubisoft Game Launcher\\games|GOG Galaxy\\Games)\\"
        return true
    SplitPath path, &exe
    if exe ~= "i)^(chrome|msedge|firefox|brave|arc|opera|explorer)\.exe$"
        return false
    hwnd := WinExist("A")
    if IsShell(hwnd) || WinGetMinMax(hwnd) = 1   ; maximized apps aren't games
        return false
    WinGetPos &x, &y, &w, &h, hwnd
    hMon := DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr")
    mi := Buffer(40, 0)
    NumPut("uint", 40, mi)
    DllCall("GetMonitorInfo", "ptr", hMon, "ptr", mi)
    return x <= NumGet(mi, 4, "int") && y <= NumGet(mi, 8, "int")
        && x + w >= NumGet(mi, 12, "int") && y + h >= NumGet(mi, 16, "int")
}

; Fast path: press Raycast's own hotkey, Ctrl+Shift+Space (set that in
; Raycast Settings > General > Raycast Hotkey). Uses LEFT Ctrl, never Right
; Ctrl, so Willow Voice never sees it.
; Fallback: if Raycast doesn't appear within 150 ms, open the raycast:// link
; (slower, ~0.5 s). Pressing Cmd+Space again while it's open closes it.
ToggleRaycast() {
    ; Raycast's hotkey toggles it, so the same keys open and close it.
    ; (Closing with Esc doesn't work: Cmd is holding Ctrl, and Ctrl+Esc opens Start.)
    wasOpen := RaycastVisible()
    t0 := A_TickCount
    Send "{Blind}{LCtrl down}{RShift down}{Space}{RShift up}"
    if !Cmd()
        Send "{Blind}{LCtrl up}"
    if wasOpen
        return
    while A_TickCount - t0 < 300 {
        if RaycastVisible() {
            Log("raycast hotkey " (A_TickCount - t0) " ms")
            return
        }
        Sleep 5
    }
    Log("raycast hotkey failed, using raycast:// link")
    try Run "raycast://"
}

RaycastVisible() {
    for h in WinGetList("ahk_exe Raycast.exe") {
        WinGetPos , , &w, &h2, h
        ; The launcher is the window titled exactly "Raycast" (2x2 px when
        ; hidden). Others (AI Chat, Settings) can stay open and must not count.
        if w > 200 && h2 > 100 && WinGetTitle(h) == "Raycast"
            return true
    }
    return false
}

; Caps+Space: switch to the next keyboard layout (English <-> Spanish).
; Asks the focused window directly instead of pressing Win+Space, so it
; can't collide with Raycast, Willow or the Start menu.
SwitchLayout() {
    hwnd := WinExist("A")
    if !hwnd
        return
    try focus := ControlGetFocus(hwnd)
    target := (IsSet(focus) && focus) ? focus : hwnd
    PostMessage 0x50, 2, 0, , target   ; WM_INPUTLANGCHANGEREQUEST, next layout
}

; Test hook: lets a helper script trigger these without physical keys
OnMessage(0x8001, (wp, *) => (wp = 1 ? ToggleRaycast() : wp = 3 ? Log("IsGame(" WinGetProcessName("A") ") = " IsGame()) : SwitchLayout(), 0))

CycleAppWindows() {
    try exe := WinGetProcessName("A")
    catch
        return
    wins := []
    for hwnd in WinGetList("ahk_exe " exe) {
        if WinGetTitle(hwnd) = "" || IsShell(hwnd)
            continue
        if !(WinGetStyle(hwnd) & 0x10000000) || (WinGetExStyle(hwnd) & 0x80)
            continue
        wins.Push(hwnd)
    }
    if wins.Length > 1
        WinActivate wins[wins.Length]
}

; ---- helpers ---------------------------------------------------------------
IsShell(hwnd) {
    try cls := WinGetClass(hwnd)
    catch
        return true
    return cls ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$"
}

WorkArea(hwnd) {
    hMon := DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr")
    mi := Buffer(40, 0)
    NumPut("uint", 40, mi)
    DllCall("GetMonitorInfo", "ptr", hMon, "ptr", mi)
    return {x: NumGet(mi, 20, "int"), y: NumGet(mi, 24, "int")
          , r: NumGet(mi, 28, "int"), b: NumGet(mi, 32, "int")}
}

; Visible frame (excludes Windows 10/11 invisible resize borders)
Frame(hwnd) {
    rect := Buffer(16, 0)
    if DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 9, "ptr", rect, "uint", 16) = 0 {
        l := NumGet(rect, 0, "int"), t := NumGet(rect, 4, "int")
        return {x: l, y: t, w: NumGet(rect, 8, "int") - l, h: NumGet(rect, 12, "int") - t}
    }
    WinGetPos &x, &y, &w, &h, hwnd
    return {x: x, y: y, w: w, h: h}
}

SetFrame(hwnd, rc) {
    WinGetPos &wx, &wy, &ww, &wh, hwnd
    f := Frame(hwnd)
    bl := f.x - wx, bt := f.y - wy
    br := (wx + ww) - (f.x + f.w), bb := (wy + wh) - (f.y + f.h)
    WinMove rc.x - bl, rc.y - bt, rc.w + bl + br, rc.h + bt + bb, hwnd
}

RoundRect(rc) => {x: Round(rc.x), y: Round(rc.y), w: Round(rc.w), h: Round(rc.h)}

ClampRect(rc, wa) {
    x := Max(rc.x, wa.x), y := Max(rc.y, wa.y)
    return {x: x, y: y, w: Min(rc.x + rc.w, wa.r) - x, h: Min(rc.y + rc.h, wa.b) - y}
}

SameRect(a, b) => Abs(a.x - b.x) <= 2 && Abs(a.y - b.y) <= 2 && Abs(a.w - b.w) <= 2 && Abs(a.h - b.h) <= 2
