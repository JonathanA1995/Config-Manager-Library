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


    return renderInput
end

return { create = createRenderer }
