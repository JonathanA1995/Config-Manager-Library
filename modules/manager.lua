local Validation = require("modules/validation")
local Storage = require("modules/storage")
local Renderers = require("modules/renderers")
local SettingsUI = require("modules/settings_ui")

local Manager = {}
Manager.__index = Manager

local Setting = {}
Setting.__index = Setting

local Section = {}
Section.__index = Section

local unpackValues = table.unpack or unpack
local managerSequence = 0

local function sharedSectionLayout()
    local dependency
    pcall(function() dependency = ConfigManager end)
    if type(dependency) ~= "table" or type(dependency.getSectionLayout) ~= "function" then
        return nil
    end
    local ok, value = pcall(dependency.getSectionLayout)
    if ok and (value == "ACCORDION" or value == "TABBED") then
        return value
    end
end

-- Shared helpers
local function equalValues(a, b, visited)
    if type(a) ~= type(b) then
        return false
    end
    if type(a) ~= "table" then
        return a == b
    end

    visited = visited or {}
    if visited[a] == b then return true end
    visited[a] = b

    for key, value in pairs(a) do
        if not equalValues(value, b[key], visited) then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end

    return true
end

local function report(manager, message)
    if type(manager.onError) == "function" then
        pcall(manager.onError, message)
    elseif type(print) == "function" then
        print("[ConfigLibrary] " .. message)
    end
end

local function protectedCallbacks(manager, callbacks, ...)
    local args = { ... }
    for _, callback in ipairs(callbacks) do
        local ok, err = pcall(callback, unpackValues(args))
        if not ok then
            report(manager, "callback failed: " .. tostring(err))
        end
    end
end

local function positionOf(value)
    return value.definition and value.definition.position or value.position
end

