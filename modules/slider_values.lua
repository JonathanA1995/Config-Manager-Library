local SliderValues = {}

local MAX_UI_INTEGER = 2147483647

local function round(value)
    if value < 0 then return math.ceil(value - 0.5) end
    return math.floor(value + 0.5)
end

local function decimalPlaces(value)
    local formatted = string.format("%.6f", math.abs(value))
    local fraction = formatted:match("%.(%d+)")
    if not fraction then return 0 end
    fraction = fraction:gsub("0+$", "")
    return #fraction
end

function SliderValues.toUiRange(definition, value)
    local values = { definition.min, definition.max, definition.default }
    if definition.step ~= nil then values[#values + 1] = definition.step end

    local places = definition.valueType == "INT" and 0 or 3
    for _, number in ipairs(values) do
        if type(number) ~= "number" then
            return nil, nil, nil, nil, nil, "slider values must be numbers"
        end
        places = math.max(places, decimalPlaces(number))
    end

    local magnitude = math.max(math.abs(definition.min), math.abs(definition.max))
    while places > 0 and magnitude * (10 ^ places) > MAX_UI_INTEGER do
        places = places - 1
    end
    local scale = 10 ^ places
    if magnitude * scale > MAX_UI_INTEGER then
        return nil, nil, nil, nil, nil, "slider range is too large for the RuneScape UI"
    end

    local increment = definition.step and round(definition.step * scale) or 1
    if increment < 1 then
        return nil, nil, nil, nil, nil, "slider step is too precise for the RuneScape UI"
    end

    local uiValue = round(value * scale)
    if math.abs(uiValue / scale - value) > 1e-8 * math.max(1, math.abs(value)) then
        return nil, nil, nil, nil, nil, "slider value is too precise for the RuneScape UI"
    end

    return round(definition.min * scale), round(definition.max * scale),
        uiValue, scale, increment
end

function SliderValues.fromUiValue(value, scale)
    return value / scale
end

function SliderValues.adjust(definition, value, direction)
    local minimum, maximum, current, scale, increment, err =
        SliderValues.toUiRange(definition, value)
    if err then return value end

    local amount = increment
    if definition.step == nil and definition.valueType ~= "INT" then
        amount = math.max(1, math.floor((maximum - minimum) / 100 + 0.5))
    end
    local nextValue = math.max(minimum, math.min(maximum, current + amount * direction))
    return SliderValues.fromUiValue(nextValue, scale)
end

return SliderValues
