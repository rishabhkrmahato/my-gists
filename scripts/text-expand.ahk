; SPDX-License-Identifier: MIT
; Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
#Requires AutoHotkey v2.0
#SingleInstance Force

/*
====================================================================
 TEXT EXPANDER (AHK v2) — Quick Reference
====================================================================
 Usage:
   Type any ;;trigger followed by Space, Tab, or Enter (;;? is instant).
   All generic snippets live below; personal/PII snippets load from
   text-expand.private.ahk (gitignored, optional #Include *i).

 Controls:
   LCtrl + LAlt + E  -> Toggle expander ON / PAUSED (never uses Suspend)
   ;;?               -> Open self-syncing dark Cheat Sheet
   Tray icon         -> Toggle, Cheat Sheet, Edit Common/Private, Reload, Exit

 Elevated (Admin) windows:
   Standard AHK cannot intercept keystrokes inside elevated windows.
   For Admin apps, launch via AutoHotkey64_UIA.exe (optional UI Access).

 Uninstall:
   1. Remove "text-expand.ahk" from _start-all.ahk `scripts` allowlist.
   2. Exit via Tray -> Exit (or taskkill /im AutoHotkey* /f).
   3. Delete text-expand.ahk, text-expand.example.ahk, and (if created)
      text-expand.private.ahk.
====================================================================
*/

; ====================================================================
; GLOBALS & CONFIG
; ====================================================================

global gEnabled := true
global gExcludedExes := ["Bitwarden.exe", "KeePassXC.exe", "mstsc.exe"]
global gSavedClip := ""
global gClipRestorePending := false
global gCheatGui := ""
global gCheatHwnd := 0
global gPrevHwnd := 0
global gCheatSearch := ""
global gCheatLv := ""
global gCheatEntries := []
global gToggleMenuLabel := "Enabled (LCtrl+LAlt+E)"

SetupTray()

; ====================================================================
; SCOPED GATE, TOGGLE & TRAY
; ====================================================================

<^<!e:: ToggleExpander()

CanExpand() {
    global gEnabled
    return gEnabled && !IsExcludedWindow()
}

IsExcludedWindow() {
    global gExcludedExes, gCheatHwnd
    if (gCheatHwnd && WinActive("ahk_id " gCheatHwnd))
        return true
    exe := ""
    try exe := WinGetProcessName("A")
    if (exe == "")
        return false
    exeLower := StrLower(exe)
    for blocked in gExcludedExes {
        if (exeLower == StrLower(blocked))
            return true
    }
    return false
}

SetupTray() {
    global gEnabled, gToggleMenuLabel
    A_TrayMenu.Delete()
    A_TrayMenu.Add(gToggleMenuLabel, ToggleExpander)
    if gEnabled
        A_TrayMenu.Check(gToggleMenuLabel)
    A_TrayMenu.Add("Cheat Sheet (;;?)", (*) => ShowCheatSheet())
    A_TrayMenu.Default := "Cheat Sheet (;;?)"
    A_TrayMenu.Add()
    A_TrayMenu.Add("Edit Common Snippets", (*) => OpenInEditor(A_ScriptFullPath))
    A_TrayMenu.Add("Edit Private Snippets", EditPrivateSnippets)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Reload", (*) => Reload())
    A_TrayMenu.Add("Exit", (*) => ExitApp())
    ApplyTrayState()
}

ApplyTrayState() {
    global gEnabled, gToggleMenuLabel
    if gEnabled
        A_TrayMenu.Check(gToggleMenuLabel)
    else
        A_TrayMenu.Uncheck(gToggleMenuLabel)
    try TraySetIcon(A_AhkPath, gEnabled ? 1 : 4)
    A_IconTip := gEnabled ? "Text Expander: ON" : "Text Expander: PAUSED"
}

ToggleExpander(*) {
    global gEnabled
    gEnabled := !gEnabled
    ApplyTrayState()
    ShowTip(gEnabled ? "Text Expander: ON" : "Text Expander: PAUSED")
}

