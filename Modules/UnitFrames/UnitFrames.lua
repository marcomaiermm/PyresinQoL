local _, ns = ...

ns.RegisterModule("unitFrames", function(module)
    local frames = {}
    local statusTexts = {}
    local healthStyles, updatingColor = {}, {}

    function module.UpdateStatusText()
        if not PyresinQoLDB then return end
        for _, entry in ipairs(statusTexts) do
            local hidden = PyresinQoLDB[entry.unit .. "HideStatusText"] == true
            if hidden and not entry.hidden then
                entry.alpha = entry.text:GetAlpha()
                entry.text:SetAlpha(0)
            elseif not hidden and entry.hidden then
                entry.text:SetAlpha(entry.alpha)
            end
            entry.hidden = hidden
        end
    end

    local function UpdateClassColor(health, unit)
        if not health or updatingColor[health] then return end
        updatingColor[health] = true
        local texture = health:GetStatusBarTexture()
        local originalHealthStyle = healthStyles[health]
        local _, class = UnitClass(unit)
        local color = not issecretvalue(class) and RAID_CLASS_COLORS[class]
        if PyresinQoLDB[unit .. "ClassColor"] and UnitIsPlayer(unit) and color then
            if not originalHealthStyle then
                originalHealthStyle = {
                    desaturation = texture:GetDesaturation(),
                    color = { health:GetStatusBarColor() },
                }
                healthStyles[health] = originalHealthStyle
                -- Remove the green tint while preserving Blizzard's shading and highlights.
                texture:SetDesaturation(1)
            end
            health:SetStatusBarColor(color.r, color.g, color.b)
        elseif originalHealthStyle then
            texture:SetDesaturation(originalHealthStyle.desaturation)
            health:SetStatusBarColor(unpack(originalHealthStyle.color))
            healthStyles[health] = nil
        end
        updatingColor[health] = nil
    end

    function module.UpdatePlayerFrame()
        if not PyresinQoLDB then return end
        for unit, frame in pairs(frames) do
            UpdateClassColor(frame.healthbar, unit)
        end
    end

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        frames = { player = PlayerFrame, target = TargetFrame }
        for unit, frame in pairs(frames) do
            hooksecurefunc(frame.healthbar, "SetStatusBarColor", function(health, r, g, b, a)
                if updatingColor[health] then return end
                if healthStyles[health] then healthStyles[health].color = { r, g, b, a or 1 } end
                UpdateClassColor(health, unit)
            end)
        end
        hooksecurefunc(TargetFrame, "Update", module.UpdatePlayerFrame)
        -- Only the values; DEAD/UNCONSCIOUS stay visible like Blizzard's own status text option.
        for unit, frame in pairs({ pet = PetFrame, target = TargetFrame, focus = FocusFrame }) do
            for _, bar in ipairs({ frame.healthbar, frame.manabar }) do
                for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
                    if bar[key] then statusTexts[#statusTexts + 1] = { unit = unit, text = bar[key] } end
                end
            end
        end
        -- Only change font opacity; Blizzard retains its values, formatter and shown state.
        module.UpdateStatusText()
        module.UpdatePlayerFrame()
    end)
end)
