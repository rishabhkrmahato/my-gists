; SPDX-License-Identifier: MIT
; Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

/*
====================================================================
 FLASH KEY (AHK v2) — Quick Reference
====================================================================
 Shortcut (Global — works in any app, dialog, or Explorer):
   Ctrl + Alt + F  -> Open dark multi-line Flash Thought popup
                      (Ctrl+Enter: Save · Ctrl+Shift+Enter: Next · Ctrl+O: Open · Esc: Cancel)

 Manage:
   Reload after editing : Double-click this file (replaces running instance)
   Stop script / AHK    : Run in PS/CMD -> taskkill /im AutoHotkey* /f
====================================================================
*/

global flashGui := ""
global flashGuiHwnd := 0
global flashPrevHwnd := 0
global flashEdit := ""
global flashCtxEdit := ""

^!f:: OpenFlashPopup()

#HotIf flashGuiHwnd && WinActive("ahk_id " flashGuiHwnd)
^Enter:: SaveFlashThought(false)
^NumpadEnter:: SaveFlashThought(false)
^+Enter:: SaveFlashThought(true)
^+NumpadEnter:: SaveFlashThought(true)
^a:: SendMessage(0x00B1, 0, -1, flashEdit)
^o:: OpenFlashFile()
^Backspace:: DeletePrevWord(flashEdit)
#HotIf

GetFlashDir() {
    dir := Trim(EnvGet("FLASH_DIR"))
    return (dir != "") ? dir : (A_MyDocuments "\FlashThoughts")
}

GetFlashFilePath() => GetFlashDir() "\flash.txt"

FindExeOnPath(fileName) {
    buf := Buffer(2048, 0)
    len := DllCall("Kernel32\SearchPathW", "ptr", 0, "wstr", fileName, "ptr", 0, "uint", 1024, "ptr", buf, "ptr*", 0, "uint")
    if (len > 0 && len < 1024)
        return StrGet(buf, len, "UTF-16")
    return ""
}

ApplyDarkControlTheme(ctrl) {
    try DllCall("uxtheme\SetWindowTheme", "ptr", ctrl.Hwnd, "wstr", "DarkMode_Explorer", "ptr", 0)
}

HasDirtyVsCodeFlashTab() {
    dot1 := Chr(0x25CF) ; ●
    dot2 := Chr(0x2022) ; •
    try {
        for hwnd in WinGetList("ahk_exe Code.exe") {
            title := ""
            try title := WinGetTitle("ahk_id " hwnd)
            if (title != "" && RegExMatch(title, "i)flash\.txt") && (InStr(title, dot1) || InStr(title, dot2)))
                return true
        }
    }
    return false
}

GetRecentFlashPreview() {
    flashFile := GetFlashFilePath()
    if !FileExist(flashFile)
        return "(no recent thoughts yet)"

    try content := FileRead(flashFile, "UTF-8")
    catch
        return "(could not read flash.txt)"

    content := LTrim(content, Chr(0xFEFF))
    content := StrReplace(StrReplace(content, "`r`n", "`n"), "`r", "`n")
    if (Trim(content, " `t`n") == "")
        return "(no recent thoughts yet)"

    entries := []
    cur := []
    for line in StrSplit(content, "`n") {
        if RegExMatch(line, "^=== .+ ===$") {
            if (cur.Length > 0) {
                entries.Push(cur)
                cur := []
            }
        } else if (Trim(line, " `t") == "") {
            if (cur.Length > 0) {
                entries.Push(cur)
                cur := []
            }
        } else if RegExMatch(line, "^\[\d{2}-\d{2}-\d{4} \d{2}:\d{2}\]") {
            if (cur.Length > 0)
                entries.Push(cur)
            cur := [line]
        } else if RegExMatch(line, "^(  \S|\t|  +[^\s])") {
            cur.Push(line)
        } else {
            if (cur.Length > 0)
                entries.Push(cur)
            cur := [line]
        }
    }
    if (cur.Length > 0)
        entries.Push(cur)

    if (entries.Length == 0)
        return "(no recent thoughts yet)"

    ellip := Chr(0x2026)
    allLines := []
    startIdx := Max(1, entries.Length - 2)
    idx := startIdx
    while (idx <= entries.Length) {
        for ln in entries[idx] {
            trimmed := RTrim(ln, " `t")
            if (StrLen(trimmed) > 62)
                trimmed := SubStr(trimmed, 1, 61) ellip
            allLines.Push(trimmed)
        }
        idx++
    }

    maxLines := 5
    truncated := false
    if (allLines.Length > maxLines) {
        truncated := true
        sliceStart := allLines.Length - maxLines + 1
        kept := []
        k := sliceStart
        while (k <= allLines.Length) {
            kept.Push(allLines[k])
            k++
        }
        allLines := kept
    }

    out := ""
    for i, ln in allLines {
        if (i == 1 && truncated)
            out .= ellip " " ln
        else
            out .= ln
        if (i < allLines.Length)
            out .= "`n"
    }
    return out
}

