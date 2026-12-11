local SliderValues = require("modules/slider_values")

local SliderDrag = {}
local THUMB_WIDTH = 11
local DRAG_HITBOX_WIDTH = 18
local capturedOrigins = setmetatable({}, { __mode = "k" })

local function beginCapture(component)
    capturedOrigins[component] = {
        x = component.x or 0,
        y = component.y or 0,
    }
end

local function capturedPosition(component, x, y)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    local origin = capturedOrigins[component]
    return {
        x = (origin and origin.x or component.x or 0) + x,
        y = (origin and origin.y or component.y or 0) + y,
    }
end

local function endCapture(component)
    capturedOrigins[component] = nil
end

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function SliderDrag.bind(uiApi, parent, control, definition, onValue, hook, onPosition)
    local surface = uiApi.Layer.new(parent)
    surface.clickthrough = false

    local dragging = false
    local dragStartX
    local dragStartValue

    local function isInsideSlider(x, y)
        local left = control.x or 0
        local top = control.y or 0
        return type(x) == "number"
            and type(y) == "number"
            and x >= left
            and x <= left + (control.width or 0)
            and y >= top
            and y <= top + (control.height or 0)
    end

    local function moveThumbHitbox()
        if dragging then return end
        local minValue, maxValue = SliderValues.toUiRange(definition, definition.default)
        local value = control.value
        local ratio = clamp((value - minValue) / (maxValue - minValue), 0, 1)
        local travel = math.max(0, control.width - THUMB_WIDTH)
        local thumbCenter = (control.x or 0) + THUMB_WIDTH / 2 + travel * ratio
        local x = math.floor(thumbCenter - DRAG_HITBOX_WIDTH / 2)
        local y = control.y or 0
        surface:SetPos(x, y)
        surface:SetSize(DRAG_HITBOX_WIDTH, control.height or 32)
        surface.hidden = false
        surface:MoveToFront()
        if onPosition then onPosition(surface, x, y) end
    end

    local function setFromDragX(x)
        local minValue, maxValue, _, scale, increment =
            SliderValues.toUiRange(definition, definition.default)
        local travel = math.max(1, control.width - THUMB_WIDTH)
        local rawValue = dragStartValue + (x - dragStartX) * (maxValue - minValue) / travel
        rawValue = clamp(rawValue, minValue, maxValue)
        local steps = math.floor((rawValue - minValue) / increment + 0.5)
        local value = math.min(maxValue, minValue + steps * increment)
        if rawValue >= maxValue then value = maxValue end
        onValue(SliderValues.fromUiValue(value, scale))
        return value
    end

    local function start(component, x, y)
        if type(x) ~= "number" or type(y) ~= "number" then return true end
        local parentX = (surface.x or 0) + x
        local parentY = (surface.y or 0) + y
        if not isInsideSlider(parentX, parentY) then return false end
        beginCapture(surface)
        local mouse = capturedPosition(surface, x, y)
        dragging = true
        dragStartX = mouse and mouse.x or parentX
        dragStartValue = control.value
        surface:SetPos(0, 0)
        surface:SetSize(0, 0, 1.0, 1.0)
        surface:MoveToFront()
        return false
    end

    local function finish()
        endCapture(surface)
        dragging = false
        dragStartX = nil
        dragStartValue = nil
        moveThumbHitbox()
    end

    local function update(_, x, y)
        if not dragging then return true end
        local mouse = capturedPosition(surface, x, y)
        if mouse then setFromDragX(mouse.x) end
        return false
    end

    local function stop(_, x, y)
        if not dragging then return false end
        local mouse = capturedPosition(surface, x, y)
        if mouse then setFromDragX(mouse.x) end
        finish()
        return false
    end

    local function drag(component, x, y)
        if not dragging then
            if type(x) ~= "number" or type(y) ~= "number" then return false end
            local mouse = capturedPosition(surface, x, y)
            local parentX = mouse and mouse.x or ((surface.x or 0) + x)
            local parentY = mouse and mouse.y or ((surface.y or 0) + y)
            if not isInsideSlider(parentX, parentY) then return false end
            return start(component, x, y)
        end
        return update(component, x, y)
    end

    local function complete(component, _, x, y)
        return stop(component, x, y)
    end

    local clickHook = hook .. "_drag_start"
    local holdHook = hook .. "_drag_hold"
    local moveHook = hook .. "_drag_move"
    local releaseHook = hook .. "_drag_release"
    local completeHook = hook .. "_drag_complete"

    surface:Subscribe(uiApi.Hook.ONCLICK, clickHook, start)
    surface:Subscribe(uiApi.Hook.ONHOLD, holdHook, update)
    surface:Subscribe(uiApi.Hook.ONDRAG, moveHook, drag)
    surface:Subscribe(uiApi.Hook.ONRELEASE, releaseHook, stop)
    surface:Subscribe(uiApi.Hook.ONDRAGCOMPLETE, completeHook, complete)
    moveThumbHitbox()

    local function cleanup()
        endCapture(surface)
        dragging = false
        dragStartX = nil
        dragStartValue = nil
        pcall(function() surface:Unsubscribe(uiApi.Hook.ONCLICK, clickHook) end)
        pcall(function() surface:Unsubscribe(uiApi.Hook.ONHOLD, holdHook) end)
        pcall(function() surface:Unsubscribe(uiApi.Hook.ONDRAG, moveHook) end)
        pcall(function() surface:Unsubscribe(uiApi.Hook.ONRELEASE, releaseHook) end)
        pcall(function() surface:Unsubscribe(uiApi.Hook.ONDRAGCOMPLETE, completeHook) end)
        surface:Destroy()
    end

    return cleanup, moveThumbHitbox, surface
end

return SliderDrag
