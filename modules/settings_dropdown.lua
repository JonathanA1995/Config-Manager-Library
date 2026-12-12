local function createRenderer(deps)
    local ui = deps.ui
    local id = deps.id
    local config = deps.config
    local addCleanup = deps.addCleanup
    local place = deps.place
    local hookId = deps.hookId
    local trackControl = deps.trackControl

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
