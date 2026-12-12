local Validation = require("modules/validation")
local Localization = require("modules/localization")
local FancyButton = require("modules/fancy_button")
local AnchoredTooltip = require("modules/anchored_tooltip")
local ColourPicker = require("modules/colour_picker")
local SliderValues = require("modules/slider_values")
local SliderDrag = require("modules/slider_drag")
local SliderButtons = require("modules/slider_buttons")
local SliderLabels = require("modules/slider_labels")
local NativeScroll = require("modules/native_scroll")

local SettingsUI = {}
local arrowAnimationSequence = 0

local ROW_GAP = 0
local OUTER_PADDING = 8
local BLOCK_GAP = 8
local SECTION_ACCORDION_HEIGHT = 28
local SECTION_SEARCH_HEADER_HEIGHT = 28
-- Includes the 28px tab row and its 1px-overlapping 2px divider.
local TAB_BAR_HEIGHT = 29
local TAB_LABEL_HEIGHT = 28
local TAB_TOP_Y = 54
local ROW_BASE_HEIGHT = 44
local COMPACT_CONTROL_ROW_HEIGHT = 44
local HEADER_HEIGHT = 54
local DIVIDER_X = OUTER_PADDING
local DIVIDER_Y = 44
local MAX_WINDOW_HEIGHT_INCREASE = 280
local WINDOW_EDGE_PADDING = 4
local DESCRIPTION_LINE_HEIGHT = 15
local STACKED_CONTROL_GAP = 6
local SLIDER_DESCRIPTION_GAP = 0
local STACKED_ROW_BOTTOM_PADDING = 6
local SLIDER_CONTROL_HEIGHT = 50
local SLIDER_COMPACT_CONTROL_HEIGHT = 32
local SLIDER_BUTTON_WIDTH = 16
local SLIDER_BUTTON_HEIGHT = 16
local SLIDER_BUTTON_GAP = 4
local SLIDER_BUTTON_INSET = 8
local INPUT_HEIGHT = 28
local CONTROL_WIDTH = 150
local CONTROL_RIGHT_INSET = 8
local SCROLL_STEP = 42
local ROW_X = OUTER_PADDING
local SCROLLBAR_GUTTER = 14
local SCROLLBAR_GAP = 4
local SCROLLBAR_VISUAL_OFFSET = 2
local ROW_TEXT_INSET = 8
local TEXT_CONTROL_GAP = 12

local ROW_COLOURS = {
    Vector4.new(0x2B / 255, 0x26 / 255, 0x20 / 255, 1.0),
    Vector4.new(0x26 / 255, 0x22 / 255, 0x1D / 255, 1.0),
}
local TITLE_COLOUR = Vector4.new(180 / 255, 160 / 255, 146 / 255, 1.0)
local DESCRIPTION_COLOUR = Vector4.new(219 / 255, 207 / 255, 199 / 255, 1.0)
local SECTION_HEADER_COLOUR = Vector4.new(0x25 / 255, 0x21 / 255, 0x1C / 255, 1.0)
local SECTION_HEADER_TOP_BORDER = Vector4.new(0x3A / 255, 0x33 / 255, 0x2A / 255, 1.0)
local SECTION_HEADER_BOTTOM_BORDER = Vector4.new(0x5A / 255, 0x46 / 255, 0x26 / 255, 1.0)
local SECTION_HEADER_TEXT = Vector4.new(0xE8 / 255, 0xC4 / 255, 0x6A / 255, 1.0)
local SECTION_HEADER_IDLE = Vector4.new(0xA9 / 255, 0x9F / 255, 0x8A / 255, 1.0)
local SECTION_HEADER_HOVER = Vector4.new(0xF0 / 255, 0xD8 / 255, 0x90 / 255, 1.0)
local PANEL_BACKGROUND_COLOUR = Vector4.new(0x22 / 255, 0x1F / 255, 0x1A / 255, 1.0)
local PANEL_BORDER_COLOUR = Vector4.new(0x2E / 255, 0x28 / 255, 0x20 / 255, 1.0)
local DIVIDER_COLOURS = {
    Vector4.new(0x12 / 255, 0x10 / 255, 0x0D / 255, 1.0),
    Vector4.new(0x3D / 255, 0x31 / 255, 0x20 / 255, 1.0),
    Vector4.new(0x3D / 255, 0x31 / 255, 0x20 / 255, 1.0),
    Vector4.new(0x12 / 255, 0x10 / 255, 0x0D / 255, 1.0),
}

