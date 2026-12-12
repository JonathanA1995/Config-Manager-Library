local function layoutEntries(manager)
    local entries = {}
    for _, setting in ipairs(manager:getSettings()) do
        if not setting.section then
            entries[#entries + 1] = {
                kind = "setting",
                setting = setting,
                position = setting.definition.position,
                sequence = setting._sequence,
            }
        end
    end
    local sections = {}
    for _, section in ipairs(manager:getSections()) do
        local settings = section:getSettings()
        if #settings > 0 then
            sections[#sections + 1] = {
                section = section,
                settings = settings,
            }
        end
    end
    for _, grouped in ipairs(sections) do
        entries[#entries + 1] = {
            kind = "section",
            section = grouped.section,
            settings = grouped.settings,
            position = grouped.section.position,
            sequence = grouped.section._sequence,
        }
    end
    table.sort(entries, function(left, right)
        local leftIsGeneral = left.kind == "section" and left.section.id == "general"
        local rightIsGeneral = right.kind == "section" and right.section.id == "general"
        if leftIsGeneral ~= rightIsGeneral then return leftIsGeneral end
        if left.position ~= right.position then
            if left.position == nil then return false end
            if right.position == nil then return true end
            return left.position < right.position
        end
        return left.sequence < right.sequence
    end)
    local sectionIndex = 0
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            sectionIndex = sectionIndex + 1
            if entry.section.collapsed == nil then
                entry.section.collapsed = entry.section.defaultCollapsed
                if entry.section.collapsed == nil then
                    entry.section.collapsed = sectionIndex > 1
                end
            end
        end
    end
    return entries
end

local function hasOnlyGeneralSection(entries)
    local sectionCount = 0
    for _, entry in ipairs(entries) do
        if entry.kind == "section" then
            sectionCount = sectionCount + 1
            if entry.section.id ~= "general" then return false end
        end
    end
    return sectionCount == 1
end


return { layoutEntries = layoutEntries, hasOnlyGeneralSection = hasOnlyGeneralSection }
