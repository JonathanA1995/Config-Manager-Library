-- The build bundles ConfigLibrary modules into this plugin so it owns its UI
-- components, SettingsLayerReady event, and PersistentDB access.
local Config = require("modules/config_library")

local settings = Config.create({
    id = "example_plugin",
    name = "ConfigManager Example",
})

local appearance = settings:section("appearance", {
    name = "Appearance",
    position = 1,
})

local enabled = settings:register({
    id = "enabled",
    name = "Checkbox Type",
    description = "A Boolean value that can be checked or unchecked.",
    type = Config.Type.CHECKBOX,
    default = true,
    position = 0,
    onChange = function(newValue, oldValue)
        print("Enabled changed:", oldValue, "->", newValue)
    end,
})

settings:register({
    id = "mode",
    name = "Dropdown Type",
    description = "A String value selected from three dropdown options.",
    type = Config.Type.DROPDOWN,
    options = { "Balanced", "Fast", "Detailed" },
    default = "Balanced",
    position = 1,
})

settings:register({
    id = "refresh_rate",
    name = "Input Type",
    description = "An Int value constrained to values from 1 to 300.",
    type = Config.Type.INPUT,
    valueType = Config.ValueType.INT,
    default = 30,
    min = 1,
    max = 300,
    showErrors = true,
    errorMessages = {
        invalid = "Enter a whole number.",
        min = "Enter {min} or more.",
        max = "Enter no more than {max}.",
    },
    position = 2,
})

settings:register({
    id = "pattern_input",
    name = "Pattern Input Type",
    description = "Accepts letters and numbers only.",
    type = Config.Type.INPUT,
    valueType = Config.ValueType.STRING,
    default = "Example123",
    regex = "^[%a%d]+$",
    placeholder = "Letters and numbers",
    minLength = 3,
    maxLength = 24,
    showErrors = true,
    errorMessages = {
        regex = "Use letters and numbers only.",
        minLength = "Use at least {minLength} characters.",
        maxLength = "Use no more than {maxLength} characters.",
    },
    position = 3,
})

appearance:register({
    id = "highlight_colour",
    name = "Colour Type",
    description = "An RGBA colour value with channels from 0 to 1.",
    type = Config.Type.COLOUR,
    default = { r = 0.25, g = 0.65, b = 0.9, a = 1 },
    position = 4,
})

appearance:register({
    id = "label_font",
    name = "Font Type",
    description = "A font control using the supported font names.",
    type = Config.Type.FONT,
    valueType = Config.ValueType.STRING,
    default = "MUSEO_SANS_13PT_REGULAR",
    position = 5,
})

settings:register({
    id = "long_description_mode",
    name = "Long Description Type",
    description = "This three-line description demonstrates the stacked control layout.<br>When a description needs three or more lines beside its control, it uses the full row width.<br>The dropdown moves below the description so both remain easy to read.",
    type = Config.Type.DROPDOWN,
    options = { "Inline", "Below" },
    default = "Below",
    position = 6,
})

settings:register({
    id = "jumping_slider",
    name = "Jumping Slider Type",
    description = "An integer slider that moves in steps of 10.",
    type = Config.Type.SLIDER,
    valueType = Config.ValueType.INT,
    min = 0,
    max = 100,
    step = 10,
    default = 50,
    showValues = true,
    position = 7,
})

settings:register({
    id = "free_range_slider",
    name = "Free Range Slider Type",
    description = "A fine-grained slider; omitting step gives it a 0.001 range resolution.",
    type = Config.Type.SLIDER,
    valueType = Config.ValueType.FLOAT,
    min = 0,
    max = 1,
    default = 0.5,
    showButtons = true,
    position = 8,
})

settings:onChange(function(settingId, newValue)
    print("Setting changed:", settingId, newValue)
end)

print("ConfigManager example plugin loaded:", enabled:get())

local unsubscribeSettingsLayer, attachError = settings:attachSettingsLayer()
if not unsubscribeSettingsLayer then
    print(attachError)
end

function PluginShutdown()
    settings:destroy()
end

return settings
