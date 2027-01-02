; SPDX-License-Identifier: MIT
; Copyright (c) 2027 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#DllLoad oleacc

/*
====================================================================
 EXCEL AUTOFIT (AHK v2) — Quick Reference
====================================================================
 Hotkey:
   Ctrl + Alt + A  -> AutoFit UsedRange columns & rows on the active
                      Excel worksheet (scoped to EXCEL.EXE only).

 Uninstall:
   1. Remove "excel-autofit.ahk" from _start-all.ahk `scripts` list.
   2. Stop AHK (taskkill /im AutoHotkey* /f) and re-run _start-all.ahk.
   3. Delete excel-autofit.ahk.
====================================================================
*/

#HotIf WinActive("ahk_exe EXCEL.EXE")
^!a:: AutoFitActiveSheet()
#HotIf

ShowTip(msg, ms := 1400) {
    ToolTip(msg)
    SetTimer(HideTip, -ms)
}

HideTip() => ToolTip()

GetActiveExcelApp() {
    hwnd := 0
    try hwnd := ControlGetHwnd("EXCEL71", "A")
    if (hwnd) {
        ; IID_IDispatch = {00020400-0000-0000-C000-000000000046}
        iid := Buffer(16, 0)
        NumPut("int64", 0x0000000000020400, "int64", 0x46000000000000C0, iid)
        pObj := 0
        ; OBJID_NATIVEOM = -16 (0xFFFFFFF0)
        hr := DllCall("oleacc\AccessibleObjectFromWindow", "ptr", hwnd, "uint", 0xFFFFFFF0, "ptr", iid, "ptr*", &pObj, "int")
        if (hr == 0 && pObj) {
            winObj := ComValue(9, pObj, 1)
            return winObj.Application
        }
    }
    return ComObjActive("Excel.Application")
}

AutoFitActiveSheet() {
    xl := ""
    wb := ""
    sheet := ""
    try {
        xl := GetActiveExcelApp()
        wb := xl.ActiveWorkbook
        sheet := xl.ActiveSheet
    } catch {
        ShowTip("Excel busy — finish editing cell first", 1400)
        return
    }

    if (!wb || !sheet) {
        ShowTip("No active worksheet", 1400)
        return
    }

    try {
        sheetType := sheet.Type
    } catch {
        ShowTip("Excel busy — finish editing cell first", 1400)
        return
    }

    ; xlWorksheet = -4167
    if (sheetType != -4167) {
        ShowTip("Skipped — active sheet is not a worksheet", 1400)
        return
    }

    prevUpdating := true
    try prevUpdating := xl.ScreenUpdating

    try {
        try xl.ScreenUpdating := false
        rng := sheet.UsedRange
        rng.EntireColumn.AutoFit()
        rng.EntireRow.AutoFit()
    } catch as err {
        if (InStr(err.Message, "0x80010001") || InStr(err.Message, "0x8001010A")) {
            ShowTip("Excel busy — finish editing cell first", 1400)
            return
        }
        ShowTip("AutoFit skipped — sheet may be protected", 1600)
        return
    } finally {
        try xl.ScreenUpdating := prevUpdating
    }

    ShowTip("AutoFit done", 1000)
}
