; Volume Concierge - AutoHotkey v1.1.33
; Schedule Windows system-volume changes by day and time.
; No external libraries are required.

#NoEnv
#SingleInstance Force
SendMode Input
SetWorkingDir %A_ScriptDir%
SetBatchLines, -1

Rules := []
NextRuleId := 1
IniPath := A_ScriptDir . "\VolumeConcierge.ini"
GuiReady := false
GuiPositionSaved := false
RulesDirty := false

if (!LoadRules())
{
    AddRule(true, "Every Day", "1:00 AM", 0)
    AddRule(true, "Every Day", "7:00 AM", 90)
    RulesDirty := true
    SaveRules()
}

Menu, Tray, NoStandard
Menu, Tray, Add, Show Volume Concierge, ShowGui
Menu, Tray, Add, Exit, ExitProgram
Menu, Tray, Default, Show Volume Concierge
Menu, Tray, Click, 1
Menu, Tray, Tip, Volume Concierge
OnMessage(0x0114, "HandleSliderScroll")
HideScriptWindowFromTaskbar()
Gosub, BuildGui
Gui, 1:Hide
SetTimer, ValidateTimeInputs, 250
SetTimer, CheckSchedule, 15000
return

; ---------------- GUI actions ----------------
AddNewRule:
    SaveRules()
    AddRule(true, "Every Day", "8:00 AM", 50)
    Gosub, BuildGui
    RulesDirty := true
    SaveRules()
return

ToggleRule:
    id := RegExReplace(A_GuiControl, "\D")
    GuiControlGet, value,, %A_GuiControl%
    idx := FindRuleIndex(id)
    if (idx)
    {
        Rules[idx].enabled := value ? true : false
        UpdateToggleLabel(id, value)
        RulesDirty := true
    }
return

VolumeChanged:
    if (!GuiReady)
        return
    id := RegExReplace(A_GuiControl, "\D")
    idx := FindRuleIndex(id)
    if (idx)
        UpdateRuleVolume(idx, GetSliderPosition(Rules[idx].volumeHwnd))
return

ValidateTimeInputs:
    if (!GuiReady)
        return
    focusedHwnd := DllCall("GetFocus", "Ptr")
    for index, rule in Rules
    {
        timeValue := ReadControlText(rule.timeHwnd)
        if (timeValue = rule.time)
        {
            rule.pendingTime := ""
            rule.timeChangedAt := 0
            continue
        }

        if (timeValue != rule.pendingTime)
        {
            rule.pendingTime := timeValue
            rule.timeChangedAt := A_TickCount
            continue
        }
        if (focusedHwnd = rule.timeHwnd && A_TickCount - rule.timeChangedAt < 1500)
            continue

        normalizedTime := NormalizeTime(timeValue)
        if (normalizedTime = "")
            normalizedTime := rule.time
        if (normalizedTime != rule.time)
        {
            rule.time := normalizedTime
            RulesDirty := true
        }
        if (timeValue != normalizedTime && !SetControlText(rule.timeHwnd, normalizedTime))
            return
        rule.pendingTime := ""
        rule.timeChangedAt := 0
        SaveRules()
        return
    }
return

RemoveRule:
    id := RegExReplace(A_GuiControl, "\D")
    idx := FindRuleIndex(id)
    if (idx)
    {
        SaveRules()
        Rules.RemoveAt(idx)
        Gosub, BuildGui
        RulesDirty := true
        SaveRules()
    }
return

ShowGui:
    Gui, 1:Show, Restore
    WinActivate, ahk_id %MainGuiHwnd%
return

^!v::
    Gosub, ShowGui
return

ExitProgram:
    SaveRules(true)
    ExitApp

