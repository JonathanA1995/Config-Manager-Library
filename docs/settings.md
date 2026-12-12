# Setting fields

Pass a definition to `settings:register(definition)` or `section:register(definition)`.

| Field | Required | Purpose |
| --- | --- | --- |
| `id` | Yes | Stable key used to read and save this setting. |
| `type` | Yes | Control type, such as `Config.Type.INPUT`. |
| `default` | Yes | Starting value; must match the type and its options. |
| `name` | No | Label shown in settings. Defaults to the ID. |
| `description` | No | Help text under the label. Use `<br>` for a line break. |
| `position` | No | Sort order within the section; lower numbers appear first. |
| `section` | No | Section ID or section object. Defaults to General. |
| `onChange` | No | Callback receiving `newValue, oldValue, setting`. |

Options such as `min`, `max`, `step`, `options`, and input validation depend on the selected type. See [Setting types](setting-types.md) for the options each type supports.