EditPrivateSnippets(*) {
    priv := A_ScriptDir "\text-expand.private.ahk"
    ex := A_ScriptDir "\text-expand.example.ahk"
    if !FileExist(priv) {
        if FileExist(ex) {
            try FileCopy(ex, priv, 0)
            catch as err {
                MsgBox("Could not create private snippet file:`n" err.Message, "Text Expander", "Iconx")
                return
            }
        } else {
            MsgBox("Template file not found:`n" ex, "Text Expander", "Icon!")
            return
        }
    }
    OpenInEditor(priv)
}

OpenInEditor(filePath) {
    editor := FindExeOnPath("code.cmd")
    if (editor == "")
        editor := FindExeOnPath("code.exe")
    if (editor != "") {
        try {
            isCmd := (SubStr(StrLower(editor), -4) == ".cmd")
            Run('"' editor '" "' filePath '"', , isCmd ? "Hide" : "")
            return
        }
    }
    try Run('notepad.exe "' filePath '"')
    catch as err
        MsgBox("Could not open editor:`n" err.Message, "Text Expander", "Iconx")
}

FindExeOnPath(fileName) {
    buf := Buffer(2048, 0)
    len := DllCall("Kernel32\SearchPathW", "ptr", 0, "wstr", fileName, "ptr", 0, "uint", 1024, "ptr", buf, "ptr*", 0, "uint")
    if (len > 0 && len < 1024)
        return StrGet(buf, len, "UTF-16")
    return ""
}

ShowTip(msg, ms := 900) {
    ToolTip(msg)
    SetTimer(HideTip, -ms)
}

HideTip() => ToolTip()

; ====================================================================
; WIN+V-SAFE CLIPBOARD PASTE & CARET PLACEMENT
; ====================================================================

PasteText(text) {
    global gSavedClip, gClipRestorePending

    pos := InStr(text, "$|$")
    if (pos) {
        head := SubStr(text, 1, pos - 1)
        tail := SubStr(text, pos + 3)
        fullText := head tail
        tailNorm := StrReplace(StrReplace(tail, "`r`n", "`n"), "`r", "`n")
    } else {
        fullText := text
        tailNorm := ""
    }

    leftSteps := 0
    if (tailNorm != "") {
        loop parse, tailNorm {
            code := Ord(A_LoopField)
            if (code < 0xDC00 || code > 0xDFFF)
                leftSteps++
        }
    }

    clipText := StrReplace(StrReplace(fullText, "`r`n", "`n"), "`r", "`n")
    clipText := StrReplace(clipText, "`n", "`r`n")

    wasPending := gClipRestorePending
    if (!wasPending) {
        try gSavedClip := ClipboardAll()
        catch
            gSavedClip := ""
        gClipRestorePending := true
    }
    SetTimer(RestoreClipboard, 0)

    if !SetClipboardTransient(clipText) {
        if (wasPending) {
            SetTimer(RestoreClipboard, -350)
        } else {
            gSavedClip := ""
            gClipRestorePending := false
        }
        ShowTip("Clipboard busy — paste cancelled")
        return
    }

    exe := ""
    try exe := WinGetProcessName("A")
    if (StrLower(exe) == "mintty.exe")
        SendInput("+{Insert}")
    else
        SendInput("^v")

    if (leftSteps > 0) {
        Sleep(45)
        SendInput("{Left " leftSteps "}")
    }

    SetTimer(RestoreClipboard, -350)
}

SetClipboardTransient(str) {
    opened := false
    loop 5 {
        if DllCall("User32\OpenClipboard", "ptr", A_ScriptHwnd, "int") {
            opened := true
            break
        }
        if (A_Index < 5)
            Sleep(15)
    }
    if (!opened)
        return false

    ok := false
    try {
        DllCall("User32\EmptyClipboard")

        bytes := StrPut(str, "UTF-16")
        hText := DllCall("Kernel32\GlobalAlloc", "uint", 0x0042, "uptr", bytes, "ptr")
        if (hText) {
            pText := DllCall("Kernel32\GlobalLock", "ptr", hText, "ptr")
            if (pText) {
                StrPut(str, pText, "UTF-16")
                DllCall("Kernel32\GlobalUnlock", "ptr", hText)
                if !DllCall("User32\SetClipboardData", "uint", 13, "ptr", hText, "ptr")
                    DllCall("Kernel32\GlobalFree", "ptr", hText)
                else
                    ok := true
            } else {
                DllCall("Kernel32\GlobalFree", "ptr", hText)
            }
        }

        if (ok) {
            WriteClipboardDword("ExcludeClipboardContentFromMonitorProcessing", 0)
            WriteClipboardDword("CanIncludeInClipboardHistory", 0)
            WriteClipboardDword("CanUploadToCloudClipboard", 0)
        }
    } finally {
        DllCall("User32\CloseClipboard")
    }
    return ok
}

