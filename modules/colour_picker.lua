-- HSV picker built from native RS3 UI components.

local ColourPicker = {}
ColourPicker.__index = ColourPicker

local FIELD_SIZE = 140
local HUE_WIDTH = 18
local ALPHA_WIDTH = 120
local ALPHA_HEIGHT = 16
local ALPHA_X = 222
local ALPHA_Y = 140
local HUE_COLOURS = { 0xFF0000FF, 0xFF00FFFF, 0x0000FFFF, 0x00FFFFFF, 0x00FF00FF, 0xFFFF00FF, 0xFF0000FF }

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function pack(red, green, blue, alpha)
    local r = math.floor(clamp(red, 0, 1) * 255 + 0.5)
    local g = math.floor(clamp(green, 0, 1) * 255 + 0.5)
    local b = math.floor(clamp(blue, 0, 1) * 255 + 0.5)
    local a = math.floor(clamp(alpha, 0, 1) * 255 + 0.5)
    return r * 0x1000000 + g * 0x10000 + b * 0x100 + a
end

local function rgbToHsv(red, green, blue)
    local maximum = math.max(red, green, blue)
    local minimum = math.min(red, green, blue)
    local delta = maximum - minimum
    local hue = 0
    if delta > 0 then
        if maximum == red then
            hue = ((green - blue) / delta) % 6
        elseif maximum == green then
            hue = (blue - red) / delta + 2
        else
            hue = (red - green) / delta + 4
        end
        hue = hue / 6
    end
    local saturation = maximum == 0 and 0 or delta / maximum
    return hue, saturation, maximum
end

local function hsvToRgb(hue, saturation, value)
    local sector = (hue % 1) * 6
    local index = math.floor(sector)
    local fraction = sector - index
    local low = value * (1 - saturation)
    local falling = value * (1 - fraction * saturation)
    local rising = value * (1 - (1 - fraction) * saturation)
    index = index % 6
    if index == 0 then return value, rising, low end
    if index == 1 then return falling, value, low end
    if index == 2 then return low, value, rising end
    if index == 3 then return low, falling, value end
    if index == 4 then return rising, low, value end
    return value, low, falling
end

