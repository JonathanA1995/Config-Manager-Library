local Renderers = {}
local Validation = require("modules/validation")
local SliderValues = require("modules/slider_values")
local SliderDrag = require("modules/slider_drag")
local SliderButtons = require("modules/slider_buttons")
local SliderLabels = require("modules/slider_labels")

local SLIDER_HEIGHT = 50
local SLIDER_COMPACT_HEIGHT = 32
local SLIDER_BUTTON_WIDTH = 16
local SLIDER_BUTTON_HEIGHT = 16
local SLIDER_BUTTON_GAP = 4
local SLIDER_BUTTON_INSET = 8
local SLIDER_LABEL_COLOUR = Vector4.new(219 / 255, 207 / 255, 199 / 255, 1.0)

local function copyTable(source)
    local result = {}
    for key, value in pairs(source) do
        result[key] = value
    end
    return result
end

local function uiFor(context)
    return context.ui or ui
end

-- The library owns setting-box layout; callers can supply a host-specific box.
function Renderers.createSettingBox(parent, definition, setting, context, index)
    if type(context.createSettingBox) == "function" then
        return context.createSettingBox(parent, definition, setting), context, false
    end
    local uiApi = uiFor(context)
    if type(uiApi) ~= "table" or not uiApi.GroupBox then
        return parent, context, false
    end

    local layout = context.boxLayout or {}
    local width = layout.width or parent.width or 360
    local hasTitle = type(definition.name) == "string" and definition.name ~= ""
    local hasDescription = type(definition.description) == "string" and definition.description ~= ""
    local isSlider = definition.type == "SLIDER"
    local sliderHeight = definition.showValues == true and SLIDER_HEIGHT or SLIDER_COMPACT_HEIGHT
    local sliderBoxHeight = sliderHeight + 50
    local height = layout.height or (hasDescription and (isSlider and sliderBoxHeight or 82)
        or (isSlider and (sliderHeight + 38) or 58))
    local spacing = layout.spacing or 7

    local box = uiApi.GroupBox.new(parent)
    box:SetPos(layout.x or 0, (layout.y or 0) + (index - 1) * (height + spacing))
    box:SetSize(width, height)
    box.stylesheetID = layout.stylesheetID or id.StyleSheet.DEFAULT

    local top = layout.padding or 8
    if hasTitle then
        local headerWidth = math.min(255, math.max(0, width - top * 2))
        box:SetHeaderLayout(headerWidth, 22, top, 0, uiApi.GroupBoxHeaderAlignMode.LEFT)
        box.headerText.content = definition.name
        box.headerText.font = context.titleFont or config.Font.MUSEO_SANS_13PT_REGULAR.id
        box.headerText.colour = context.titleColour or Vector4.new(0.86, 0.81, 0.77, 1.0)
        top = top + 22
    end

    if hasDescription then
        local description = uiApi.Text.new(box)
        local descriptionY = hasTitle and 20 or top
        description:SetPos(top, descriptionY)
        description:SetSize(width - top * 2, 18)
        description.content = definition.description
        description.font = context.descriptionFont or config.Font.MUSEO_SANS_11PT_REGULAR.id
        description.colour = context.descriptionColour or Vector4.new(0.78, 0.74, 0.70, 1.0)
        description.isShadowed = true
        top = hasTitle and 42 or 28
    end

    local settingContext = copyTable(context)
    local controlLayout = copyTable(layout.control or {})
    controlLayout.x = controlLayout.x or 8
    controlLayout.y = controlLayout.y or top
    controlLayout.width = controlLayout.width or width - 16
    controlLayout.height = controlLayout.height or (isSlider and sliderHeight or 28)
    settingContext.controlLayout = controlLayout

    return box, settingContext, true
end

function Renderers.destroySettingBox(box, context, setting)
    if type(context.destroySettingBox) == "function" then
        return context.destroySettingBox(box, setting)
    end
    if box ~= nil and type(box.Destroy) == "function" then
        box:Destroy()
    end
end

local function hookId(setting)
    return "configlib_" .. setting.manager.id .. "_" .. setting:getId()
end

-- RS3 native controls
local function applyLayout(control, parent, context)
    local layout = context.controlLayout or {}
    local width = layout.width or parent.width or 180
    local height = layout.height or 32

    control:SetPos(layout.x or 0, layout.y or 0)
    control:SetSize(width, height)
    if layout.stylesheetID ~= nil then
        control.stylesheetID = layout.stylesheetID
    end
end

local function controlStyle(context, defaultStyle)
    local layout = context.controlLayout or {}
    return layout.stylesheetID or defaultStyle
end

local function cleanupControl(control, event, hook, unsubscribe)
    return function()
        unsubscribe()
        control:Unsubscribe(event, hook)
        control:Destroy()
    end
end

local function isNumericValueType(valueType)
    return valueType == "INT" or valueType == "FLOAT" or valueType == "DOUBLE"
end