WriteClipboardDword(fmtName, val) {
    fmt := DllCall("User32\RegisterClipboardFormatW", "wstr", fmtName, "uint")
    if (!fmt)
        return false
    hMem := DllCall("Kernel32\GlobalAlloc", "uint", 0x0042, "uptr", 4, "ptr")
    if (!hMem)
        return false
    pMem := DllCall("Kernel32\GlobalLock", "ptr", hMem, "ptr")
    if (!pMem) {
        DllCall("Kernel32\GlobalFree", "ptr", hMem)
        return false
    }
    NumPut("uint", val, pMem)
    DllCall("Kernel32\GlobalUnlock", "ptr", hMem)
    if !DllCall("User32\SetClipboardData", "uint", fmt, "ptr", hMem, "ptr") {
        DllCall("Kernel32\GlobalFree", "ptr", hMem)
        return false
    }
    return true
}

RestoreClipboard() {
    global gSavedClip, gClipRestorePending
    loop 3 {
        try {
            A_Clipboard := gSavedClip
            break
        } catch {
            if (A_Index < 3)
                Sleep(30)
        }
    }
    gSavedClip := ""
    gClipRestorePending := false
}

CopyToClipboard(text) {
    loop 3 {
        try {
            A_Clipboard := text
            return true
        } catch {
            if (A_Index < 3)
                Sleep(30)
        }
    }
    return false
}

; ====================================================================
; NATIVE DYNAMIC HELPERS (0ms, ZERO EXTERNAL DEPS)
; ====================================================================

CryptoRandInt(maxVal) {
    if (maxVal <= 1)
        return 0
    buf := Buffer(4, 0)
    range := 4294967296
    limit := range - Mod(range, maxVal)
    loop {
        status := DllCall("bcrypt\BCryptGenRandom", "ptr", 0, "ptr", buf, "uint", 4, "uint", 0x2, "int")
        if (status != 0)
            throw Error("BCryptGenRandom failed: " Format("0x{:08X}", status & 0xFFFFFFFF))
        val := NumGet(buf, 0, "uint")
        if (val < limit)
            return Mod(val, maxVal)
    }
}

GenPassword(len := 20) {
    upper := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    lower := "abcdefghijklmnopqrstuvwxyz"
    digits := "0123456789"
    syms := "!@#$%^&*-_=+?"
    allChars := upper lower digits syms

    if (len < 4)
        len := 4

    chars := [
        SubStr(upper, CryptoRandInt(StrLen(upper)) + 1, 1),
        SubStr(lower, CryptoRandInt(StrLen(lower)) + 1, 1),
        SubStr(digits, CryptoRandInt(StrLen(digits)) + 1, 1),
        SubStr(syms, CryptoRandInt(StrLen(syms)) + 1, 1)
    ]

    allLen := StrLen(allChars)
    loop (len - 4)
        chars.Push(SubStr(allChars, CryptoRandInt(allLen) + 1, 1))

    i := chars.Length
    while (i > 1) {
        j := CryptoRandInt(i) + 1
        tmp := chars[i]
        chars[i] := chars[j]
        chars[j] := tmp
        i--
    }

    out := ""
    for ch in chars
        out .= ch
    return out
}

ExpandPassword(len := 20) {
    try pw := GenPassword(len)
    catch {
        ShowTip("CSPRNG error — password not generated")
        return
    }
    SendText(pw)
}

GenUuid() {
    guid := Buffer(16, 0)
    if (DllCall("ole32\CoCreateGuid", "ptr", guid, "int") != 0)
        throw Error("CoCreateGuid failed")
    strBuf := Buffer(80, 0)
    if (DllCall("ole32\StringFromGUID2", "ptr", guid, "ptr", strBuf, "int", 40, "int") <= 0)
        throw Error("StringFromGUID2 failed")
    return StrLower(Trim(StrGet(strBuf, "UTF-16"), "{}"))
}

