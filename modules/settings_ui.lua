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
local createComponentRenderers = require("modules/settings_components").create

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

local Layout = require("modules/settings_layout")
local layoutEntries = Layout.layoutEntries
local hasOnlyGeneralSection = Layout.hasOnlyGeneralSection

local ComponentRenderers = createComponentRenderers({
    addCleanup = addCleanup,
    place = place,
    addText = addText,
    hookId = hookId,
    trackControl = trackControl,
    setControlsLocked = setControlsLocked,
    rowTextLayout = rowTextLayout,
    attachFullTextTooltip = attachFullTextTooltip,
    truncateText = truncateText,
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
})
local settingRowHeight = ComponentRenderers.settingRowHeight
local renderSectionHeader = ComponentRenderers.renderSectionHeader
local renderSetting = ComponentRenderers.renderSetting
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

local createSectionTabs = require("modules/settings_tabs").create
local addSectionTabs = createSectionTabs({
    addCleanup = addCleanup,
    truncateText = truncateText,
    attachFullTextTooltip = attachFullTextTooltip,
    OUTER_PADDING = OUTER_PADDING,
    ROW_X = ROW_X,
    TAB_BAR_HEIGHT = TAB_BAR_HEIGHT,
    TAB_LABEL_HEIGHT = TAB_LABEL_HEIGHT,
    TAB_TOP_Y = TAB_TOP_Y,
    SECTION_HEADER_COLOUR = SECTION_HEADER_COLOUR,
    SECTION_HEADER_TOP_BORDER = SECTION_HEADER_TOP_BORDER,
    SECTION_HEADER_BOTTOM_BORDER = SECTION_HEADER_BOTTOM_BORDER,
    SECTION_HEADER_TEXT = SECTION_HEADER_TEXT,
    SECTION_HEADER_IDLE = SECTION_HEADER_IDLE,
    SECTION_HEADER_HOVER = SECTION_HEADER_HOVER,
    PANEL_BACKGROUND_COLOUR = PANEL_BACKGROUND_COLOUR,
})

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
