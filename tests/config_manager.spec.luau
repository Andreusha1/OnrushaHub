-- Runs with standalone Luau; the runner inserts the exact production module.
local nativeTypeof = typeof
local function typeof(value) return type(value) == "table" and value.__kind or nativeTypeof(value) end
local Color3 = {}
function Color3.new(r, g, b) return { __kind = "Color3", R = r, G = g, B = b } end
local UDim2 = {}
function UDim2.new(xs, xo, ys, yo) return { __kind = "UDim2", X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } } end
local Enum = { KeyCode = { H = { __kind = "EnumItem", Name = "H", EnumType = "Enum.KeyCode" } } }
local fixtures = {}
local function serialize(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys, result = {}, {}
    for key in pairs(value) do table.insert(keys, key) end
    table.sort(keys, function(a,b) return tostring(a)<tostring(b) end)
    for _, key in ipairs(keys) do table.insert(result, tostring(key)..":"..serialize(value[key])) end
    return "{"..table.concat(result,",").."}"
end
local http = { JSONDecode = function(_, key) return fixtures[key] end, JSONEncode = function(_, value) return serialize(value) end }
local game = { GetService = function() return http end }
local __onrusha_modules = {}
-- PRODUCTION_MODULE
local Manager = __onrusha_modules["Core/ConfigManager"]()
local values = { toggle = false, slider = 10, color = Color3.new(0,0,0), protected = false }
local owner = { _components = {}, _settings = { ReducedMotion = false, WindowSize = { X = 960, Y = 605 } }, _ctx = { _scale = 0.96, WindowFrame = { Position = UDim2.new(0.5,0,0.5,0) } } }
local palette, themeName = { Accent = Color3.new(0,0,0) }, "Minimal"
owner.Theme = { GetName = function() return themeName end, Get = function() return palette end }
function owner:CreateTheme(_, value) palette = value end
function owner:SetTheme(value) themeName = value end
function owner:SetScale(value) self._ctx._scale = value end
function owner:SetPosition(value) self._ctx.WindowFrame.Position = value end
function owner:SetWindowSize(value) self._settings.WindowSize = value end
for id, value in pairs(values) do
    owner._components[id] = { Name = id, Type = id == "toggle" and "Toggle" or id == "slider" and "Slider" or "ColorPicker", _configurable = id ~= "protected", Get = function() return values[id] end, Set = function(_, nextValue) if id == "slider" and nextValue == 999 then error("simulated setter failure") end; values[id] = nextValue end }
end
local manager = Manager.new(owner)
fixtures.full = { Version = 1, Values = { toggle = true, slider = 25, color = { __onrushaType = "Color3", R = 1, G = 0, B = 0 }, protected = true }, Scale = 1.5, Position = { __onrushaType = "UDim2", XScale = 0.4, XOffset = 0, YScale = 0.5, YOffset = 0 }, Settings = { ReducedMotion = true }, Theme = "Minimal", ThemePalette = { Accent = { __onrushaType = "Color3", R = 0.5, G = 0.5, B = 0.5 } } }
local preview, failure = manager:Preview("full")
assert(preview, failure)
assert(#preview == 7, "Every changed control, palette color, scale, position and interface setting must be visible")
assert(values.toggle == false and values.slider == 10 and owner._settings.ReducedMotion == false, "Preview mutated current state")
assert(manager:MatchesPreview("full", preview), "Unchanged preview was invalidated")
values.slider = 11
assert(not manager:MatchesPreview("full", preview), "Stale current values must invalidate confirmation")
values.slider = 10
assert(manager:Import("full", "Reviewed"))
assert(values.toggle == true and values.slider == 25 and values.color.R == 1)
assert(values.protected == false, "Nonconfigurable controls were applied")
assert(owner._settings.ReducedMotion == true and owner._ctx._scale == 1.02)
assert(owner._ctx.WindowFrame.Position.X.Scale == 0.4 and palette.Accent.R == 0.5)
fixtures.invalid = { Values = { slider = "not a number" } }
assert(not manager:Import("invalid", "Bad"), "Incompatible values must be rejected")
fixtures.failure = { Values = { slider = 999 } }
local applied, applyError = manager:Import("failure", "Broken")
assert(not applied and string.find(applyError, "restored"), "Setter failure was reported as success")
assert(values.slider == 25, "Previous value was not restored")
fixtures.badVersion = { Version = 2, Values = {} }
assert(not manager:Preview("badVersion"))
fixtures.badColor = { Values = { color = { __onrushaType = "Color3", R = 9, G = 0, B = 0 } } }
assert(not manager:Preview("badColor"))
print("PASS: preview completeness, nonmutation, stale detection, typed import, protected controls, rollback, version/color validation")
