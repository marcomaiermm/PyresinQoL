-- Run from the addon directory: luajit tests/integration/core/startup.lua
function GetLocale() return "enUS" end
local function Registry()
    local ns = {}
    assert(loadfile("Core/Localization.lua"))("PyresinQoL", ns)
    assert(loadfile("Core/Modules.lua"))("PyresinQoL", ns)
    return ns
end

local files = {
    gameMenu = { "Modules/GameMenu/GameMenu.lua" }, editMode = { "Modules/EditMode/PixelPerfect.lua", "Modules/EditMode/SettingsDialog.lua" },
    performance = { "Modules/EditMode/CustomDisplay.lua", "Modules/Performance/Performance.lua" },
    dungeonMaps = { "Modules/DungeonMaps/Data.lua", "Modules/DungeonMaps/Logic.lua", "Modules/DungeonMaps/DungeonMaps.lua" },
    experience = { "Modules/Experience/Experience.lua" },
    flightTimer = { "Modules/FlightTimer/Data.lua", "Modules/FlightTimer/Times.lua", "Modules/FlightTimer/Options.lua", "Modules/FlightTimer/Bar.lua", "Modules/FlightTimer/FlightTimer.lua", "Modules/FlightTimer/EditMode.lua" },
    quests = { "Modules/Quests/Quests.lua", "Modules/Quests/Sparkles.lua" }, unitFrames = { "Modules/UnitFrames/UnitFrames.lua", "Modules/UnitFrames/TargetThreat.lua", "Modules/UnitFrames/DruidMana.lua", "Modules/UnitFrames/PlayerAuras.lua", "Modules/UnitFrames/TargetDebuffs.lua", "Modules/UnitFrames/NameplateThreat.lua", "Modules/UnitFrames/NameplateComboPoints.lua", "Modules/UnitFrames/ThreatMeter.lua" },
    tooltips = { "Modules/Tooltips/Tooltip.lua" }, gamepad = { "Modules/Gamepad/Gamepad.lua" },
    actionBars = { "Modules/ActionBars/Config.lua", "Modules/ActionBars/ActionBars.lua", "Modules/ActionBars/Visibility.lua", "Modules/ActionBars/EditMode.lua" },
    flyouts = { "Modules/EditMode/CustomDisplay.lua", "Modules/Flyouts/Options.lua", "Modules/Flyouts/Flyouts.lua" },
}
-- Loading files or initializing a disabled module must not touch game APIs.
function CreateFrame() error("A disabled module created a frame") end
function hooksecurefunc() error("A disabled module installed a hook") end
-- The one exception: a disabled gamepad module listens through Blizzard's EventRegistry, without a frame, to take back its button labels.
local testing
EventRegistry = { RegisterFrameEventAndCallback = function(_, event)
    assert((testing == "gamepad" or testing == nil) and (event == "PLAYER_LOGIN" or event == "PLAYER_REGEN_ENABLED"), "A disabled module registered an event")
end }
for id, paths in pairs(files) do
    testing = id
    local ns = Registry()
    PyresinQoLDB = { modules = { [id] = false }, showFPS = false }
    for _, path in ipairs(paths) do assert(loadfile(path))("PyresinQoL", ns) end
    ns.InitializeModules()
    assert(not ns.ModulesNeedReload() and PyresinQoLDB.showFPS == false)
    PyresinQoLDB.modules[id] = true
    assert(ns.ModulesNeedReload(), "Enabling a module must require a reload")
    PyresinQoLDB.modules[id] = false
    assert(not ns.ModulesNeedReload(), "Reverting a toggle must cancel the reload requirement")
end

local ns = Registry()
local started = {}
PyresinQoLDB = { modules = { performance = false } }
for id, paths in pairs(files) do
    for _ = 1, #paths do
        ns.RegisterModule(id, function() started[id] = (started[id] or 0) + 1 end)
    end
