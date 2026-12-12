local function createRenderer(deps)
    local ui = deps.ui
    local id = deps.id
    local config = deps.config
    local Vector4 = deps.Vector4
    local addCleanup = deps.addCleanup
    local place = deps.place
    local addText = deps.addText
    local hookId = deps.hookId
    local trackControl = deps.trackControl
    local setControlsLocked = deps.setControlsLocked
    local rowTextLayout = deps.rowTextLayout
    local attachFullTextTooltip = deps.attachFullTextTooltip
    local truncateText = deps.truncateText
    local settingTitleY = deps.settingTitleY
    local settingRowHeight = deps.settingRowHeight
    local settingControlGap = deps.settingControlGap
    local sliderControlHeight = deps.sliderControlHeight
    local addRowBackground = deps.addRowBackground
    local ROW_GAP = deps.ROW_GAP
    local ROW_BASE_HEIGHT = deps.ROW_BASE_HEIGHT
    local COMPACT_CONTROL_ROW_HEIGHT = deps.COMPACT_CONTROL_ROW_HEIGHT
    local SECTION_ACCORDION_HEIGHT = deps.SECTION_ACCORDION_HEIGHT
    local DESCRIPTION_LINE_HEIGHT = deps.DESCRIPTION_LINE_HEIGHT
    local STACKED_CONTROL_GAP = deps.STACKED_CONTROL_GAP
    local SLIDER_DESCRIPTION_GAP = deps.SLIDER_DESCRIPTION_GAP
    local STACKED_ROW_BOTTOM_PADDING = deps.STACKED_ROW_BOTTOM_PADDING
    local SLIDER_CONTROL_HEIGHT = deps.SLIDER_CONTROL_HEIGHT
    local SLIDER_COMPACT_CONTROL_HEIGHT = deps.SLIDER_COMPACT_CONTROL_HEIGHT
    local SLIDER_BUTTON_WIDTH = deps.SLIDER_BUTTON_WIDTH
    local SLIDER_BUTTON_HEIGHT = deps.SLIDER_BUTTON_HEIGHT
    local SLIDER_BUTTON_GAP = deps.SLIDER_BUTTON_GAP
    local SLIDER_BUTTON_INSET = deps.SLIDER_BUTTON_INSET
    local INPUT_HEIGHT = deps.INPUT_HEIGHT
    local CONTROL_WIDTH = deps.CONTROL_WIDTH
    local CONTROL_RIGHT_INSET = deps.CONTROL_RIGHT_INSET
    local ROW_X = deps.ROW_X
    local ROW_TEXT_INSET = deps.ROW_TEXT_INSET
    local TEXT_CONTROL_GAP = deps.TEXT_CONTROL_GAP
    local ROW_COLOURS = deps.ROW_COLOURS
    local TITLE_COLOUR = deps.TITLE_COLOUR
    local DESCRIPTION_COLOUR = deps.DESCRIPTION_COLOUR
    local SECTION_HEADER_COLOUR = deps.SECTION_HEADER_COLOUR
    local SECTION_HEADER_TOP_BORDER = deps.SECTION_HEADER_TOP_BORDER
    local SECTION_HEADER_BOTTOM_BORDER = deps.SECTION_HEADER_BOTTOM_BORDER
    local SECTION_HEADER_TEXT = deps.SECTION_HEADER_TEXT
    local SECTION_HEADER_IDLE = deps.SECTION_HEADER_IDLE
    local SECTION_HEADER_HOVER = deps.SECTION_HEADER_HOVER

    local Validation = require("modules/validation")
    local AnchoredTooltip = require("modules/anchored_tooltip")
local function selectedOptionIndex(options, value)
    for index, option in ipairs(options) do
        if Validation.equalOption(option.value, value) then
            return index
        end
    end
end

