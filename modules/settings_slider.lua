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

    local SliderValues = require("modules/slider_values")
    local SliderDrag = require("modules/slider_drag")
    local SliderButtons = require("modules/slider_buttons")
    local SliderLabels = require("modules/slider_labels")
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


    return renderSlider
end

return { create = createRenderer }
