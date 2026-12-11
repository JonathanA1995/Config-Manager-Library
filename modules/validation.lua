local Validation = {}

local SUPPORTED_SETTING_TYPES = {
    INPUT = true,
    DROPDOWN = true,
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
    return true
end

Validation.equalOption = sameOptionValue

return Validation