local function renderDropdown(parent, setting, manager, y, controlX, controlWidth, state, optionOverride)
    local options = optionOverride or setting.definition.options
    local labels, values = {}, {}
    for index, option in ipairs(options) do
        local label = tostring(option.label)
        if labels[label] then
            label = label .. " (" .. tostring(index) .. ")"
        end
        labels[label] = index
        values[index] = option.value
    end

    local control = place(state, ui.List.new(parent), controlX, y)
    control.stylesheetID = id.StyleSheet.DROPDOWN_DEFAULT
    control:SetSize(controlWidth, 32)
    control.dropdownMaxVisibleEntries = optionOverride and math.min(#options, 8) or #options
    control.entryHeight = 24
    control:SetEntries(labels, selectedOptionIndex(options, setting:get()))

    local valueTooltip = AnchoredTooltip.attach(control, parent, "", state.modalParent)
    if valueTooltip then addCleanup(state, function() valueTooltip:Destroy() end) end
    local function refreshValueTooltip(value)
        if not valueTooltip then return end
        local index = selectedOptionIndex(options, value)
        local label = index and tostring(options[index].label) or ""
        local font = config.Font.MUSEO_SANS_13PT_REGULAR
        local ok, textWidth = pcall(function() return font:GetStringWidth(label, false) end)
        valueTooltip:SetText(ok and textWidth > controlWidth - 28 and label or "")
    end
    refreshValueTooltip(setting:get())

    local hook = hookId(manager, setting)
    local event = ui.Hook.ONSELECTIONCHANGED
    control:Subscribe(event, hook, function(_, entryId, selectionType)
        if state.controlsLocked then return end
        if selectionType == ui.SelectionChangeEvent.SELECTED then
            setting:set(values[entryId])
        end
    end)
    trackControl(state, control, event, hook)
    local refresh = function()
        control:SetEntries(labels, selectedOptionIndex(options, setting:get()))
        refreshValueTooltip(setting:get())
    end
    state.refreshers[#state.refreshers + 1] = refresh
    addCleanup(state, setting:subscribe(refresh))
end

local function getFontOptions(setting)
    local definition = setting.definition
    if definition.options then return definition.options end

    local options = {}
    local seen = {}
    local valueType = definition.valueType or "STRING"
    local function addFont(name, font)
        if font == nil then return end
        local fontName, fontId
        pcall(function()
            fontName = font.configName
            fontId = font.id
        end)
        fontName = fontName or name
        local value = valueType == "INT" and fontId or fontName
        if value == nil or seen[tostring(value)] then return end
        seen[tostring(value)] = true
        options[#options + 1] = { value = value, label = tostring(fontName):gsub("_", " ") }
    end

    -- id.Font is the enumerable source; config.Font itself is a proxy and may
    -- not expose its font names through pairs().
    for name, fontId in pairs(type(id.Font) == "table" and id.Font or {}) do
        if type(name) == "string" and type(fontId) == "number" then
            local ok, font = pcall(function() return config.Font.FromID(fontId) end)
            if ok then addFont(name, font) end
        end
    end

    -- Keep common fonts available on clients whose id.Font table is not enumerable.
    for _, name in ipairs({
        "MUSEO_SANS_11PT_REGULAR",
        "MUSEO_SANS_11PT_REGULAR_MULTILINE",
        "MUSEO_SANS_13PT_REGULAR",
        "MUSEO_SANS_15PT_REGULAR",
        "CINZEL_13PT_BOLD",
    }) do
        local ok, font = pcall(function() return config.Font[name] end)
        if ok then addFont(name, font) end
    end

    local currentValue = setting:get()
    local ok, currentFont = pcall(function()
        if valueType == "INT" then return config.Font.FromID(currentValue) end
        return config.Font[currentValue]
    end)
    if ok and currentFont then addFont(tostring(currentValue), currentFont) end

    table.sort(options, function(left, right) return left.label < right.label end)
    return options
end



    return { renderDropdown = renderDropdown, getFontOptions = getFontOptions }
end

return { create = createRenderer }
