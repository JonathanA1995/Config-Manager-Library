local Validation = require("modules/validation")
local Localization = require("modules/localization")
local FancyButton = require("modules/fancy_button")
local AnchoredTooltip = require("modules/anchored_tooltip")
local ColourPicker = require("modules/colour_picker")
local SliderValues = require("modules/slider_values")
local SliderDrag = require("modules/slider_drag")
local SliderButtons = require("modules/slider_buttons")
local SliderLabels = require("modules/slider_labels")

local SettingsUI = {}
local scrollTo

local ROW_GAP = 0
local ROW_BASE_HEIGHT = 46
local COMPACT_ROW_HEIGHT = 32
local COMPACT_CONTROL_ROW_HEIGHT = 40
local HEADER_HEIGHT = 39
local DIVIDER_X = 4
local DIVIDER_WIDTH = 582
local DIVIDER_Y = 32
local MAX_WINDOW_HEIGHT_INCREASE = 280
local WINDOW_EDGE_PADDING = 4
local DESCRIPTION_LINE_HEIGHT = 15
local STACKED_CONTROL_GAP = 6
local SLIDER_DESCRIPTION_GAP = 0
local STACKED_ROW_BOTTOM_PADDING = 5
local SLIDER_CONTROL_HEIGHT = 50
local SLIDER_COMPACT_CONTROL_HEIGHT = 32
local SLIDER_BUTTON_WIDTH = 16
local SLIDER_BUTTON_HEIGHT = 16
local SLIDER_BUTTON_GAP = 4
local SLIDER_BUTTON_INSET = 8
local CONTROL_WIDTH = 150
local CONTROL_RIGHT_INSET = 12
local SCROLL_STEP = 42
local ROW_X = 0
local SCROLLBAR_GUTTER = 8

local ROW_COLOURS = {
    Vector4.new(46 / 255, 40 / 255, 37 / 255, 1.0),
    Vector4.new(53 / 255, 46 / 255, 42 / 255, 1.0),
}
local TITLE_COLOUR = Vector4.new(180 / 255, 160 / 255, 146 / 255, 1.0)
local DESCRIPTION_COLOUR = Vector4.new(219 / 255, 207 / 255, 199 / 255, 1.0)
local SCROLL_TRACK_COLOUR = Vector4.new(32 / 255, 28 / 255, 26 / 255, 1.0)
local SCROLL_THUMB_COLOUR = Vector4.new(180 / 255, 160 / 255, 146 / 255, 1.0)
local DIVIDER_COLOURS = {
    Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1.0),
    Vector4.new(0x9A / 255, 0x7E / 255, 0x4E / 255, 1.0),
    Vector4.new(0x3D / 255, 0x31 / 255, 0x20 / 255, 1.0),
    Vector4.new(0x12 / 255, 0x10 / 255, 0x0D / 255, 1.0),
}

