local NativeScroll = {}

local BAR_WIDTH = 16
local ARROW_SIZE = 16
local END_SIZE = 5
local MIN_THUMB_HEIGHT = 24
local ARROW_STEP = 6

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function makeSprite(parent, name, clickthrough)
    local sprite = ui.Sprite.new(parent)
    local spriteId = id.Sprite[name]
    if spriteId ~= nil then sprite.spriteID = spriteId end
    sprite.clickthrough = clickthrough ~= false
    return sprite
end

function NativeScroll.new(parent, options)
    options = options or {}
    local self = {
        parent = parent,
        scrollY = 0,
        contentHeight = 0,
        width = options.width,
        height = options.height,
        contentWidth = options.contentWidth,
        x = options.x or 0,
        y = options.y or 0,
        barX = options.barX,
        alwaysShow = options.alwaysShow == true,
        scrollStep = options.scrollStep or 42,
        hook = options.hook or "configlib_native_scroll",
        cleanups = {},
    }
    self.viewport = ui.Layer.new(parent)
    self.viewport:SetPos(self.x, self.y)
    self.viewport:SetSize(self.contentWidth, self.height)
    self.viewport:SetScrollSize(self.contentWidth, 0)

    self.content = ui.Layer.new(self.viewport)
    self.content:SetSize(self.contentWidth, 0)

    self.upArrow = makeSprite(parent, "SCROLLBAR_V2_0", false)
    self.downArrow = makeSprite(parent, "SCROLLBAR_V2_1", false)
    self.track = ui.Layer.new(parent)
    self.trackTop = makeSprite(self.track, "SCROLLBAR_DRAGGER_V2_3")
    self.trackTop:SetSize(BAR_WIDTH, END_SIZE)
    self.trackCentre = makeSprite(self.track, "SCROLLBAR_DRAGGER_V2_3")
    self.trackCentre:SetPos(0, END_SIZE)
    self.trackCentre.isTiling = true
    self.trackBottom = makeSprite(self.track, "SCROLLBAR_DRAGGER_V2_3")
    self.thumb = ui.Layer.new(self.track)
    self.thumbTop = makeSprite(self.thumb, "SCROLLBAR_DRAGGER_V2_0")
    self.thumbTop:SetSize(BAR_WIDTH, END_SIZE)
    self.thumbCentre = makeSprite(self.thumb, "SCROLLBAR_DRAGGER_V2_1")
    self.thumbCentre:SetPos(0, END_SIZE)
    self.thumbCentre.isTiling = true
    self.thumbBottom = makeSprite(self.thumb, "SCROLLBAR_DRAGGER_V2_2")

    self.thumbDrag = ui.Layer.new(parent)
    self.thumbDrag.clickthrough = false
    self.thumbDrag:MoveToFront()
    self.dragStart = nil

    local function subscribe(component, event, suffix, callback)
        local hook = self.hook .. "_" .. suffix
        component:Subscribe(event, hook, callback)
        self.cleanups[#self.cleanups + 1] = function()
            pcall(function() component:Unsubscribe(event, hook) end)
        end
    end

    local function maxScroll()
        return math.max(0, self.contentHeight - self.height)
    end

    local function refreshThumbDrag()
        if self.dragStart then return end
        self.thumbDrag:SetPos(self.barX, self.y + ARROW_SIZE + self.thumbY)
        self.thumbDrag:SetSize(BAR_WIDTH, self.thumbHeight)
        self.thumbDrag.hidden = not self.visible or maxScroll() <= 0
    end

    function self:SetScrollPosition(position)
        self.scrollY = clamp(math.floor(position or 0), 0, maxScroll())
        self.viewport:SetScrollPos(0, self.scrollY)
        local thumbTravel = self.trackHeight - self.thumbHeight
        self.thumbY = maxScroll() > 0 and thumbTravel > 0
            and math.floor(self.scrollY / maxScroll() * thumbTravel) or 0
        self.thumb:SetPos(0, self.thumbY)
        refreshThumbDrag()
    end

    function self:ScrollBy(delta)
        local previous = self.scrollY
        self:SetScrollPosition(previous + delta)
        return self.scrollY ~= previous
    end

    function self:SetContentHeight(contentHeight)
        self.contentHeight = math.max(0, math.floor(contentHeight or 0))
        self.content:SetSize(self.contentWidth, self.contentHeight)
        self.viewport:SetScrollSize(self.contentWidth, self.contentHeight)
        self.visible = self.alwaysShow or self.contentHeight > self.height
        self.trackHeight = math.max(1, self.height - ARROW_SIZE * 2)
        self.thumbHeight = clamp(
            math.floor(self.trackHeight * self.height / math.max(self.contentHeight, self.height, 1)),
            math.min(MIN_THUMB_HEIGHT, self.trackHeight),
            self.trackHeight
        )
        local canScroll = maxScroll() > 0
        self.track:SetPos(self.barX, self.y + ARROW_SIZE)
        self.track:SetSize(BAR_WIDTH, self.trackHeight)
        self.trackCentre:SetSize(BAR_WIDTH, math.max(1, self.trackHeight - END_SIZE * 2))
        self.trackBottom:SetPos(0, -END_SIZE, 0, 1.0)
        self.trackBottom:SetSize(BAR_WIDTH, END_SIZE)
        self.thumb:SetSize(BAR_WIDTH, self.thumbHeight)
        self.thumb.hidden = not canScroll
        self.thumbCentre:SetSize(BAR_WIDTH, math.max(1, self.thumbHeight - END_SIZE * 2))
        self.thumbBottom:SetPos(0, -END_SIZE, 0, 1.0)
        self.thumbBottom:SetSize(BAR_WIDTH, END_SIZE)
        self.upArrow:SetPos(self.barX, self.y)
        self.upArrow:SetSize(BAR_WIDTH, ARROW_SIZE)
        self.downArrow:SetPos(self.barX, self.y + self.height - ARROW_SIZE)
        self.downArrow:SetSize(BAR_WIDTH, ARROW_SIZE)
        self.upArrow.hidden = not self.visible
        self.downArrow.hidden = not self.visible
        self.track.hidden = not self.visible
        self.upArrow.clickthrough = not canScroll
        self.downArrow.clickthrough = not canScroll
        self.track.clickthrough = not canScroll
        self:SetScrollPosition(self.scrollY)
    end

    function self:SetViewport(y, height)
        self.y = y
        self.height = math.max(0, height)
        self.viewport:SetPos(self.x, self.y)
        self.viewport:SetSize(self.contentWidth, self.height)
        self:SetContentHeight(self.contentHeight)
    end

    function self:SetAlwaysShow(alwaysShow)
        self.alwaysShow = alwaysShow == true
        self:SetContentHeight(self.contentHeight)
    end

    local function onWheel(_, delta)
        if maxScroll() <= 0 then return true end
        if self:ScrollBy(delta * self.scrollStep) then return false end
        return true
    end
    subscribe(self.viewport, ui.Hook.ONSCROLLWHEEL, "viewport_wheel", onWheel)
    subscribe(self.content, ui.Hook.ONSCROLLWHEEL, "content_wheel", onWheel)
    subscribe(self.track, ui.Hook.ONSCROLLWHEEL, "track_wheel", onWheel)
    subscribe(self.upArrow, ui.Hook.ONSCROLLWHEEL, "up_wheel", onWheel)
    subscribe(self.downArrow, ui.Hook.ONSCROLLWHEEL, "down_wheel", onWheel)
    subscribe(self.thumbDrag, ui.Hook.ONSCROLLWHEEL, "thumb_wheel", onWheel)

    subscribe(self.upArrow, ui.Hook.ONCLICK, "up_click", function()
        if maxScroll() <= 0 then return true end
        self:ScrollBy(-ARROW_STEP)
        return false
    end)
    subscribe(self.downArrow, ui.Hook.ONCLICK, "down_click", function()
        if maxScroll() <= 0 then return true end
        self:ScrollBy(ARROW_STEP)
        return false
    end)
    subscribe(self.track, ui.Hook.ONCLICK, "track_click", function(_, _, clickY)
        if maxScroll() <= 0 then return true end
        if self.thumbDrag.isMouseOver
            or (clickY >= self.thumbY and clickY <= self.thumbY + self.thumbHeight) then
            return false
        end
        local travel = self.trackHeight - self.thumbHeight
        if travel > 0 and maxScroll() > 0 then
            local targetThumbY = clamp(clickY - self.thumbHeight / 2, 0, travel)
            self:SetScrollPosition(targetThumbY * maxScroll() / travel)
        end
        return false
    end)
    subscribe(self.upArrow, ui.Hook.ONHOLD, "up_hold", function()
        if maxScroll() <= 0 then return true end
        self:ScrollBy(-ARROW_STEP)
        return false
    end)
    subscribe(self.downArrow, ui.Hook.ONHOLD, "down_hold", function()
        if maxScroll() <= 0 then return true end
        self:ScrollBy(ARROW_STEP)
        return false
    end)

    local function stopDragging()
        self.dragStart = nil
        self:SetScrollPosition(self.scrollY)
        return false
    end
    subscribe(self.thumbDrag, ui.Hook.ONCLICK, "thumb_click", function()
        if not self.visible or maxScroll() <= 0 then return true end
        self.dragStart = {
            captureExpanded = false,
            awaitingBaseline = false,
            scrollY = self.scrollY,
        }
        return false
    end)
    subscribe(self.thumbDrag, ui.Hook.ONHOLD, "thumb_hold", function(_, _, mouseY)
        if not self.dragStart then return true end
        if not self.dragStart.captureExpanded then
            self.dragStart.captureExpanded = true
            self.dragStart.awaitingBaseline = true
            self.dragStart.scrollY = self.scrollY
            self.thumbDrag:SetPos(0, 0)
            self.thumbDrag:SetSize(self.parent.width or self.width, self.parent.height or self.height)
            self.thumbDrag:MoveToFront()
            return false
        end
        if self.dragStart.awaitingBaseline then
            self.dragStart.lastMouseY = mouseY
            self.dragStart.awaitingBaseline = false
            return false
        end
        local travel = self.trackHeight - self.thumbHeight
        if travel > 0 then
            local delta = mouseY - self.dragStart.lastMouseY
            local position = self.scrollY + delta * maxScroll() / travel
            self:SetScrollPosition(position)
        end
        self.dragStart.lastMouseY = mouseY
        return false
    end)
    subscribe(self.thumbDrag, ui.Hook.ONRELEASE, "thumb_release", stopDragging)
    subscribe(self.thumbDrag, ui.Hook.ONDRAGCOMPLETE, "thumb_drag_complete", stopDragging)

    function self:Destroy()
        self.dragStart = nil
        for index = #self.cleanups, 1, -1 do pcall(self.cleanups[index]) end
        for _, component in ipairs({ self.thumbDrag, self.track, self.upArrow,
            self.downArrow, self.viewport }) do
            pcall(function() component:Destroy() end)
        end
    end

    self:SetContentHeight(0)
    return self
end

return NativeScroll
