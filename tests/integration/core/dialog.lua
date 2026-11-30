-- Run from the addon directory: luajit tests/integration/core/dialog.lua
-- Drives Core/Dialog.lua's own button and keyboard scripts through frame stubs.
local methods = {}
methods.__index = methods
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:Show() self.shown = true end
function methods:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:SetShown(shown) self.shown = shown end
function methods:SetText(text) self.text = text end
function methods:GetText() return self.text end
function methods:SetEnabled(enabled) self.enabled = enabled end
function methods:ClearFocus() self.focused = false end
function methods:GetStringHeight() return 12 end
function methods:CreateFontString() return setmetatable({ scripts = {} }, methods) end
setmetatable(methods, { __index = function() return function() end end })
function CreateFrame(_, name)
    local frame = setmetatable({ scripts = {} }, methods)
    if name then _G[name] = frame end
    return frame
end
UIParent, UISpecialFrames = CreateFrame(), {}

local ns = {}
assert(loadfile("Core/Dialog.lua"))("PyresinQoL", ns)
local accepted, escaped = {}, 0
ns.dialogs.NAME = {
    text = "%s", button1 = "Accept", button2 = "Cancel", hasEditBox = true,
    OnAccept = function(dialog, data) accepted[#accepted + 1] = data .. dialog:GetEditBox():GetText() end,
    EditBoxOnEnterPressed = function(input, data)
        accepted[#accepted + 1] = data .. input:GetText()
        input:GetParent():Hide()
    end,
}
ns.dialogs.KEEP = { text = "%s", button1 = "Accept", hasEditBox = true, OnAccept = function() return true end,
    EditBoxOnEscapePressed = function() escaped = escaped + 1 end }

ns.ShowDialog("NAME", "Name", nil, "new:")
local dialog = PyresinQoLDialog
assert(dialog:IsShown() and dialog:GetTextFontString().text == "Name" and UISpecialFrames[1] == "PyresinQoLDialog")
local input = dialog:GetEditBox()
input.GetParent = function() return dialog end
input:SetText("UI")
input.scripts.OnEnterPressed(input)
assert(accepted[1] == "new:UI" and not dialog:IsShown() and rawget(dialog, "info") == nil, "Enter runs the dialog's handler")

ns.ShowDialog("NAME", "Name", nil, "new:")
input.scripts.OnEscapePressed(input)
assert(not dialog:IsShown() and #accepted == 1, "Escape without a handler closes without accepting")

ns.ShowDialog("NAME", "Name", nil, "x:")
input:SetText("A")
dialog:GetButton1().scripts.OnClick()
assert(accepted[2] == "x:A" and not dialog:IsShown(), "Accept runs OnAccept and closes")
ns.ShowDialog("NAME", "Name", nil, "x:")
dialog:GetButton2().scripts.OnClick()
assert(#accepted == 2 and not dialog:IsShown(), "Cancel closes without accepting")

ns.ShowDialog("KEEP", "Keep")
assert(not dialog:GetButton2():IsShown(), "A one-button dialog hides Cancel")
dialog:GetButton1().scripts.OnClick()
assert(dialog:IsShown(), "OnAccept returning true keeps the dialog open")
input.scripts.OnEscapePressed(input)
assert(escaped == 1 and dialog:IsShown(), "A custom Escape handler replaces the default close")
print("PASS: addon dialog buttons, Enter and Escape follow each definition")
