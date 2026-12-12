# Callbacks and storage

## Listen for changes

Add a callback to one setting:

```lua
setting:onChange(function(newValue, oldValue, setting)
    print(oldValue, "->", newValue)
end)
```

Or listen to all settings through the manager:

```lua
settings:onChange(function(settingId, newValue, oldValue)
    print(settingId, oldValue, "->", newValue)
end)
```

`setting:subscribe(callback)` also listens for changes and returns a function you can call to unsubscribe.

## Saving values

The library saves settings with the client's `PersistentDB` by default. Most plugins do not need to configure storage.

For a custom store, pass `storage` to `Config.create`. The adapter needs three methods: `has(key, definition)`, `get(key, definition)`, and `set(key, value, definition)`. Methods receive the adapter as their first argument (`self`). Return `false, message` from `set` if a value cannot be saved.

See the [API reference](api-reference.md) for manager options.
