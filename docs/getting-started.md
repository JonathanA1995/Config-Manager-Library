# Getting started

Bundle the library's `modules` directory with your plugin. In `main.lua`, create a manager, register settings, then attach the settings interface:

```lua
local Config = require("modules/config_library")

local settings = Config.create({
    id = "my_plugin",
    name = "My Plugin",
})

local enabled = settings:register({
    id = "enabled",
    name = "Enable plugin",
    type = Config.Type.CHECKBOX,
    default = true,
})

settings:attachSettingsLayer()

function PluginShutdown()
    settings:destroy()
end

return settings
```

Every setting needs an `id`, `type`, and `default`. See [Setting types](setting-types.md) for the fields each control accepts.

## Group settings

Unassigned settings go in General. Create a section to group related settings:

```lua
local appearance = settings:section("appearance", {
    name = "Appearance",
    position = 10,
})

appearance:register({
    id = "show_overlay",
    name = "Show overlay",
    type = Config.Type.CHECKBOX,
    default = true,
})
```

You can also set `section = "appearance"` in a setting definition. See [Sections](sections.md) for layout options.

## Use a setting

```lua
local enabledValue = settings:get("enabled")
settings:set("enabled", false)
```

`settings:set` returns `false, message` if the value is invalid or could not be saved.