ExpandUuid() {
    try u := GenUuid()
    catch {
        ShowTip("UUID error — nothing inserted")
        return
    }
    SendText(u)
}

NormalizeKD(str) {
    ; NORM_FORM NormalizationKD = 6
    est := DllCall("Normaliz\NormalizeString", "int", 6, "wstr", str, "int", -1, "ptr", 0, "int", 0, "int")
    if (est <= 0)
        throw Error("NormalizeString estimate failed")
    cap := est + 16
    loop 3 {
        buf := Buffer(cap * 2, 0)
        written := DllCall("Normaliz\NormalizeString", "int", 6, "wstr", str, "int", -1, "ptr", buf, "int", cap, "int")
        if (written > 0)
            return StrGet(buf, "UTF-16")
        if (A_LastError != 122) ; ERROR_INSUFFICIENT_BUFFER
            throw Error("NormalizeString failed: " A_LastError)
        cap *= 2
    }
    throw Error("NormalizeString buffer overflow")
}

ExpandSlug() {
    raw := ""
    try raw := A_Clipboard
    trimmed := Trim(raw, " `t`r`n")
    if (trimmed == "") {
        ShowTip("Clipboard empty — nothing to slug")
        return
    }
    if (StrLen(trimmed) > 500) {
        ShowTip("Clipboard too long for slug (>500 chars)")
        return
    }

    ; Transliterate non-decomposing Latin characters
    s := RegExReplace(trimmed, "[\x{00DF}\x{1E9E}]", "ss")
    s := RegExReplace(s, "[\x{00E6}\x{00C6}]", "ae")
    s := RegExReplace(s, "[\x{0153}\x{0152}]", "oe")
    s := RegExReplace(s, "[\x{00F8}\x{00D8}]", "o")
    s := RegExReplace(s, "[\x{0142}\x{0141}]", "l")
    s := RegExReplace(s, "[\x{0111}\x{0110}]", "d")
    s := RegExReplace(s, "[\x{00F0}\x{00D0}]", "d")
    s := RegExReplace(s, "[\x{00FE}\x{00DE}]", "th")

    try s := NormalizeKD(s)
    catch {
        ShowTip("Unicode normalization failed")
        return
    }

    s := RegExReplace(s, "[\p{Mn}\p{Cf}]", "")
    s := RegExReplace(s, "['\x{2018}\x{2019}]", "")
    s := RegExReplace(s, "&+", " and ")
    s := RegExReplace(s, "%+", " percent ")
    s := RegExReplace(s, "\$+", " dollar ")
    s := RegExReplace(s, "[^a-zA-Z0-9]+", "-")
    slug := StrLower(Trim(s, "-"))

    if (slug == "") {
        ShowTip("Input produced an empty slug")
        return
    }
    SendText(slug)
}

ExpandMdLink() {
    clip := ""
    try clip := Trim(A_Clipboard, " `t`r`n")
    if (clip != "" && StrLen(clip) <= 2048 && RegExMatch(clip, "i)^https?://\S+$"))
        PasteText("[$|$](" clip ")")
    else
        PasteText("[$|$]()")
}

GetGitHubDir() {
    root := Trim(EnvGet("CTX_ROOT_DIR"))
    return root != "" ? root : A_MyDocuments "\GitHub"
}

; ====================================================================
; SELF-SYNCING DARK CHEAT SHEET (;;?)
; ====================================================================

#HotIf gCheatHwnd && WinActive("ahk_id " gCheatHwnd)
Enter:: CopySelectedTrigger()
NumpadEnter:: CopySelectedTrigger()
#HotIf

