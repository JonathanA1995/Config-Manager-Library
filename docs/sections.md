# Sections

Settings without a section are placed in **General**. Create a section with `settings:section(id, options)`:

```lua
local appearance = settings:section("appearance", {
    name = "Appearance",
    position = 10,
    defaultCollapsed = false,
})

appearance:register({
    id = "show_overlay",
    name = "Show overlay",
    type = Config.Type.CHECKBOX,
    default = true,
})
```

| Option | Required | Purpose |
| --- | --- | --- |
| `name` | No | Display name; defaults to the section ID. |
| `position` | No | Order; lower numbers appear first. |
| `defaultCollapsed` | No | Initial accordion state. Defaults to open for the first section and closed for later sections. |

Settings can also select a section with `section = "appearance"`. The ConfigManager Library setting chooses Accordion or Tabbed layout; Accordion is the default. The choice is remembered.
