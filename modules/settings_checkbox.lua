local function createRenderer(deps)
    local ui = deps.ui
    local id = deps.id
    local config = deps.config
    local addCleanup = deps.addCleanup
    local place = deps.place
    local addText = deps.addText
    local hookId = deps.hookId
    local trackControl = deps.trackControl
    local rowTextLayout = deps.rowTextLayout
    local attachFullTextTooltip = deps.attachFullTextTooltip
    local truncateText = deps.truncateText
    local settingTitleY = deps.settingTitleY
    local DESCRIPTION_LINE_HEIGHT = deps.DESCRIPTION_LINE_HEIGHT
    local STACKED_CONTROL_GAP = deps.STACKED_CONTROL_GAP
    local CONTROL_RIGHT_INSET = deps.CONTROL_RIGHT_INSET
    local ROW_X = deps.ROW_X
    local ROW_TEXT_INSET = deps.ROW_TEXT_INSET
    local TITLE_COLOUR = deps.TITLE_COLOUR
    local DESCRIPTION_COLOUR = deps.DESCRIPTION_COLOUR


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