ShowCheatSheet() {
    global gCheatGui, gCheatHwnd, gPrevHwnd, gCheatSearch, gCheatLv, gCheatEntries

    if (gCheatGui && gCheatHwnd && WinExist("ahk_id " gCheatHwnd)) {
        WinActivate("ahk_id " gCheatHwnd)
        if gCheatSearch
            gCheatSearch.Focus()
        return
    }

    gPrevHwnd := WinExist("A")

    gCheatEntries := ParseSnippetsFile(A_ScriptFullPath, "Common")
    privPath := A_ScriptDir "\text-expand.private.ahk"
    if FileExist(privPath) {
        for item in ParseSnippetsFile(privPath, "Private")
            gCheatEntries.Push(item)
    }

    gCheatGui := Gui("+AlwaysOnTop +ToolWindow", "Text Expander — Cheat Sheet")
    gCheatGui.BackColor := "070708"
    gCheatGui.MarginX := 14
    gCheatGui.MarginY := 12
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", gCheatGui.Hwnd, "int", 20, "int*", 1, "int", 4)

    gCheatGui.SetFont("s11 Bold cD5A848", "Segoe UI")
    gCheatGui.AddText("xm w620", "Text Expander — Snippets")

    gCheatGui.SetFont("s8 c9A9A9A", "Segoe UI")
    gCheatGui.AddText("xm y+2 w620", "Type to filter  ·  Enter / Double-click: Copy trigger  ·  Esc: Close")

    gCheatGui.SetFont("s10 cFFFFFF", "Segoe UI")
    gCheatSearch := gCheatGui.AddEdit("xm y+8 w620 Background141414 cFFFFFF")

    gCheatGui.SetFont("s9 cFFFFFF", "Consolas")
    gCheatLv := gCheatGui.AddListView("xm y+8 w620 r16 ReadOnly -Multi Background141414 cFFFFFF", ["Trigger", "Description", "Scope"])
    gCheatLv.ModifyCol(1, 110)
    gCheatLv.ModifyCol(2, 400)
    gCheatLv.ModifyCol(3, 82)

    FilterCheatSheet()

    gCheatSearch.OnEvent("Change", (*) => FilterCheatSheet())
    gCheatLv.OnEvent("DoubleClick", OnCheatDoubleClick)
    gCheatGui.OnEvent("Escape", (*) => CloseCheatSheet())
    gCheatGui.OnEvent("Close", (*) => CloseCheatSheet())

    gCheatGui.Show()
    gCheatHwnd := gCheatGui.Hwnd
    gCheatSearch.Focus()
}

ParseSnippetsFile(filePath, scope) {
    entries := []
    if !FileExist(filePath)
        return entries
    try content := FileRead(filePath, "UTF-8")
    catch
        return entries

    lastDesc := ""
    content := StrReplace(StrReplace(content, "`r`n", "`n"), "`r", "`n")
    for rawLine in StrSplit(content, "`n") {
        line := Trim(rawLine, " `t")
        if (line == "") {
            lastDesc := ""
            continue
        }
        if RegExMatch(line, "^;(.*)$", &cm) {
            txt := Trim(cm[1])
            if (txt == "" || SubStr(txt, 1, 3) == "===" || SubStr(txt, 1, 3) == "---")
                lastDesc := ""
            else
                lastDesc := txt
            continue
        }
        if RegExMatch(line, "^:[^:]*:(;;[^\s:]+)::", &hm) {
            entries.Push({ trigger: hm[1], desc: (lastDesc != "" ? lastDesc : "(no description)"), scope: scope })
            lastDesc := ""
            continue
        }
        lastDesc := ""
    }
    return entries
}

FilterCheatSheet() {
    global gCheatSearch, gCheatLv, gCheatEntries
    if (!gCheatLv || !gCheatSearch)
        return
    q := Trim(gCheatSearch.Value)
    gCheatLv.Opt("-Redraw")
    gCheatLv.Delete()
    for item in gCheatEntries {
        if (q == "" || InStr(item.trigger, q) || InStr(item.desc, q) || InStr(item.scope, q))
            gCheatLv.Add(, item.trigger, item.desc, item.scope)
    }
    gCheatLv.Opt("+Redraw")
}

OnCheatDoubleClick(lv, row) {
    if (row > 0)
        CopySelectedTrigger(row)
}

CopySelectedTrigger(explicitRow := 0) {
    global gCheatLv
    if (!gCheatLv)
        return
    row := explicitRow > 0 ? explicitRow : gCheatLv.GetNext()
    if (row == 0 && gCheatLv.GetCount() > 0)
        row := 1
    if (row == 0)
        return
    trigger := gCheatLv.GetText(row, 1)
    copied := CopyToClipboard(trigger)
    CloseCheatSheet()
    ShowTip(copied ? ("Copied: " trigger) : "Clipboard busy — copy failed")
}