CheckSchedule:
    FormatTime, nowTime,, h:mm tt
    nowTime := NormalizeTime(nowTime)
    dayNum := A_WDay ; 1=Sunday ... 7=Saturday
    todayKey := A_YYYY . A_MM . A_DD

    for index, rule in Rules
    {
        ; Read current GUI values so edits are picked up without rebuilding.
        dayControl := "Day" . rule.id
        volumeControl := "Vol" . rule.id
        GuiControlGet, dayValue,, %dayControl%
        GuiControlGet, volValue,, %volumeControl%
        if (dayValue != "" && dayValue != rule.day)
        {
            rule.day := dayValue
            RulesDirty := true
        }
        if (volValue != "" && NormalizeVolume(volValue) != rule.volume)
        {
            rule.volume := NormalizeVolume(volValue)
            RulesDirty := true
        }
        if (!rule.enabled)
            continue

        ruleTime := NormalizeTime(rule.time)
        if (ruleTime = "")
            continue
        if (ruleTime != nowTime || rule.lastApplied = todayKey)
            continue
        if (!DayMatches(rule.day, dayNum))
            continue

        SoundSet, % rule.volume
        rule.lastApplied := todayKey
        RulesDirty := true
    }
    if (RulesDirty)
        SaveRules()
return

; ---------------- Helpers ----------------
HideScriptWindowFromTaskbar()
{
    DetectHiddenWindows, On
    WinGet, windows, List, ahk_class AutoHotkey
    currentPid := DllCall("GetCurrentProcessId")
    Loop, %windows%
    {
        hwnd := windows%A_Index%
        WinGet, windowPid, PID, ahk_id %hwnd%
        if (windowPid != currentPid)
            continue

        WinSet, ExStyle, +0x80, ahk_id %hwnd%
        WinSet, ExStyle, -0x40000, ahk_id %hwnd%
    }
}

AddRule(enabled, day, time, volume, lastApplied := "")
{
    global Rules, NextRuleId
    rule := {id: NextRuleId, enabled: enabled, day: day, time: time, volume: volume, lastApplied: lastApplied, pendingTime: "", timeChangedAt: 0}
    Rules.Push(rule)
    NextRuleId++
}

LoadRules()
{
    global Rules, IniPath
    IniRead, ruleCount, %IniPath%, Settings, RuleCount, -1
    if (ruleCount = "-1")
        return false
    if (!RegExMatch(ruleCount, "^\d+$"))
    {
        MsgBox, 48, Volume Concierge, The saved rule count is invalid. Default rules will be used.
        return false
    }

    ruleCount += 0
    Loop, %ruleCount%
    {
        section := "Rule" . A_Index
        IniRead, enabledText, %IniPath%, %section%, Enabled, 1
        IniRead, day, %IniPath%, %section%, Day, Every Day
        IniRead, time, %IniPath%, %section%, Time, 8:00 AM
        IniRead, volumeText, %IniPath%, %section%, Volume, 50
        IniRead, lastApplied, %IniPath%, %section%, LastApplied,

        enabled := (enabledText = "1" || enabledText = "true")
        if (!IsValidDay(day))
            day := "Every Day"
        time := NormalizeTime(time)
        if (time = "")
            time := "8:00 AM"
        if (!RegExMatch(volumeText, "^\s*\d+(\.\d+)?\s*$"))
            volumeText := 50
        volume := NormalizeVolume(volumeText)
        if (!RegExMatch(lastApplied, "^\d{8}$"))
            lastApplied := ""

        AddRule(enabled, day, time, volume, lastApplied)
    }
    return true
}

