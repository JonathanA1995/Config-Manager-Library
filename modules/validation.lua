local Validation = {}
local SliderValues = require("modules/slider_values")

local SUPPORTED_SETTING_TYPES = {
    INPUT = true,
    DROPDOWN = true,
    SLIDER = true,
    CHECKBOX = true,
    COLOUR = true,
    FONT = true,
    CUSTOM = true,
}

local NUMERIC_VALUE_TYPES = {
    INT = true,
    FLOAT = true,
    DOUBLE = true,
}

local INPUT_VALUE_TYPES = {
    STRING = true,
    INT = true,
    FLOAT = true,
    DOUBLE = true,
}

local INPUT_ERROR_MESSAGES = {
    invalid = true,
    regex = true,
    pattern = true,
    min = true,
    max = true,
    minLength = true,
    maxLength = true,
    storage = true,
}

local FONT_VALUE_TYPES = {
    INT = true,
    STRING = true,
}

local CUSTOM_VALUE_TYPES = {
    STRING = true,
    BOOLEAN = true,
    INT = true,
    FLOAT = true,
    DOUBLE = true,
    COLOUR = true,
    STRUCTURED = true,
}

-- Primitive type and option helpers
local function isFinite(value)
    return type(value) == "number"
        and value == value
        and value ~= math.huge
        and value ~= -math.huge
end

local function stringLength(value)
    if type(utf8) == "table" and type(utf8.len) == "function" then
        local ok, length = pcall(utf8.len, value)
        if ok and length ~= nil then return length end
    end
    return #value
end

local function valueTypeName(value)
    if value == nil then
        return "NIL"
    end
    if type(value) == "number" then
        if not isFinite(value) then
            return "NON_FINITE_NUMBER"
        end
        return value % 1 == 0 and "INT" or "FLOAT"
    end
    if type(value) == "boolean" then
        return "BOOLEAN"
    end
    if type(value) == "string" then
        return "STRING"
    end
    return type(value):upper()
end

local function makeOption(item, fallbackLabel)
    if type(item) == "table" and item.value ~= nil then
        local label = fallbackLabel
        if label == nil then
            label = item.value
        end
        return {
            value = item.value,
            label = item.label or tostring(label),
        }
    end

    local label = item
    if fallbackLabel ~= nil then
        label = fallbackLabel
    end
    return {
        value = item,
        label = tostring(label),
    }
end

