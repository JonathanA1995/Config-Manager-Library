local SliderButtons = {}
local BUTTON_SIZE = 16

local SPRITES = {
    decrease = {
        active = id.Sprite.RS3_BTN_DECREASE_ACTIVE_SMALL,
        hover = id.Sprite.RS3_BTN_DECREASE_OVER_SMALL,
    },
    increase = {
        active = id.Sprite.RS3_BTN_INCREASE_ACTIVE_SMALL,
        hover = id.Sprite.RS3_BTN_INCREASE_OVER_SMALL,
    },
}

function SliderButtons.create(uiApi, parent, direction, hook, onClick)
    local sprites = direction < 0 and SPRITES.decrease or SPRITES.increase
    local button = uiApi.Layer.new(parent)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button.clickthrough = false

    local icon = uiApi.Sprite.new(button)
    icon:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    icon.spriteID = sprites.active
    icon.clickthrough = true

    local clickHook = hook .. "_click"
    local hoverHook = hook .. "_hover"
    local leaveHook = hook .. "_leave"
    button:Subscribe(uiApi.Hook.ONCLICK, clickHook, function()
        onClick()
        return false
    end)
    button:Subscribe(uiApi.Hook.ONMOUSEOVER, hoverHook, function()
        icon.spriteID = sprites.hover
        return true
    end)
    button:Subscribe(uiApi.Hook.ONMOUSELEAVE, leaveHook, function()
        icon.spriteID = sprites.active
        return true
    end)

    local function cleanup()
        pcall(function() button:Unsubscribe(uiApi.Hook.ONCLICK, clickHook) end)
        pcall(function() button:Unsubscribe(uiApi.Hook.ONMOUSEOVER, hoverHook) end)
        pcall(function() button:Unsubscribe(uiApi.Hook.ONMOUSELEAVE, leaveHook) end)
        pcall(function() button:Destroy() end)
    end

    return button, cleanup
end

return SliderButtons