local function renderInput(parent, setting, context, initialValue)
    local uiApi = uiFor(context)
    assert(type(uiApi) == "table" and uiApi.InputField, "RS3 ui.InputField is unavailable")

    local control = uiApi.InputField.new(parent)
    applyLayout(control, parent, context)
    control.stylesheetID = controlStyle(context, id.StyleSheet.INPUT_DEFAULT)
    control.content = initialValue

    local valueType = setting.definition.valueType
    local inputFilter = uiApi.InputFieldFilterMode.NONE
    if valueType == "INT" then
        inputFilter = uiApi.InputFieldFilterMode.NUMERIC
    end
    control:Setup(uiApi.TextContentVisibilityMode.VISIBLE, inputFilter, 0)

    local event = uiApi.Hook.ONCONTENTCHANGED
    local hook = hookId(setting)
    control:Subscribe(event, hook, function(_, _, content)
        local value = content
        if isNumericValueType(valueType) then
            value = tonumber(content)
        end

        local ok = setting:set(value)
        if not ok then
            control.content = tostring(setting:get())
        end
    end)

    local unsubscribe = setting:subscribe(function(value)
        control.content = tostring(value)
    end)
    return cleanupControl(control, event, hook, unsubscribe)
end

local function renderSlider(parent, setting, context)
    local uiApi = uiFor(context)
    assert(type(uiApi) == "table" and uiApi.Slider, "RS3 ui.Slider is unavailable")

    local control = uiApi.Slider.new(parent)
    applyLayout(control, parent, context)
    local definition = setting.definition
    local sliderHeight = definition.showValues == true and SLIDER_HEIGHT or SLIDER_COMPACT_HEIGHT
    control:SetHeight(math.max(sliderHeight, control.height or 0))
    control.stylesheetID = controlStyle(context, id.StyleSheet.SLIDER_DEFAULT)
    local showButtons = definition.showButtons ~= false
    local totalWidth = control.width
    local controlX = control.x
    local controlY = control.y
    local buttonSpace = showButtons and (SLIDER_BUTTON_WIDTH * 2 + SLIDER_BUTTON_GAP * 2) or 0
    local sliderX = controlX + (showButtons and (SLIDER_BUTTON_WIDTH + SLIDER_BUTTON_GAP) or 0)
    local sliderWidth = math.max(1, totalWidth - buttonSpace)
    control:SetPos(sliderX, controlY)
    control:SetWidth(sliderWidth)

    local minValue, maxValue, currentValue, scale, increment, err =
        SliderValues.toUiRange(definition, setting:get())
    assert(not err, err)
    assert(control:Setup(minValue, maxValue, currentValue, scale, increment),
        "could not configure slider '" .. setting:getId() .. "'")
    if definition.step == nil and control.notchSprite then
        control.notchSprite.alpha = 0
    end
    SliderLabels.configure(control, definition.showValues,
        context.descriptionColour or SLIDER_LABEL_COLOUR)

    local buttonCleanups = {}
    if showButtons then
        local buttonY = controlY + math.floor((control.height - SLIDER_BUTTON_HEIGHT) / 2)
        local function addStepButton(x, direction, suffix)
            local buttonHook = hookId(setting) .. "_" .. suffix
            local button, cleanupButton = SliderButtons.create(uiApi, parent,
                direction, buttonHook, function()
                setting:set(SliderValues.adjust(definition, setting:get(), direction))
            end)
            button:SetPos(x, buttonY)
            buttonCleanups[#buttonCleanups + 1] = cleanupButton
        end
        addStepButton(controlX + SLIDER_BUTTON_INSET,
            -1, "decrease")
        addStepButton(control.x + sliderWidth + SLIDER_BUTTON_GAP - SLIDER_BUTTON_INSET,
            1, "increase")
    end

    local event = uiApi.Hook.ONSELECTIONCHANGED
    local hook = hookId(setting)
    local changingFromSlider = false
    local refreshDrag
    local function updateSetting(value)
        changingFromSlider = true
        local ok = setting:set(value)
        changingFromSlider = false
        local _, _, savedValue = SliderValues.toUiRange(setting.definition, setting:get())
        control:SetValue(savedValue, false)
        SliderLabels.configure(control, definition.showValues,
            context.descriptionColour or SLIDER_LABEL_COLOUR)
        if refreshDrag then refreshDrag() end
        return ok
    end
    control:Subscribe(event, hook, function(component, entryId, selectedStatus)
        if selectedStatus == 0 then return end
        local rawValue = entryId or component.value
        local value = SliderValues.fromUiValue(rawValue, scale)
        updateSetting(value)
    end)
    local unbindDrag
    unbindDrag, refreshDrag = SliderDrag.bind(uiApi, parent, control, definition,
        updateSetting, hookId(setting))

    local unsubscribe = setting:subscribe(function(value)
        if changingFromSlider then return end
        local _, _, savedValue = SliderValues.toUiRange(setting.definition, value)
        control:SetValue(savedValue, false)
        SliderLabels.configure(control, definition.showValues,
            context.descriptionColour or SLIDER_LABEL_COLOUR)
        if refreshDrag then refreshDrag() end
    end)
    local cleanup = cleanupControl(control, event, hook, unsubscribe)
    return function()
        unbindDrag()
        cleanup()
        for _, cleanupButton in ipairs(buttonCleanups) do cleanupButton() end
    end
end

local function renderCheckbox(parent, setting, context)
    local uiApi = uiFor(context)
    assert(type(uiApi) == "table" and uiApi.Check, "RS3 ui.Check is unavailable")

    local control = uiApi.Check.new(parent)
    applyLayout(control, parent, context)
    control.stylesheetID = controlStyle(context, id.StyleSheet.CHECKBOX_DEFAULT_RIGHT_ALIGNED)
    control.label = setting.definition.name or setting:getId()
    control.value = setting:get()
    control.alignment = uiApi.CheckAlignMode.RIGHT
    control.buttonSize = 20

    local event = uiApi.Hook.ONBUTTONPRESSED
    local hook = hookId(setting)
    control:Subscribe(event, hook, function(_, ticked)
        local ok = setting:set(ticked == true or ticked == 1)
        if not ok then
            control.value = setting:get()
        end
    end)

    local unsubscribe = setting:subscribe(function(value)
        control.value = value
    end)
    return cleanupControl(control, event, hook, unsubscribe)
end

local function selectedOptionIndex(options, value)
    for index, option in ipairs(options) do
        if Validation.equalOption(option.value, value) then
            return index
        end
    end
end

local function renderDropdown(parent, setting, context)
    local uiApi = uiFor(context)
    assert(type(uiApi) == "table" and uiApi.List, "RS3 ui.List is unavailable")

    local options = setting.definition.options
    local control = uiApi.List.new(parent)
    applyLayout(control, parent, context)
    control.stylesheetID = controlStyle(context, id.StyleSheet.DROPDOWN_DEFAULT)
    control.dropdownMaxVisibleEntries = context.dropdownMaxVisibleEntries or #options
    control.entryHeight = context.entryHeight or 24

    local labels, values = {}, {}
    for index, option in ipairs(options) do
        local label = tostring(option.label)
        if labels[label] then
            label = label .. " (" .. tostring(index) .. ")"
        end
        labels[label] = index
        values[index] = option.value
    end
    control:SetEntries(labels, selectedOptionIndex(options, setting:get()))

    local event = uiApi.Hook.ONSELECTIONCHANGED
    local hook = hookId(setting)
    control:Subscribe(event, hook, function(_, entryId, selectionType)
        if uiApi.SelectionChangeEvent and selectionType ~= uiApi.SelectionChangeEvent.SELECTED then
            return
        end

        local ok = setting:set(values[entryId])
        if not ok then
            control:SetEntries(labels, selectedOptionIndex(options, setting:get()))
        end
    end)

    local unsubscribe = setting:subscribe(function(value)
        control:SetEntries(labels, selectedOptionIndex(options, value))
    end)
    return cleanupControl(control, event, hook, unsubscribe)
end

local function formatColour(value)
    local red = math.floor(value.r * 255 + 0.5)
    local green = math.floor(value.g * 255 + 0.5)
    local blue = math.floor(value.b * 255 + 0.5)
    local alpha = math.floor(value.a * 255 + 0.5)
    return string.format("#%02X%02X%02X%02X", red, green, blue, alpha)
end

local function parseColour(text)
    local hex = text:match("^#?(%x%x%x%x%x%x%x%x)$")
    if not hex then
        return nil
    end

    return {
        r = tonumber(hex:sub(1, 2), 16) / 255,
        g = tonumber(hex:sub(3, 4), 16) / 255,
        b = tonumber(hex:sub(5, 6), 16) / 255,
        a = tonumber(hex:sub(7, 8), 16) / 255,
    }
end

local function renderColour(parent, setting, context)
    local uiApi = uiFor(context)
    assert(type(uiApi) == "table" and uiApi.InputField, "RS3 ui.InputField is unavailable")

    local control = uiApi.InputField.new(parent)
    applyLayout(control, parent, context)
    control.stylesheetID = controlStyle(context, id.StyleSheet.INPUT_DEFAULT)
    control.content = formatColour(setting:get())
    control:Setup(uiApi.TextContentVisibilityMode.VISIBLE, uiApi.InputFieldFilterMode.NONE, 0)

    local event = uiApi.Hook.ONCONTENTCHANGED
    local hook = hookId(setting)
    control:Subscribe(event, hook, function(_, _, content)
        local value = parseColour(content)
        if value and setting:set(value) then
            return
        end
        control.content = formatColour(setting:get())
    end)

    local unsubscribe = setting:subscribe(function(value)
        control.content = formatColour(value)
    end)
    return cleanupControl(control, event, hook, unsubscribe)
end

local function renderFont(parent, setting, context)
    if setting.definition.options then
        return renderDropdown(parent, setting, context)
    end
    return renderInput(parent, setting, context, tostring(setting:get()))
end

Renderers.default = {
    INPUT = function(parent, setting, context)
        return renderInput(parent, setting, context, tostring(setting:get()))
    end,
    DROPDOWN = renderDropdown,
    SLIDER = renderSlider,
    CHECKBOX = renderCheckbox,
    COLOUR = renderColour,
    FONT = renderFont,
}

return Renderers