SaveRules(forceTimeValidation := false)
{
    global Rules, IniPath, GuiReady, RulesDirty

    if (GuiReady)
    {
        focusedHwnd := DllCall("GetFocus", "Ptr")
        for index, rule in Rules
        {
            dayControl := "Day" . rule.id
            volumeControl := "Vol" . rule.id
            GuiControlGet, dayValue,, %dayControl%
            timeValue := ReadControlText(rule.timeHwnd)
            GuiControlGet, volumeValue,, %volumeControl%
            if (dayValue != "")
                rule.day := dayValue
            if (forceTimeValidation || focusedHwnd != rule.timeHwnd)
            {
                normalizedTime := NormalizeTime(timeValue)
                if (normalizedTime = "")
                    normalizedTime := rule.time
                if (normalizedTime != rule.time)
                {
                    rule.time := normalizedTime
                    RulesDirty := true
                }
                if (timeValue != normalizedTime)
                    if (!SetControlText(rule.timeHwnd, normalizedTime))
                        return false
                rule.pendingTime := ""
                rule.timeChangedAt := 0
            }
            if (volumeValue != "")
                rule.volume := NormalizeVolume(volumeValue)
        }
    }

    ruleCount := Rules.MaxIndex()
    if (ruleCount = "")
        ruleCount := 0

    failed := false
    IniWrite, %ruleCount%, %IniPath%, Settings, RuleCount
    if (ErrorLevel)
        failed := true

    ; Removing a rule changes RuleCount but does not remove its old INI
    ; section automatically. Remove all Rule sections beyond the new count.
    IniRead, sectionNames, %IniPath%
    Loop, Parse, sectionNames, `n
    {
        sectionName := Trim(A_LoopField)
        if (RegExMatch(sectionName, "^Rule(\d+)$", sectionMatch))
        {
            sectionIndex := sectionMatch1 + 0
            if (sectionIndex > ruleCount)
            {
                IniDelete, %IniPath%, %sectionName%
                if (ErrorLevel)
                    failed := true
            }
        }
    }

    for index, rule in Rules
    {
        section := "Rule" . index
        enabledValue := rule.enabled ? 1 : 0
        IniWrite, %enabledValue%, %IniPath%, %section%, Enabled
        if (ErrorLevel)
            failed := true
        IniWrite, % rule.day, %IniPath%, %section%, Day
        if (ErrorLevel)
            failed := true
        IniWrite, % rule.time, %IniPath%, %section%, Time
        if (ErrorLevel)
            failed := true
        IniWrite, % rule.volume, %IniPath%, %section%, Volume
        if (ErrorLevel)
            failed := true
        IniWrite, % rule.lastApplied, %IniPath%, %section%, LastApplied
        if (ErrorLevel)
            failed := true
    }

    if (failed)
    {
        MsgBox, 16, Volume Concierge, Could not save settings to:`n%IniPath%
        return false
    }

    RulesDirty := false
    return true
}

FindRuleIndex(id)
{
    global Rules
    for index, rule in Rules
        if (rule.id = id)
            return index
    return 0
}

UpdateRuleVolume(index, value)
{
    global Rules, RulesDirty
    Rules[index].volume := NormalizeVolume(value)
    if (!SetControlText(Rules[index].percentageHwnd, Rules[index].volume . "%"))
        return
    RulesDirty := true
}

GetSliderPosition(hwnd)
{
    return DllCall("SendMessage", "Ptr", hwnd, "UInt", 0x0400, "Ptr", 0, "Ptr", 0, "Ptr")
}

ReadControlText(hwnd)
{
    VarSetCapacity(buffer, 512, 0)
    length := DllCall("GetWindowTextW", "Ptr", hwnd, "Ptr", &buffer, "Int", 256, "Int")
    return StrGet(&buffer, length, "UTF-16")
}

SetControlText(hwnd, text)
{
    if (DllCall("SetWindowTextW", "Ptr", hwnd, "WStr", text))
        return true
    MsgBox, 16, Volume Concierge, Could not update a GUI control.
    return false
}

HandleSliderScroll(wParam, lParam, msg, hwnd)
{
    global Rules, GuiReady
    if (!GuiReady || (wParam & 0xFFFF) != 5 || !lParam)
        return

    for index, rule in Rules
    {
        if (rule.volumeHwnd != lParam)
            continue
        UpdateRuleVolume(index, GetSliderPosition(lParam))
        return
    }
}

UpdateToggleLabel(id, isOn)
{
    label := isOn ? "ON" : "OFF"
    GuiControl,, ToggleText%id%, %label%
}

IsValidDay(day)
{
    if (day = "Every Day" || day = "Weekdays" || day = "Weekends")
        return true
    names := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    for index, name in names
        if (name = day)
            return true
    return false
}

NormalizeTime(time)
{
    time := Trim(time)
    if (!RegExMatch(time, "i)^(\d{1,2})(?:\:(\d{1,2}))?\s*(AM|PM)$", match))
        return ""

    hour := match1 + 0
    minute := (match2 = "" ? 0 : match2 + 0)
    meridiem := match3
    StringUpper, meridiem, meridiem
    if (hour < 1 || hour > 12 || minute < 0 || minute > 59)
        return ""

    minuteText := minute < 10 ? "0" . minute : "" . minute
    return hour . ":" . minuteText . " " . meridiem
}