OpenFlashPopup() {
    global flashGui, flashGuiHwnd, flashPrevHwnd, flashEdit, flashCtxEdit
    if (flashGui && flashGuiHwnd && WinExist("ahk_id " flashGuiHwnd)) {
        WinActivate("ahk_id " flashGuiHwnd)
        if flashEdit
            flashEdit.Focus()
        return
    }

    flashPrevHwnd := WinExist("A")

    flashGui := Gui("+AlwaysOnTop +ToolWindow", "Flash Thought")
    flashGui.BackColor := "070708"
    flashGui.MarginX := 14
    flashGui.MarginY := 12
    try {
        if DllCall("dwmapi\DwmSetWindowAttribute", "ptr", flashGui.Hwnd, "int", 20, "int*", 1, "int", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "ptr", flashGui.Hwnd, "int", 19, "int*", 1, "int", 4)
    }

    flashGui.SetFont("s9 c9A9A9A", "Consolas")
    flashCtxEdit := flashGui.AddEdit("xm w480 r5 ReadOnly -Wrap -Tabstop Background0F0F12 c9A9A9A", GetRecentFlashPreview())
    ApplyDarkControlTheme(flashCtxEdit)

    if HasDirtyVsCodeFlashTab() {
        flashGui.SetFont("s8.5 Bold cD5A848", "Segoe UI")
        flashGui.AddText("xm y+8 w480", "! Unsaved flash.txt open in VS Code — save there first to avoid overwrite")
    }

    flashGui.SetFont("s10 cFFFFFF", "Segoe UI")
    flashEdit := flashGui.AddEdit("xm y+8 w480 r5 WantReturn Background121216 cFFFFFF")
    ApplyDarkControlTheme(flashEdit)

    flashGui.SetFont("s8 c9A9A9A", "Segoe UI")
    flashGui.AddText("xm y+10 w480", "Ctrl+Enter: Save · Ctrl+Shift+Enter: Next · Ctrl+O: Open · Esc: Cancel")

    flashGui.SetFont("s9 cFFFFFF", "Segoe UI")
    btnOpen := flashGui.AddButton("xm+256 y+8 w68", "Open")
    btnSave := flashGui.AddButton("x+6 yp w72", "Save")
    btnCancel := flashGui.AddButton("x+6 yp w72", "Cancel")
    ApplyDarkControlTheme(btnOpen)
    ApplyDarkControlTheme(btnSave)
    ApplyDarkControlTheme(btnCancel)

    btnOpen.OnEvent("Click", (*) => OpenFlashFile())
    btnSave.OnEvent("Click", (*) => SaveFlashThought(false))
    btnCancel.OnEvent("Click", (*) => CloseFlashPopup())
    flashGui.OnEvent("Escape", (*) => CloseFlashPopup())
    flashGui.OnEvent("Close", (*) => CloseFlashPopup())

    flashGui.Show()
    flashGuiHwnd := flashGui.Hwnd
    try SendMessage(0x00B1, 0, 0, flashCtxEdit)
    flashEdit.Focus()
}

CloseFlashPopup() {
    global flashGui, flashGuiHwnd, flashPrevHwnd, flashEdit, flashCtxEdit
    prev := flashPrevHwnd
    if (flashGui) {
        try flashGui.Destroy()
    }
    flashGui := ""
    flashGuiHwnd := 0
    flashPrevHwnd := 0
    flashEdit := ""
    flashCtxEdit := ""
    if (prev && WinExist("ahk_id " prev)) {
        try WinActivate("ahk_id " prev)
    }
}

OpenFlashFile() {
    dir := GetFlashDir()
    flashFile := GetFlashFilePath()
    try {
        DirCreate(dir)
        if !FileExist(flashFile)
            FileAppend("", flashFile, "UTF-8-RAW")
    } catch as err {
        MsgBox("Could not prepare flash.txt:`n" err.Message, "Flash Thought", "Iconx")
        return
    }
    CloseFlashPopup()

    candidates := [
        EnvGet("LOCALAPPDATA") "\Programs\Microsoft VS Code\Code.exe",
        EnvGet("ProgramFiles") "\Microsoft VS Code\Code.exe",
        EnvGet("ProgramFiles(x86)") "\Microsoft VS Code\Code.exe"
    ]
    for exe in candidates {
        if (exe != "" && FileExist(exe)) {
            try {
                Run('"' exe '" "' flashFile '"')
                return
            }
        }
    }
    codeShim := FindExeOnPath("code.cmd")
    if (codeShim != "") {
        try {
            Run('"' codeShim '" "' flashFile '"', , "Hide")
            return
        }
    }
    npp := FindExeOnPath("notepad++.exe")
    if (npp == "" && FileExist("C:\Program Files\Notepad++\notepad++.exe"))
        npp := "C:\Program Files\Notepad++\notepad++.exe"
    if (npp != "") {
        try {
            Run('"' npp '" "' flashFile '"')
            return
        }
    }
    try Run('notepad.exe "' flashFile '"')
    catch as err
        MsgBox("Could not open flash.txt:`n" err.Message, "Flash Thought", "Iconx")
}

