# Custom controls

Use `Config.Type.CUSTOM` when the built-in controls do not fit. Set a supported `valueType`, a matching `default`, and a `render` function:

```lua
settings:register({
    id = "custom_value",
    name = "Custom value",
    type = Config.Type.CUSTOM,
    valueType = Config.ValueType.STRING,
    default = "default",
    render = function(parent, setting, context)
        local layout = context.controlLayout
        local button = ui.Button.new(parent)
        button:SetSize(layout.width, layout.height)
        context.track(button, layout.x, layout.y)
        button.content = setting:get()
        local hook = "my_plugin_custom_value"
        button:Subscribe(ui.Hook.ONCLICK, hook, function()
            setting:set("updated")
        end)

        return function()
            button:Unsubscribe(ui.Hook.ONCLICK, hook)
            button:Destroy()
        end
    end,
})
```

The render function receives `(parent, setting, context)`. In the settings window, `context.controlLayout` provides the control's position and size. `context.track` places the control and connects it to the setting row. Return a cleanup function if the control needs to be destroyed or unsubscribed.

## Manager-level renderer

You can also provide renderers when creating the settings manager. They are selected by setting type and can be shared by multiple settings:

```lua
local settings = Config.create({
    id = "my_plugin",
    renderers = {
        CUSTOM = function(parent, setting, context)
            -- Create and subscribe the custom UI control.
            -- Return a function that removes subscriptions and destroys it.
        end,
    },
})
```

See [API reference](api-reference.md) for the other `Config.create` options.