local function colourFromText(text, alpha)
    local digits = tostring(text):match("^#?(%x+)$")
    if not digits or (#digits ~= 6 and #digits ~= 8) then return nil end
    local number = tonumber(digits, 16)
    if #digits == 6 then
        return {
            r = math.floor(number / 0x10000) / 255,
            g = math.floor(number / 0x100) % 0x100 / 255,
            b = number % 0x100 / 255,
            a = alpha,
        }
    end
    return {
        r = math.floor(number / 0x1000000) / 255,
        g = math.floor(number / 0x10000) % 0x100 / 255,
        b = math.floor(number / 0x100) % 0x100 / 255,
        a = number % 0x100 / 255,
    }
end

local function colourText(colour)
    local red = math.floor(colour.r * 255 + 0.5)
    local green = math.floor(colour.g * 255 + 0.5)
    local blue = math.floor(colour.b * 255 + 0.5)
    local alpha = math.floor(colour.a * 255 + 0.5)
    if alpha == 255 then return string.format("#%02X%02X%02X", red, green, blue) end
    return string.format("#%02X%02X%02X%02X", red, green, blue, alpha)
end

local function rectangle(parent, x, y, width, height, colour)
    local component = ui.Rectangle.new(parent)
    component:SetPos(x, y)
    component:SetSize(width, height)
    if type(colour) == "table" and colour.r ~= nil then
        component.colour = Vector4.new(colour.r, colour.g, colour.b, colour.a)
    else
        component.colour = colour
    end
    component.fill = true
    component.clickthrough = true
    return component
end

local function text(parent, content, x, y, width, height, font, colour, alignment)
    local component = ui.Text.new(parent)
    component:SetPos(x, y)
    component:SetSize(width, height)
    component.content = content
    component.font = font
    component.colour = colour
    component.isShadowed = true
    component.alignVertical = ui.AlignMode.CENTRE
    component.alignHorizontal = alignment or ui.AlignMode.TOPLEFT
    component.clickthrough = true
    return component
end

function ColourPicker.new(buttonParent, overlayParent, options)
    local self = setmetatable({
        buttonParent = buttonParent,
        overlayParent = overlayParent,
        options = options,
        colour = options.value,
        onChange = options.onChange,
        onOpen = options.onOpen,
        onClose = options.onClose,
        hook = options.hook,
        root = nil,
        overlay = nil,
    }, ColourPicker)

    self.root = ui.Layer.new(buttonParent)
    self.root:SetPos(options.x, options.y)
    self.root:SetSize(21, 21)
    self.root.clickthrough = false
    local frame = rectangle(self.root, 0, 0, 21, 21, Vector4.new(0.08, 0.07, 0.06, 1))
    local swatch = rectangle(self.root, 2, 2, 17, 17, self.colour)
    self.swatch = swatch
    self.frame = frame
    self.root:Subscribe(ui.Hook.ONCLICK, options.hook .. "_open", function()
        self:Open()
        return false
    end)
    return self
end

function ColourPicker:SetColour(colour)
    self.colour = colour
    if self.swatch then self.swatch.colour = Vector4.new(colour.r, colour.g, colour.b, colour.a) end
    if self.overlay then self:_SetPending(colour) end
end

function ColourPicker:_SetPending(colour)
    self.pending = { r = colour.r, g = colour.g, b = colour.b, a = colour.a }
    self.hue, self.saturation, self.value = rgbToHsv(colour.r, colour.g, colour.b)
    self:_UpdateVisuals(true)
end

function ColourPicker:_PendingColour()
    local red, green, blue = hsvToRgb(self.hue, self.saturation, self.value)
    return { r = red, g = green, b = blue, a = self.pending.a }
end

function ColourPicker:_DrawField()
    self.fieldCanvas:Clear()
    for x = 0, FIELD_SIZE - 1 do
        local value = x / (FIELD_SIZE - 1)
        local hueRed, hueGreen, hueBlue = hsvToRgb(self.hue, 1, value)
        local whiteRed, whiteGreen, whiteBlue = hsvToRgb(self.hue, 0, value)
        self.fieldCanvas:AddGradientV(x, 0, 1, FIELD_SIZE,
            pack(hueRed, hueGreen, hueBlue, 1),
            pack(whiteRed, whiteGreen, whiteBlue, 1))
    end
end

function ColourPicker:_DrawHue()
    self.hueCanvas:Clear()
    for index = 1, #HUE_COLOURS - 1 do
        local top = math.floor((index - 1) * FIELD_SIZE / (#HUE_COLOURS - 1))
        local bottom = math.floor(index * FIELD_SIZE / (#HUE_COLOURS - 1))
        self.hueCanvas:AddGradientV(0, top, HUE_WIDTH, bottom - top,
            HUE_COLOURS[index], HUE_COLOURS[index + 1])
    end
end

function ColourPicker:_DrawAlpha()
    if not self.alphaCanvas then return end
    if not self.alphaCheckerDrawn then
        self.alphaChecker:Clear()
        for y = 0, ALPHA_HEIGHT - 1, 8 do
            for x = 0, ALPHA_WIDTH - 1, 8 do
                local light = (math.floor(x / 8) + math.floor(y / 8)) % 2 == 0
                self.alphaChecker:AddRectangle(x, y, math.min(8, ALPHA_WIDTH - x),
                    math.min(8, ALPHA_HEIGHT - y), light and 0xA8A8A8FF or 0x606060FF)
            end
        end
        self.alphaCheckerDrawn = true
    end
    local red, green, blue = hsvToRgb(self.hue, self.saturation, self.value)
    local spectrumColour = pack(red, green, blue, 1)
    if self.alphaSpectrumColour == spectrumColour then return end
    self.alphaCanvas:Clear()
    self.alphaCanvas:AddGradientH(0, 0, ALPHA_WIDTH, ALPHA_HEIGHT,
        pack(red, green, blue, 0), pack(red, green, blue, 1))
    self.alphaSpectrumColour = spectrumColour
end

function ColourPicker:_UpdateVisuals(redrawField, keepText)
    if redrawField then self:_DrawField() end
    local x = math.floor(self.value * (FIELD_SIZE - 1) + 0.5)
    local y = math.floor((1 - self.saturation) * (FIELD_SIZE - 1) + 0.5)
    self.fieldMarkerH:SetPos(20 + x - 4, 42 + y)
    self.fieldMarkerV:SetPos(20 + x, 38 + y - 4)

    local hueY = math.floor((1 - self.hue) * (FIELD_SIZE - 1) + 0.5)
    self.hueMarker:SetPos(168, 41 + hueY)
    local colour = self:_PendingColour()
    self.preview.rgba = pack(colour.r, colour.g, colour.b, colour.a)
    self.pending = colour
    if self.alphaCanvas then
        self:_DrawAlpha()
        self.alphaMarker:SetPos(ALPHA_X + math.floor(colour.a * (ALPHA_WIDTH - 1) + 0.5), ALPHA_Y - 3)
        self.opacityValue.content = tostring(math.floor(colour.a * 100 + 0.5)) .. "%"
    end
    if self.hexField and not keepText then self.hexField.content = colourText(colour) end
end

function ColourPicker:_UpdateField(x, y)
    self.value = clamp(x / (FIELD_SIZE - 1), 0, 1)
    self.saturation = 1 - clamp(y / (FIELD_SIZE - 1), 0, 1)
    self:_UpdateVisuals(false)
end

function ColourPicker:_UpdateHue(y)
    self.hue = 1 - clamp(y / (FIELD_SIZE - 1), 0, 1)
    self:_UpdateVisuals(true)
end

function ColourPicker:_UpdateAlpha(x)
    self.pending.a = clamp(x / (ALPHA_WIDTH - 1), 0, 1)
    self:_UpdateVisuals(false)
end

function ColourPicker:_UpdateFromHit(kind, hit, x, y)
    local localX, localY
    if self.dragExpanded then
        localX, localY = x, y
    else
        localX, localY = hit.x + x, hit.y + y
    end
    if kind == "field" then
        self:_UpdateField(localX - 20, localY - 42)
    elseif kind == "hue" then
        self:_UpdateHue(localY - 42)
    else
        self:_UpdateAlpha(localX - ALPHA_X)
    end
end

function ColourPicker:_BindHitArea(hit, kind)
    local function update(component, x, y)
        if self.dragKind == kind then self:_UpdateFromHit(kind, component, x, y) end
        return false
    end
    local function start(component, x, y)
        self.dragKind = kind
        self.dragExpanded = false
        self:_UpdateFromHit(kind, component, x, y)
        component:SetPos(0, 0)
        component:SetSize(0, 0, 1, 1)
        component:MoveToFront()
        self.dragExpanded = true
        return false
    end
    local function finish(component, x, y)
        if self.dragKind == kind then update(component, x, y) end
        self.dragKind = nil
        self.dragExpanded = false
        if kind == "field" then
            component:SetPos(20, 42)
            component:SetSize(FIELD_SIZE, FIELD_SIZE)
        elseif kind == "hue" then
            component:SetPos(168, 42)
            component:SetSize(HUE_WIDTH, FIELD_SIZE)
        else
            component:SetPos(ALPHA_X, ALPHA_Y)
            component:SetSize(ALPHA_WIDTH, ALPHA_HEIGHT)
        end
        return false
    end

    hit:Subscribe(ui.Hook.ONCLICK, self.hook .. "_" .. kind .. "_start", start)
    hit:Subscribe(ui.Hook.ONHOLD, self.hook .. "_" .. kind .. "_hold", update)
    hit:Subscribe(ui.Hook.ONDRAG, self.hook .. "_" .. kind .. "_drag", function(component, x, y)
        if self.dragKind ~= kind then start(component, x, y) end
        return false
    end)
    hit:Subscribe(ui.Hook.ONRELEASE, self.hook .. "_" .. kind .. "_release", finish)
    hit:Subscribe(ui.Hook.ONDRAGCOMPLETE, self.hook .. "_" .. kind .. "_complete", function(component, _, x, y)
        return finish(component, x, y)
    end)
end

local function addActionButton(parent, label, x, hook, action)
    local button = ui.Button.new(parent)
    button:SetPos(x, 277)
    button:SetSize(120, 27)
    button.stylesheetID = id.StyleSheet.BUTTON_CORNERED_NEUTRAL or id.StyleSheet.BUTTON_DEFAULT
    button.label = label
    button:Subscribe(ui.Hook.ONBUTTONPRESSED, hook, function()
        action()
        return false
    end)
    return button
end

function ColourPicker:Open()
    if self.overlay then return end
    if self.onOpen then self.onOpen() end

    local parent = self.overlayParent
    local width, height = 380, 318
    self.pending = { r = self.colour.r, g = self.colour.g, b = self.colour.b, a = self.colour.a }
    self.hue, self.saturation, self.value = rgbToHsv(self.colour.r, self.colour.g, self.colour.b)
    self.overlay = ui.Layer.new(parent)
    self.overlay:SetPos(0, 0)
    self.overlay:SetSize(0, 0, 1, 1)
    self.overlay:MoveToFront()

    local dim = ui.Rectangle.new(self.overlay)
    dim:SetPos(0, 0)
    dim:SetSize(0, 0, 1, 1)
    dim.colour = Vector4.new(0, 0, 0, 0.55)
    dim.fill = true
    dim.clickthrough = false

    local frame = ui.Layer.new(self.overlay)
    frame:SetSize(width, height)
    frame:SetPos(math.max(0, math.floor(((parent.width or width) - width) / 2)),
        math.max(0, math.floor(((parent.height or height) - height) / 2)))
    frame:MoveToFront()
    self.frameRoot = frame
    rectangle(frame, 1, 1, width - 2, height - 2, Vector4.new(18 / 255, 16 / 255, 13 / 255, 1))
    rectangle(frame, 0, 0, width, 2, Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1))
    rectangle(frame, 0, height - 2, width, 2, Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1))
    rectangle(frame, 0, 0, 2, height, Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1))
    rectangle(frame, width - 2, 0, 2, height, Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1))
    text(frame, self.options.title, 12, 5, width - 24, 26,
        id.Font.CINZEL_13PT_BOLD, Vector4.new(180 / 255, 160 / 255, 146 / 255, 1), ui.AlignMode.CENTRE)

    self.fieldCanvas = ui.Canvas.new(frame)
    self.fieldCanvas:SetPos(20, 42)
    self.fieldCanvas:SetSize(FIELD_SIZE, FIELD_SIZE)
    self.fieldCanvas.clickthrough = true
    self.hueCanvas = ui.Canvas.new(frame)
    self.hueCanvas:SetPos(168, 42)
    self.hueCanvas:SetSize(HUE_WIDTH, FIELD_SIZE)
    self.hueCanvas.clickthrough = true
    self.alphaChecker = ui.Canvas.new(frame)
    self.alphaChecker:SetPos(ALPHA_X, ALPHA_Y)
    self.alphaChecker:SetSize(ALPHA_WIDTH, ALPHA_HEIGHT)
    self.alphaChecker.clickthrough = true
    self.alphaCanvas = ui.Canvas.new(frame)
    self.alphaCanvas:SetPos(ALPHA_X, ALPHA_Y)
    self.alphaCanvas:SetSize(ALPHA_WIDTH, ALPHA_HEIGHT)
    self.alphaCanvas.clickthrough = true

    local fieldHit = ui.Layer.new(frame)
    fieldHit:SetPos(20, 42)
    fieldHit:SetSize(FIELD_SIZE, FIELD_SIZE)
    fieldHit.clickthrough = false
    self.fieldHit = fieldHit
    local hueHit = ui.Layer.new(frame)
    hueHit:SetPos(168, 42)
    hueHit:SetSize(HUE_WIDTH, FIELD_SIZE)
    hueHit.clickthrough = false
    self.hueHit = hueHit
    self:_BindHitArea(fieldHit, "field")
    self:_BindHitArea(hueHit, "hue")

    self.fieldMarkerH = rectangle(frame, 20, 42, 9, 1, Vector4.new(0, 0, 0, 1))
    self.fieldMarkerV = rectangle(frame, 20, 42, 1, 9, Vector4.new(0, 0, 0, 1))
    self.preview = rectangle(frame, 222, 47, 46, 46, self.colour)
    text(frame, self.options.alphaLabel, ALPHA_X, 111, ALPHA_WIDTH, 18,
        config.Font.MUSEO_SANS_11PT_REGULAR.id, Vector4.new(219 / 255, 207 / 255, 199 / 255, 1))
    self.opacityValue = text(frame, "100%", ALPHA_X, 160, ALPHA_WIDTH, 18,
        config.Font.MUSEO_SANS_11PT_REGULAR.id, Vector4.new(219 / 255, 207 / 255, 199 / 255, 1))
    rectangle(frame, ALPHA_X - 1, ALPHA_Y - 1, ALPHA_WIDTH + 2, ALPHA_HEIGHT + 2,
        Vector4.new(0x74 / 255, 0x5D / 255, 0x39 / 255, 1))
    self.alphaMarker = rectangle(frame, ALPHA_X, ALPHA_Y - 3, 2, ALPHA_HEIGHT + 6,
        Vector4.new(1, 1, 1, 1))
    local alphaHit = ui.Layer.new(frame)
    alphaHit:SetPos(ALPHA_X, ALPHA_Y)
    alphaHit:SetSize(ALPHA_WIDTH, ALPHA_HEIGHT)
    alphaHit.clickthrough = false
    self.alphaHit = alphaHit
    self:_BindHitArea(alphaHit, "alpha")

    self.hexField = ui.InputField.new(frame)
    self.hexField:SetPos(20, 227)
    self.hexField:SetSize(150, 28)
    self.hexField.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    self.hexField.content = colourText(self.pending)
    self.hexField:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 0)
    self.hexField:Subscribe(ui.Hook.ONCONTENTCHANGED, self.hook .. "_hex", function(_, _, content)
        local colour = colourFromText(content, self.pending.a)
        if not colour then return end
        self.pending = colour
        self.hue, self.saturation, self.value = rgbToHsv(colour.r, colour.g, colour.b)
        self:_UpdateVisuals(true, true)
    end)

    self.backButton = addActionButton(frame, self.options.backText, 56,
        self.hook .. "_back", function() self:Close() end)
    self.applyButton = addActionButton(frame, self.options.applyText, 204,
        self.hook .. "_apply", function()
        local colour = self:_PendingColour()
        if self.onChange then
            local ok, message = self.onChange(colour)
            if ok == false then
                print("[ConfigLibrary] Could not apply colour: " .. tostring(message))
            end
        end
        self:Close()
    end)
    self:_UpdateVisuals(true)
end

function ColourPicker:Close()
    if not self.overlay then return end
    pcall(function() self.overlay:Destroy() end)
    self.overlay = nil
    self.frameRoot = nil
    self.fieldCanvas = nil
    self.hueCanvas = nil
    self.fieldHit = nil
    self.hueHit = nil
    self.alphaChecker = nil
    self.alphaCanvas = nil
    self.alphaHit = nil
    self.alphaMarker = nil
    self.alphaCheckerDrawn = nil
    self.alphaSpectrumColour = nil
    self.opacityValue = nil
    self.hexField = nil
    self.fieldMarkerH = nil
    self.fieldMarkerV = nil
    self.preview = nil
    self.backButton = nil
    self.applyButton = nil
    if self.onClose then self.onClose() end
end

function ColourPicker:Destroy()
    self:Close()
    if self.root then
        self.root:Unsubscribe(ui.Hook.ONCLICK, self.options.hook .. "_open")
        self.root:Destroy()
        self.root = nil
    end
end

return ColourPicker
