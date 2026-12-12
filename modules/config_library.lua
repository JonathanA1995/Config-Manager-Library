local Manager = require("modules/manager")
local Storage = require("modules/storage")

local ConfigLibrary = {}

-- Lua has no native enum type. These constant tables are the supported public values.
ConfigLibrary.Type = {
    INPUT = "INPUT",
    DROPDOWN = "DROPDOWN",
    SLIDER = "SLIDER",
    CHECKBOX = "CHECKBOX",
    COLOUR = "COLOUR",
    FONT = "FONT",
    CUSTOM = "CUSTOM",
}

ConfigLibrary.ValueType = {
    STRING = "STRING",
    BOOLEAN = "BOOLEAN",
    INT = "INT",
    FLOAT = "FLOAT",
    DOUBLE = "DOUBLE",
    COLOUR = "COLOUR",
    STRUCTURED = "STRUCTURED",
}

ConfigLibrary.SectionLayout = {
    ACCORDION = "ACCORDION",
    TABBED = "TABBED",
}

ConfigLibrary.Storage = {
    persistentDB = Storage.persistentDB,
}

function ConfigLibrary.create(options)
    return Manager.create(options)
end

return ConfigLibrary
