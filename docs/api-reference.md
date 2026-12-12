# API reference

## Components and value types

| Component (`Config.Type`) | Supported value type (`Config.ValueType`) | Other required options |
| --- | --- | --- |
| `CHECKBOX` | `BOOLEAN` (automatic) | — |
| `DROPDOWN` | Inferred (`STRING`, `BOOLEAN`, `INT`, `FLOAT`, `DOUBLE`, `STRUCTURED`) or set explicitly | Non-empty `options` |
| `INPUT` | `STRING`, `INT`, `FLOAT`, `DOUBLE` | `valueType` |
| `SLIDER` | `INT`, `FLOAT`, `DOUBLE` | `valueType`, `min`, `max` |
| `COLOUR` | `COLOUR` (automatic) | — |
| `FONT` | `STRING` or `INT` | — |
| `CUSTOM` | `STRING`, `BOOLEAN`, `INT`, `FLOAT`, `DOUBLE`, `COLOUR`, `STRUCTURED` | `valueType` and a renderer |

Value type meanings:

| Value type | Value |
| --- | --- |
| `STRING` | Text |
| `BOOLEAN` | `true` or `false` |
| `INT` | Whole number |
| `FLOAT`, `DOUBLE` | Number, including decimals |
| `COLOUR` | Table with `r`, `g`, `b`, and `a` channels from `0` to `1` |
| `STRUCTURED` | Lua table |

## Create a settings manager

```lua
local settings = Config.create(options)
```

| Option | Required | Purpose |
| --- | --- | --- |
| `id` | Yes | Stable ID for this plugin's settings. |
| `name` | No | Name shown in the settings window. |
| `sectionLayout` | No | Fallback layout: `Config.SectionLayout.ACCORDION` or `TABBED`. The ConfigManager Library preference takes precedence. |
| `showSectionCounts` | No | Show counts beside accordion section names; defaults to `true`. |
| `alwaysShowScrollbar` | No | Keep the scrollbar visible when content fits; defaults to `false`. |
| `storage` | No | Custom storage adapter. By default, the library uses `PersistentDB`. |
| `onError` | No | Function called with an error message. |
| `renderers` | No | Custom control renderers. See [Custom controls](custom-renderers.md). |

## Register settings

```lua
settings:register(definition)
settings:section(id, options)
section:register(definition)
```

See [Setting fields](settings.md) and [Setting types](setting-types.md) for the accepted definition fields and type-specific options.

## Read and change values

| Call | Result |
| --- | --- |
| `settings:get(id)` | Current value, or `nil` if the ID is unknown. |
| `settings:getSetting(id)` | Setting object, or `nil` if the ID is unknown. |
| `settings:set(id, value)` | `true` on success, or `false, message` if invalid or not saved. |
| `settings:reset(id)` | Reset one setting; without an ID, reset all. |
| `settings:resetAll()` | Reset all settings. |
| `settings:onChange(callback)` | Listen for changes to any setting. |
| `setting:get()` / `setting:set(value)` | Read or change one setting. |
| `setting:reset()` | Restore one setting's default. |
| `setting:onChange(callback)` | Listen for changes to one setting. |
| `setting:subscribe(callback)` | Listen and receive an unsubscribe function. |

## Show the settings interface

```lua
local stop = settings:attachSettingsLayer()
```

Call `settings:destroy()` when the plugin shuts down. See [Getting started](getting-started.md) for a complete example.
