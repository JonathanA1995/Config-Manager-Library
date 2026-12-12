local Config = require("modules/config_library")
local Localization = require("modules/localization")
local locale = Localization.get()

local settings = Config.create({
    id = "config_manager",
    name = "ConfigManager Library",
})

local sectionLayout = settings:register({
    id = "section_layout",
    name = locale.sectionLayoutName,
    description = locale.sectionLayoutDescription,
    type = Config.Type.DROPDOWN,
    options = {
        { label = locale.accordionLayout, value = Config.SectionLayout.ACCORDION },
        { label = locale.tabbedLayout, value = Config.SectionLayout.TABBED },
    },
    default = Config.SectionLayout.ACCORDION,
    position = 0,
})

settings:attachSettingsLayer()

return {
    getSectionLayout = function()
        return sectionLayout:get()
    end,
}
