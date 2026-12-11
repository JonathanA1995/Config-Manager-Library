-- A compact anchored tooltip, following PrettyUI's overlay positioning pattern.
local AnchoredTooltip = {}

function AnchoredTooltip.attach(target, targetParent, text, overlayParent)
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
    label.maxLines = 5
    label.clickthrough = true

    local hovered = false
    local function show()
        hovered = true
        if label.content == "" then return end
        local targetGlobal = target.xyGlobal
        local hostGlobal = host.xyGlobal
        local x, y
        if host == targetParent then
            -- Header controls and their tooltip share the settings-panel
            -- coordinate space. Avoid cross-interface global transforms here.
            x = (target.x or 0) + math.floor(((target.width or 0) - width) / 2)
            y = (target.y or 0) + (target.height or 0) + 4
        elseif targetGlobal and hostGlobal then
            x = targetGlobal.x - hostGlobal.x + math.floor(((target.width or 0) - width) / 2)
            y = targetGlobal.y - hostGlobal.y + (target.height or 0) + 4
        else
            x = (targetParent.x or 0) + (target.x or 0)
                + math.floor(((target.width or 0) - width) / 2)
            y = (targetParent.y or 0) + (target.y or 0) + (target.height or 0) + 4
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
        root.hidden = true
    end

    local function setText(value)
        value = tostring(value or "")
        label.content = value
        if value == "" then
            root.hidden = true
            return
        end

        width = math.min(280, math.max(140, #value * 6 + 20))
        local charsPerLine = math.max(12, math.floor((width - 16) / 6))
        local lines = math.min(5, math.max(1, math.ceil(#value / charsPerLine)))
        height = 8 + lines * 15
        root:SetSize(width, height)
        background:SetSize(width, height)
        label:SetSize(width - 16, height - 8)
        if hovered then show() end
    end

    local hook = "configlib_tooltip_" .. tostring(target.interfaceID) .. "_" .. tostring(target.x)
    target:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "_show", show)
    target:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide", hide)
    setText(text)
    return {
        SetText = function(_, value) setText(value) end,
        Show = function() show() end,
        Hide = function() hide() end,
        Destroy = function()
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSEOVER, hook .. "_show") end)
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide") end)
            pcall(function() root:Destroy() end)
        end,
    }
end

return AnchoredTooltip