DeletePrevWord(editCtrl) {
    global flashGui
    if (!editCtrl || !flashGui || flashGui.FocusedCtrl != editCtrl)
        return

    ; Align word boundaries with Win32 CRLF indices used by EM_GETSEL/EM_SETSEL
    text := StrReplace(StrReplace(editCtrl.Value, "`r`n", "`n"), "`r", "`n")
    text := StrReplace(text, "`n", "`r`n")

    startBuf := Buffer(4, 0)
    endBuf := Buffer(4, 0)
    SendMessage(0x00B0, startBuf.Ptr, endBuf.Ptr, editCtrl.Hwnd) ; EM_GETSEL
    selStart := NumGet(startBuf, 0, "uint")
    selEnd := NumGet(endBuf, 0, "uint")

    if (selEnd > selStart) {
        SendMessage(0x00C2, 1, StrPtr(""), editCtrl.Hwnd) ; EM_REPLACESEL
        return
    }
    if (selStart <= 0)
        return

    p := selStart
    skippedSpace := false
    while (p > 0) {
        ch := SubStr(text, p, 1)
        if (ch == " " || ch == "`t") {
            p--
            skippedSpace := true
        } else {
            break
        }
    }

    if (p > 0) {
        ch := SubStr(text, p, 1)
        if (ch == "`n" && p > 1 && SubStr(text, p - 1, 1) == "`r") {
            if (!skippedSpace)
                p -= 2
        } else if RegExMatch(ch, "[A-Za-z0-9_]") {
            while (p > 0 && RegExMatch(SubStr(text, p, 1), "[A-Za-z0-9_]"))
                p--
        } else {
            while (p > 0) {
                c := SubStr(text, p, 1)
                if (c == " " || c == "`t" || c == "`r" || c == "`n" || RegExMatch(c, "[A-Za-z0-9_]"))
                    break
                p--
            }
        }
    }

    if (p < selStart) {
        SendMessage(0x00B1, p, selStart, editCtrl.Hwnd) ; EM_SETSEL
        SendMessage(0x00C2, 1, StrPtr(""), editCtrl.Hwnd) ; EM_REPLACESEL
    }
}

SaveFlashThought(keepOpen := false) {
    global flashEdit, flashCtxEdit
    if (!flashEdit)
        return

    raw := StrReplace(StrReplace(flashEdit.Value, "`r`n", "`n"), "`r", "`n")
    lines := StrSplit(raw, "`n")

    startIdx := 1
    while (startIdx <= lines.Length && Trim(lines[startIdx], " `t") == "")
        startIdx++

    endIdx := lines.Length
    while (endIdx >= startIdx && Trim(lines[endIdx], " `t") == "")
        endIdx--

    if (startIdx > endIdx) {
        if (!keepOpen)
            CloseFlashPopup()
        ToolTip("Nothing to save")
        SetTimer(HideFlashTip, -1200)
        if (keepOpen && flashEdit)
            flashEdit.Focus()
        return
    }

    ts := FormatTime(, "dd-MM-yyyy HH:mm")
    entry := "[" ts "] " Trim(lines[startIdx], " `t") "`n"
    idx := startIdx + 1
    while (idx <= endIdx) {
        entry .= "  " RTrim(lines[idx], " `t") "`n"
        idx++
    }

    dir := GetFlashDir()
    flashFile := GetFlashFilePath()
    dirty := HasDirtyVsCodeFlashTab()
    saved := false
    lastErr := ""

    loop 3 {
        try {
            DirCreate(dir)
            payload := entry
            if FileExist(flashFile) {
                sz := FileGetSize(flashFile)
                if (sz > 0) {
                    f := FileOpen(flashFile, "r")
                    try {
                        f.Seek(-1, 2)
                        lastByte := f.ReadUChar()
                    } finally {
                        f.Close()
                    }
                    if (lastByte != 10)
                        payload := "`n" entry
                }
            }
            FileAppend(payload, flashFile, "UTF-8-RAW")
            saved := true
            break
        } catch as err {
            lastErr := err
            if (A_Index < 3)
                Sleep(50)
        }
    }

    if (saved) {
        if (keepOpen) {
            flashEdit.Value := ""
            if (flashCtxEdit) {
                flashCtxEdit.Value := GetRecentFlashPreview()
                try SendMessage(0x00B1, 0, 0, flashCtxEdit)
            }
            flashEdit.Focus()
            if (dirty) {
                ToolTip("Saved [" ts "] — next (unsaved flash.txt in VS Code!)")
                SetTimer(HideFlashTip, -2200)
            } else {
                ToolTip("Saved [" ts "] — next")
                SetTimer(HideFlashTip, -1200)
            }
        } else {
            CloseFlashPopup()
            if (dirty) {
                ToolTip("Saved [" ts "] — unsaved flash.txt in VS Code!")
                SetTimer(HideFlashTip, -2200)
            } else {
                ToolTip("Saved [" ts "]")
                SetTimer(HideFlashTip, -1200)
            }
        }
    } else {
        MsgBox("Could not save flash thought:`n" lastErr.Message, "Flash Thought", "Iconx")
    }
}

HideFlashTip() => ToolTip()
