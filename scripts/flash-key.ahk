#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

/*
====================================================================
 FLASH KEY (AHK v2) — Quick Reference
====================================================================
 Shortcut (Global — works in any app, dialog, or Explorer):
   Ctrl + Alt + F  -> Open multi-line Flash Thought capture popup
                      (Ctrl + Enter to save, Esc to cancel)

 Manage:
   Reload after editing : Double-click this file (replaces running instance)
   Stop script / AHK    : Run in PS/CMD -> taskkill /im AutoHotkey* /f
====================================================================
*/

global flashGui := ""
global flashGuiHwnd := 0
global flashEdit := ""

^!f:: OpenFlashPopup()

#HotIf flashGuiHwnd && WinActive("ahk_id " flashGuiHwnd)
^Enter:: SaveFlashThought()
^NumpadEnter:: SaveFlashThought()
^a:: SendMessage(0x00B1, 0, -1, flashEdit)
#HotIf

OpenFlashPopup() {
    global flashGui, flashGuiHwnd, flashEdit
    if (flashGui && WinExist("ahk_id " flashGuiHwnd)) {
        WinActivate("ahk_id " flashGuiHwnd)
        flashEdit.Focus()
        return
    }

    flashGui := Gui("+AlwaysOnTop +ToolWindow", "Flash Thought")
    flashGui.MarginX := 14
    flashGui.MarginY := 12
    flashGui.SetFont("s10", "Segoe UI")

    flashEdit := flashGui.AddEdit("w440 r5 WantReturn")
    flashGui.SetFont("s8 c666666", "Segoe UI")
    flashGui.AddText("xm y+10 w260", "Ctrl+Enter: Save   |   Esc: Cancel")
    flashGui.SetFont("s9 cDefault", "Segoe UI")
    btnSave := flashGui.AddButton("x+12 yp-4 w80", "Save")
    btnCancel := flashGui.AddButton("x+8 yp w80", "Cancel")

    btnSave.OnEvent("Click", (*) => SaveFlashThought())
    btnCancel.OnEvent("Click", (*) => CloseFlashPopup())
    flashGui.OnEvent("Escape", (*) => CloseFlashPopup())
    flashGui.OnEvent("Close", (*) => CloseFlashPopup())

    flashGui.Show()
    flashGuiHwnd := flashGui.Hwnd
    flashEdit.Focus()
}

CloseFlashPopup() {
    global flashGui, flashGuiHwnd, flashEdit
    if (flashGui) {
        try flashGui.Destroy()
    }
    flashGui := ""
    flashGuiHwnd := 0
    flashEdit := ""
}

SaveFlashThought() {
    global flashEdit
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
        CloseFlashPopup()
        ToolTip("Nothing to save")
        SetTimer(HideFlashTip, -1200)
        return
    }

    ts := FormatTime(, "dd-MM-yyyy HH:mm")
    entry := "[" ts "] " Trim(lines[startIdx], " `t") "`n"
    idx := startIdx + 1
    while (idx <= endIdx) {
        entry .= "  " RTrim(lines[idx], " `t") "`n"
        idx++
    }

    dir := Trim(EnvGet("FLASH_DIR"))
    if (dir == "")
        dir := A_MyDocuments "\FlashThoughts"
    flashFile := dir "\flash.txt"

    try {
        DirCreate(dir)
        if FileExist(flashFile) {
            sz := FileGetSize(flashFile)
            if (sz > 0) {
                f := FileOpen(flashFile, "r")
                f.Seek(-1, 2)
                lastByte := f.ReadUChar()
                f.Close()
                if (lastByte != 10)
                    entry := "`n" entry
            }
        }
        FileAppend(entry, flashFile, "UTF-8-RAW")
        CloseFlashPopup()
        ToolTip("Saved [" ts "]")
        SetTimer(HideFlashTip, -1200)
    } catch as err {
        MsgBox("Could not save flash thought:`n" err.Message, "Flash Thought", "Iconx")
    }
}

HideFlashTip() => ToolTip()
