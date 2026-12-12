local function createRenderer(deps)
    local addCleanup = deps.addCleanup
    local place = deps.place
    local hookId = deps.hookId
    local setControlsLocked = deps.setControlsLocked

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
