# Setting types

Use the constants in `Config.Type` and `Config.ValueType`. Every setting also needs `id` and `default`; see [Setting fields](settings.md).

## Checkbox

Stores `true` or `false`. No extra fields are required.

```lua
{ id = "enabled", type = Config.Type.CHECKBOX, default = true }
```

## Dropdown

Requires a non-empty `options` list. The default must equal one of its values.

```lua
settings:register({
    id = "mode",
    type = Config.Type.DROPDOWN,
    options = { "Balanced", "Fast", "Detailed" },
    default = "Balanced",
})
```

To show a different label from the stored value, use entries like `{ value = "fast", label = "Fast mode" }`. `valueType` is inferred from the first value, or you can set it explicitly.

```lua
settings:register({
    id = "quality",
    type = Config.Type.DROPDOWN,
    options = {
        { value = "balanced", label = "Balanced mode" },
        { value = "fast", label = "Fast mode" },
    },
    default = "balanced",
})
```

## Input

Requires `valueType`: `STRING`, `INT`, `FLOAT`, or `DOUBLE`.

```lua
{
    id = "refresh_rate",
    type = Config.Type.INPUT,
    valueType = Config.ValueType.INT,
    default = 30,
    min = 1,
    max = 300,
}
```

| Optional field | Use |
| --- | --- |
| `min`, `max` | Inclusive numeric bounds for numeric inputs. Either or both may be set. |
| `minLength`, `maxLength` | Inclusive length limits for string inputs. |
| `placeholder` | Hint shown while empty. `emptyText` is an alias. |
| `pattern` | Lua pattern the input must match. `regex` is an alias. Use `^` and `$` to match the whole value. |
| `sensitive` | Mask the displayed value. |
| `showErrors` | Show a red outline and tooltip for invalid values. Defaults to `true`. |
| `errorMessages` | Custom messages for `invalid`, `pattern`, `regex`, `min`, `max`, `minLength`, `maxLength`, and `storage`. Templates can use `{min}`, `{max}`, `{minLength}`, and `{maxLength}`. |

String input example:

```lua
settings:register({
    id = "username",
    type = Config.Type.INPUT,
    valueType = Config.ValueType.STRING,
    default = "Player1",
    placeholder = "Letters and numbers",
    pattern = "^[%a%d]+$",
    minLength = 3,
    maxLength = 20,
})
```

## Slider

Requires numeric `valueType`, `min`, and `max`. The default must be within the range.

| Optional field | Default | Use |
| --- | --- | --- |
| `step` | Fine-grained movement | Set a positive increment. `INT` sliders need whole-number steps. |
| `showValues` | `false` | Show the slider values. |
| `showButtons` | `true` | Show the increase and decrease buttons. |

`max` must be greater than `min`. `showInput` is not supported.

```lua
settings:register({
    id = "volume",
    type = Config.Type.SLIDER,
    valueType = Config.ValueType.FLOAT,
    min = 0,
    max = 1,
    default = 0.5,
    showValues = true,
})
```

## Colour

The default is an RGBA table with each channel from `0` to `1`:

```lua
settings:register({
    id = "accent",
    type = Config.Type.COLOUR,
    default = { r = 0.25, g = 0.65, b = 0.9, a = 1 },
})
```

## Font

The default is a supported font name (`STRING`) or font ID (`INT`). `valueType` is inferred from the default if omitted. Optional `options` can limit the choices.

```lua
settings:register({
    id = "label_font",
    type = Config.Type.FONT,
    valueType = Config.ValueType.STRING,
    default = "MUSEO_SANS_13PT_REGULAR",
})
```

## Custom

For a plugin-provided control. Set a supported `valueType`, a matching `default`, and a renderer. See [Custom controls](custom-renderers.md).
