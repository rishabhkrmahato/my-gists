; SPDX-License-Identifier: MIT
; Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

/*
====================================================================
 RND KEY (AHK v2) — Quick Reference
====================================================================
 Shortcut (Global — works in any app, dialog, or Explorer):
   Ctrl + Alt + R  -> Copy short timestamped random filename
                      (format: yyMMdd_xxxx, e.g. 261207_a4f9)

 Manage:
   Reload after editing : Double-click this file (replaces running instance)
   Stop script / AHK    : Run in PS/CMD -> taskkill /im AutoHotkey* /f
                          (or Task Manager -> end AutoHotkey64.exe)

 Full Uninstall:
   1. Stop it    : taskkill /im AutoHotkey* /f
   2. Auto-start : Remove from your startup launcher / shell:startup
   3. Script     : Delete this rnd-key.ahk file
====================================================================
*/

; Global: Ctrl + Alt + R -> Generate short Windows-safe filename & copy
^!r:: {
    name := FormatTime(, "yyMMdd") "_" Format("{:04x}", Random(0, 0xFFFF))
    copied := false
    loop 3 {
        try {
            A_Clipboard := name
            copied := true
            break
        } catch {
            if (A_Index < 3)
                Sleep(30)
        }
    }
    ToolTip(copied ? ("Copied: " name) : "Clipboard busy — try again")
    SetTimer(HideTip, -1200)
}

HideTip() => ToolTip()