NormalizeVolume(volume)
{
    volume += 0
    if (volume < 0)
        return 0
    if (volume > 100)
        return 100
    return volume
}

DayMatches(day, dayNum)
{
    if (day = "Every Day")
        return true
    if (day = "Weekdays")
        return (dayNum >= 2 && dayNum <= 6)
    if (day = "Weekends")
        return (dayNum = 1 || dayNum = 7)
    names := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    return (names[dayNum] = day)
}

BuildGui:
    if (GuiReady && DllCall("IsWindow", "Ptr", MainGuiHwnd))
    {
        WinGetPos, SavedGuiX, SavedGuiY,,, ahk_id %MainGuiHwnd%
        GuiPositionSaved := true
    }
    GuiReady := false
    Gui, 1:Destroy
    Gui, 1:New, -MaximizeBox -MinimizeBox +HwndMainGuiHwnd, Volume Concierge
    Gui, Color, FFFFFF
    Gui, Font, s10, Segoe UI

    Gui, Font, s24 c24384D, Segoe UI Symbol
    Gui, Add, Text, x16 y8 w52 h42 Center, % Chr(128266)
    Gui, Font, s20 c315F91, Segoe UI
    Gui, Add, Text, x78 y8 w650 h32, Volume Concierge
    Gui, Font, s10 c222222, Segoe UI
    Gui, Add, Text, x80 y42 w700 h20, Schedule automatic volume adjustment to avoid uncomfortable situations.
    Gui, Font, s9 c666666, Segoe UI
    Gui, Add, Text, x80 y64 w700 h28, % "Example: Set auto-change to 20% at 8pm to prevent loud notifications from waking kids."
    Gui, Add, Text, x0 y106 w820 h1 0x10

    y := 116
    for index, rule in Rules
    {
        id := rule.id
        Gui, Font, s10 c222222, Segoe UI
        checkOptions := "x18 y" . y . " w16 h24 vEn" . id . " gToggleRule" . (rule.enabled ? " Checked" : "")
        Gui, Add, Checkbox, %checkOptions%
        Gui, Add, Text, % "x38 y" . y . " w38 h24 vToggleText" . id . " BackgroundTrans", % rule.enabled ? "ON" : "OFF"
        Gui, Add, DropDownList, % "x125 y" . y . " w110 h30 vDay" . id . " Choose1", Every Day|Weekdays|Weekends|Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday
        dayControl := "Day" . id
        GuiControl, 1:ChooseString, %dayControl%, % rule.day
        Gui, Add, Edit, % "x245 y" . y . " w125 h30 vTime" . id . " hwndhTime", % rule.time
        rule.timeHwnd := hTime
        Gui, Add, Slider, % "x385 y" . y . " w245 h30 vVol" . id . " hwndhVol gVolumeChanged Range0-100 ToolTip", % rule.volume
        rule.volumeHwnd := hVol
        Gui, Add, Text, % "x640 y" . y . " w48 h26 vPct" . id . " hwndhPercentage c438C45", % rule.volume . "%"
        rule.percentageHwnd := hPercentage
        Gui, Add, Text, % "x700 y" . y . " w75 h26 c2585C5 gRemoveRule vRemove" . id, Remove
        separatorY := y + 35
        Gui, Add, Text, % "x0 y" . separatorY . " w820 h1 0x10"
        y += 46
    }

    Gui, Font, s10 c4B91C8 Underline, Segoe UI
    footerY := y + 4
    Gui, Add, Text, % "x14 y" . footerY . " w200 h25 gAddNewRule", % Chr(8853) . " Add New Volume Rule"

    height := y + 30
    if (height < 250)
        height := 250
    if (GuiPositionSaved)
        Gui, 1:Show, x%SavedGuiX% y%SavedGuiY% w820 h%height%
    else
        Gui, 1:Show, w820 h%height%
    GuiReady := true
return

GuiClose:
GuiEscape:
    SaveRules(true)
    Gui, 1:Hide
return
