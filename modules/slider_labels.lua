local SliderLabels = {}

function SliderLabels.configure(control, visible, colour, backgroundColour)
    local labels = control.labelsText
    if not labels then return end
    -- The native slider redraws label text and ignores its alpha/content when hidden.
    -- Matching the row fill keeps those generated labels invisible.
    local labelColour = visible and colour or backgroundColour or Vector4.new(0, 0, 0, 0)

    pcall(function()
        local textConfig = labels:GetConfigCopy()
        textConfig.alpha = 1
        textConfig.colour = labelColour
        textConfig.isShadowed = visible == true
        labels:SetConfig(textConfig)
    end)

    pcall(function()
        labels.colour = labelColour
        labels.isShadowed = visible == true
        labels.alpha = 1
    end)
end

return SliderLabels
