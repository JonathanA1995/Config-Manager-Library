-- A compact anchored tooltip, following PrettyUI's overlay positioning pattern.
local AnchoredTooltip = {}

function AnchoredTooltip.attach(target, targetParent, text)
    local host = targetParent and targetParent.parent or targetParent
    if target == nil or host == nil then return nil end

    local width = math.min(280, math.max(120, #text * 6 + 18))
    local height = 42
    local root = ui.Layer.new(host)
    root:SetSize(width, height)
    root.hidden = true
    root.clickthrough = true

    local background = ui.Rectangle.new(root)
    background:SetPos(1, 1)
    background:SetSize(width - 2, height - 2)
    background.colour = Vector4.new(18 / 255, 16 / 255, 13 / 255, 0.98)
    background.fill = true
    background.clickthrough = true

    local label = ui.Text.new(root)
    label:SetPos(8, 4)
    label:SetSize(width - 16, height - 8)
    label.font = config.Font.MUSEO_SANS_11PT_REGULAR_MULTILINE.id
    label.colour = Vector4.new(219 / 255, 207 / 255, 199 / 255, 1)
    label.isShadowed = true
    label.content = text
    label.maxLines = 2
    label.clickthrough = true

    local function show()
        local x = (targetParent.x or 0) + (target.x or 0) + math.floor(((target.width or 0) - width) / 2)
        local y = (targetParent.y or 0) + (target.y or 0) + (target.height or 0) + 4
        local hostWidth, hostHeight = host.width or 0, host.height or 0
        if y + height > hostHeight then y = (targetParent.y or 0) + (target.y or 0) - height - 4 end
        x = math.max(0, math.min(x, math.max(0, hostWidth - width)))
        y = math.max(0, math.min(y, math.max(0, hostHeight - height)))
        root:SetPos(x, y)
        root.hidden = false
        root:MoveToFront()
    end
    local function hide() root.hidden = true end

    local hook = "configlib_tooltip_" .. tostring(target.interfaceID) .. "_" .. tostring(target.x)
    target:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "_show", show)
    target:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide", hide)
    return {
        Destroy = function()
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSEOVER, hook .. "_show") end)
            pcall(function() target:Unsubscribe(ui.Hook.ONMOUSELEAVE, hook .. "_hide") end)
            pcall(function() root:Destroy() end)
        end,
    }
end

return AnchoredTooltip