local function sorted(values)
    local result = {}
    for _, value in pairs(values) do result[#result + 1] = value end
    table.sort(result, function(a, b)
        local ap, bp = positionOf(a), positionOf(b)
        if ap ~= bp then
            if ap == nil then
                return false
            end
            if bp == nil then
                return true
            end
            return ap < bp
        end
        return a._sequence < b._sequence
    end)
    return result
end

local function storageKey(manager, id)
    return manager.id .. "." .. id
end

local function uiStorageKey(manager, id)
    return storageKey(manager, "_configmanager.ui." .. id)
end

local function loadUiValue(manager, id, valueType)
    local key = uiStorageKey(manager, id)
    local definition = { valueType = valueType }
    local hasOk, exists = pcall(manager.storage.has, manager.storage, key, definition)
    if not hasOk or exists ~= true then return nil, false end
    local getOk, value = pcall(manager.storage.get, manager.storage, key, definition)
    if not getOk then return nil, false end
    if valueType == "BOOLEAN" and type(value) ~= "boolean" then return nil, false end
    if valueType == "STRING" and type(value) ~= "string" then return nil, false end
    return value, true
end

local function saveUiValue(manager, id, value, valueType)
    local key = uiStorageKey(manager, id)
    local definition = { valueType = valueType }
    local ok, stored, err = pcall(
        manager.storage.set,
        manager.storage,
        key,
        value,
        definition
    )
    if not ok or stored == false then
        report(manager, "could not save settings UI state '" .. id .. "': " .. tostring(ok and err or stored))
        return false
    end
    return true
end

local function validateCallback(callback)
    assert(type(callback) == "function", "callback must be a function")
end

local function createRenderers(customRenderers)
    local renderers = {}
    for kind, renderer in pairs(Renderers.default) do
        renderers[kind] = renderer
    end
    for kind, renderer in pairs(customRenderers or {}) do
        renderers[kind] = renderer
    end
    return renderers
end

-- Setting instance API
function Setting:get()
    return self.value
end

function Setting:getDefault()
    return self.definition.default
end

function Setting:getDefinition()
    return self.definition
end

function Setting:getId()
    return self.definition.id
end

function Setting:onChange(callback)
    validateCallback(callback)
    self.callbacks[#self.callbacks + 1] = callback
    return self
end

function Setting:subscribe(callback)
    validateCallback(callback)
    self.callbacks[#self.callbacks + 1] = callback
    local active = true
    return function()
        if not active then
            return false
        end
        active = false
        for index = #self.callbacks, 1, -1 do
            if self.callbacks[index] == callback then
                table.remove(self.callbacks, index)
                return true
            end
        end
        return false
    end
end

function Setting:set(value)
    local valid, reason = Validation.value(self.definition, value)
    if not valid then
        return false, "[ConfigLibrary] Invalid value for '" .. self.definition.id .. "': " .. reason .. "."
    end
    if equalValues(value, self.value) then
        return true, false
    end

    local key = storageKey(self.manager, self.definition.id)
    local ok, stored, storageError = pcall(
        self.manager.storage.set,
        self.manager.storage,
        key,
        value,
        self.definition
    )
    if not ok or stored == false then
        local reason = ok and storageError or stored
        return false, "[ConfigLibrary] Could not persist '" .. self.definition.id .. "': " .. tostring(reason)
    end

    local oldValue = self.value
    self.value = value
    protectedCallbacks(self.manager, self.callbacks, value, oldValue, self)
    protectedCallbacks(self.manager, self.manager.callbacks, self.definition.id, value, oldValue, self)
    return true, true
end

function Setting:reset()
    return self:set(self.definition.default)
end

local function saveDefault(manager, key, definition, operation)
    local ok, stored, storageError = pcall(
        manager.storage.set,
        manager.storage,
        key,
        definition.default,
        definition
    )
    if not ok or stored == false then
        local reason = ok and storageError or stored
        report(manager, "could not " .. operation .. " for '" .. definition.id .. "': " .. tostring(reason))
    end
end

-- Registration and stored-value loading
local function loadStoredValue(manager, key, definition)
    local checkOk, exists = pcall(manager.storage.has, manager.storage, key, definition)
    if not checkOk then
        report(manager, "could not check saved value for '" .. definition.id .. "': " .. tostring(exists))
        return nil
    end

    if not exists then
        saveDefault(manager, key, definition, "save default")
        return nil
    end

    local readOk, saved = pcall(manager.storage.get, manager.storage, key, definition)
    if not readOk then
        report(manager, "could not load saved value for '" .. definition.id .. "': " .. tostring(saved))
        return nil
    end

    local valid, reason = Validation.value(definition, saved)
    if not valid then
        report(manager, "invalid saved value for '" .. definition.id .. "': " .. reason .. "; restoring default")
        saveDefault(manager, key, definition, "restore default")
        return nil
    end

    return saved
end

local function loadSetting(manager, definition, section)
    local setting = setmetatable({
        manager = manager, definition = definition, section = section,
        value = definition.default, callbacks = {}, _sequence = manager._sequence + 1,
    }, Setting)
    manager._sequence = setting._sequence
    if type(definition.onChange) == "function" then setting.callbacks[#setting.callbacks + 1] = definition.onChange end

    local key = storageKey(manager, definition.id)
    local saved = loadStoredValue(manager, key, definition)
    if saved ~= nil then
        setting.value = saved
    end
    return setting
end

function Manager.create(options)
    options = options or {}
    assert(type(options.id) == "string" and options.id ~= "", "ConfigLibrary.create requires a non-empty id")
    assert(
        options.alwaysShowScrollbar == nil or type(options.alwaysShowScrollbar) == "boolean",
        "ConfigLibrary.create alwaysShowScrollbar must be a boolean"
    )
    assert(options.sectionLayout == nil or options.sectionLayout == "ACCORDION"
        or options.sectionLayout == "TABBED",
        "ConfigLibrary.create sectionLayout must be ACCORDION or TABBED")
    assert(options.showSectionCounts == nil or type(options.showSectionCounts) == "boolean",
        "ConfigLibrary.create showSectionCounts must be a boolean")
    managerSequence = managerSequence + 1

    local self = setmetatable({
        id = options.id,
        name = options.name or options.id,
        alwaysShowScrollbar = options.alwaysShowScrollbar == true,
        sectionLayout = sharedSectionLayout() or options.sectionLayout or "ACCORDION",
        showSectionCounts = options.showSectionCounts ~= false,
        _compactMode = false,
        _showDetails = true,
        _searchTerm = "",
        storage = Storage.normalize(options.storage),
        onError = options.onError,
        renderers = createRenderers(options.renderers),
        settings = {},
        sections = {},
        callbacks = {},
        _rendered = {},
        _eventCleanups = {},
        _instanceId = managerSequence,
        _sequence = 0,
    }, Manager)
    self._selectedSectionId = select(1, loadUiValue(self, "activeSection", "STRING"))
    local generalCollapsed, generalLoaded = loadUiValue(self, "section.general.collapsed", "BOOLEAN")
    self.sections.general = setmetatable({
        id = "general",
        name = "General",
        position = 0,
        defaultCollapsed = false,
        collapsed = generalLoaded and generalCollapsed or false,
        settings = {},
        manager = self,
        _sequence = 0,
        _collapseLoaded = generalLoaded,
        _implicitGeneral = true,
    }, Section)
    return self
end

function Manager:_refreshSectionLayout()
    local layout = sharedSectionLayout()
    if layout then self.sectionLayout = layout end
    return self.sectionLayout
end

-- Manager configuration API
function Manager:register(definition)
    local normalized, err = Validation.definition(definition)
    if not normalized then
        return nil, "[ConfigLibrary] " .. err .. "."
    end
    local existing = self.settings[normalized.id]
    if existing then
        return existing
    end

    local sectionId = normalized.section
    if type(sectionId) == "table" then
        sectionId = sectionId.id
    end
    if sectionId ~= nil and type(sectionId) ~= "string" then
        return nil, "[ConfigLibrary] section must be a section ID or section object."
    end
    sectionId = sectionId or "general"
    if sectionId ~= nil and not self.sections[sectionId] then
        self:section(sectionId, {})
    end

    local section = sectionId and self.sections[sectionId] or nil
    local setting = loadSetting(self, normalized, section)
    self.settings[normalized.id] = setting
    if sectionId then
        section.settings[normalized.id] = setting
    end
    return setting
end

function Manager:get(id)
    local setting = self.settings[id]
    return setting and setting:get()
end

function Manager:getSetting(id)
    return self.settings[id]
end

function Manager:set(id, value)
    local setting = self.settings[id]
    if not setting then
        return false, "[ConfigLibrary] Unknown setting '" .. tostring(id) .. "'."
    end
    return setting:set(value)
end

function Manager:reset(id)
    if id ~= nil then
        local setting = self.settings[id]
        if not setting then
            return false, "[ConfigLibrary] Unknown setting '" .. tostring(id) .. "'."
        end
        return setting:reset()
    end
    return self:resetAll()
end

function Manager:resetAll()
    local results = {}
    for _, setting in ipairs(self:getSettings()) do
        local ok, err = setting:reset()
        if not ok then
            results[#results + 1] = err
        end
    end
    if #results > 0 then
        return false, table.concat(results, "\n")
    end
    return true
end

function Manager:onChange(callback)
    validateCallback(callback)
    self.callbacks[#self.callbacks + 1] = callback
    return self
end

function Manager:getSettings()
    return sorted(self.settings)
end

function Section:register(definition)
    definition.section = self.id
    return self.manager:register(definition)
end

function Section:getSettings()
    return sorted(self.settings)
end

function Manager:section(id, options)
    assert(type(id) == "string" and id ~= "", "section ID is required")
    options = options or {}
    local position = options.position
    local validPosition = type(position) == "number"
        and position == position
        and position ~= math.huge
        and position ~= -math.huge
    if position ~= nil and not validPosition then
        return nil, "[ConfigLibrary] section position must be a finite number."
    end
    local defaultCollapsed = options.defaultCollapsed
    if defaultCollapsed ~= nil and type(defaultCollapsed) ~= "boolean" then
        return nil, "[ConfigLibrary] section defaultCollapsed must be a boolean."
    end
    local existing = self.sections[id]
    if existing then
        if existing._implicitGeneral then
            if options.name ~= nil then existing.name = options.name end
            if position ~= nil then existing.position = position end
            if defaultCollapsed ~= nil then
                existing.defaultCollapsed = defaultCollapsed
                if not existing._collapseLoaded then
                    existing.collapsed = defaultCollapsed
                end
            end
            existing._implicitGeneral = false
        end
        return existing
    end

    local savedCollapsed, collapseLoaded = loadUiValue(self, "section." .. id .. ".collapsed", "BOOLEAN")
    local collapsed = savedCollapsed
    if not collapseLoaded then collapsed = defaultCollapsed end
    self._sequence = self._sequence + 1
    local section = setmetatable({
        id = id,
        name = options.name or id,
        position = position,
        defaultCollapsed = defaultCollapsed,
        collapsed = collapsed,
        settings = {},
        manager = self,
        _sequence = self._sequence,
        _collapseLoaded = collapseLoaded,
    }, Section)
    self.sections[id] = section
    return section
end

function Manager:getSections()
    return sorted(self.sections)
end

function Manager:_saveSectionCollapsed(sectionId, collapsed)
    if type(collapsed) ~= "boolean" or not self.sections[sectionId] then return false end
    self.sections[sectionId].collapsed = collapsed
    return saveUiValue(self, "section." .. sectionId .. ".collapsed", collapsed, "BOOLEAN")
end

function Manager:_saveSelectedSection(sectionId)
    self._selectedSectionId = sectionId
    return saveUiValue(self, "activeSection", sectionId, "STRING")
end

-- UI and event lifecycle
function Manager:clearRenderers()
    for index = #self._rendered, 1, -1 do
        local rendered = self._rendered[index]
        if type(rendered.cleanup) == "function" then
            local ok, err = pcall(rendered.cleanup)
            if not ok then
                report(self, "renderer cleanup failed: " .. tostring(err))
            end
        end
        if type(rendered.context.destroySettingBox) == "function" then
            pcall(rendered.context.destroySettingBox, rendered.container, rendered.setting)
        elseif rendered.ownedBox then
            pcall(Renderers.destroySettingBox, rendered.container, rendered.context, rendered.setting)
        end
    end
    self._rendered = {}
    return true
end

function Manager:attachSettingsLayer(options)
    options = options or {}
    local hookId = options.hookId
        or ("configlib_" .. self.id .. "_" .. self._instanceId .. "_settings_layer")
    local previous = self._eventCleanups[hookId]
    if previous then
        previous()
    end

    local attachOptions = {
        event = options.event,
        hookId = hookId,
        context = options.context,
    }
    local stop, err = SettingsUI.attach(self, attachOptions)
    if not stop then
        return nil, err
    end

    local active = true
    local unsubscribe
    unsubscribe = function()
        if not active then
            return false
        end
        active = false
        self._eventCleanups[hookId] = nil
        return stop()
    end
    self._eventCleanups[hookId] = unsubscribe
    return unsubscribe
end

function Manager:destroy()
    local cleanups = {}
    for _, cleanup in pairs(self._eventCleanups) do
        cleanups[#cleanups + 1] = cleanup
    end
    for _, cleanup in ipairs(cleanups) do
        cleanup()
    end
    self:clearRenderers()
end

function Manager:render(parent, context)
    context = context or {}
    self:clearRenderers()
    for index, setting in ipairs(self:getSettings()) do
        local definition = setting.definition
        local renderer = definition.render or self.renderers[definition.type]
        if type(renderer) ~= "function" then
            self:clearRenderers()
            return false,
                "[ConfigLibrary] No renderer registered for setting '" .. definition.id .. "' (" .. definition.type .. ")."
        end
        local boxOk, container, settingContext, ownedBox = pcall(
            Renderers.createSettingBox,
            parent,
            definition,
            setting,
            context,
            index
        )
        if not boxOk then
            self:clearRenderers()
            return false,
                "[ConfigLibrary] Could not create setting box for '" .. definition.id .. "': " .. tostring(container)
        end
        settingContext = settingContext or context
        local ok, cleanup = pcall(renderer, container, setting, settingContext)
        if not ok then
            if type(context.destroySettingBox) == "function" then
                pcall(context.destroySettingBox, container, setting)
            else
                pcall(Renderers.destroySettingBox, container, context, setting)
            end
            self:clearRenderers()
            return false,
                "[ConfigLibrary] Renderer failed for '" .. definition.id .. "': " .. tostring(cleanup)
        end
        self._rendered[#self._rendered + 1] = {
            cleanup = cleanup,
            container = container,
            setting = setting,
            context = context,
            ownedBox = ownedBox,
        }
    end
    return true
end

return Manager
