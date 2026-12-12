local function createSectionTabs(deps)
    local addCleanup = deps.addCleanup
    local truncateText = deps.truncateText
    local attachFullTextTooltip = deps.attachFullTextTooltip
    local OUTER_PADDING = deps.OUTER_PADDING
    local ROW_X = deps.ROW_X
    local TAB_BAR_HEIGHT = deps.TAB_BAR_HEIGHT
    local TAB_LABEL_HEIGHT = deps.TAB_LABEL_HEIGHT
    local TAB_TOP_Y = deps.TAB_TOP_Y
    local SECTION_HEADER_COLOUR = deps.SECTION_HEADER_COLOUR
    local SECTION_HEADER_TOP_BORDER = deps.SECTION_HEADER_TOP_BORDER
    local SECTION_HEADER_BOTTOM_BORDER = deps.SECTION_HEADER_BOTTOM_BORDER
    local SECTION_HEADER_TEXT = deps.SECTION_HEADER_TEXT
    local SECTION_HEADER_IDLE = deps.SECTION_HEADER_IDLE
    local SECTION_HEADER_HOVER = deps.SECTION_HEADER_HOVER
    local PANEL_BACKGROUND_COLOUR = deps.PANEL_BACKGROUND_COLOUR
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

    return addSectionTabs
end

return { create = createSectionTabs }