-- A compact anchored tooltip, following PrettyUI's overlay positioning pattern.
local AnchoredTooltip = {}
local tooltipSequence = 0

function AnchoredTooltip.attach(target, targetParent, text, overlayParent, options)
    options = options or {}
    local host = overlayParent or (targetParent and targetParent.parent) or targetParent
    if target == nil or host == nil then return nil end

    local width = 120
    local height = 34
    local root = ui.Layer.new(host)
    root:SetSize(width, height)
    root.hidden = true
    root.clickthrough = true

    local background = ui.Rectangle.new(root)
    background:SetPos(0, 0)
    background:SetSize(width, height)
    background.colour = Vector4.new(18 / 255, 16 / 255, 13 / 255, 0.98)
    background.fill = true
    background.clickthrough = true

    local label = ui.Text.new(root)
    label:SetPos(8, 4)
    label:SetSize(width - 16, height - 8)
    label.font = config.Font.MUSEO_SANS_11PT_REGULAR_MULTILINE.id
    label.colour = Vector4.new(219 / 255, 207 / 255, 199 / 255, 1)
    label.isShadowed = true
    label.content = text or ""
    label.maxLines = options.singleLine and 1 or 5
    label.clickthrough = true

    local hovered = false
    local hook
    local delayHook
    local function cancelDelay()
        if delayHook and type(Event) == "table" and Event.Draw then
            pcall(function() Event.Draw.Unsubscribe(delayHook) end)
        end
        delayHook = nil
    end
    local function show()
        cancelDelay()
        hovered = true
        if label.content == "" then return end
        local targetGlobal = target.xyGlobal
        local hostGlobal = host.xyGlobal
        local x, y, targetX, targetY
        if host == targetParent then
            -- Header controls and their tooltip share the settings-panel
            -- coordinate space. Avoid cross-interface global transforms here.
            targetX, targetY = target.x or 0, target.y or 0
        elseif targetGlobal and hostGlobal then
            targetX = targetGlobal.x - hostGlobal.x
            targetY = targetGlobal.y - hostGlobal.y
        else
            targetX = (targetParent.x or 0) + (target.x or 0)
            targetY = (targetParent.y or 0) + (target.y or 0)
        end
        x = options.alignRight
            and (targetX + (target.width or 0) - width)
            or (targetX + math.floor(((target.width or 0) - width) / 2))
        if options.placement == "top" then
            y = targetY - height - (options.offset or 6)
        else
            y = targetY + (target.height or 0) + (options.offset or 4)
        end
        local hostWidth, hostHeight = host.width or 0, host.height or 0
        if y + height > hostHeight then y = (targetParent.y or 0) + (target.y or 0) - height - 4 end
        x = math.max(0, math.min(x, math.max(0, hostWidth - width)))
        y = math.max(0, math.min(y, math.max(0, hostHeight - height)))
        root:SetPos(x, y)
        root.hidden = false
        root:MoveToFront()
    end
    local function hide()
        hovered = false
        cancelDelay()
        root.hidden = true
    end

    local function scheduleShow()
        hovered = true
        if label.content == "" then return end
        local delay = options.delay
        if delay == nil then delay = 400 end
        if delay <= 0 or type(Event) ~= "table" or Event.Draw == nil then
            show()
            return
        end
        cancelDelay()
        tooltipSequence = tooltipSequence + 1
        delayHook = hook .. "_delay_" .. tostring(tooltipSequence)
        local elapsed = 0
        local activeHook = delayHook
        Event.Draw.Subscribe(activeHook, function(event)
            if not hovered then
                cancelDelay()
                return
            end
            elapsed = elapsed + ((event and event.timeDeltaSecs) or 0.016) * 1000
            if elapsed >= delay then show() end
        end)
    end

    local function setText(value)
        value = tostring(value or "")
        label.content = value
        if value == "" then
            hide()
            return
        end

        if options.singleLine then
            local font = config.Font.MUSEO_SANS_11PT_REGULAR
            local measuredOk, measuredWidth = pcall(function()
                return font:GetStringWidth(value, false)
            end)
            local maximumWidth = math.max(140, (host.width or 300) - 16)
            width = math.min(maximumWidth,
                math.max(140, (measuredOk and measuredWidth or (#value * 6)) + 16))
            height = 23
        else
            width = math.min(280, math.max(140, #value * 6 + 20))
            local charsPerLine = math.max(12, math.floor((width - 16) / 6))
            local lines = math.min(5, math.max(1, math.ceil(#value / charsPerLine)))
            height = 8 + lines * 15
        end
        root:SetSize(width, height)
        background:SetSize(width, height)
        label:SetSize(width - 16, height - 8)
        if hovered then show() end
    end

    tooltipSequence = tooltipSequence + 1
    hook = "configlib_tooltip_" .. tostring(tooltipSequence)
    target:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "_show", scheduleShow)
    target:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide", hide)
    setText(text)
    return {
        SetText = function(_, value) setText(value) end,
        Show = function() show() end,
        Hide = function() hide() end,
        Destroy = function()
            hide()
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSEOVER, hook .. "_show") end)
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide") end)
            pcall(function() root:Destroy() end)
        end,
    }
end

return AnchoredTooltip
