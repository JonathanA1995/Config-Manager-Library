local locales = {
    en = require("modules/locales/en"),
    fr = require("modules/locales/fr"),
    de = require("modules/locales/de"),
    pt = require("modules/locales/pt"),
}

local Localization = {}

local function getLanguageCode()
    local languageLabel
    pcall(function()
        local languageOption = game.options.Language
        languageLabel = languageOption:GetLabel(languageOption.setting)
    end)

    if type(languageLabel) ~= "string" then
        return "en"
    end

    languageLabel = languageLabel:lower()
    if languageLabel:find("french", 1, true) or languageLabel:find("français", 1, true) then
        return "fr"
    end
    if languageLabel:find("german", 1, true) or languageLabel:find("deutsch", 1, true) then
        return "de"
    end
    if languageLabel:find("portugu", 1, true) then
        return "pt"
    end
    return "en"
end

function Localization.get()
    return locales[getLanguageCode()] or locales.en
end

return Localization
