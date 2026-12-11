package.path = "./?.lua;./?/init.lua;" .. package.path

PersistentDB = {
    values = {
        ["example_plugin.enabled"] = false,
    },
}

function PersistentDB:CheckExists(key)
    return self.values[key] ~= nil
end

function PersistentDB:Get(key)
    return self.values[key]
end

function PersistentDB:Set(key, value)
    self.values[key] = value
    return true
end

function PersistentDB:GetBool(key) return self.values[key] end
function PersistentDB:SetBool(key, value) self.values[key] = value; return true end
function PersistentDB:GetString(key) return self.values[key] end
function PersistentDB:SetString(key, value) self.values[key] = value; return true end
function PersistentDB:GetInt(key) return self.values[key] end
function PersistentDB:SetInt(key, value) self.values[key] = value; return true end
function PersistentDB:GetFloat(key) return self.values[key] end
function PersistentDB:SetFloat(key, value) self.values[key] = value; return true end
function PersistentDB:GetStructuredData(key) return self.values[key] end
function PersistentDB:SetStructuredData(key, value) self.values[key] = value; return true end

ConfigLibrary = require("main")
local unsubscribed
local eventListeners = { existing_handler = function() end }
local existingHandler = eventListeners.existing_handler
Event = { SettingsLayerReady = {} }
function Event.SettingsLayerReady.Subscribe(id, callback)
    eventListeners[id] = callback
end
function Event.SettingsLayerReady.Unsubscribe(id)
    unsubscribed = id
    eventListeners[id] = nil
end

local settings = dofile("examples/basic_usage/main.lua")
assert(settings:get("enabled") == false)
assert(settings:get("mode") == "Balanced")
assert(PersistentDB.values["example_plugin.mode"] == "Balanced")
assert(settings:set("refresh_rate", 60))
assert(PersistentDB.values["example_plugin.refresh_rate"] == 60)
assert(settings:set("refresh_rate", "60") == false)
assert(PersistentDB.values["example_plugin.refresh_rate"] == 60)
local settingsHook
for hookId, callback in pairs(eventListeners) do
    if hookId ~= "existing_handler" then
        settingsHook = hookId
        assert(type(callback) == "function")
    end
end
assert(settingsHook:match("^configlib_example_plugin_%d+_settings_layer$") ~= nil)
assert(eventListeners.existing_handler == existingHandler)

id = {
    StyleSheet = {
        CHECKBOX_DEFAULT_RIGHT_ALIGNED = "checkbox",
        DROPDOWN_DEFAULT = "dropdown",
        INPUT_DEFAULT = "input",
    },
}
config = {
    Font = {
        MUSEO_SANS_13PT_REGULAR = { id = "title" },
        MUSEO_SANS_11PT_REGULAR = { id = "description" },
    },
}
Vector4 = { new = function(...) return { ... } end }

local function newControl(parent, kind)
    local control = { kind = kind, parent = parent }
    function control:SetPos(x, y) self.x, self.y = x, y end
    function control:SetSize(width, height) self.width, self.height = width, height end
    function control:Subscribe(event, hook, callback)
        self.event, self.hook, self.callback = event, hook, callback
    end
    function control:Unsubscribe() self.unsubscribed = true end
    function control:Destroy() self.destroyed = true end
    function control:SetEntries(entries, selected) self.entries, self.selected = entries, selected end
    function control:Setup() end
    parent.children[#parent.children + 1] = control
    return control
end

ui = {
    Hook = {
        ONBUTTONPRESSED = "button",
        ONSELECTIONCHANGED = "selection",
        ONCONTENTCHANGED = "content",
    },
    CheckAlignMode = { RIGHT = "right" },
    SelectionChangeEvent = { SELECTED = "selected" },
    InputFieldFilterMode = { NONE = "none", NUMERIC = "numeric" },
    TextContentVisibilityMode = { VISIBLE = "visible" },
    Text = { new = function(parent) return newControl(parent, "text") end },
    Check = { new = function(parent) return newControl(parent, "check") end },
    List = { new = function(parent) return newControl(parent, "list") end },
    InputField = { new = function(parent) return newControl(parent, "input") end },
}

local parent = { width = 460, children = {} }
eventListeners[settingsHook]({ component = parent })
assert(#parent.children == 8)

local controlsByType = {}
for _, control in ipairs(parent.children) do
    controlsByType[control.kind] = controlsByType[control.kind] or {}
    table.insert(controlsByType[control.kind], control)
end
local modeControl = controlsByType.list[1]
local refreshControl = controlsByType.input[1]
local enabledControl = controlsByType.check[1]
assert(modeControl.selected == 1)
modeControl.callback(modeControl, 2, ui.SelectionChangeEvent.SELECTED)
assert(settings:get("mode") == "Fast")
refreshControl.callback(refreshControl, nil, "45")
assert(settings:get("refresh_rate") == 45)
enabledControl.callback(enabledControl, true)
assert(settings:get("enabled") == true)

PluginShutdown()
assert(unsubscribed == settingsHook)
assert(eventListeners.existing_handler == existingHandler)
for _, control in ipairs(parent.children) do
    assert(control.destroyed == true)
end

print("RS3 example plugin integration passed")
