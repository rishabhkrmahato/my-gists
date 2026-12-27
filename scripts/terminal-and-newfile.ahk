; SPDX-License-Identifier: MIT
; Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

/*
====================================================================
 EXPLORER SHORTCUTS (AHK v2) — Quick Reference
====================================================================
 Shortcuts (active ONLY inside File Explorer & Desktop):
   Ctrl + Alt + T  -> Open Windows Terminal in current folder
   Ctrl + Alt + N  -> New 0-byte blank file (supports dotfiles & sub/paths)

 Global Shortcuts:
   Win + ~         -> Cold-start Windows Terminal Quake Mode (when closed)

 Manage:
   Reload after editing : Double-click this file (replaces running instance)
   Stop right now       : Run in PS/CMD -> taskkill /im AutoHotkey* /f
                          (or Task Manager -> end AutoHotkey64.exe)

 Full Uninstall:
   1. Stop it      : taskkill /im AutoHotkey* /f
   2. Auto-start   : Remove from your startup launcher / shell:startup
   3. Script       : Delete this terminal-and-newfile.ahk file
   4. Engine (opt) : winget uninstall AutoHotkey.AutoHotkey
====================================================================
*/

; Active ONLY inside File Explorer or Desktop
#HotIf WinActive("ahk_class CabinetWClass") || WinActive("ahk_class Progman") || WinActive("ahk_class WorkerW")

; Ctrl + Alt + T -> Open Windows Terminal in current folder & focus it
^!t:: {
    dir := GetActiveExplorerPath()
    before := Map()
    for hwnd in WinGetList("ahk_exe WindowsTerminal.exe")
        before[hwnd] := true

    try {
        if (dir != "" && DirExist(dir)) {
            safeDir := StrReplace(dir, ";", "\;")
            if (SubStr(safeDir, -1) == "\")
                safeDir .= "\"
            Run('wt.exe -d "' safeDir '"')
        } else {
            Run('wt.exe')
        }
    } catch {
        ToolTip("Windows Terminal not found.")
        SetTimer(() => ToolTip(), -1500)
        return
    }

    ; Wait up to ~500ms for a new WT window (or ~2.4s on cold start)
    maxWait := before.Count ? 8 : 40
    target := 0
    loop maxWait {
        Sleep(60)
        for hwnd in WinGetList("ahk_exe WindowsTerminal.exe") {
            if (!before.Has(hwnd)) {
                target := hwnd
                break 2
            }
        }
    }
    if (!target)
        target := WinExist("ahk_exe WindowsTerminal.exe")
    if (target) {
        try {
            if (WinGetMinMax(target) == -1)
                WinRestore(target)
            WinActivate(target)
        }
    }
}

; Ctrl + Alt + N -> Create a 0-byte blank file with any name & extension
^!n:: {
    dir := GetActiveExplorerPath()
    if (dir == "" || !DirExist(dir)) {
        ToolTip("Can't create a file in this virtual folder.")
        SetTimer(() => ToolTip(), -1500)
        return
    }

    ib := InputBox("Filename with any extension (e.g. .env, notes.md, src/app.js):", "New Blank File", "w380")
    if (ib.Result != "OK")
        return

    name := LTrim(StrReplace(Trim(ib.Value), "/", "\"), "\")
    if (name == "")
        return

    invalid := (name ~= '[*?:<>|"]')
    if (!invalid) {
        for seg in StrSplit(name, "\") {
            if (seg == "" || seg == "." || seg == ".." || seg ~= '[\s.]$' || seg ~= 'i)^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') {
                invalid := true
                break
            }
        }
    }
    if (invalid) {
        MsgBox("Invalid filename:`n" name, "New Blank File", "Icon!")
        return
    }

    fullPath := RTrim(dir, "\") "\" name

    if FileExist(fullPath) {
        MsgBox("Path already exists:`n" fullPath, "New Blank File", "Icon!")
        return
    }

    try {
        SplitPath(fullPath, , &parentDir)
        if (parentDir != "" && !DirExist(parentDir "\"))
            DirCreate(parentDir)
        FileOpen(fullPath, "w").Close()
    } catch as err {
        MsgBox("Could not create file:`n" err.Message, "Error", "Iconx")
    }
}

#HotIf

; Global Quake Mode cold-start guard (when WT is closed, launch _quake & focus it; when running, WT handles Win+~ natively)
#HotIf !ProcessExist("WindowsTerminal.exe")
#sc029:: {
    try Run("wt.exe -w _quake")
    catch {
        ToolTip("Windows Terminal not found.")
        SetTimer(() => ToolTip(), -1500)
        return
    }
    if (hwnd := WinWait("ahk_class CASCADIA_HOSTING_WINDOW_CLASS ahk_exe WindowsTerminal.exe", , 4)) {
        loop 4 {
            try {
                if (WinGetMinMax(hwnd) == -1)
                    WinRestore(hwnd)
                WinActivate(hwnd)
            }
            if WinWaitActive(hwnd, , 0.15)
                break
            Sleep(60)
        }
    }
}
#HotIf

; Reads the active tab's exact path on Windows 11 File Explorer (or Desktop)
GetActiveExplorerPath() {
    hwnd := WinExist("A")
    if (!hwnd)
        return ""
    try winClass := WinGetClass(hwnd)
    catch
        return ""

    if (winClass ~= "Progman|WorkerW")
        return A_Desktop

    if !(winClass ~= "(Cabinet|Explore)WClass")
        return ""

    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", hwnd)

    try windows := ComObject("Shell.Application").Windows
    catch
        return ""

    for window in windows {
        try {
            if (window.HWND != hwnd)
                continue
        } catch {
            continue
        }
        if (activeTab) {
            static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
            try {
                shellBrowser := ComObjQuery(window, IID_IShellBrowser, IID_IShellBrowser)
                ComCall(3, shellBrowser, "ptr*", &thisTab := 0)
            } catch {
                continue
            }
            if (thisTab != activeTab)
                continue
        }
        try return window.Document.Folder.Self.Path
    }
    return ""
}
