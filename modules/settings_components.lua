local function createComponentRenderers(deps)

    local addCleanup = deps.addCleanup
    local place = deps.place
    local addText = deps.addText
    local hookId = deps.hookId
    local trackControl = deps.trackControl
    local setControlsLocked = deps.setControlsLocked
    local rowTextLayout = deps.rowTextLayout
    local attachFullTextTooltip = deps.attachFullTextTooltip
    local truncateText = deps.truncateText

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

local context = {
    ui = ui, id = id, config = config, Vector4 = Vector4,
    addCleanup = addCleanup,
    place = place,
    addText = addText,
    hookId = hookId,
    trackControl = trackControl,
    setControlsLocked = setControlsLocked,
    rowTextLayout = rowTextLayout,
    attachFullTextTooltip = attachFullTextTooltip,
    truncateText = truncateText,
    settingTitleY = settingTitleY,
    settingRowHeight = settingRowHeight,
    settingControlGap = settingControlGap,
    sliderControlHeight = sliderControlHeight,
    addRowBackground = addRowBackground,
    ROW_GAP = ROW_GAP,
    ROW_BASE_HEIGHT = ROW_BASE_HEIGHT,
    COMPACT_CONTROL_ROW_HEIGHT = COMPACT_CONTROL_ROW_HEIGHT,
    SECTION_ACCORDION_HEIGHT = SECTION_ACCORDION_HEIGHT,
    DESCRIPTION_LINE_HEIGHT = DESCRIPTION_LINE_HEIGHT,
    STACKED_CONTROL_GAP = STACKED_CONTROL_GAP,
    SLIDER_DESCRIPTION_GAP = SLIDER_DESCRIPTION_GAP,
    STACKED_ROW_BOTTOM_PADDING = STACKED_ROW_BOTTOM_PADDING,
    SLIDER_CONTROL_HEIGHT = SLIDER_CONTROL_HEIGHT,
    SLIDER_COMPACT_CONTROL_HEIGHT = SLIDER_COMPACT_CONTROL_HEIGHT,
    SLIDER_BUTTON_WIDTH = SLIDER_BUTTON_WIDTH,
    SLIDER_BUTTON_HEIGHT = SLIDER_BUTTON_HEIGHT,
    SLIDER_BUTTON_GAP = SLIDER_BUTTON_GAP,
    SLIDER_BUTTON_INSET = SLIDER_BUTTON_INSET,
    INPUT_HEIGHT = INPUT_HEIGHT,
    CONTROL_WIDTH = CONTROL_WIDTH,
    CONTROL_RIGHT_INSET = CONTROL_RIGHT_INSET,
    ROW_X = ROW_X,
    ROW_TEXT_INSET = ROW_TEXT_INSET,
    TEXT_CONTROL_GAP = TEXT_CONTROL_GAP,
    ROW_COLOURS = ROW_COLOURS,
    TITLE_COLOUR = TITLE_COLOUR,
    DESCRIPTION_COLOUR = DESCRIPTION_COLOUR,
    SECTION_HEADER_COLOUR = SECTION_HEADER_COLOUR,
    SECTION_HEADER_TOP_BORDER = SECTION_HEADER_TOP_BORDER,
    SECTION_HEADER_BOTTOM_BORDER = SECTION_HEADER_BOTTOM_BORDER,
    SECTION_HEADER_TEXT = SECTION_HEADER_TEXT,
    SECTION_HEADER_IDLE = SECTION_HEADER_IDLE,
    SECTION_HEADER_HOVER = SECTION_HEADER_HOVER,
}
local renderCheckbox = require("modules/settings_checkbox").create(context)
local dropdownRenderers = require("modules/settings_dropdown").create(context)
local renderDropdown = dropdownRenderers.renderDropdown
local getFontOptions = dropdownRenderers.getFontOptions
local renderSlider = require("modules/settings_slider").create(context)
local renderInput = require("modules/settings_input").create(context)
local renderColour = require("modules/settings_colour").create(context)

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


    return {
        settingRowHeight = settingRowHeight,
        renderSectionHeader = renderSectionHeader,
        renderSetting = renderSetting,
    }
end

return { create = createComponentRenderers }