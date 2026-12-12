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

    local ColourPicker = require("modules/colour_picker")
    local getFontOptions = getFontOptions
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

    return renderColour
end

return { create = createRenderer }
