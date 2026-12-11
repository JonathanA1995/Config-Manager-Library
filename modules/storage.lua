local Storage = {}

local GET_METHODS = {
    STRING = "GetString",
    BOOLEAN = "GetBool",
    INT = "GetInt",
    FLOAT = "GetFloat",
    DOUBLE = "GetFloat",
    COLOUR = "GetStructuredData",
    STRUCTURED = "GetStructuredData",
}

local SET_METHODS = {
    STRING = "SetString",
    BOOLEAN = "SetBool",
    INT = "SetInt",
    FLOAT = "SetFloat",
    DOUBLE = "SetFloat",
    COLOUR = "SetStructuredData",
    STRUCTURED = "SetStructuredData",
}

-- Missing typed methods fall back to PersistentDB's generic method where supported.
local function call(db, methodName, ...)
    local method = db[methodName]
    if type(method) ~= "function" then
        return nil
    end
    return method(db, ...)
end

function Storage.persistentDB(db)
    db = db or PersistentDB
    assert(db ~= nil, "PersistentDB or storage adapter is required")

    return {
        has = function(_, key)
            if type(db.CheckExists) == "function" then
                return db:CheckExists(key) == true
            end
            return call(db, "Get", key) ~= nil
        end,

        get = function(_, key, definition)
            local methodName = GET_METHODS[definition.valueType] or "Get"
            return call(db, methodName, key)
        end,

        set = function(_, key, value, definition)
            local methodName = SET_METHODS[definition.valueType] or "Set"
            if type(db[methodName]) ~= "function" then
                methodName = "Set"
            end

            local result = call(db, methodName, key, value)
            if result == false then
                return false, "PersistentDB rejected the value"
            end
            return true
        end,
    }
end

function Storage.normalize(storage)
    if storage == nil then
        return Storage.persistentDB()
    end

    assert(type(storage) == "table", "storage must be a table")
    for _, methodName in ipairs({ "has", "get", "set" }) do
        assert(type(storage[methodName]) == "function", "storage adapter must implement " .. methodName)
    end
    return storage
end

return Storage