CloseCheatSheet() {
    global gCheatGui, gCheatHwnd, gPrevHwnd, gCheatSearch, gCheatLv
    prev := gPrevHwnd
    if (gCheatGui) {
        try gCheatGui.Destroy()
    }
    gCheatGui := ""
    gCheatHwnd := 0
    gPrevHwnd := 0
    gCheatSearch := ""
    gCheatLv := ""
    if (prev && WinExist("ahk_id " prev)) {
        try WinActivate("ahk_id " prev)
    }
}

; ====================================================================
; HOTSTRING DIRECTIVES & GENERIC SNIPPETS
; ====================================================================

#Hotstring ? O T
#Hotstring EndChars `s`t`n
#HotIf CanExpand()

; === Meta ===
; Open live snippet cheat sheet (instant)
:*X:;;?::ShowCheatSheet()

; === Dates & Time ===
; Current date (dd-MM-yyyy)
:X:;;d::SendText(FormatTime(, "dd-MM-yyyy"))
; Current date ISO (yyyy-MM-dd)
:X:;;iso::SendText(FormatTime(, "yyyy-MM-dd"))
; Current time 24h (HH:mm)
:X:;;t::SendText(FormatTime(, "HH:mm"))
; Current time 12h (hh:mm AM/PM)
:X:;;t12::SendText(FormatTime(, "hh:mm tt"))
; Current date and time (dd-MM-yyyy HH:mm)
:X:;;dt::SendText(FormatTime(, "dd-MM-yyyy HH:mm"))
; Compact timestamp for filenames (yyyyMMdd_HHmm)
:X:;;fdt::SendText(FormatTime(, "yyyyMMdd_HHmm"))

; === Symbols & Emote ===
; Indian Rupee sign (₹)
::;;rs::₹
; Em dash (—)
::;;em::—
; En dash (–)
::;;en::–
; Right arrow (→)
::;;ar::→
; Left arrow (←)
::;;lar::←
; Down arrow (↓)
::;;dar::↓
; Up arrow (↑)
::;;uar::↑
; Bent step-down arrow (↳)
::;;bar::↳
; Short down pointer (▾)
::;;var::▾
; Check mark (✓)
::;;ck::✓
; Cross mark (✗)
::;;xx::✗
; Degree symbol (°)
::;;deg::°
; Plus-minus sign (±)
::;;pm::±
; Heart & GLHF emote
:X:;;glhf::PasteText("❤️ ༼ つ ◕_◕ ༽つ GLHF")

; === Markdown & Smart Wraps ===
; Fenced code block with caret at language
:X:;;cb::PasteText("``````$|$`n`n``````")
; Markdown link (auto-fills URL from clipboard)
:X:;;link::ExpandMdLink()
; HTML collapsible details block
:X:;;det::PasteText("<details>`n<summary>$|$</summary>`n`n</details>")
; Markdown task checkbox
:X:;;todo::SendText("- [ ] ")
; HTML / Markdown comment
:X:;;cm::PasteText("<!-- $|$ -->")

; === Dynamic Utilities ===
; Random 20-char CSPRNG password (no clipboard)
:X:;;pass::ExpandPassword(20)
; Random lowercase UUID v4 (no clipboard)
:X:;;uuid::ExpandUuid()
; Short timestamped filename token (yyMMdd_xxxx)
:X:;;rnd::SendText(FormatTime(, "yyMMdd") "_" Format("{:04x}", Random(0, 0xFFFF)))
; URL slug from current clipboard text
:X:;;slug::ExpandSlug()

; === Windows Resolved Paths ===
; Downloads folder path
:X:;;dl::SendText(EnvGet("USERPROFILE") "\Downloads")
; Documents folder path
:X:;;docs::SendText(A_MyDocuments)
; Desktop folder path
:X:;;desk::SendText(A_Desktop)
; GitHub workspace folder path
:X:;;gh::SendText(GetGitHubDir())
; Toolkit directory path (_bin)
:X:;;bin::SendText(A_ScriptDir)

#Include *i %A_ScriptDir%\text-expand.private.ahk
#HotIf