local function addCleanup(state, callback)
    state.cleanups[#state.cleanups + 1] = callback
end

local function place(state, component, x, y)
    state.created[#state.created + 1] = component
    state.positions[component] = { x = x, y = y }
    if state.currentRow then
        state.currentRow.components[#state.currentRow.components + 1] = component
        state.currentRow.localPositions[component] = { x = x, y = y - state.currentRow.baseY }
    end
    component:SetPos(x, y - state.scrollY)
    if state.scrollEvent and state.scrollHook then
        pcall(function()
            component:Subscribe(state.scrollEvent, state.scrollHook, function(_, delta)
                scrollTo(state, state.scrollY + delta * SCROLL_STEP)
                return false
            end)
        end)
        addCleanup(state, function()
            pcall(function() component:Unsubscribe(state.scrollEvent, state.scrollHook) end)
        end)
    end
    return component
end

local function addText(parent, state, content, x, y, width, height, font, colour)
    local label = place(state, ui.Text.new(parent), x, y)
    label:SetSize(width, height)
    label.font = font
    label.colour = colour
    label.isShadowed = true
    label.content = content
    addCleanup(state, function() label:Destroy() end)
    return label
end

local function hookId(manager, setting)
    return "configlib_" .. manager.id .. "_" .. setting:getId()
end

local function trackControl(state, control, event, hook)
    state.interactiveControls[#state.interactiveControls + 1] = {
        component = control,
        row = state.currentRow,
    }
    addCleanup(state, function()
        pcall(function() control:Unsubscribe(event, hook) end)
        pcall(function() control:Destroy() end)
    end)
end

local function setControlsLocked(state, locked)
    state.controlsLocked = locked == true
end

local function descriptionLineCount(description, textWidth)
    local charactersPerLine = math.max(24, math.floor(textWidth / 5.5))
    local lineCount = 0
    local explicitLines = description:gsub("<[Bb][Rr]%s*/?>", "\n")

    for explicitLine in (explicitLines .. "\n"):gmatch("(.-)\n") do
        local lineLength = 0
        local wrappedLines = 1
        for word in explicitLine:gmatch("%S+") do
            local wordLength = #word
            if lineLength > 0 and lineLength + 1 + wordLength > charactersPerLine then
                wrappedLines = wrappedLines + 1
                lineLength = wordLength
            else
                lineLength = lineLength + (lineLength > 0 and 1 or 0) + wordLength
            end
        end
        lineCount = lineCount + wrappedLines
    end

    return math.max(1, lineCount)
end

local function rowTextLayout(setting, width, showDetails)
    local title = setting.definition.name or setting:getId()
    local inlineWidth = math.max(1, width - CONTROL_WIDTH - CONTROL_RIGHT_INSET - 16)
    local fullWidth = math.max(1, width - 20)
    local descriptionLines = 0
    local controlBelow = setting.definition.type == "SLIDER"
    if setting.definition.description and showDetails then
        local inlineLines = descriptionLineCount(setting.definition.description, inlineWidth)
        controlBelow = controlBelow or inlineLines >= 3
        if controlBelow then
            descriptionLines = descriptionLineCount(setting.definition.description, fullWidth)
        else
            descriptionLines = inlineLines
        end
    end
    return title, controlBelow and fullWidth or inlineWidth, descriptionLines, controlBelow
end

local function matchesSearch(setting, searchTerm)
    local definition = setting.definition
    searchTerm = (searchTerm or ""):lower()
    if searchTerm == "" then return true end
    local searchable = table.concat({
        setting:getId(),
        definition.name or "",
        definition.description or "",
    }, " "):lower()
    return searchable:find(searchTerm, 1, true) ~= nil
end

local function sliderControlHeight(definition)
    return definition.showValues == true
        and SLIDER_CONTROL_HEIGHT
        or SLIDER_COMPACT_CONTROL_HEIGHT
end

local function settingControlGap(definition)
    return definition.type == "SLIDER" and SLIDER_DESCRIPTION_GAP or STACKED_CONTROL_GAP
end

local function compactRowHeight(setting)
    if setting.definition.type == "SLIDER" then
        return 25 + settingControlGap(setting.definition) + sliderControlHeight(setting.definition)
            + STACKED_ROW_BOTTOM_PADDING
    end
    return setting.definition.type == "CHECKBOX"
        and COMPACT_ROW_HEIGHT
        or COMPACT_CONTROL_ROW_HEIGHT
end

local function settingRowHeight(setting, descriptionLines, controlBelow, showDetails)
    if not showDetails then
        return compactRowHeight(setting)
    end
    if controlBelow then
        local controlHeight = setting.definition.type == "SLIDER"
            and sliderControlHeight(setting.definition) or 32
        return 25 + descriptionLines * DESCRIPTION_LINE_HEIGHT
            + settingControlGap(setting.definition) + controlHeight + STACKED_ROW_BOTTOM_PADDING
    end
    return ROW_BASE_HEIGHT + math.max(0, descriptionLines - 1) * DESCRIPTION_LINE_HEIGHT
end

local function addRowBackground(parent, state, index, y, width, height)
    local background = place(state, ui.Rectangle.new(parent), ROW_X, y)
    background:SetSize(width, height)
    background.colour = ROW_COLOURS[(index - 1) % #ROW_COLOURS + 1]
    background.fill = true
    if state.currentRow then
        state.currentRow.background = background
    end
    addCleanup(state, function() background:Destroy() end)
end

local function selectedOptionIndex(options, value)
    for index, option in ipairs(options) do
        if Validation.equalOption(option.value, value) then
            return index
        end
    end
end

local function renderCheckbox(parent, setting, manager, y, width, state)
    local title, textWidth = rowTextLayout(setting, width, state.showDetails)
    addText(
        parent,
        state,
        title,
        ROW_X + 10,
        y + 5,
        textWidth,
        20,
        config.Font.MUSEO_SANS_13PT_REGULAR.id,
        TITLE_COLOUR
    )

    local controlY = state.controlBelow
        and (y + 25 + state.descriptionLines * DESCRIPTION_LINE_HEIGHT + STACKED_CONTROL_GAP)
        or (y + math.floor((state.rowHeight - 32) / 2))
    local control = place(state, ui.Check.new(parent), ROW_X, controlY)
    control:SetSize(math.max(0, width - CONTROL_RIGHT_INSET), 32)
    control.stylesheetID = id.StyleSheet.CHECKBOX_DEFAULT_RIGHT_ALIGNED
    control.alignment = ui.CheckAlignMode.RIGHT
    control.buttonSize = 20
    control.value = setting:get()

    local hook = hookId(manager, setting)
    local event = ui.Hook.ONBUTTONPRESSED
    control:Subscribe(event, hook, function(_, ticked)
        if state.controlsLocked then return end
        setting:set(ticked == true or ticked == 1)
    end)
    trackControl(state, control, event, hook)
    local refresh = function() control.value = setting:get() end
    state.refreshers[#state.refreshers + 1] = refresh
    addCleanup(state, setting:subscribe(refresh))

    if setting.definition.description and state.showDetails then
        addText(
            parent,
            state,
            setting.definition.description,
            ROW_X + 10,
            y + 25,
            textWidth,
            state.descriptionLines * DESCRIPTION_LINE_HEIGHT,
            config.Font.MUSEO_SANS_11PT_REGULAR.id,
            DESCRIPTION_COLOUR
        )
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

    local hook = hookId(manager, setting)
    local event = ui.Hook.ONSELECTIONCHANGED
    control:Subscribe(event, hook, function(_, entryId, selectionType)
        if state.controlsLocked then return end
        if selectionType == ui.SelectionChangeEvent.SELECTED then
            setting:set(values[entryId])
        end
    end)
    trackControl(state, control, event, hook)
    local refresh = function() control:SetEntries(labels, selectedOptionIndex(options, setting:get())) end
    state.refreshers[#state.refreshers + 1] = refresh
    addCleanup(state, setting:subscribe(refresh))
end

local function renderSlider(parent, setting, manager, y, controlX, controlWidth, state)
    local definition = setting.definition
    local showButtons = definition.showButtons ~= false
    local buttonSpace = showButtons and (SLIDER_BUTTON_WIDTH * 2 + SLIDER_BUTTON_GAP * 2) or 0
    local sliderX = controlX + (showButtons and (SLIDER_BUTTON_WIDTH + SLIDER_BUTTON_GAP) or 0)
    local sliderWidth = math.max(1, controlWidth - buttonSpace)
    local controlHeight = sliderControlHeight(definition)
    local control = place(state, ui.Slider.new(parent), sliderX, y)
    control.stylesheetID = id.StyleSheet.SLIDER_DEFAULT
    control:SetSize(sliderWidth, controlHeight)

    local minValue, maxValue, currentValue, scale, increment, err =
        SliderValues.toUiRange(definition, setting:get())
    assert(not err, err)
    assert(control:Setup(minValue, maxValue, currentValue, scale, increment),
        "could not configure slider '" .. setting:getId() .. "'")
    if definition.step == nil and control.notchSprite then
        control.notchSprite.alpha = 0
    end
    local hiddenLabelColour = state.currentRow and state.currentRow.background
        and state.currentRow.background.colour
    SliderLabels.configure(control, definition.showValues, DESCRIPTION_COLOUR, hiddenLabelColour)

    local hook = hookId(manager, setting)
    if showButtons then
        local buttonY = y + math.floor((controlHeight - SLIDER_BUTTON_HEIGHT) / 2)
        local function addStepButton(x, direction, suffix)
            local buttonHook = hook .. "_" .. suffix
            local button, cleanup = SliderButtons.create(ui, parent, direction,
                buttonHook, function()
                if not state.controlsLocked then
                    setting:set(SliderValues.adjust(definition, setting:get(), direction))
                end
            end)
            place(state, button, x, buttonY)
            addCleanup(state, cleanup)
        end
        addStepButton(controlX + SLIDER_BUTTON_INSET, -1, "decrease")
        addStepButton(sliderX + sliderWidth + SLIDER_BUTTON_GAP - SLIDER_BUTTON_INSET,
            1, "increase")
    end

    local event = ui.Hook.ONSELECTIONCHANGED
    local changingFromSlider = false
    local refreshDrag
    local function updateSetting(value)
        if state.controlsLocked then
            local _, _, savedValue = SliderValues.toUiRange(definition, setting:get())
            control:SetValue(savedValue, false)
            SliderLabels.configure(control, definition.showValues, DESCRIPTION_COLOUR, hiddenLabelColour)
            if refreshDrag then refreshDrag() end
            return
        end

        changingFromSlider = true
        local ok = setting:set(value)
        changingFromSlider = false
        local _, _, savedValue = SliderValues.toUiRange(definition, setting:get())
        control:SetValue(savedValue, false)
        SliderLabels.configure(control, definition.showValues, DESCRIPTION_COLOUR, hiddenLabelColour)
        if refreshDrag then refreshDrag() end
        return ok
    end
    control:Subscribe(event, hook, function(component, entryId, selectedStatus)
        if selectedStatus == 0 then return end
        local rawValue = entryId or component.value
        local value = SliderValues.fromUiValue(rawValue, scale)
        updateSetting(value)
    end)
    local dragCleanup
    dragCleanup, refreshDrag = SliderDrag.bind(ui, parent, control, setting.definition,
        updateSetting, hookId(manager, setting), function(surface, x, surfaceY)
            local y = surfaceY + state.scrollY
            state.positions[surface] = { x = x, y = y }
            local row = state.currentRow
            if row then
                if not row.localPositions[surface] then
                    row.components[#row.components + 1] = surface
                end
                row.localPositions[surface] = { x = x, y = y - row.baseY }
            end
        end)
    addCleanup(state, dragCleanup)
    trackControl(state, control, event, hook)

    local refresh = function(value)
        if changingFromSlider then return end
        local _, _, savedValue = SliderValues.toUiRange(definition, value)
        control:SetValue(savedValue, false)
        SliderLabels.configure(control, definition.showValues, DESCRIPTION_COLOUR, hiddenLabelColour)
        if refreshDrag then refreshDrag() end
    end
    state.refreshers[#state.refreshers + 1] = refresh
    addCleanup(state, setting:subscribe(refresh))
end

local function inputErrorMessage(definition, reason, storageFailure)
    local messages = definition.errorMessages or {}
    local key = "invalid"
    local fallback = "Enter a valid " .. tostring(definition.valueType or "value"):lower() .. "."

    if storageFailure then
        key = "storage"
        fallback = "Could not save this value."
    elseif reason == "does not match pattern" or reason == "pattern is invalid" then
        key = messages.regex and "regex" or "pattern"
        fallback = "Value does not match the required pattern."
    elseif reason and reason:match("^must be at least .- characters") then
        key = "minLength"
        fallback = "Value must contain at least {minLength} characters."
    elseif reason and reason:match("^must be at most .- characters") then
        key = "maxLength"
        fallback = "Value must contain no more than {maxLength} characters."
    elseif reason and reason:match("^must be at least") then
        key = "min"
        fallback = "Value must be at least {min}."
    elseif reason and reason:match("^must be at most") then
        key = "max"
        fallback = "Value must be at most {max}."
    end

    local message = messages[key] or fallback
    message = message:gsub("{min}", tostring(definition.min or ""))
    message = message:gsub("{max}", tostring(definition.max or ""))
    message = message:gsub("{minLength}", tostring(definition.minLength or ""))
    message = message:gsub("{maxLength}", tostring(definition.maxLength or ""))
    return message
end

local function renderInput(parent, setting, manager, y, controlX, controlWidth, state)
    local definition = setting.definition
    local valueType = definition.valueType or "STRING"
    local control = place(state, ui.InputField.new(parent), controlX, y)
    control.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    control:SetSize(controlWidth, 32)
    control.content = tostring(setting:get())
    control.emptyText = definition.sensitive and "" or (definition.placeholder or "")

    local filter = valueType == "INT" and ui.InputFieldFilterMode.NUMERIC or ui.InputFieldFilterMode.NONE
    control:Setup(ui.TextContentVisibilityMode.VISIBLE, filter, definition.maxLength or 0)

    local maskedGlyphs = {}
    local maskedPlaceholder
    if definition.sensitive then
        -- Keep the native field editable, but hide its text drawing. The mask
        -- below places each asterisk at the corresponding raw-text character
        -- advance, keeping it aligned with the native caret.
        pcall(function()
            control.text.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
            control.text.alpha = 0
            control.text.rgba = 0
            control.text.colour = Vector4.new(0, 0, 0, 0)
            control.text.shadowRGBA = 0
            control.text.isShadowed = false
        end)
        pcall(function()
            control.contentMargin = ui.Margin.new(8, 3, 8, 0)
        end)
        if definition.placeholder then
            maskedPlaceholder = place(state, ui.Text.new(parent), controlX + 8, y)
            maskedPlaceholder:SetSize(math.max(1, controlWidth - 16), 32)
            maskedPlaceholder.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
            maskedPlaceholder.colour = DESCRIPTION_COLOUR
            maskedPlaceholder.alignVertical = ui.AlignMode.CENTRE
            maskedPlaceholder.maxLines = 1
            maskedPlaceholder.isShadowed = true
            maskedPlaceholder.clickthrough = true
            maskedPlaceholder.content = definition.placeholder
            maskedPlaceholder.hidden = true
            addCleanup(state, function() maskedPlaceholder:Destroy() end)
        end
    end

    local errorBorder = place(state, ui.Rectangle.new(parent), controlX - 1, y - 1)
    errorBorder:SetSize(controlWidth + 2, 34)
    errorBorder.colour = Vector4.new(0.95, 0.16, 0.12, 1)
    errorBorder.fill = false
    errorBorder.clickthrough = true
    errorBorder.hidden = true
    addCleanup(state, function() errorBorder:Destroy() end)

    local errorsEnabled = definition.showErrors ~= false
    local tooltip
    if errorsEnabled then
        tooltip = AnchoredTooltip.attach(control, parent, "")
        if tooltip then addCleanup(state, function() tooltip:Destroy() end) end
    end
    local function showError(message)
        errorBorder.hidden = not (errorsEnabled and message ~= nil)
        if tooltip then tooltip:SetText(message or "") end
    end
    local function updateMask(value)
        if not definition.sensitive then return end

        local font = config.Font.MUSEO_SANS_13PT_REGULAR
        local textValue = tostring(value)
        local hasValue = textValue ~= ""
        if maskedPlaceholder then maskedPlaceholder.hidden = hasValue end
        local characters = {}
        for character in textValue:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            characters[#characters + 1] = character
        end
        local prefix = ""
        for index, character in ipairs(characters) do
            local prefixWidth = font:GetStringWidth(prefix, false)
            prefix = prefix .. character
            local glyph = maskedGlyphs[index]
            if glyph == nil then
                glyph = ui.Text.new(parent)
                glyph:SetSize(16, 32)
                glyph.font = font.id
                glyph.colour = Vector4.new(0.94, 0.94, 0.94, 1)
                glyph.alignVertical = ui.AlignMode.CENTRE
                glyph.alignHorizontal = ui.AlignMode.TOPLEFT
                glyph.isShadowed = true
                glyph.clickthrough = true
                maskedGlyphs[index] = place(state, glyph, controlX + 8, y)
                addCleanup(state, function() glyph:Destroy() end)
            end
            glyph:SetPos(controlX + 8 + math.floor(prefixWidth), y - state.scrollY)
            glyph.content = "*"
            glyph.hidden = false
        end
        for index = #characters + 1, #maskedGlyphs do
            maskedGlyphs[index].hidden = true
        end
    end
    updateMask(setting:get())

    local hook = hookId(manager, setting)
    local event = ui.Hook.ONCONTENTCHANGED
    control:Subscribe(event, hook, function(_, _, content)
        if state.controlsLocked then return end
        local value
        if valueType == "INT" or valueType == "FLOAT" or valueType == "DOUBLE" then
            value = tonumber(content)
        else
            value = content
        end

        local valid, reason
        if value == nil then
            valid, reason = false, "invalid input"
        else
            valid, reason = Validation.value(definition, value)
        end
        if not valid then
            updateMask(content)
            showError(inputErrorMessage(definition, reason))
            return
        end

        local ok, result = setting:set(value)
        if not ok then
            updateMask(content)
            showError(inputErrorMessage(definition, result, true))
        else
            showError(nil)
        end
    end)
    trackControl(state, control, event, hook)
    local refresh = function()
        local value = setting:get()
        control.content = tostring(value)
        updateMask(value)
        showError(nil)
    end
    state.refreshers[#state.refreshers + 1] = refresh
    addCleanup(state, setting:subscribe(refresh))
end

local function renderColour(parent, setting, manager, y, controlX, controlWidth, state)
    local picker = ColourPicker.new(parent, state.modalParent, {
        x = controlX,
        y = y,
        value = setting:get(),
        hook = hookId(manager, setting) .. "_picker",
        title = state.locale.colourPickerTitle,
        alphaLabel = state.locale.colourPickerAlpha,
        backText = state.locale.colourPickerBack,
        applyText = state.locale.colourPickerApply,
        onOpen = function() setControlsLocked(state, true) end,
        onClose = function() setControlsLocked(state, false) end,
        onChange = function(value) return setting:set(value) end,
    })
    place(state, picker.root, controlX, y)
    picker.root:SetSize(32, 32)
    state.interactiveControls[#state.interactiveControls + 1] = {
        component = picker.root,
        row = state.currentRow,
    }
    addCleanup(state, function() picker:Destroy() end)

    local refresh = function() picker:SetColour(setting:get()) end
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

local function renderSetting(parent, setting, manager, index, y, width, state)
    local definition = setting.definition
    local title, textWidth, descriptionLines, controlBelow = rowTextLayout(setting, width, state.showDetails)
    local rowHeight = settingRowHeight(setting, descriptionLines, controlBelow, state.showDetails)
    state.rowHeight = rowHeight
    state.descriptionLines = descriptionLines
    state.controlBelow = controlBelow
    addRowBackground(parent, state, index, y, width, rowHeight)

    if definition.type == "CHECKBOX" then
        renderCheckbox(parent, setting, manager, y, width, state)
        return rowHeight
    end

    local controlX = controlBelow
        and (ROW_X + 10)
        or (ROW_X + width - CONTROL_WIDTH - CONTROL_RIGHT_INSET)
    local controlY = controlBelow
        and (y + 25 + descriptionLines * DESCRIPTION_LINE_HEIGHT + settingControlGap(definition))
        or (y + math.floor((rowHeight - 32) / 2))
    local controlWidth = controlBelow and math.max(1, width - 20) or CONTROL_WIDTH
    addText(
        parent,
        state,
        title,
        ROW_X + 10,
        y + 5,
        textWidth,
        20,
        config.Font.MUSEO_SANS_13PT_REGULAR.id,
        TITLE_COLOUR
    )
    if definition.description and state.showDetails then
        addText(
            parent,
            state,
            definition.description,
            ROW_X + 10,
            y + 25,
            textWidth,
            descriptionLines * DESCRIPTION_LINE_HEIGHT,
            config.Font.MUSEO_SANS_11PT_REGULAR.id,
            DESCRIPTION_COLOUR
        )
    end

    if definition.type == "DROPDOWN" then
        renderDropdown(parent, setting, manager, controlY, controlX, controlWidth, state)
    elseif definition.type == "FONT" then
        local fonts = getFontOptions(setting)
        renderDropdown(parent, setting, manager, controlY, controlX, controlWidth, state, fonts)
    elseif definition.type == "COLOUR" then
        renderColour(parent, setting, manager, controlY, controlX, controlWidth, state)
    elseif definition.type == "SLIDER" then
        renderSlider(parent, setting, manager, controlY, controlX, controlWidth, state)
    elseif definition.type == "CUSTOM" then
        local renderer = definition.render or (manager.renderers and manager.renderers.CUSTOM)
        if type(renderer) == "function" then
            local cleanup = renderer(parent, setting, {
                controlLayout = { x = controlX, y = controlY, width = controlWidth, height = 32 },
                track = function(component, x, componentY)
                    local tracked = place(state, component, x, componentY)
                    state.interactiveControls[#state.interactiveControls + 1] = { component = tracked }
                    return tracked
                end,
            })
            if type(cleanup) == "function" then
                addCleanup(state, cleanup)
            end
        else
            addText(parent, state, "Custom setting renderer required", controlX, controlY,
                controlWidth, 32, config.Font.MUSEO_SANS_11PT_REGULAR.id, DESCRIPTION_COLOUR)
        end
    else
        renderInput(parent, setting, manager, controlY, controlX, controlWidth, state)
    end
    return rowHeight
end

local function measureContentHeight(settings, width, startY, showDetails)
    local y = startY
    for _, setting in ipairs(settings) do
        local _, _, descriptionLines, controlBelow = rowTextLayout(setting, width, showDetails)
        local rowHeight = settingRowHeight(setting, descriptionLines, controlBelow, showDetails)
        y = y + rowHeight + ROW_GAP
    end
    return y
end

local function getInterfaceComponent(componentId)
    if componentId == nil then return nil end
    local ok, component = pcall(function()
        return ui.Interfaces:GetComponent(componentId)
    end)
    return ok and component or nil
end

local function addLibraryMarker(parent, manager, state)
    local markerText = "ConfigLibrarySettings:" .. manager.id
    local marker = ui.Text.new(parent)
    marker.content = markerText
    marker.hidden = true
    marker:SetPos(-100, -100)
    marker:SetSize(1, 1)
    addCleanup(state, function() marker:Destroy() end)

    local found = false
    local ok = pcall(function()
        parent:IterateDynamicComponents(function(component)
            if component.content == markerText then
                found = true
                return true
            end
            return false
        end)
    end)
    return not ok or found
end

local function enlargeSettingsWindow(state, contentLayer)
    if contentLayer == nil then return end
    local componentIds = id and id.Component
    local panel = componentIds
        and getInterfaceComponent(componentIds.PLUGIN_HUB_PARENT_MANAGE_SETTINGS__SETTINGS)
    if panel == nil then return end

    local geometry = { x = panel.x, y = panel.y, width = panel.width, height = panel.height }
    local host = panel.parent
    local hostHeight
    pcall(function() hostHeight = host.height end)
    local targetHeight = geometry.height + MAX_WINDOW_HEIGHT_INCREASE
    if type(hostHeight) == "number" and hostHeight > 0 then
        targetHeight = math.min(targetHeight, math.max(geometry.height, hostHeight - WINDOW_EDGE_PADDING * 2))
    else
        targetHeight = geometry.height + math.floor(MAX_WINDOW_HEIGHT_INCREASE / 2)
    end
    local heightIncrease = math.max(0, targetHeight - geometry.height)
    if heightIncrease == 0 then return end

    local contentGeometry = {
        x = contentLayer.x,
        y = contentLayer.y,
        width = contentLayer.width,
        height = contentLayer.height,
    }
    local ok = pcall(function()
        local targetY = geometry.y - heightIncrease
        if type(hostHeight) == "number" and hostHeight > 0 then
            targetY = math.max(0, math.min(hostHeight - targetHeight, targetY))
        end
        panel:SetSize(geometry.width, targetHeight)
        panel:SetPos(geometry.x, targetY)
    end)
    if not ok then
        pcall(function()
            panel:SetSize(geometry.width, geometry.height)
            panel:SetPos(geometry.x, geometry.y)
        end)
        return
    end

    addCleanup(state, function()
        pcall(function()
            panel:SetSize(geometry.width, geometry.height)
            panel:SetPos(geometry.x, geometry.y)
        end)
    end)

    if contentLayer ~= panel and contentLayer.height == contentGeometry.height then
        if pcall(function()
            contentLayer:SetSize(contentGeometry.width, contentGeometry.height + heightIncrease)
        end) then
            addCleanup(state, function()
                pcall(function()
                    contentLayer:SetSize(contentGeometry.width, contentGeometry.height)
                    contentLayer:SetPos(contentGeometry.x, contentGeometry.y)
                end)
            end)
        end
    end
end

local function addHeaderButton(parent, state, label, x, y, width, hook, callback, height,
    iconName, activeIconName, tooltipText, iconSize, styleSheetID,
    normalBackgroundName, activeBackgroundName)
    local ok, button = pcall(function() return ui.Button.new(parent) end)
    if not ok or button == nil then
        return nil
    end

    local configured = pcall(function()
        button:SetPos(x, y)
        button:SetSize(width, height or 22)
        button.stylesheetID = styleSheetID or id.StyleSheet.BUTTON_DEFAULT
        button.label = iconName and "" or label
        button:Subscribe(ui.Hook.ONBUTTONPRESSED, hook, callback)
    end)
    if not configured then
        pcall(function() button:Destroy() end)
        return nil
    end

    addCleanup(state, function()
        pcall(function() button:Unsubscribe(ui.Hook.ONBUTTONPRESSED, hook) end)
        pcall(function() button:Destroy() end)
    end)

    if iconName then
        local background
        local function setBackground(name)
            if not background or not name then return end
            pcall(function() background.sprite = Plugin.resources[name] end)
        end

        if normalBackgroundName then
            pcall(function()
                background = ui.Sprite.new(parent)
                background:SetPos(x, y)
                background:SetSize(width, height or 22)
                background.clickthrough = true
            end)
            if background then
                addCleanup(state, function()
                    pcall(function() background:Destroy() end)
                end)
            end
        end
        setBackground(normalBackgroundName)

        local icon
        pcall(function()
            local size = iconSize or 19
            local iconOffsetX = math.floor((width - size) / 2)
            local iconOffsetY = math.floor(((height or 22) - size) / 2)
            icon = ui.Sprite.new(parent)
            icon:SetPos(x + iconOffsetX, y + iconOffsetY)
            icon:SetSize(size, size)
            icon.clickthrough = true
            icon.sprite = Plugin.resources[iconName]
        end)
        if icon then
            addCleanup(state, function() pcall(function() icon:Destroy() end) end)
        end

        local function setIcon(name)
            if not icon then return end
            pcall(function() icon.sprite = Plugin.resources[name] end)
        end

        local buttonTooltip
        local hoverHook = hook .. "_icon_hover"
        local leaveHook = hook .. "_icon_leave"
        pcall(function()
            button:Subscribe(ui.Hook.ONMOUSEOVER, hoverHook, function()
                setIcon(activeIconName or iconName)
                setBackground(activeBackgroundName or normalBackgroundName)
                if buttonTooltip then buttonTooltip:Show() end
            end)
            button:Subscribe(ui.Hook.ONMOUSELEAVE, leaveHook, function()
                setIcon(iconName)
                setBackground(normalBackgroundName)
                if buttonTooltip then buttonTooltip:Hide() end
            end)
        end)
        addCleanup(state, function()
            pcall(function() button:Unsubscribe(ui.Hook.ONMOUSEOVER, hoverHook) end)
            pcall(function() button:Unsubscribe(ui.Hook.ONMOUSELEAVE, leaveHook) end)
        end)

        if tooltipText then
            -- Header buttons sit inside the Plugin Hub panel. Mount their tooltip
            -- at the top-level UI so the panel cannot cover it.
            local tooltipHost = getInterfaceComponent(id.Component.TOPLEVEL_V2__ROOT)
                or getInterfaceComponent(id.Component.TOPLEVEL_V2__GAME_AREA)
                or parent
            local ok, tooltip = pcall(
                AnchoredTooltip.attach,
                button,
                parent,
                tooltipText,
                tooltipHost
            )
            if ok and tooltip then
                buttonTooltip = tooltip
                addCleanup(state, function()
                    pcall(function() tooltip:Destroy() end)
                end)
            elseif not ok then
                print("[ConfigLibrary] Could not attach header tooltip: " .. tostring(tooltip))
            end

            -- The icon and background are sibling sprites above the native
            -- button. Bind their hover events too so the tooltip follows the
            -- visible part of the custom control.
            local function bindTooltipVisual(visual, suffix)
                if visual then
                    local visualHook = hook .. "_tooltip_visual_" .. suffix
                    pcall(function()
                        visual:Subscribe(ui.Hook.ONMOUSEOVER, visualHook .. "_show", function()
                            if buttonTooltip then buttonTooltip:Show() end
                        end)
                        visual:Subscribe(ui.Hook.ONMOUSELEAVE, visualHook .. "_hide", function()
                            if buttonTooltip then buttonTooltip:Hide() end
                        end)
                    end)
                    addCleanup(state, function()
                        pcall(function() visual:Unsubscribe(ui.Hook.ONMOUSEOVER, visualHook .. "_show") end)
                        pcall(function() visual:Unsubscribe(ui.Hook.ONMOUSELEAVE, visualHook .. "_hide") end)
                    end)
                end
            end
            bindTooltipVisual(background, "background")
            bindTooltipVisual(icon, "icon")
        end
    end

    return button
end

local function addHeaderButtons(parent, manager, state, onCompactToggle, onClose)
    local componentIds = id and id.Component
    if componentIds == nil then return end

    local settingsPanel = getInterfaceComponent(componentIds.PLUGIN_HUB_PARENT_MANAGE_SETTINGS__SETTINGS) or parent
    local closeButton = getInterfaceComponent(componentIds.PLUGIN_HUB_PARENT_MANAGE_SETTINGS__SETTINGS_CLOSE_BUTTON)
    local detailsWidth = 19
    local modeWidth = 19
    local resetWidth = 19
    local gap = 4
    local closeX = closeButton and closeButton.x or ((settingsPanel.width or state.parentWidth) - 20)
    local closeY = closeButton and closeButton.y or 0
    local closeHeight = closeButton and closeButton.height or 22
    local y = closeY + math.floor((closeHeight - 19) / 2)
    local resetX = closeX - gap - resetWidth
    local modeX = resetX - gap - modeWidth
    local detailsX = modeX - gap - detailsWidth

    local function openResetConfirmation()
        if state.resetConfirmation then return end
        setControlsLocked(state, true)
        local width, height = 380, 214
        local x = math.floor(((settingsPanel.width or state.parentWidth) - width) / 2)
        local y = math.floor(((settingsPanel.height or 200) - height) / 2)
        local overlay = ui.Layer.new(settingsPanel)
        overlay:SetPos(0, 0)
        overlay:SetSize(0, 0, 1, 1)
        overlay:MoveToFront()

        local dim = ui.Rectangle.new(overlay)
        dim:SetPos(0, 0)
        dim:SetSize(0, 0, 1, 1)
        dim.colour = Vector4.new(0, 0, 0, 0.55)
        dim.fill = true
        dim.clickthrough = false

        local frame = ui.Layer.new(overlay)
        frame:SetPos(x, y)
        frame:SetSize(width, height)

        local background = ui.Rectangle.new(frame)
        background:SetPos(1, 1)
        background:SetSize(width - 2, height - 2)
        background.colour = Vector4.new(18 / 255, 16 / 255, 13 / 255, 1)
        background.fill = true
        background.clickthrough = true

        local border = ui.Rectangle.new(frame)
        border:SetPos(0, 0)
        border:SetSize(width, height)
        border.colour = Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1)
        border.fill = false
        border.clickthrough = true

        local title = ui.Text.new(frame)
        title:SetPos(12, 7)
        title:SetSize(width - 24, 24)
        title.font = id.Font.CINZEL_13PT_BOLD
        title.colour = TITLE_COLOUR
        title.isShadowed = true
        title.alignHorizontal = ui.AlignMode.CENTRE
        title.alignVertical = ui.AlignMode.CENTRE
        title.content = state.locale.resetConfirmTitle
        title.clickthrough = true

        local warning = ui.Sprite.new(frame)
        warning:SetPos(math.floor((width - 48) / 2), 38)
        warning:SetSize(48, 48)
        warning.clickthrough = true
        local warningSprite = id.Sprite["SEPT16_ICON_EMPTY_WARNING_52PX"]
        if warningSprite then
            warning.spriteID = warningSprite
        else
            warning:Destroy()
            warning = ui.Text.new(frame)
            warning:SetPos(math.floor((width - 48) / 2), 38)
            warning:SetSize(48, 48)
            warning.content = "!"
            warning.font = config.Font.MUSEO_SANS_15PT_REGULAR.id
            warning.colour = Vector4.new(1, 0.72, 0.24, 1)
            warning.alignHorizontal = ui.AlignMode.CENTRE
            warning.alignVertical = ui.AlignMode.CENTRE
            warning.clickthrough = true
        end

        local message = ui.Text.new(frame)
        message:SetPos(24, 94)
        message:SetSize(width - 48, 48)
        message.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
        message.colour = DESCRIPTION_COLOUR
        message.isShadowed = true
        message.alignHorizontal = ui.AlignMode.CENTRE
        message.alignVertical = ui.AlignMode.CENTRE
        message.maxLines = 3
        message.content = state.locale.resetConfirmMessage
        message.clickthrough = true

        local modal = { overlay = overlay }
        local backButton = FancyButton.new(frame, state.locale.back, function()
            modal:Destroy()
        end, { x = 58, y = 166, width = 125, variant = "neutral" })
        local confirmButton = FancyButton.new(frame, state.locale.confirm, function()
            modal:Destroy()
            local resetOk, err = manager:resetAll()
            if not resetOk then print(err) end
            if state.refreshValues then state.refreshValues() end
        end, { x = 197, y = 166, width = 125, variant = "negative" })
        modal.buttons = { backButton, confirmButton }
        function modal:Destroy()
            if state.resetConfirmation ~= self then return end
            state.resetConfirmation = nil
            setControlsLocked(state, false)
            for _, actionButton in ipairs(self.buttons or {}) do
                pcall(function() actionButton:Destroy() end)
            end
            pcall(function() self.overlay:Destroy() end)
        end
        local backTooltip = AnchoredTooltip.attach(backButton.root, frame, state.locale.resetConfirmBackTooltip)
        local confirmTooltip = AnchoredTooltip.attach(confirmButton.root, frame, state.locale.resetConfirmConfirmTooltip)
        modal.tooltips = { backTooltip, confirmTooltip }
        local destroyModal = modal.Destroy
        function modal:Destroy()
            if state.resetConfirmation ~= self then return end
            for _, tooltip in ipairs(self.tooltips or {}) do
                if tooltip then pcall(function() tooltip:Destroy() end) end
            end
            destroyModal(self)
        end
        state.resetConfirmation = modal
        addCleanup(state, function()
            if state.resetConfirmation == modal then modal:Destroy() end
        end)
    end
    local resetAction = function()
        openResetConfirmation()
    end
    local resetButton = addHeaderButton(settingsPanel, state, "", resetX, y, resetWidth,
        "configlib_" .. manager.id .. "_reset_all", resetAction,
        19, "icon_reset_28", "icon_reset_active_28", state.locale.resetAllTooltip,
        13, id.StyleSheet.BUTTON_CORNERED_NEUTRAL, "button_normal", "button_active")

    local compactAction = function()
        manager._compactMode = not manager._compactMode
        manager._showDetails = not manager._compactMode
        manager._searchTerm = ""
        if onCompactToggle then onCompactToggle() end
    end
    local compactTooltip = manager._compactMode
        and state.locale.switchToAdvancedTooltip
        or state.locale.switchToCompactTooltip
    local compactButton = addHeaderButton(settingsPanel, state, "",
        modeX, y, modeWidth, "configlib_" .. manager.id .. "_compact_mode", function()
            compactAction()
        end, 19, "icon_compact_28", "icon_compact_active_28",
        compactTooltip,
        13, id.StyleSheet.BUTTON_CORNERED_NEUTRAL, "button_normal", "button_active")

    if manager._compactMode then
        local detailsAction = function()
            manager._showDetails = not manager._showDetails
            if onCompactToggle then onCompactToggle() end
        end
        local detailsTooltip = manager._showDetails
            and state.locale.hideDescriptionsTooltip
            or state.locale.showDescriptionsTooltip
        local detailsButton = addHeaderButton(settingsPanel, state,
            "",
            detailsX, y, detailsWidth, "configlib_" .. manager.id .. "_compact_details",
            detailsAction, 19, "icon_less_details_28", "icon_less_details_active_28",
            detailsTooltip,
            13, id.StyleSheet.BUTTON_CORNERED_NEUTRAL, "button_normal", "button_active")
    end

    if closeButton and onClose then
        local closeHook = "configlib_" .. manager.id .. "_settings_close"
        local ok = pcall(function()
            closeButton:Subscribe(ui.Hook.ONBUTTONPRESSED, closeHook, onClose)
        end)
        if ok then
            addCleanup(state, function()
                pcall(function() closeButton:Unsubscribe(ui.Hook.ONBUTTONPRESSED, closeHook) end)
            end)
        end
    end
end

local function addSettingsToolbar(parent, manager, state, onDetailsToggle)
    if state.compactMode then return end

    local detailsWidth = 26
    local searchWidth = math.max(100, state.parentWidth - detailsWidth - 28)
    local search = ui.InputField.new(parent)
    search:SetPos(10, 0)
    search:SetSize(searchWidth, 29)
    search.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    search.content = manager._searchTerm or ""
    search.emptyText = state.locale.searchSettings
    search:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 0)
    local searchHook = "configlib_" .. manager.id .. "_settings_search"
    search:Subscribe(ui.Hook.ONCONTENTCHANGED, searchHook, function(_, _, content)
        manager._searchTerm = content or ""
        state.applyFilters()
    end)
    trackControl(state, search, ui.Hook.ONCONTENTCHANGED, searchHook)

    for index, colour in ipairs(DIVIDER_COLOURS) do
        local divider = ui.Rectangle.new(parent)
        divider:SetPos(DIVIDER_X, DIVIDER_Y + index - 1)
        divider:SetSize(DIVIDER_WIDTH, 1)
        divider.colour = colour
        divider.fill = true
        addCleanup(state, function() divider:Destroy() end)
    end

    local detailsAction = function()
        manager._showDetails = not manager._showDetails
        if onDetailsToggle then onDetailsToggle() end
    end
    local detailsTooltip = manager._showDetails
        and state.locale.hideDescriptionsTooltip
        or state.locale.showDescriptionsTooltip
    local detailsButton = addHeaderButton(parent, state, "",
        state.parentWidth - detailsWidth, 2, detailsWidth,
        "configlib_" .. manager.id .. "_toolbar_details", detailsAction,
        26, "icon_less_details_28", "icon_less_details_active_28",
        detailsTooltip)
end

scrollTo = function(state, position)
    state.scrollY = math.max(0, math.min(state.maxScroll, math.floor(position)))
    for component, original in pairs(state.positions) do
        pcall(function() component:SetPos(original.x, original.y - state.scrollY) end)
    end

    if state.scrollThumb then
        local travel = math.max(0, state.viewportHeight - state.thumbHeight)
        local thumbY = state.maxScroll > 0
            and math.floor(state.scrollY / state.maxScroll * travel)
            or 0
        pcall(function() state.scrollThumb:SetPos(state.scrollbarX, state.contentStartY + thumbY) end)
    end
end

local function addScrollbar(parent, manager, state)
    local trackWidth = 5
    state.scrollbarX = state.parentWidth - trackWidth - 2
    state.scrollTrack = ui.Rectangle.new(parent)
    state.scrollTrack:SetPos(state.scrollbarX, state.contentStartY)
    state.scrollTrack:SetSize(trackWidth, state.viewportHeight)
    state.scrollTrack.colour = SCROLL_TRACK_COLOUR
    state.scrollTrack.fill = true

    local hook = "configlib_scroll_" .. manager.id
    local event = ui.Hook.ONSCROLLWHEEL
    parent:Subscribe(event, hook, function(_, delta)
        if state.maxScroll <= 0 then return true end
        scrollTo(state, state.scrollY + delta * SCROLL_STEP)
        return false
    end)

    state.scrollTrack:Subscribe(ui.Hook.ONCLICK, hook .. "_track", function(_, _, yPosition)
        local ratio = math.max(0, math.min(state.viewportHeight, yPosition)) / state.viewportHeight
        scrollTo(state, state.maxScroll * ratio)
        return false
    end)
    state.scrollTrack:Subscribe(event, hook, function(_, delta)
        if state.maxScroll <= 0 then return true end
        scrollTo(state, state.scrollY + delta * SCROLL_STEP)
        return false
    end)

    state.scrollThumb = ui.Rectangle.new(parent)
    state.scrollThumb.colour = SCROLL_THUMB_COLOUR
    state.scrollThumb.fill = true
    state.scrollThumb:Subscribe(event, hook, function(_, delta)
        if state.maxScroll <= 0 then return true end
        scrollTo(state, state.scrollY + delta * SCROLL_STEP)
        return false
    end)
    state.updateScrollbar = function()
        local visible = manager.alwaysShowScrollbar or state.maxScroll > 0
        state.scrollTrack.hidden = not visible
        state.scrollThumb.hidden = not visible
        local contentHeight = math.max(1, state.contentHeight - state.contentStartY)
        state.thumbHeight = state.maxScroll > 0
            and math.min(state.viewportHeight, math.max(24,
                math.floor(state.viewportHeight * state.viewportHeight / contentHeight)))
            or state.viewportHeight
        state.scrollTrack:SetSize(trackWidth, state.viewportHeight)
        state.scrollThumb:SetSize(trackWidth, state.thumbHeight)
        scrollTo(state, state.scrollY)
    end
    state.updateScrollbar()

    state.scrollCleanup = function()
        pcall(function() parent:Unsubscribe(event, hook) end)
        pcall(function() state.scrollTrack:Unsubscribe(ui.Hook.ONCLICK, hook .. "_track") end)
        pcall(function() state.scrollTrack:Unsubscribe(event, hook) end)
        pcall(function() state.scrollTrack:Destroy() end)
        pcall(function() state.scrollThumb:Unsubscribe(event, hook) end)
        pcall(function() state.scrollThumb:Destroy() end)
    end
end

function SettingsUI.render(parent, manager, options, onModeChange, onClose)
    options = options or {}
    local settings = manager:getSettings()
    local state = {
        created = {},
        positions = {},
        cleanups = {},
        interactiveControls = {},
        refreshers = {},
        rows = {},
        locale = Localization.get(),
        scrollY = 0,
        maxScroll = 0,
        compactMode = manager._compactMode,
        showDetails = manager._showDetails,
        scrollHook = "configlib_scroll_" .. manager.id,
        scrollEvent = ui.Hook.ONSCROLLWHEEL,
        scrollbarX = 0,
        thumbHeight = 0,
    }
    local settingsPanelId = id and id.Component
        and id.Component.PLUGIN_HUB_PARENT_MANAGE_SETTINGS__SETTINGS
    state.modalParent = getInterfaceComponent(settingsPanelId) or parent

    if addLibraryMarker(parent, manager, state) then
        enlargeSettingsWindow(state, parent)
    end

    state.parentWidth = parent.width or 420
    state.parentHeight = parent.height or 300
    state.contentStartY = state.compactMode and (options.y or 0) or HEADER_HEIGHT
    state.viewportHeight = math.max(0, state.parentHeight - state.contentStartY)
    state.width = state.parentWidth
    local contentHeight = measureContentHeight(
        settings,
        state.width,
        state.contentStartY,
        state.showDetails
    )
    local showScrollbar = manager.alwaysShowScrollbar or contentHeight > state.parentHeight
    if showScrollbar then
        state.width = math.max(0, state.width - SCROLLBAR_GUTTER)
    end

    local y = state.contentStartY
    for index, setting in ipairs(settings) do
        local row = {
            setting = setting,
            components = {},
            localPositions = {},
            baseY = y,
        }
        state.rows[#state.rows + 1] = row
        state.currentRow = row
        row.height = renderSetting(parent, setting, manager, index, y, state.width, state)
        state.currentRow = nil
        y = y + row.height + ROW_GAP
    end

    local emptyState = ui.Text.new(parent)
    emptyState:SetPos(0, state.contentStartY)
    emptyState:SetSize(state.width, state.viewportHeight)
    emptyState.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
    emptyState.colour = DESCRIPTION_COLOUR
    emptyState.isShadowed = true
    emptyState.alignHorizontal = ui.AlignMode.CENTRE
    emptyState.alignVertical = ui.AlignMode.CENTRE
    emptyState.hidden = true
    addCleanup(state, function() emptyState:Destroy() end)

    state.applyFilters = function()
        local rowY = state.contentStartY
        local visibleIndex = 0
        for _, row in ipairs(state.rows) do
            row.visible = matchesSearch(row.setting, manager._searchTerm)
            if row.visible then
                visibleIndex = visibleIndex + 1
                if row.background then
                    row.background.colour = ROW_COLOURS[(visibleIndex - 1) % #ROW_COLOURS + 1]
                end
            end

            for _, component in ipairs(row.components) do
                pcall(function() component.hidden = not row.visible end)
                if row.visible then
                    local localPosition = row.localPositions[component]
                    local x = localPosition.x
                    local componentY = rowY + localPosition.y
                    state.positions[component] = { x = x, y = componentY }
                    pcall(function() component:SetPos(x, componentY - state.scrollY) end)
                end
            end

            if row.visible then
                rowY = rowY + row.height + ROW_GAP
            end
        end

        local searchTerm = manager._searchTerm or ""
        emptyState.content = string.format(state.locale.noSettingsFound, searchTerm)
        emptyState.hidden = searchTerm == "" or visibleIndex > 0
        state.contentHeight = rowY
        state.maxScroll = math.max(0, rowY - (state.contentStartY + state.viewportHeight))
        state.scrollY = math.min(state.scrollY, state.maxScroll)
        if state.updateScrollbar then
            state.updateScrollbar()
        else
            scrollTo(state, state.scrollY)
        end
    end
    state.refreshValues = function()
        for _, refresh in ipairs(state.refreshers) do
            pcall(refresh)
        end
    end

    state.applyFilters()
    addScrollbar(parent, manager, state)
    if not state.compactMode then
        addSettingsToolbar(parent, manager, state, onModeChange)
    end
    addHeaderButtons(parent, manager, state, onModeChange, onClose)

    return function()
        if state.scrollCleanup then
            state.scrollCleanup()
        end
        for index = #state.cleanups, 1, -1 do
            pcall(state.cleanups[index])
        end
    end
end

function SettingsUI.attach(manager, options)
    options = options or {}
    local eventSource = options.event
    if eventSource == nil and type(Event) == "table" then
        eventSource = Event.SettingsLayerReady
    end
    if type(eventSource) ~= "table"
        or type(eventSource.Subscribe) ~= "function"
        or type(eventSource.Unsubscribe) ~= "function" then
        return nil, "[ConfigLibrary] SettingsLayerReady event is unavailable."
    end

    local hookId = options.hookId
        or ("configlib_" .. manager.id .. "_" .. manager._instanceId .. "_settings_layer")
    local renderCleanup
    local active = true
    local renderParent
    local renderCurrent
    local closeCurrent
    closeCurrent = function()
        renderParent = nil
        if renderCleanup then
            local cleanup = renderCleanup
            renderCleanup = nil
            cleanup()
        end
    end
    renderCurrent = function()
        if not active or renderParent == nil then return end
        if renderCleanup then
            local cleanup = renderCleanup
            renderCleanup = nil
            cleanup()
        end
        renderCleanup = SettingsUI.render(renderParent, manager, options.context, renderCurrent, closeCurrent)
    end
    local callback = function(event)
        if event == nil or event.component == nil then
            return
        end
        renderParent = event.component
        renderCurrent()
    end

    eventSource.Subscribe(hookId, callback)
    return function()
        if not active then
            return false
        end
        active = false
        closeCurrent()
        eventSource.Unsubscribe(hookId)
        return true
    end
end

return SettingsUI