end
ns.InitializeModules()
for id, paths in pairs(files) do
    assert(started[id] == (id ~= "performance" and id ~= "flyouts" and id ~= "quests" and #paths or nil))
end
assert(PyresinQoLDB.modules.flyouts == false and PyresinQoLDB.modules.quests == false, "Opt-in modules must start disabled")
assert(not ns.ModulesNeedReload())
PyresinQoLDB.modules.tooltips = false
assert(ns.ModulesNeedReload() and started.tooltips == #files.tooltips, "A toggle must not reinitialize running modules")

-- Boot the actual TOC with everything disabled; only the core event frame may exist.
ns = {}
local core, frameCount = nil, 0
function CreateFrame()
    frameCount = frameCount + 1
    assert(frameCount == 1, "Disabled modules must not create any runtime frames")
    core = { events = {} }
    function core:RegisterEvent(event) self.events[event] = true end
    function core:UnregisterEvent(event) self.events[event] = nil end
    function core:SetScript(_, callback) self.callback = callback end
    return core
end
testing = nil
PyresinQoLDB = nil -- SavedVariables become available only after the files are loaded.
for line in io.lines("PyresinQoL.toc") do
    if line:match("%.lua$") then assert(loadfile(line))("PyresinQoL", ns) end
end
local configured = 0
ns.InitializeSettings = function() configured = configured + 1 end
PyresinQoLDB = { modules = {}, showPerformance = false, performancePosition = { x = 12, y = 34 } }
for id in pairs(files) do PyresinQoLDB.modules[id] = false end
core.callback(core, "ADDON_LOADED", "OtherAddon")
assert(configured == 0)
core.callback(core, "ADDON_LOADED", "PyresinQoL")
assert(configured == 0 and frameCount == 1 and not core.events.ADDON_LOADED and core.events.PLAYER_LOGIN,
    "Settings wait for the addons listed under PyresinQoL")
local timers = 0
C_Timer = { After = function() timers = timers + 1 end }
core.callback(core, "PLAYER_LOGIN")
core.callback(core, "PLAYER_LOGIN")
assert(configured == 1 and frameCount == 1 and timers == 1, "One window, however often the event fires")
assert(not PyresinQoLDB.showFPS and not PyresinQoLDB.showLatency and PyresinQoLDB.showPerformance == nil)
assert(PyresinQoLDB.performancePosition.x == 12 and not ns.ModulesNeedReload())
assert(not ns.GetModule("unitFrames").UpdateTargetThreat and not ns.GetModule("tooltips").UpdateTooltips and not ns.GetModule("performance").performanceDisplay)
print("PASS: deferred module startup, isolated disabling, grouped target features, reload state and saved settings")

-- Every runtime and settings file must be present exactly once in the real manifest.
local seen, title, savedVariables = {}, nil, nil
for line in io.lines("PyresinQoL.toc") do
    title = line:match("^## Title: (.+)$") or title
    savedVariables = line:match("^## SavedVariables: ([^,]+)") or savedVariables
    if line:match("%.lua$") then
        assert(not seen[line], "Duplicate TOC entry: " .. line)
        seen[line] = true
        assert(loadfile(line))
    end
end
assert(title == "PyresinQoL" and savedVariables == "PyresinQoLDB")
assert(_G[savedVariables] == PyresinQoLDB, "The runtime database must match the saved variable in the TOC")
local order = { "gameMenu", "editMode", "performance", "dungeonMaps", "experience", "flightTimer", "quests", "unitFrames", "tooltips", "gamepad", "actionBars", "flyouts" }
assert(#ns.modules == #order)
for index, id in ipairs(order) do
    local module = ns.GetModule(id)
    assert(module == ns.modules[index], "Module identity and startup order must be stable")
    assert(type(module.buildSettings) == "function", "Missing settings builder: " .. id)
    for key in pairs(module) do
        assert(not key:match("^Update"), "Disabled modules must not export runtime callbacks")
    end
end
-- Legacy migration preserves explicit values, unknown keys and saved positions.
local position = { x = 10, y = -20 }
PyresinQoLDB = { showPerformance = true, showFPS = false, performancePosition = position, custom = "keep" }
ns.InitializeDatabase()
assert(PyresinQoLDB.showFPS == false and PyresinQoLDB.showLatency == true and PyresinQoLDB.showPerformance == nil)
assert(PyresinQoLDB.performancePosition == position and PyresinQoLDB.custom == "keep")
ns.InitializeDatabase()
assert(PyresinQoLDB.showFPS == false and PyresinQoLDB.showLatency == true)
print("PASS: TOC integrity, complete module/settings registration, shared interfaces, startup order and migration preservation")
