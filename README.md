# ConfigManager Library

Define typed settings for a RuneScape plugin and show them in its settings interface.

## Quick start

Bundle the library's `modules` directory with your plugin, then create and attach a settings manager from `main.lua`:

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

Register settings before calling `attachSettingsLayer`. The `id` passed to `Config.create` should stay the same between releases so saved settings remain associated with your plugin.

## Register settings

Every setting needs a unique `id`, a `type`, and a `default`. `name`, `description`, `position`, and `section` are optional.

```lua
settings:register({
    id = "refresh_rate",
    name = "Refresh rate",
    description = "Seconds between updates.",
    type = Config.Type.INPUT,
    valueType = Config.ValueType.INT,
    default = 30,
    min = 1,
    max = 300,
})
```

Use `position` to order settings; lower numbers appear first. Numeric inputs can have optional inclusive `min` and `max` values. String inputs can use `minLength`, `maxLength`, `placeholder`, and a Lua `pattern`.

## Available types

| Component | Value type | Required options |
| --- | --- | --- |
| `Config.Type.CHECKBOX` | `BOOLEAN` | — |
| `Config.Type.DROPDOWN` | Inferred from `options`, or set with `valueType` | Non-empty `options`; default must be one of its values |
| `Config.Type.INPUT` | `STRING`, `INT`, `FLOAT`, or `DOUBLE` | `valueType` |
| `Config.Type.SLIDER` | `INT`, `FLOAT`, or `DOUBLE` | `valueType`, `min`, and `max` |
| `Config.Type.COLOUR` | `COLOUR` | — |
| `Config.Type.FONT` | `STRING` or `INT` | — |
| `Config.Type.CUSTOM` | `STRING`, `BOOLEAN`, `INT`, `FLOAT`, `DOUBLE`, `COLOUR`, or `STRUCTURED` | `valueType` and a renderer |

Slider options include `step`, `showValues`, and `showButtons`. For dropdown labels, use `{ value = "stored_value", label = "Shown label" }` entries. See the [setting type guide](docs/setting-types.md) for all type-specific options and examples.

## Sections

Settings go into General by default. Create a named section and register settings through it:

```lua
local appearance = settings:section("appearance", {
    name = "Appearance",
    position = 10,
    defaultCollapsed = false,
})

appearance:register({
    id = "show_overlay",
    type = Config.Type.CHECKBOX,
    default = true,
})
```

You can also set `section = "appearance"` in a setting definition. The settings interface supports accordion and tab layouts. See [Sections and layout](docs/sections.md).

## Read values and listen for changes

```lua
local value = settings:get("enabled")
settings:set("enabled", false)

settings:onChange(function(settingId, newValue, oldValue)
    print(settingId, oldValue, "->", newValue)
end)
```

`settings:getSetting(id)` returns the setting object for `get`, `set`, `reset`, and setting-specific change callbacks. Invalid values are rejected and `set` returns `false, message`.

## Documentation

- [Getting started](docs/getting-started.md)
- [Common setting fields](docs/settings.md)
- [Setting types and options](docs/setting-types.md)
- [Sections and layout](docs/sections.md)
- [Callbacks and storage](docs/events-storage.md)
- [API reference](docs/api-reference.md)
- [Custom renderers](docs/custom-renderers.md)
- [Documentation contents](docs/SUMMARY.md)

The [basic example plugin](examples/basic_usage/main.lua) demonstrates the controls.

## Credits

The FancyButton visuals and anchored tooltip helper are adapted from PrettyUI by PrettyRS: [FancyButton](https://github.com/PrettyRS/prettyui/blob/main/src/fancy_button.lua) and [anchored tooltip](https://github.com/PrettyRS/prettyui/blob/main/src/anchored_tooltip.lua).
