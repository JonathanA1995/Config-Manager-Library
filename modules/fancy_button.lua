-- Small, bundled version of PrettyUI's FancyButton visuals for this library.
local FancyButton = {}

local PART_WIDTH = 25
local HEIGHT = 27
local TEXT_PADDING = 12
local FONT = id.Font.CINZEL_13PT_BOLD
local nextButtonId = 0

local VARIANTS = {
    neutral = {
        { id.Sprite.RS3_BTN_MAIN_NEUTRAL_0, id.Sprite.RS3_BTN_MAIN_NEUTRAL_1, id.Sprite.RS3_BTN_MAIN_NEUTRAL_2 },
        { id.Sprite.RS3_BTN_MAIN_NEUTRAL_3, id.Sprite.RS3_BTN_MAIN_NEUTRAL_4, id.Sprite.RS3_BTN_MAIN_NEUTRAL_5 },
        { id.Sprite.RS3_BTN_MAIN_NEUTRAL_6, id.Sprite.RS3_BTN_MAIN_NEUTRAL_7, id.Sprite.RS3_BTN_MAIN_NEUTRAL_8 },
    },
    negative = {
        { id.Sprite.RS3_BTN_MAIN_NEGATIVE_0, id.Sprite.RS3_BTN_MAIN_NEGATIVE_1, id.Sprite.RS3_BTN_MAIN_NEGATIVE_2 },
        { id.Sprite.RS3_BTN_MAIN_NEGATIVE_3, id.Sprite.RS3_BTN_MAIN_NEGATIVE_4, id.Sprite.RS3_BTN_MAIN_NEGATIVE_5 },
        { id.Sprite.RS3_BTN_MAIN_NEGATIVE_6, id.Sprite.RS3_BTN_MAIN_NEGATIVE_7, id.Sprite.RS3_BTN_MAIN_NEGATIVE_8 },
    },
}

local function measureWidth(text)
    local ok, width = pcall(function() return config.Font.CINZEL_13PT_BOLD:GetStringWidth(text, false) end)
    return (ok and width or #text * 9) + TEXT_PADDING * 2 + PART_WIDTH * 2
end

local function setState(self, index)
    local parts = self.sprites[index]
    for partIndex, sprite in ipairs(self.parts) do
        sprite.spriteID = parts[partIndex]
    end
end

function FancyButton.new(parent, text, action, options)
    options = options or {}
    local variant = VARIANTS[options.variant or "neutral"]
    assert(variant, "Unknown fancy button variant: " .. tostring(options.variant))

    nextButtonId = nextButtonId + 1
    local self = { parts = {}, sprites = variant, action = action }
    self.root = ui.Layer.new(parent)
    self.root:SetPos(options.x or 0, options.y or 0)
    self.root:SetSize(math.max(75, options.width or measureWidth(text)), HEIGHT)
    self.root.clickthrough = false

    for index = 1, 3 do
        local sprite = ui.Sprite.new(self.root)
        sprite.spriteID = variant[1][index]
        sprite.clickthrough = true
        self.parts[index] = sprite
    end
    self.parts[1]:SetSize(PART_WIDTH, HEIGHT)
    self.parts[2]:SetPos(PART_WIDTH, 0)
    self.parts[2]:SetSize(-PART_WIDTH * 2, HEIGHT, 1.0)
    self.parts[2].isTiling = true
    self.parts[3]:SetPos(-PART_WIDTH, 0, 1.0)
    self.parts[3]:SetSize(PART_WIDTH, HEIGHT)

    self.label = ui.Text.new(self.root)
    self.label:SetPos(PART_WIDTH, 0)
    self.label:SetSize(-PART_WIDTH * 2, HEIGHT, 1.0)
    self.label.content = tostring(text or "")
    self.label.font = FONT
    self.label.alignHorizontal = ui.AlignMode.CENTRE
    self.label.alignVertical = ui.AlignMode.CENTRE
    self.label.isShadowed = false
    self.label.clickthrough = true

    local hook = "configlib_fancy_" .. tostring(nextButtonId) .. "_"
    self.root:Subscribe(ui.Hook.ONMOUSEOVER, hook .. "over", function() setState(self, 2) end)
    self.root:Subscribe(ui.Hook.ONMOUSELEAVE, hook .. "leave", function() setState(self, 1) end)
    self.root:Subscribe(ui.Hook.ONCLICK, hook .. "click", function()
        setState(self, 3)
        if self.action then self.action() end
        if self.root then setState(self, 1) end
        return false
    end)
    return self
end

function FancyButton:Destroy()
    if self.root then self.root:Destroy() end
    self.root = nil
end

return FancyButton
