local UI = PyresinQoLUITest

local color, savedColor, originalColor, originalDesaturation
UI.Flow("player class-color checkbox changes and restores the native health bar", {
    function(_, sidebar, list)
        color = Settings.GetSetting("PyresinQoL_playerClassColor")
        savedColor = color:GetValue()
        color:SetValue(false)
        originalColor = { PlayerFrame.healthbar:GetStatusBarColor() }
        originalDesaturation = PlayerFrame.healthbar:GetStatusBarTexture():GetDesaturation()
        UI.PageButton(sidebar, "Player Frame"):Click()
        list:ScrollToElementByName(color:GetName())
    end,
    function(_, _, list) UI.VisibleSetting(list, color).Checkbox:Click() end,
    function(_, _, list)
        local _, class = UnitClass("player")
        local expected = RAID_CLASS_COLORS[class]
        local r, g, b = PlayerFrame.healthbar:GetStatusBarColor()
        assertTrue(math.abs(expected.r - r) < 0.00001)
        assertTrue(math.abs(expected.g - g) < 0.00001)
        assertTrue(math.abs(expected.b - b) < 0.00001)
        assertEquals(1, PlayerFrame.healthbar:GetStatusBarTexture():GetDesaturation())
        UI.VisibleSetting(list, color).Checkbox:Click()
    end,
    function()
        local r, g, b = PlayerFrame.healthbar:GetStatusBarColor()
        assertEquals(originalColor[1], r); assertEquals(originalColor[2], g); assertEquals(originalColor[3], b)
        assertEquals(originalDesaturation, PlayerFrame.healthbar:GetStatusBarTexture():GetDesaturation())
    end,
}, function() if color then color:SetValue(savedColor) end end)

local hidden, savedHidden, previousTarget, previousHealth, previousMaximum, savedText, savedDisplay
local function AssertTargetNumbers()
    -- Cappa's report: "Both" mode shows percent left and value right on the target frame.
    local bar = TargetFrame.healthbar
    assertTrue(bar.LeftText:IsVisible() and bar.RightText:IsVisible())
    assertEquals(1, bar.LeftText:GetAlpha()); assertEquals(1, bar.RightText:GetAlpha())
    assertEquals("70%", bar.LeftText:GetText())
    assertTrue((bar.RightText:GetText() or "") ~= "")
end
UI.Flow("target status-text checkbox hides and restores the native numbers", {
    function(_, sidebar, list)
        hidden = Settings.GetSetting("PyresinQoL_targetHideStatusText")
        savedHidden = hidden:GetValue()
        hidden:SetValue(false)
        savedText, savedDisplay = GetCVar("statusText"), GetCVar("statusTextDisplay")
        SetCVar("statusText", "1")
        SetCVar("statusTextDisplay", "BOTH")
        if UnitExists("target") then
            previousTarget = { UnitName("target"), UnitLevel("target"), select(3, UnitClass("target")), UnitCanAttack("player", "target") }
            previousHealth, previousMaximum = UnitHealth("target"), UnitHealthMax("target")
        end
        A_Admin.SetTarget("Status text UI enemy", 80, 1, true)
        A_Admin.SetTargetHealth(7000, 10000)
        A_Admin.FireEvent("PLAYER_TARGET_CHANGED")
        AssertTargetNumbers()
        UI.PageButton(sidebar, "Status Text"):Click()
        list:ScrollToElementByName(hidden:GetName())
    end,
    function(_, _, list) UI.VisibleSetting(list, hidden).Checkbox:Click() end,
    function(_, _, list)
        assertTrue(TargetFrame:IsVisible())
        assertEquals(0, TargetFrame.healthbar.LeftText:GetAlpha())
        assertEquals(0, TargetFrame.healthbar.RightText:GetAlpha())
        assertEquals(0, TargetFrame.manabar.TextString:GetAlpha())
        UI.VisibleSetting(list, hidden).Checkbox:Click()
    end,
    function()
        AssertTargetNumbers()
        A_Admin.FireEvent("PLAYER_TARGET_CHANGED")
        AssertTargetNumbers()
    end,
}, function()
    if hidden then hidden:SetValue(savedHidden) end
    if savedText then SetCVar("statusText", savedText); SetCVar("statusTextDisplay", savedDisplay) end
    if previousTarget then
        A_Admin.SetTarget(unpack(previousTarget))
        A_Admin.SetTargetHealth(previousHealth, previousMaximum)
    else A_Admin.ClearTarget() end
    A_Admin.FireEvent("PLAYER_TARGET_CHANGED")
end)
