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


    return renderCheckbox
end

return { create = createRenderer }