local function optionEntries(options)
    if type(options) ~= "table" then
        return nil, "options must be a table"
    end

    local result = {}
    if #options > 0 then
        for _, item in ipairs(options) do
            result[#result + 1] = makeOption(item)
        end
    else
        local keys = {}
        for key in pairs(options) do
            keys[#keys + 1] = key
        end
        table.sort(keys, function(a, b)
            return tostring(a) < tostring(b)
        end)

        for _, key in ipairs(keys) do
            result[#result + 1] = makeOption(options[key], key)
        end
    end

    if #result == 0 then
        return nil, "options must not be empty"
    end
    return result
end

local function sameNumberCategory(a, b)
    if not isFinite(a) or not isFinite(b) then
        return false
    end
    return (a % 1 == 0) == (b % 1 == 0)
end

local function deepEqual(a, b, visited)
    if type(a) ~= type(b) then
        return false
    end
    if type(a) ~= "table" then
        return a == b
    end

    visited = visited or {}
    if visited[a] == b then
        return true
    end
    visited[a] = b

    for key, value in pairs(a) do
        if not deepEqual(value, b[key], visited) then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end
    return true
end

local function sameOptionValue(a, b)
    if type(a) ~= type(b) then
        return false
    end
    if type(a) == "number" then
        return sameNumberCategory(a, b) and a == b
    end
    return deepEqual(a, b)
end

local function validateColour(value)
    if type(value) ~= "table" then
        return false, "expected COLOUR table with finite r, g, b, and a channels"
    end

    for _, key in ipairs({ "r", "g", "b", "a" }) do
        local channel = value[key]
        if not isFinite(channel) or channel < 0 or channel > 1 then
            return false, "COLOUR channel '" .. key .. "' must be a finite number from 0 to 1"
        end
    end
    return true
end

local function inferDropdownValueType(value)
    local valueType = type(value)
    if valueType == "boolean" then
        return "BOOLEAN"
    end
    if valueType == "string" then
        return "STRING"
    end
    if valueType == "number" then
        return value % 1 == 0 and "INT" or "FLOAT"
    end
    return "STRUCTURED"
end

local function matchesDropdownValueType(value, valueType)
    local actualType = type(value)
    if valueType == "STRING" then
        return actualType == "string"
    end
    if valueType == "BOOLEAN" then
        return actualType == "boolean"
    end
    if valueType == "INT" then
        return actualType == "number" and isFinite(value) and value % 1 == 0
    end
    if NUMERIC_VALUE_TYPES[valueType] then
        return actualType == "number" and isFinite(value)
    end
    if valueType == "STRUCTURED" then
        return actualType == "table"
    end
    return false
end

local function normalizeDropdown(definition, normalized)
    local entries, errorMessage = optionEntries(definition.options)
    if not entries then
        return nil, errorMessage
    end

    local valueType = definition.valueType or inferDropdownValueType(entries[1].value)
    for _, entry in ipairs(entries) do
        if not matchesDropdownValueType(entry.value, valueType) then
            return nil, "dropdown options must all match valueType " .. tostring(valueType)
        end
    end

    normalized.options = entries
    normalized.valueType = valueType
    return true
end

-- Definition validation runs before any storage access.
function Validation.definition(definition)
    if type(definition) ~= "table" then
        return nil, "setting definition must be a table"
    end
    if type(definition.id) ~= "string" or definition.id == "" then
        return nil, "setting ID is required"
    end
    if definition.default == nil then
        return nil, "default value is required"
    end
    local kind = definition.type
    if not SUPPORTED_SETTING_TYPES[kind] then
        return nil, "unsupported setting type '" .. tostring(kind) .. "'"
    end

    local normalized = {}
    for key, value in pairs(definition) do
        normalized[key] = value
    end
    normalized.options = nil
    if kind == "CHECKBOX" then
        normalized.valueType = "BOOLEAN"
    elseif kind == "INPUT" then
        local valueType = definition.valueType
        if not INPUT_VALUE_TYPES[valueType] then
            return nil, "INPUT requires valueType STRING, INT, FLOAT, or DOUBLE"
        end
        normalized.valueType = valueType
    elseif kind == "COLOUR" then
        normalized.valueType = "COLOUR"
    elseif kind == "FONT" then
        normalized.valueType = definition.valueType
            or (type(definition.default) == "number" and "INT" or "STRING")
        if not FONT_VALUE_TYPES[normalized.valueType] then
            return nil, "FONT valueType must be INT or STRING"
        end
        if definition.options ~= nil then
            local entries, errorMessage = optionEntries(definition.options)
            if not entries then
                return nil, errorMessage
            end
            normalized.options = entries
        end
    elseif kind == "CUSTOM" then
        normalized.valueType = definition.valueType
        if not CUSTOM_VALUE_TYPES[normalized.valueType] then
            return nil, "CUSTOM requires a supported valueType"
        end
    elseif kind == "DROPDOWN" then
        local ok, errorMessage = normalizeDropdown(definition, normalized)
        if not ok then
            return nil, errorMessage
        end
    elseif kind == "SLIDER" then
        if not NUMERIC_VALUE_TYPES[definition.valueType] then
            return nil, "SLIDER requires valueType INT, FLOAT, or DOUBLE"
        end
        if definition.showValues ~= nil and type(definition.showValues) ~= "boolean" then
            return nil, "SLIDER showValues must be a boolean"
        end
        if definition.showButtons ~= nil and type(definition.showButtons) ~= "boolean" then
            return nil, "SLIDER showButtons must be a boolean"
        end
        if definition.min == nil or definition.max == nil then
            return nil, "SLIDER requires min and max values"
        end
        normalized.valueType = definition.valueType
        normalized.showValues = definition.showValues == true
        normalized.showButtons = definition.showButtons ~= false
        if definition.step ~= nil
            and (not isFinite(definition.step) or definition.step <= 0) then
            return nil, "SLIDER step must be a finite number greater than zero"
        end
    end
    if definition.showInput ~= nil then
        return nil, "showInput is no longer supported"
    end
    if kind ~= "SLIDER" and (definition.showValues ~= nil or definition.showButtons ~= nil) then
        return nil, "showValues and showButtons are only supported for SLIDER settings"
    end
    if definition.step ~= nil and kind ~= "SLIDER" then
        return nil, "step is only supported for SLIDER settings"
    end
    if kind == "SLIDER" and definition.valueType == "INT"
        and definition.step ~= nil and definition.step % 1 ~= 0 then
        return nil, "INT slider step must be a whole number"
    end

    local hasInputOptions = definition.sensitive ~= nil
        or definition.showErrors ~= nil
        or definition.pattern ~= nil
        or definition.regex ~= nil
        or definition.placeholder ~= nil
        or definition.emptyText ~= nil
        or definition.minLength ~= nil
        or definition.maxLength ~= nil
        or definition.errorMessages ~= nil
    if kind ~= "INPUT" and hasInputOptions then
        return nil, "input options are only supported by INPUT settings"
    end
    if kind == "INPUT" then
        if definition.sensitive ~= nil and type(definition.sensitive) ~= "boolean" then
            return nil, "sensitive must be a boolean"
        end
        if definition.showErrors ~= nil and type(definition.showErrors) ~= "boolean" then
            return nil, "showErrors must be a boolean"
        end
        if definition.pattern ~= nil and definition.regex ~= nil and definition.pattern ~= definition.regex then
            return nil, "pattern and regex cannot contain different values"
        end
        normalized.pattern = definition.pattern or definition.regex
        normalized.regex = nil
        normalized.sensitive = definition.sensitive == true
        normalized.showErrors = definition.showErrors ~= false
        if definition.placeholder ~= nil and definition.emptyText ~= nil
            and definition.placeholder ~= definition.emptyText then
            return nil, "placeholder and emptyText cannot contain different values"
        end
        normalized.placeholder = definition.placeholder or definition.emptyText
        normalized.emptyText = nil
        if normalized.placeholder ~= nil and type(normalized.placeholder) ~= "string" then
            return nil, "placeholder must be a string"
        end
        normalized.minLength = definition.minLength
        normalized.maxLength = definition.maxLength
        if normalized.minLength ~= nil
            and (not isFinite(normalized.minLength) or normalized.minLength < 0
                or normalized.minLength % 1 ~= 0) then
            return nil, "minLength must be a non-negative integer"
        end
        if normalized.maxLength ~= nil
            and (not isFinite(normalized.maxLength) or normalized.maxLength < 0
                or normalized.maxLength % 1 ~= 0) then
            return nil, "maxLength must be a non-negative integer"
        end
        if normalized.minLength ~= nil and normalized.maxLength ~= nil
            and normalized.minLength > normalized.maxLength then
            return nil, "minLength must not be greater than maxLength"
        end
        if (normalized.minLength ~= nil or normalized.maxLength ~= nil)
            and normalized.valueType ~= "STRING" then
            return nil, "minLength and maxLength are only supported for STRING inputs"
        end
        if normalized.pattern ~= nil then
            if type(normalized.pattern) ~= "string" then
                return nil, "pattern must be a string"
            end
            local ok = pcall(string.match, "", normalized.pattern)
            if not ok then
                return nil, "pattern must be a valid Lua pattern"
            end
        end
        if definition.errorMessages ~= nil then
            if type(definition.errorMessages) ~= "table" then
                return nil, "errorMessages must be a table"
            end
            normalized.errorMessages = {}
            for key, message in pairs(definition.errorMessages) do
                if not INPUT_ERROR_MESSAGES[key] then
                    return nil, "unsupported input error message '" .. tostring(key) .. "'"
                end
                if type(message) ~= "string" or message == "" then
                    return nil, "errorMessages values must be non-empty strings"
                end
                normalized.errorMessages[key] = message
            end
        end
    end

    if normalized.min ~= nil and not isFinite(normalized.min) then
        return nil, "min must be a finite number"
    end
    if normalized.max ~= nil and not isFinite(normalized.max) then
        return nil, "max must be a finite number"
    end
    if normalized.min ~= nil
        and normalized.max ~= nil
        and normalized.min > normalized.max
    then
        return nil, "min must not be greater than max"
    end
    local hasRange = normalized.min ~= nil or normalized.max ~= nil
    if hasRange and not NUMERIC_VALUE_TYPES[normalized.valueType] then
        return nil, "min and max are only supported for numeric values"
    end
    if kind == "SLIDER" then
        if normalized.min >= normalized.max then
            return nil, "SLIDER max must be greater than min"
        end
        if normalized.step ~= nil and normalized.step > normalized.max - normalized.min then
            return nil, "SLIDER step must not be greater than its range"
        end
    end
    local ok, err = Validation.value(normalized, normalized.default)
    if not ok then
        return nil, "invalid default for '" .. normalized.id .. "': " .. err
    end
    if normalized.position ~= nil and not isFinite(normalized.position) then
        return nil, "position must be a finite number"
    end
    if normalized.description ~= nil and type(normalized.description) ~= "string" then
        return nil, "description must be a string"
    end
    return normalized
end

-- Runtime values use the same checks as registered defaults and loaded data.
function Validation.value(definition, value)
    local kind = definition.type
    local valueType = definition.valueType
    if kind == "COLOUR" or valueType == "COLOUR" then
        return validateColour(value)
    end
    if kind == "DROPDOWN" then
        for _, entry in ipairs(definition.options or {}) do
            if sameOptionValue(entry.value, value) then
                return true
            end
        end
        return false, "option does not exist"
    end
    if kind == "FONT" and definition.options ~= nil then
        local found = false
        for _, entry in ipairs(definition.options) do
            if sameOptionValue(entry.value, value) then
                found = true
                break
            end
        end
        if not found then
            return false, "font is not supported"
        end
    elseif kind == "FONT" and type(config) == "table" and type(config.Font) == "table" then
        local ok, font
        if valueType == "INT" then
            if type(config.Font.FromID) ~= "function" then
                return false, "font is not supported"
            end
            ok, font = pcall(config.Font.FromID, value)
        else
            ok, font = pcall(function() return config.Font[value] end)
        end
        if not ok or font == nil then
            return false, "font is not supported"
        end
    end

    local valid = false
    if valueType == "STRING" then
        valid = type(value) == "string"
    elseif valueType == "BOOLEAN" then
        valid = type(value) == "boolean"
    elseif valueType == "INT" then
        valid = isFinite(value) and value % 1 == 0
    elseif valueType == "FLOAT" or valueType == "DOUBLE" then
        valid = isFinite(value)
    elseif valueType == "STRUCTURED" then
        valid = type(value) == "table"
    end
    if not valid then
        return false, "expected " .. tostring(valueType) .. ", got " .. valueTypeName(value)
    end
    if type(value) == "number" then
        if definition.min ~= nil and value < definition.min then
            return false, "must be at least " .. tostring(definition.min)
        end
        if definition.max ~= nil and value > definition.max then
            return false, "must be at most " .. tostring(definition.max)
        end
    end
    if kind == "SLIDER" then
        local _, _, _, _, _, sliderError = SliderValues.toUiRange(definition, value)
        if sliderError then
            return false, sliderError
        end
    end
    if kind == "SLIDER" and definition.step ~= nil and value ~= definition.max then
        local position = (value - definition.min) / definition.step
        local nearest = math.floor(position + 0.5)
        if math.abs(position - nearest) > 1e-8 * math.max(1, math.abs(position)) then
            return false, "must match the slider step"
        end
    end
    if kind == "INPUT" and valueType == "STRING" then
        local length = stringLength(value)
        if definition.minLength ~= nil and length < definition.minLength then
            return false, "must be at least " .. tostring(definition.minLength) .. " characters"
        end
        if definition.maxLength ~= nil and length > definition.maxLength then
            return false, "must be at most " .. tostring(definition.maxLength) .. " characters"
        end
    end
    if kind == "INPUT" and definition.pattern ~= nil then
        local ok, matched = pcall(string.match, tostring(value), definition.pattern)
        if not ok then
            return false, "pattern is invalid"
        end
        if matched == nil then
            return false, "does not match pattern"
        end
    end
    return true
end

Validation.equalOption = sameOptionValue

return Validation
