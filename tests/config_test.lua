package.path = "./?.lua;./?/init.lua;" .. package.path

local Config = require("main")
local passed = 0

local function equal(actual, expected, message)
    assert(actual == expected, (message or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function test(name, run)
    run()
    passed = passed + 1
    print("ok - " .. name)
end

local function memoryStore(seed)
    local values = seed or {}
    return {
        values = values,
        has = function(self, key) return self.values[key] ~= nil end,
        get = function(self, key) return self.values[key] end,
        set = function(self, key, value) self.values[key] = value; return true end,
    }
end

test("registration inserts defaults and loads saved values", function()
    local store = memoryStore({ ["test.saved"] = 17 })
    local manager = Config.create({ id = "test", storage = store })
    local fresh = manager:register({ id = "fresh", type = "CHECKBOX", default = true })
    local saved = manager:register({ id = "saved", type = "INPUT", valueType = "INT", default = 5 })
    equal(fresh:get(), true)
    equal(store.values["test.fresh"], true)
    equal(saved:get(), 17)
    equal(store.values["test.saved"], 17)
    equal(manager:register({ id = "saved", type = "INPUT", valueType = "INT", default = 8 }), saved, "duplicate registration")
end)

test("PersistentDB adapter uses matching typed accessors", function()
    local original = PersistentDB
    local db = { values = { ["db.existing"] = 4 } }
    function db:CheckExists(key) return self.values[key] ~= nil end
    for _, suffix in ipairs({ "Bool", "Int", "Float", "String", "StructuredData" }) do
        local getter = "Get" .. suffix
        local setter = "Set" .. suffix
        db[getter] = function(self, key) return self.values[key] end
        db[setter] = function(self, key, value) self.values[key] = value; return true end
    end
    PersistentDB = db
    local manager = Config.create({ id = "db" })
    local existing = manager:register({ id = "existing", type = "INPUT", valueType = "INT", default = 1 })
    local enabled = manager:register({ id = "enabled", type = "CHECKBOX", default = true })
    local colour = manager:register({ id = "colour", type = "COLOUR", default = { r = 0, g = 0.5, b = 1, a = 1 } })
    equal(existing:get(), 4)
    equal(enabled:get(), true)
    equal(db.values["db.enabled"], true)
    equal(colour:get().g, 0.5)
    existing:set(8)
    equal(db.values["db.existing"], 8)
    PersistentDB = original
end)

test("typed updates reject invalid values without changing storage", function()
    local store = memoryStore()
    local manager = Config.create({ id = "types", storage = store })
    local rate = manager:register({ id = "rate", type = "INPUT", valueType = "INT", default = 30, min = 1, max = 100 })
    local ok = rate:set("50")
    equal(ok, false)
    equal(rate:get(), 30)
    equal(store.values["types.rate"], 30)
    equal(rate:set(50.5), false)
    equal(rate:set(101), false)
    equal(rate:set(50), true)
    equal(rate:get(), 50)
end)

test("registration rejects invalid definitions", function()
    local manager = Config.create({ id = "invalid", storage = memoryStore() })
    equal(manager:register({ id = "bad", type = "INPUT", valueType = "INT", default = "3" }), nil)
    equal(manager:register({ id = "missing_value_type", type = Config.Type.INPUT, default = 3 }), nil)
    equal(manager:register({ id = "default_out_of_range", type = Config.Type.INPUT, valueType = Config.ValueType.INT, default = 0, min = 1, max = 10 }), nil)
    equal(manager:register({ id = "range", type = "INPUT", valueType = "INT", default = 3, min = 5, max = 1 }), nil)
    equal(manager:register({ id = "choice", type = "DROPDOWN", options = { "a", "b" }, default = "c" }), nil)
    equal(manager:register({ id = "unsupported", type = "TEXTBOX", default = "x" }), nil)
    local typed = manager:register({ id = "constant", type = Config.Type.INPUT, valueType = Config.ValueType.INT, default = 4 })
    equal(typed:get(), 4)

    local definitionsWithoutDefaults = {
        { id = "missing_checkbox_default", type = Config.Type.CHECKBOX },
        { id = "missing_input_default", type = Config.Type.INPUT, valueType = Config.ValueType.INT },
        { id = "missing_dropdown_default", type = Config.Type.DROPDOWN, options = { "a", "b" } },
        { id = "missing_colour_default", type = Config.Type.COLOUR },
        { id = "missing_font_default", type = Config.Type.FONT, valueType = Config.ValueType.INT },
        { id = "missing_custom_default", type = Config.Type.CUSTOM, valueType = Config.ValueType.BOOLEAN },
    }
    for _, definition in ipairs(definitionsWithoutDefaults) do
        equal(manager:register(definition), nil, definition.id .. " must require a default")
    end

    local mismatchedDefaults = {
        { id = "bad_checkbox_default", type = Config.Type.CHECKBOX, default = "true" },
        { id = "bad_input_default", type = Config.Type.INPUT, valueType = Config.ValueType.INT, default = 1.5 },
        { id = "bad_dropdown_default", type = Config.Type.DROPDOWN, options = { "a", "b" }, default = 1 },
        { id = "bad_colour_default", type = Config.Type.COLOUR, default = "blue" },
        { id = "bad_font_default", type = Config.Type.FONT, valueType = Config.ValueType.INT, options = { 1, 2 }, default = "1" },
        { id = "bad_custom_default", type = Config.Type.CUSTOM, valueType = Config.ValueType.BOOLEAN, default = 1 },
    }
    for _, definition in ipairs(mismatchedDefaults) do
        equal(manager:register(definition), nil, definition.id .. " must match its declared type")
    end

    local validFalse = manager:register({ id = "false_default", type = Config.Type.CHECKBOX, default = false })
    equal(validFalse:get(), false, "false is a valid boolean default")
end)

test("malformed saved values fall back to defaults", function()
    local store = memoryStore({ ["malformed.rate"] = "wrong" })
    local manager = Config.create({ id = "malformed", storage = store })
    local rate = manager:register({ id = "rate", type = "INPUT", valueType = "INT", default = 12 })
    equal(rate:get(), 12)
    equal(store.values["malformed.rate"], 12)
end)

test("reset persists defaults and notifies callbacks with old and new values", function()
    local manager = Config.create({ id = "reset", storage = memoryStore() })
    local seen = {}
    local setting = manager:register({ id = "enabled", type = "CHECKBOX", default = true })
    setting:onChange(function(newValue, oldValue) seen[#seen + 1] = { newValue, oldValue } end)
    manager:onChange(function(id, newValue, oldValue) seen[#seen + 1] = { id, newValue, oldValue } end)
    setting:set(false)
    setting:reset()
    setting:reset()
    equal(#seen, 4)
    equal(seen[1][1], false)
    equal(seen[1][2], true)
    equal(seen[2][1], "enabled")
    equal(seen[3][1], true)
    equal(seen[3][2], false)
    equal(seen[4][1], "enabled")
end)

test("custom renderers use the shared setting update pipeline", function()
    local store = memoryStore()
    local rendered, changed, cleaned = nil, nil, 0
    local manager = Config.create({
        id = "render",
        storage = store,
        renderers = {
            INPUT = function(container, setting)
                rendered = { container, setting:get() }
                local unsubscribe = setting:subscribe(function(value) changed = value end)
                return function() unsubscribe(); cleaned = cleaned + 1 end
            end,
        },
    })
    local setting = manager:register({ id = "opacity", type = "INPUT", valueType = "FLOAT", default = 0.75, min = 0, max = 1 })
    equal(manager:render("panel"), true)
    equal(rendered[1], "panel")
    equal(rendered[2], 0.75)
    setting:set(0.5)
    equal(changed, 0.5)
    equal(store.values["render.opacity"], 0.5)
    equal(setting:set("invalid"), false)
    manager:render("panel again")
    equal(cleaned, 1)
    manager:destroy()
    equal(cleaned, 2)

    local originalUi = ui
    local originalId, originalConfig, originalVector4 = id, config, Vector4
    local box, check
    id = { StyleSheet = { DEFAULT = "default", CHECKBOX_DEFAULT_RIGHT_ALIGNED = "check" } }
    config = {
        Font = {
            MUSEO_SANS_13PT_REGULAR = { id = "title" },
            MUSEO_SANS_11PT_REGULAR = { id = "description" },
        },
    }
    Vector4 = { new = function(...) return { ... } end }
    ui = {
        Hook = { ONBUTTONPRESSED = "pressed" },
        CheckAlignMode = { RIGHT = "right" },
        GroupBoxHeaderAlignMode = { LEFT = "left" },
        GroupBox = { new = function()
            box = { headerText = {} }
            function box:SetPos(x, y) self.x, self.y = x, y end
            function box:SetSize(width, height) self.width, self.height = width, height end
            function box:SetHeaderLayout() end
            function box:Destroy() self.destroyed = true end
            return box
        end },
        Check = { new = function()
            check = {}
            function check:SetPos() end
            function check:SetSize() end
            function check:Subscribe(_, _, callback) self.callback = callback end
            function check:Unsubscribe() end
            function check:Destroy() self.destroyed = true end
            return check
        end },
    }
    local nativeStore = memoryStore()
    local native = Config.create({ id = "native", storage = nativeStore })
    local nativeSetting = native:register({ id = "enabled", name = "Enabled", type = "CHECKBOX", default = true })
    equal(native:render({ width = 300 }), true)
    equal(box.headerText.content, "Enabled")
    check.callback(check, false)
    equal(nativeSetting:get(), false)
    equal(nativeStore.values["native.enabled"], false)
    nativeSetting:set(true)
    equal(check.value, true)
    native:destroy()
    equal(check.destroyed, true)
    equal(box.destroyed, true)
    ui = originalUi
    id, config, Vector4 = originalId, originalConfig, originalVector4
end)

test("dropdowns, colours, fonts, sections, and ordering retain their values", function()
    local manager = Config.create({ id = "types", storage = memoryStore() })
    local section = manager:section("appearance", { name = "Appearance", position = 1 })
    local theme = section:register({ id = "theme", type = "DROPDOWN", options = { Dark = "dark", Light = "light" }, default = "dark", position = 2 })
    local color = manager:register({ id = "tint", type = "COLOUR", default = { r = 0.2, g = 0.3, b = 0.4, a = 1 }, position = 0 })
    local font = manager:register({ id = "font", type = "FONT", valueType = "INT", options = { 1, 2 }, default = 1 })
    equal(theme:set("light"), true)
    equal(theme:set("missing"), false)
    equal(color:get().b, 0.4)
    equal(color:set({ r = 2, g = 0, b = 0, a = 1 }), false)
    equal(font:set(3), false)
    equal(section:getSettings()[1], theme)
    equal(manager:getSettings()[1], color)
end)

print("passed " .. passed .. " ConfigLibrary tests")