local function addCleanup(state, callback)
    state.cleanups[#state.cleanups + 1] = callback
end

local function place(state, component, x, y)
    state.created[#state.created + 1] = component
    if state.currentRow then
        state.currentRow.components[#state.currentRow.components + 1] = component
        state.currentRow.localPositions[component] = { x = x, y = y - state.currentRow.baseY }
    end
    component:SetPos(x, y)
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

local function truncateText(value, font, width)
    value = tostring(value or "")
    local ok, measured = pcall(function() return font:GetStringWidth(value, false) end)
    if not ok or measured <= width then return value, false end

    local characters = {}
    for character in value:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        characters[#characters + 1] = character
    end
    while #characters > 0 do
        table.remove(characters)
        local shortened = table.concat(characters) .. "…"
        local widthOk, shortenedWidth = pcall(function()
            return font:GetStringWidth(shortened, false)
        end)
        if widthOk and shortenedWidth <= width then return shortened, true end
    end
    return "…", true
end

local function attachFullTextTooltip(state, target, parent, text)
    local tooltip = AnchoredTooltip.attach(target, parent, text, state.modalParent)
    if tooltip then addCleanup(state, function() tooltip:Destroy() end) end
end

local function rowTextLayout(setting, width, showDetails)
    local title = setting.definition.name or setting:getId()
    local inlineWidth = math.max(1,
        width - CONTROL_WIDTH - TEXT_CONTROL_GAP - ROW_TEXT_INSET * 2)
    local fullWidth = math.max(1, width - ROW_TEXT_INSET * 2)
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

local function matchesSection(section, searchTerm)
    searchTerm = (searchTerm or ""):lower()
    if searchTerm == "" then return true end
    return table.concat({ section.id or "", section.name or "" }, " ")
        :lower():find(searchTerm, 1, true) ~= nil
end

local function layoutEntries(manager)
    local entries = {}
    for _, setting in ipairs(manager:getSettings()) do
        if not setting.section then
            entries[#entries + 1] = {
                kind = "setting",
                setting = setting,
                position = setting.definition.position,
                sequence = setting._sequence,
            }
        end
    end
    local sections = {}
    for _, section in ipairs(manager:getSections()) do
        local settings = section:getSettings()
        if #settings > 0 then
            sections[#sections + 1] = {
                section = section,
                settings = settings,
            }
        end
    end
    for _, grouped in ipairs(sections) do
        entries[#entries + 1] = {
            kind = "section",
            section = grouped.section,
            settings = grouped.settings,
            position = grouped.section.position,
            sequence = grouped.section._sequence,
        }
    end
    table.sort(entries, function(left, right)
        local leftIsGeneral = left.kind == "section" and left.section.id == "general"
        local rightIsGeneral = right.kind == "section" and right.section.id == "general"
        if leftIsGeneral ~= rightIsGeneral then return leftIsGeneral end
        if left.position ~= right.position then
            if left.position == nil then return false end
            if right.position == nil then return true end
            return left.position < right.position
        end
        return left.sequence < right.sequence
    end)
    local sectionIndex = 0
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            sectionIndex = sectionIndex + 1
            if entry.section.collapsed == nil then
                entry.section.collapsed = entry.section.defaultCollapsed
                if entry.section.collapsed == nil then
                    entry.section.collapsed = sectionIndex > 1
                end
            end
        end
    end
    return entries
end

local function hasOnlyGeneralSection(entries)
    local sectionCount = 0
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            sectionCount = sectionCount + 1
            if entry.section.id ~= "general" then return false end
        end
    end
    return sectionCount == 1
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
    if setting.definition.type == "CHECKBOX" then
        return 28
    end
    if setting.definition.type == "SLIDER" then
        return 25 + settingControlGap(setting.definition) + sliderControlHeight(setting.definition)
            + STACKED_ROW_BOTTOM_PADDING
    end
    return COMPACT_CONTROL_ROW_HEIGHT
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

local function settingTitleY(y, state, settingType)
    if state.showDetails then return y + 5 end
    if settingType == "SLIDER" then return y + 2 end
    return y + math.floor((state.rowHeight - 20) / 2)
end

local function renderSectionHeader(parent, section, y, width, state, options)
    options = options or {}
    local height = options.height or SECTION_ACCORDION_HEIGHT
    local canToggle = options.canToggle == true
    local isOpen = options.alwaysOpen == true or not section.collapsed
    local header = place(state, ui.Rectangle.new(parent), ROW_X, y)
    header:SetSize(width, height)
    header.colour = SECTION_HEADER_COLOUR
    header.fill = true
    header.clickthrough = not canToggle
    if state.currentRow then state.currentRow.header = header end

    local topBorder = place(state, ui.Rectangle.new(parent), ROW_X, y)
    topBorder:SetSize(width, 1)
    topBorder.colour = SECTION_HEADER_TOP_BORDER
    topBorder.fill = true
    topBorder.clickthrough = true
    addCleanup(state, function() topBorder:Destroy() end)
    local bottomBorder = place(state, ui.Rectangle.new(parent), ROW_X, y + height - 1)
    bottomBorder:SetSize(width, 1)
    bottomBorder.colour = SECTION_HEADER_BOTTOM_BORDER
    bottomBorder.fill = true
    bottomBorder.clickthrough = true
    addCleanup(state, function() bottomBorder:Destroy() end)

    local textFont = config.Font.MUSEO_SANS_13PT_REGULAR
    local arrowSize = 10
    local arrowX = ROW_X + ROW_TEXT_INSET
    local arrow = place(state, ui.Sprite.new(parent), arrowX,
        y + math.floor((height - arrowSize) / 2))
    arrow:SetSize(arrowSize, arrowSize)
    arrow.spriteID = id.Sprite.RS3_ICON_EXPAND_AND_COLLAPSE_0
    arrow.rotationDegrees = isOpen and 90 or 0
    arrow.colour = SECTION_HEADER_TEXT
    arrow.clickthrough = true
    arrow.hidden = options.hideArrow == true
    addCleanup(state, function() arrow:Destroy() end)

    local count = not options.hideCount and state.manager.showSectionCounts
        and string.format(state.locale.sectionSettingsCount or "%d settings", #section:getSettings())
        or nil
    local countFont = config.Font.MUSEO_SANS_11PT_REGULAR
    local countWidth = 0
    if count then countWidth = countFont:GetStringWidth(count, false) + 1 end
    local countLabel
    if count then
        countLabel = addText(parent, state, count,
            ROW_X + width - 8 - countWidth,
            y + math.floor((height - 14) / 2), countWidth, 14,
            countFont.id, SECTION_HEADER_IDLE)
        countLabel.alignVertical = ui.AlignMode.CENTRE
        countLabel.clickthrough = true
    end

    local titleX = options.hideArrow and ROW_X + ROW_TEXT_INSET
        or arrowX + arrowSize + 8
    local titleHeight = 18
    local titleWidth = math.max(1, width - (titleX - ROW_X) - countWidth - 16)
    local fullTitle = section.name or section.id
    local visibleTitle, titleTruncated = truncateText(fullTitle, textFont, titleWidth)
    local label = addText(parent, state, visibleTitle,
        titleX, y + math.floor((height - titleHeight) / 2),
        titleWidth, titleHeight,
        textFont.id, SECTION_HEADER_TEXT)
    label.maxLines = 1
    label.clickthrough = true
    if titleTruncated then attachFullTextTooltip(state, label, parent, fullTitle) end

    local function setHovered(hovered)
        local colour = hovered and SECTION_HEADER_HOVER or SECTION_HEADER_TEXT
        label.colour = colour
        if arrow then arrow.colour = colour end
    end
    local hook = "configlib_" .. state.manager.id .. "_section_" .. section.id
    if canToggle then
        header:Subscribe(ui.Hook.ONCLICK, hook, function()
            if state.controlsLocked or state.isSearching then return false end
            state.manager:_saveSectionCollapsed(section.id, not section.collapsed)
            state.applyFilters()
            return false
        end)
        trackControl(state, header, ui.Hook.ONCLICK, hook)
    else
        addCleanup(state, function() header:Destroy() end)
    end
    header:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "_hover", function()
        setHovered(true)
        return false
    end)
    header:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "_leave", function()
        setHovered(false)
        return false
    end)
    addCleanup(state, function()
        pcall(function() header:Unsubscribe(ui.Hook.ONMOUSEOVER, hook .. "_hover") end)
        pcall(function() header:Unsubscribe(ui.Hook.ONMOUSELEAVE, hook .. "_leave") end)
    end)

    return {
        arrow = arrow,
        label = label,
        count = countLabel,
        height = height,
        width = width,
        countWidth = countWidth,
        titleHeight = titleHeight,
        normalTitleX = arrowX + arrowSize + 8,
        searchTitleX = ROW_X + ROW_TEXT_INSET,
        fullTitle = fullTitle,
        textFont = textFont,
    }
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
    local titleFont = config.Font.MUSEO_SANS_13PT_REGULAR
    local visibleTitle, titleTruncated = truncateText(title, titleFont, textWidth)
    local titleLabel = addText(
        parent,
        state,
        visibleTitle,
        ROW_X + ROW_TEXT_INSET,
        settingTitleY(y, state, "CHECKBOX"),
        textWidth,
        20,
        titleFont.id,
        TITLE_COLOUR
    )
    titleLabel.maxLines = 1
    if titleTruncated then attachFullTextTooltip(state, titleLabel, parent, title) end

    local controlY = state.controlBelow
        and (y + 25 + state.descriptionLines * DESCRIPTION_LINE_HEIGHT + STACKED_CONTROL_GAP)
        or (y + math.floor((state.rowHeight - 21) / 2))
    local control = place(state, ui.Check.new(parent), ROW_X, controlY)
    control:SetSize(math.max(0, width - CONTROL_RIGHT_INSET), 21)
    control.stylesheetID = id.StyleSheet.CHECKBOX_DEFAULT_RIGHT_ALIGNED
    control.alignment = ui.CheckAlignMode.RIGHT
    control.buttonSize = 21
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
            ROW_X + ROW_TEXT_INSET,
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
            local y = surfaceY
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
    control:SetSize(controlWidth, INPUT_HEIGHT)
    control.content = tostring(setting:get())
    control.emptyText = definition.sensitive and "" or (definition.placeholder or "")

    local filter = valueType == "INT" and ui.InputFieldFilterMode.NUMERIC or ui.InputFieldFilterMode.NONE
    control:Setup(ui.TextContentVisibilityMode.VISIBLE, filter, definition.maxLength or 0)
    pcall(function() control.contentMargin = ui.Margin.new(5, 3, 5, 0) end)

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
            maskedPlaceholder:SetSize(math.max(1, controlWidth - 16), INPUT_HEIGHT)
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
    errorBorder:SetSize(controlWidth + 2, INPUT_HEIGHT + 2)
    errorBorder.colour = Vector4.new(0.95, 0.16, 0.12, 1)
    errorBorder.fill = false
    errorBorder.clickthrough = true
    errorBorder.hidden = true
    addCleanup(state, function() errorBorder:Destroy() end)

    local errorsEnabled = definition.showErrors ~= false
    local hasInputError = false
    state.componentVisibility[errorBorder] = function()
        return not hasInputError
    end
    local errorIcon = place(state, ui.Text.new(parent),
        controlX + controlWidth - 18, y + math.floor((INPUT_HEIGHT - 12) / 2))
    errorIcon:SetSize(12, 12)
    errorIcon.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
    errorIcon.colour = Vector4.new(0.95, 0.16, 0.12, 1)
    errorIcon.isShadowed = true
    errorIcon.content = "!"
    errorIcon.maxLines = 1
    errorIcon.clickthrough = true
    errorIcon.hidden = true
    state.componentVisibility[errorIcon] = function()
        return not hasInputError
    end
    addCleanup(state, function() errorIcon:Destroy() end)

    local tooltip
    if errorsEnabled then
        tooltip = AnchoredTooltip.attach(control, parent, "", state.modalParent, {
            placement = "top",
            alignRight = true,
            offset = 6,
            singleLine = true,
        })
        if tooltip then addCleanup(state, function() tooltip:Destroy() end) end
    end
    local function showError(message)
        hasInputError = errorsEnabled and message ~= nil
        errorBorder.hidden = not hasInputError
        errorIcon.hidden = not hasInputError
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
                glyph:SetSize(16, INPUT_HEIGHT)
                glyph.font = font.id
                glyph.colour = Vector4.new(0.94, 0.94, 0.94, 1)
                glyph.alignVertical = ui.AlignMode.CENTRE
                glyph.alignHorizontal = ui.AlignMode.TOPLEFT
                glyph.isShadowed = true
                glyph.clickthrough = true
                maskedGlyphs[index] = place(state, glyph, controlX + 8, y)
                addCleanup(state, function() glyph:Destroy() end)
            end
            glyph:SetPos(controlX + 8 + math.floor(prefixWidth), y)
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
    control:Subscribe(event, hook, function(_, reason, content)
        if state.controlsLocked then return end
        -- Rebuilding an InputField may emit its current contents as a change
        -- event. That value is already validated and saved, so don't treat it
        -- as fresh user input or restore a stale error border.
        if content ~= nil and tostring(content) == tostring(setting:get()) then
            updateMask(content)
            showError(nil)
            return
        end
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
            if reason == ui.InputFieldActionResult.SUBMIT
                or reason == ui.InputFieldActionResult.SUBMIT_ON_FOCUS_LOSS
                or reason == ui.InputFieldActionResult.SUBMIT_ON_ESCAPE then
                control.content = tostring(setting:get())
                updateMask(setting:get())
                showError(nil)
            elseif tooltip then
                tooltip:Show()
            end
            return
        end

        local ok, result = setting:set(value)
        if not ok then
            updateMask(content)
            showError(inputErrorMessage(definition, result, true))
        else
            showError(nil)
            if tooltip then tooltip:Hide() end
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
    local swatchX = controlX + math.max(0, controlWidth - 21)
    local picker = ColourPicker.new(parent, state.modalParent, {
        x = swatchX,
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
    place(state, picker.root, swatchX, y)
    picker.root:SetSize(21, 21)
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
        and (ROW_X + ROW_TEXT_INSET)
        or (ROW_X + width - CONTROL_WIDTH - CONTROL_RIGHT_INSET)
    local controlHeight = definition.type == "INPUT" and INPUT_HEIGHT or 32
    local controlY = controlBelow
        and (y + 25 + descriptionLines * DESCRIPTION_LINE_HEIGHT + settingControlGap(definition))
        or (y + math.floor((rowHeight - controlHeight) / 2))
    if definition.type == "COLOUR" and not controlBelow then
        controlY = y + math.floor((rowHeight - 21) / 2)
    end
    local controlWidth = controlBelow and math.max(1, width - ROW_TEXT_INSET * 2) or CONTROL_WIDTH
    local titleFont = config.Font.MUSEO_SANS_13PT_REGULAR
    local visibleTitle, titleTruncated = truncateText(title, titleFont, textWidth)
    local titleLabel = addText(
        parent,
        state,
        visibleTitle,
        ROW_X + ROW_TEXT_INSET,
        settingTitleY(y, state, definition.type),
        textWidth,
        20,
        titleFont.id,
        TITLE_COLOUR
    )
    titleLabel.maxLines = 1
    if titleTruncated then attachFullTextTooltip(state, titleLabel, parent, title) end
    if definition.description and state.showDetails then
        addText(
            parent,
            state,
            definition.description,
            ROW_X + ROW_TEXT_INSET,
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

local function settingHeight(setting, width, showDetails)
    local _, _, descriptionLines, controlBelow = rowTextLayout(setting, width, showDetails)
    return settingRowHeight(setting, descriptionLines, controlBelow, showDetails)
end

local function measureContentHeight(entries, width, showDetails, searchTerm, manager)
    local y = 0
    local isSearching = (searchTerm or "") ~= ""
    local hideGeneralHeader = manager.sectionLayout == "ACCORDION"
        and hasOnlyGeneralSection(entries)
    if manager.sectionLayout == "TABBED" and not isSearching then
        for _, entry in ipairs(entries) do
            if entry.kind == "section" and entry.section.id == manager._selectedSectionId then
                for _, setting in ipairs(entry.settings) do
                    y = y + settingHeight(setting, width, showDetails) + ROW_GAP
                end
                return y
            end
        end
    end

    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            local sectionMatches = isSearching and matchesSection(entry.section, searchTerm)
            local matchingSettings = {}
            for _, setting in ipairs(entry.settings) do
                if not isSearching or sectionMatches or matchesSearch(setting, searchTerm) then
                    matchingSettings[#matchingSettings + 1] = setting
                end
            end
            local visibleSection = not isSearching or sectionMatches or #matchingSettings > 0
            if manager.sectionLayout == "ACCORDION" and visibleSection and not hideGeneralHeader then
                y = y + SECTION_ACCORDION_HEIGHT
            elseif manager.sectionLayout == "TABBED" and isSearching and visibleSection then
                y = y + SECTION_SEARCH_HEADER_HEIGHT
            end

            local expanded = manager.sectionLayout == "TABBED"
                or isSearching or hideGeneralHeader or not entry.section.collapsed
            if visibleSection and expanded then
                for _, setting in ipairs(matchingSettings) do
                    y = y + settingHeight(setting, width, showDetails) + ROW_GAP
                end
            end
        elseif not isSearching or matchesSearch(entry.setting, searchTerm) then
            y = y + settingHeight(entry.setting, width, showDetails) + ROW_GAP
        end
    end
    return y
end

local function measureFullContentHeight(entries, width, showDetails, manager)
    if manager.sectionLayout == "TABBED" then
        return measureContentHeight(entries, width, showDetails, "", manager)
    end
    local y = 0
    local hideGeneralHeader = manager.sectionLayout == "ACCORDION"
        and hasOnlyGeneralSection(entries)
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            if not hideGeneralHeader then y = y + SECTION_ACCORDION_HEIGHT end
            for _, setting in ipairs(entry.settings) do
                y = y + settingHeight(setting, width, showDetails) + ROW_GAP
            end
        else
            y = y + settingHeight(entry.setting, width, showDetails) + ROW_GAP
        end
    end
    return y
end

local function addSettingsPanel(parent, state, topY)
    local background = ui.Rectangle.new(parent)
    background:SetPos(0, topY)
    background:SetSize(state.parentWidth, math.max(0, state.parentHeight - topY))
    background.colour = PANEL_BACKGROUND_COLOUR
    background.fill = true
    background.clickthrough = true
    addCleanup(state, function() background:Destroy() end)

    local border = ui.Rectangle.new(parent)
    border:SetPos(0, topY)
    border:SetSize(state.parentWidth, math.max(0, state.parentHeight - topY))
    border.colour = PANEL_BORDER_COLOUR
    border.fill = false
    border.clickthrough = true
    addCleanup(state, function() border:Destroy() end)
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

    local detailsWidth = 28
    local searchWidth = math.max(100,
        state.parentWidth - OUTER_PADDING * 2 - detailsWidth - 6)
    local search = ui.InputField.new(parent)
    search:SetPos(OUTER_PADDING, OUTER_PADDING)
    search:SetSize(searchWidth, 28)
    search.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    search.content = manager._searchTerm or ""
    search.emptyText = state.locale.searchSettings
    search:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 0)
    pcall(function() search.contentMargin = ui.Margin.new(28, 3, 8, 0) end)
    local icon = ui.Sprite.new(parent)
    icon:SetPos(OUTER_PADDING + 8, OUTER_PADDING + 7)
    icon:SetSize(13, 13)
    icon.spriteID = id.Sprite.RS3_WORLDMAP_ICON_SEARCH
    icon.clickthrough = true
    addCleanup(state, function() icon:Destroy() end)
    local searchHook = "configlib_" .. manager.id .. "_settings_search"
    search:Subscribe(ui.Hook.ONCONTENTCHANGED, searchHook, function(_, _, content)
        manager._searchTerm = content or ""
        state.applyFilters()
    end)
    state.searchField = search
    trackControl(state, search, ui.Hook.ONCONTENTCHANGED, searchHook)

    for index = 1, 2 do
        local divider = ui.Rectangle.new(parent)
        divider:SetPos(DIVIDER_X, DIVIDER_Y + index - 1)
        divider:SetSize(math.max(1, state.parentWidth - OUTER_PADDING * 2), 1)
        divider.colour = DIVIDER_COLOURS[index]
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
        state.parentWidth - OUTER_PADDING - detailsWidth, OUTER_PADDING, detailsWidth,
        "configlib_" .. manager.id .. "_toolbar_details", detailsAction,
        28, "icon_less_details_28", "icon_less_details_active_28",
        detailsTooltip)
end

local function addScrollbar(parent, manager, state)
    state.scrollbarX = state.parentWidth - OUTER_PADDING - 10 + SCROLLBAR_VISUAL_OFFSET
    state.scroll = NativeScroll.new(parent, {
        x = 0,
        y = state.contentStartY,
        width = state.scrollWidth,
        height = state.viewportHeight,
        contentWidth = state.scrollWidth,
        barX = state.scrollbarX,
        -- Keep the scrollbar visible whenever the fully expanded content needs
        -- it. Otherwise collapsing a section would hide the bar while its
        -- gutter remains reserved, causing the settings UI to jump in width.
        alwaysShow = state.reserveScrollbar,
        scrollStep = SCROLL_STEP,
        hook = "configlib_scroll_" .. manager.id,
    })
    state.content = state.scroll.content
    addCleanup(state, function() state.scroll:Destroy() end)
end

local function addSectionTabs(parent, manager, state, entries, options)
    local sections = {}
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then sections[#sections + 1] = entry.section end
    end
    if #sections <= 1 then return end

    local topY = state.compactMode and (options.y or 0) or TAB_TOP_Y
    local tabAreaWidth = math.max(0, state.parentWidth - OUTER_PADDING * 2)
    local background = ui.Rectangle.new(parent)
    background:SetPos(ROW_X, topY)
    background:SetSize(tabAreaWidth, TAB_BAR_HEIGHT - 2)
    background.colour = SECTION_HEADER_COLOUR
    background.fill = true
    background.clickthrough = true

    local topBorder = ui.Rectangle.new(parent)
    topBorder:SetPos(ROW_X, topY)
    topBorder:SetSize(tabAreaWidth, 1)
    topBorder.colour = SECTION_HEADER_TOP_BORDER
    topBorder.fill = true
    topBorder.clickthrough = true

    local viewport = ui.Layer.new(parent)
    viewport:SetPos(ROW_X, topY + 1)
    viewport:SetSize(tabAreaWidth, TAB_LABEL_HEIGHT)
    local content = ui.Layer.new(viewport)
    content:SetSize(tabAreaWidth, TAB_LABEL_HEIGHT)

    local font = config.Font.MUSEO_SANS_13PT_REGULAR
    local tabWidth = {}
    local totalWidth = 0
    for index, section in ipairs(sections) do
        local label = section.name or section.id
        tabWidth[index] = math.min(120, math.max(56, font:GetStringWidth(label, false) + 18))
        totalWidth = totalWidth + tabWidth[index] + (index > 1 and 8 or 0)
    end

    local tabs = {}
    local x = 0
    for index, section in ipairs(sections) do
        local width = tabWidth[index]
        local button = ui.Rectangle.new(content)
        button:SetPos(x, 0)
        button:SetSize(width, TAB_LABEL_HEIGHT)
        button.fill = false
        button.clickthrough = false

        local label = ui.Text.new(content)
        label:SetPos(x + 9, 0)
        label:SetSize(width - 18, TAB_LABEL_HEIGHT)
        label.font = font.id
        label.isShadowed = true
        label.alignHorizontal = ui.AlignMode.CENTRE
        label.alignVertical = ui.AlignMode.CENTRE
        local fullLabel = section.name or section.id
        label.content = truncateText(fullLabel, font, math.min(102, width - 18))
        label.maxLines = 1
        label.clickthrough = true
        if label.content ~= fullLabel then
            attachFullTextTooltip(state, label, content, fullLabel)
        end

        local tab = {
            section = section,
            button = button,
            label = label,
            x = x,
            width = width,
            hovered = false,
        }
        tabs[#tabs + 1] = tab
        local hook = "configlib_" .. manager.id .. "_tab_" .. section.id
        button:Subscribe(ui.Hook.ONCLICK, hook, function()
            if state.controlsLocked then return false end
            manager:_saveSelectedSection(section.id)
            state.applyFilters()
            return false
        end)
        button:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "_hover", function()
            tab.hovered = true
            state.updateTabs()
            return false
        end)
        button:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "_leave", function()
            tab.hovered = false
            state.updateTabs()
            return false
        end)
        addCleanup(state, function()
            pcall(function() button:Unsubscribe(ui.Hook.ONCLICK, hook) end)
            pcall(function() button:Unsubscribe(ui.Hook.ONMOUSEOVER, hook .. "_hover") end)
            pcall(function() button:Unsubscribe(ui.Hook.ONMOUSELEAVE, hook .. "_leave") end)
            pcall(function() button:Destroy() end)
            pcall(function() label:Destroy() end)
        end)
        x = x + width + 8
    end
    content:SetSize(math.max(tabAreaWidth, totalWidth), TAB_LABEL_HEIGHT)
    viewport:SetScrollSize(math.max(tabAreaWidth, totalWidth), TAB_LABEL_HEIGHT)

    -- Draw the continuous strip above the tab components so inactive tab
    -- backgrounds cannot cover it. The active colour is a separate overlay.
    local bottomBorder = ui.Rectangle.new(parent)
    bottomBorder:SetPos(ROW_X, topY + TAB_LABEL_HEIGHT - 1)
    bottomBorder:SetSize(tabAreaWidth, 2)
    bottomBorder.colour = SECTION_HEADER_BOTTOM_BORDER
    bottomBorder.fill = true
    bottomBorder.clickthrough = true

    local activeUnderline = ui.Rectangle.new(parent)
    activeUnderline:SetPos(ROW_X, topY + TAB_LABEL_HEIGHT - 1)
    activeUnderline:SetSize(0, 2)
    activeUnderline.colour = SECTION_HEADER_TEXT
    activeUnderline.fill = true
    activeUnderline.clickthrough = true

    local function updateActiveUnderline()
        activeUnderline.hidden = true
        if not state.tabsVisible then return end
        local scrollX = viewport.scrollX or 0
        for _, tab in ipairs(tabs) do
            if manager._selectedSectionId == tab.section.id then
                local left = tab.x - scrollX
                local right = left + tab.width
                local visibleLeft = math.max(0, left)
                local visibleRight = math.min(tabAreaWidth, right)
                if visibleRight > visibleLeft then
                    activeUnderline:SetPos(ROW_X + visibleLeft,
                        topY + TAB_LABEL_HEIGHT - 1)
                    activeUnderline:SetSize(visibleRight - visibleLeft, 2)
                    activeUnderline.hidden = false
                end
                return
            end
        end
    end

    local scrollHook = "configlib_" .. manager.id .. "_tabs_scroll"
    local function scrollTabs(_, delta)
        local oldPosition = viewport.scrollX or 0
        local maxPosition = math.max(0, totalWidth - tabAreaWidth)
        local nextPosition = math.max(0, math.min(maxPosition, oldPosition + delta * 48))
        if nextPosition == oldPosition then return true end
        viewport:SetScrollPos(nextPosition, 0)
        if state.updateTabs then state.updateTabs() end
        return false
    end
    viewport:Subscribe(ui.Hook.ONSCROLLWHEEL, scrollHook, scrollTabs)
    content:Subscribe(ui.Hook.ONSCROLLWHEEL, scrollHook .. "_content", scrollTabs)
    addCleanup(state, function()
        pcall(function() viewport:Unsubscribe(ui.Hook.ONSCROLLWHEEL, scrollHook) end)
        pcall(function() content:Unsubscribe(ui.Hook.ONSCROLLWHEEL, scrollHook .. "_content") end)
        pcall(function() viewport:Destroy() end)
    end)
    addCleanup(state, function() background:Destroy() end)
    addCleanup(state, function() topBorder:Destroy() end)
    addCleanup(state, function() bottomBorder:Destroy() end)
    addCleanup(state, function() activeUnderline:Destroy() end)

    state.tabs = tabs
    state.tabBarComponents = {
        background, topBorder, viewport, bottomBorder, activeUnderline,
    }
    state.updateTabs = function()
        for _, tab in ipairs(tabs) do
            local active = manager._selectedSectionId == tab.section.id
            tab.button.fill = active
            tab.button.colour = active and PANEL_BACKGROUND_COLOUR or SECTION_HEADER_COLOUR
            tab.label.colour = active and SECTION_HEADER_TEXT
                or (tab.hovered and SECTION_HEADER_HOVER or SECTION_HEADER_IDLE)
        end
        updateActiveUnderline()
    end
    state.updateTabs()
end

function SettingsUI.render(parent, manager, options, onModeChange, onClose)
    options = options or {}
    if manager._refreshSectionLayout then manager:_refreshSectionLayout() end
    local entries = layoutEntries(manager)
    local sectionCount = 0
    local firstSectionId
    local selectedSectionFound = false
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            sectionCount = sectionCount + 1
            firstSectionId = firstSectionId or entry.section.id
            if entry.section.id == manager._selectedSectionId then selectedSectionFound = true end
        end
    end
    if not selectedSectionFound then
        manager._selectedSectionId = firstSectionId
        if firstSectionId then manager:_saveSelectedSection(firstSectionId) end
    end

    local state = {
        manager = manager,
        created = {},
        cleanups = {},
        interactiveControls = {},
        refreshers = {},
        componentVisibility = {},
        arrowAnimations = {},
        rows = {},
        locale = Localization.get(),
        compactMode = manager._compactMode,
        showDetails = manager._showDetails,
        sectionLayout = manager.sectionLayout,
        sectionCount = sectionCount,
        hasTabs = manager.sectionLayout == "TABBED" and sectionCount > 1,
        hideGeneralHeader = manager.sectionLayout == "ACCORDION"
            and sectionCount == 1 and firstSectionId == "general",
        isSearching = (manager._searchTerm or "") ~= "",
    }
    local settingsPanelId = id and id.Component
        and id.Component.PLUGIN_HUB_PARENT_MANAGE_SETTINGS__SETTINGS
    state.modalParent = getInterfaceComponent(settingsPanelId) or parent

    if addLibraryMarker(parent, manager, state) then
        enlargeSettingsWindow(state, parent)
    end

    state.parentWidth = parent.width or 420
    state.parentHeight = parent.height or 300

    state.animateArrow = function(arrow, targetRotation)
        local eventApi = type(Event) == "table" and Event.Draw or nil
        if eventApi == nil then
            arrow.rotationDegrees = targetRotation
            return
        end
        local previousHook = state.arrowAnimations[arrow]
        if previousHook then pcall(function() eventApi.Unsubscribe(previousHook) end) end

        arrowAnimationSequence = arrowAnimationSequence + 1
        local hook = "configlib_arrow_" .. tostring(arrowAnimationSequence)
        local startRotation = arrow.rotationDegrees or 0
        local elapsed = 0
        local ok = pcall(function()
            eventApi.Subscribe(hook, function(event)
                elapsed = elapsed + ((event and event.timeDeltaSecs) or 0.016) * 1000
                local progress = math.min(1, elapsed / 150)
                local eased = progress * progress * (3 - 2 * progress)
                arrow.rotationDegrees = startRotation
                    + (targetRotation - startRotation) * eased
                if progress >= 1 then
                    pcall(function() eventApi.Unsubscribe(hook) end)
                    state.arrowAnimations[arrow] = nil
                end
            end)
        end)
        if ok then
            state.arrowAnimations[arrow] = hook
            addCleanup(state, function()
                pcall(function() eventApi.Unsubscribe(hook) end)
            end)
        else
            arrow.rotationDegrees = targetRotation
        end
    end
    state.tabsVisible = state.hasTabs and not state.isSearching
    local compactTop = options.y or 0
    state.contentStartY = state.tabsVisible
        and (state.compactMode and compactTop + TAB_BAR_HEIGHT + BLOCK_GAP
            or TAB_TOP_Y + TAB_BAR_HEIGHT + BLOCK_GAP)
        or (state.compactMode and compactTop or HEADER_HEIGHT)
    state.viewportHeight = math.max(0, state.parentHeight - state.contentStartY)
    state.width = math.max(0, state.parentWidth - OUTER_PADDING * 2)
    state.scrollWidth = state.parentWidth
    state.reserveScrollbar = true
    state.width = math.max(0, state.width - SCROLLBAR_GUTTER)
    state.scrollWidth = math.max(0,
        state.parentWidth - OUTER_PADDING - 10 - SCROLLBAR_GAP)
    addSettingsPanel(parent, state, state.compactMode and compactTop or state.contentStartY)
    addScrollbar(parent, manager, state)

    local y = 0
    local settingIndex = 0
    local function addSettingRow(setting, section, hideSectionHeader)
        settingIndex = settingIndex + 1
        local row = {
            kind = "setting",
            setting = setting,
            section = section,
            components = {},
            localPositions = {},
            baseY = y,
        }
        state.rows[#state.rows + 1] = row
        state.currentRow = row
        row.height = renderSetting(state.content, setting, manager,
            settingIndex, y, state.width, state)
        state.currentRow = nil
        y = y + row.height + ROW_GAP
    end
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            if not state.hideGeneralHeader then
                local headerHeight = manager.sectionLayout == "ACCORDION"
                    and SECTION_ACCORDION_HEIGHT or SECTION_SEARCH_HEADER_HEIGHT
                local row = {
                    kind = "section",
                    section = entry.section,
                    components = {},
                    localPositions = {},
                    baseY = y,
                    height = headerHeight,
                }
                state.rows[#state.rows + 1] = row
                state.currentRow = row
                row.headerVisual = renderSectionHeader(state.content, entry.section,
                    y, state.width, state, {
                        height = headerHeight,
                        canToggle = manager.sectionLayout == "ACCORDION",
                        alwaysOpen = state.isSearching,
                        small = manager.sectionLayout == "TABBED",
                        hideCount = manager.sectionLayout == "TABBED",
                        hideArrow = state.isSearching,
                    })
                state.currentRow = nil
                y = y + row.height
            end
            for _, setting in ipairs(entry.settings) do
                addSettingRow(setting, entry.section)
            end
        else
            addSettingRow(entry.setting, nil)
        end
    end

    local emptyMessage = ui.Text.new(parent)
    emptyMessage:SetPos(ROW_X, state.contentStartY)
    emptyMessage:SetSize(state.width, 18)
    emptyMessage.font = config.Font.MUSEO_SANS_13PT_REGULAR.id
    emptyMessage.colour = DESCRIPTION_COLOUR
    emptyMessage.isShadowed = true
    emptyMessage.alignHorizontal = ui.AlignMode.CENTRE
    emptyMessage.clickthrough = true
    emptyMessage.hidden = true
    addCleanup(state, function() emptyMessage:Destroy() end)

    local clearSearchButton = FancyButton.new(parent, state.locale.clearSearch, function()
        manager._searchTerm = ""
        if state.searchField then state.searchField.content = "" end
        state.applyFilters()
    end, { width = 150 })
    clearSearchButton.root.hidden = true
    addCleanup(state, function() clearSearchButton:Destroy() end)

    state.updateViewport = function()
        local searching = (manager._searchTerm or "") ~= ""
        state.isSearching = searching
        state.tabsVisible = state.hasTabs and not searching
        local nextTop = state.tabsVisible
        and (state.compactMode and compactTop + TAB_BAR_HEIGHT + BLOCK_GAP
            or TAB_TOP_Y + TAB_BAR_HEIGHT + BLOCK_GAP)
            or (state.compactMode and compactTop or HEADER_HEIGHT)
        state.contentStartY = nextTop
        state.viewportHeight = math.max(0, state.parentHeight - nextTop)
        state.scroll:SetViewport(nextTop, state.viewportHeight)
        emptyMessage:SetSize(state.width, 18)
        for _, component in ipairs(state.tabBarComponents or {}) do
            component.hidden = not state.tabsVisible
        end
    end

    state.applyFilters = function()
        state.updateViewport()
        local rowY = 0
        local visibleIndex = 0
        local searchTerm = manager._searchTerm or ""
        local isSearching = searchTerm ~= ""
        local isTabbed = manager.sectionLayout == "TABBED"
        local matchingSettings, matchingSectionNames = {}, {}
        for _, row in ipairs(state.rows) do
            if row.kind == "setting" and row.section then
                if matchesSearch(row.setting, searchTerm) then
                    matchingSettings[row.section] = true
                end
                if searchTerm ~= "" and matchesSection(row.section, searchTerm) then
                    matchingSectionNames[row.section] = true
                end
            elseif row.kind == "section"
                and searchTerm ~= ""
                and matchesSection(row.section, searchTerm) then
                matchingSectionNames[row.section] = true
            end
        end

        for _, row in ipairs(state.rows) do
            if row.kind == "section" then
                local hasMatches = matchingSettings[row.section] == true
                    or matchingSectionNames[row.section] == true
                row.visible = isTabbed
                    and isSearching and hasMatches
                    or (not isTabbed and (not isSearching or hasMatches))
                if row.headerVisual then
                    local open = isSearching or not row.section.collapsed
                    local visual = row.headerVisual
                    local titleX = isSearching and visual.searchTitleX or visual.normalTitleX
                    visual.arrow.hidden = isSearching
                    if isSearching then
                        visual.arrow.rotationDegrees = open and 90 or 0
                    else
                        state.animateArrow(visual.arrow, open and 90 or 0)
                    end
                    visual.label:SetSize(
                        math.max(1, visual.width - titleX - visual.countWidth - 20),
                        visual.titleHeight
                    )
                    visual.label.content = truncateText(
                        visual.fullTitle,
                        visual.textFont,
                        math.max(1, visual.width - titleX - visual.countWidth - 20)
                    )
                    local labelPosition = row.localPositions[visual.label]
                    labelPosition.x = titleX
                    row.header.clickthrough = isSearching or isTabbed
                end
            else
                local matches = matchesSearch(row.setting, searchTerm)
                    or matchingSectionNames[row.section] == true
                if isTabbed and not isSearching then
                    row.visible = row.section ~= nil
                        and row.section.id == manager._selectedSectionId
                else
                    row.visible = matches and (row.section == nil or isSearching or isTabbed
                        or (state.hideGeneralHeader and row.section.id == "general")
                        or not row.section.collapsed)
                end
                if row.visible then
                    visibleIndex = visibleIndex + 1
                    if row.background then
                        row.background.colour = ROW_COLOURS[(visibleIndex - 1) % #ROW_COLOURS + 1]
                    end
                end
            end

            for _, component in ipairs(row.components) do
                local visibility = state.componentVisibility[component]
                local preserveHidden = visibility and visibility() or false
                pcall(function() component.hidden = not row.visible or preserveHidden end)
                if row.visible then
                    local localPosition = row.localPositions[component]
                    local x = localPosition.x
                    local componentY = rowY + localPosition.y
                    pcall(function() component:SetPos(x, componentY) end)
                end
            end

            if row.visible then
                rowY = rowY + row.height + ROW_GAP
            end
        end

        local noResults = isSearching and visibleIndex == 0
        local emptyStateHeight = 18 + 8 + 27
        local messageY = state.contentStartY
            + math.floor((state.viewportHeight - emptyStateHeight) / 2)
        emptyMessage.content = string.format(state.locale.noSettingsFound, searchTerm)
        emptyMessage:SetPos(ROW_X, messageY)
        emptyMessage.hidden = not noResults
        clearSearchButton.root:SetPos(
            ROW_X + math.floor((state.width - 150) / 2), messageY + 26)
        clearSearchButton.root.hidden = not noResults
        state.scroll:SetAlwaysShow(true)
        state.scroll:SetContentHeight(rowY)
        if state.updateTabs then state.updateTabs() end
    end
    state.refreshValues = function()
        for _, refresh in ipairs(state.refreshers) do
            pcall(refresh)
        end
    end

    if not state.compactMode then
        addSettingsToolbar(parent, manager, state, onModeChange)
    end
    if manager.sectionLayout == "TABBED" then
        addSectionTabs(parent, manager, state, entries, options)
    end
    state.applyFilters()
    addHeaderButtons(parent, manager, state, onModeChange, onClose)

    return function()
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
