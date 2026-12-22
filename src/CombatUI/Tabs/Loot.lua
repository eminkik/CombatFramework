-- CombatFramework / CombatUI / Tabs / Loot.lua
return function(ctx)
    local CONFIG = ctx.CONFIG
    local menu = ctx.Menu
    local AddToggle, AddSlider, AddBox, AddColor =
        ctx.AddToggle, ctx.AddSlider, ctx.AddBox, ctx.AddColor
    local ParseCommaSeparated = ctx.ParseCommaSeparated
    local SetupLootDetector = ctx.SetupLootDetector
    local SetupThrownDetector = ctx.SetupThrownDetector
    local CleanupThrownDetector = ctx.CleanupThrownDetector
    local CheckThrownPart = ctx.CheckThrownPart
    local LootHighlights = ctx.LootHighlights
    local ThrownPartConnections = ctx.ThrownPartConnections
    local ThrownPartHighlights = ctx.ThrownPartHighlights

-- TAB 5: LOOT
local lootTab = menu:AddTab("Loot", 5)
local lootSection = lootTab:AddSection("Loot Highlighting", 1)
local thrownSection = lootTab:AddSection("Thrown Object Detector", 2)

AddToggle(lootSection, "Enable Loot Highlighting", "LootHighlightEnabled", function()
    SetupLootDetector()
end)
AddBox(lootSection, "Loot Folder Path", "LootFolderPath", function()
    SetupLootDetector()
end)
AddSlider(lootSection, "Maximum Highlight Distance", "LootMaxDistance", 5, 500, 5, " studs")
AddColor(lootSection, "Loot Fill Color", "LootHighlightFillColor", nil, function()
    for adornee, highlight in pairs(LootHighlights) do
        highlight.FillColor = CONFIG.LootHighlightFillColor
    end
end)
AddColor(lootSection, "Loot Outline Color", "LootHighlightOutlineColor", nil, function()
    for adornee, highlight in pairs(LootHighlights) do
        highlight.OutlineColor = CONFIG.LootHighlightOutlineColor
    end
end)
AddSlider(lootSection, "Loot Fill Transparency", "LootHighlightFillTransparency", 0, 1, 0.01, "", function(value)
    for adornee, highlight in pairs(LootHighlights) do highlight.FillTransparency = value end
end)
AddSlider(lootSection, "Loot Outline Transparency", "LootHighlightOutlineTransparency", 0, 1, 0.01, "", function(value)
    for adornee, highlight in pairs(LootHighlights) do highlight.OutlineTransparency = value end
end)

AddToggle(thrownSection, "Enable Thrown Detector", "ThrownDetectorEnabled", function(enabled)
    if enabled then SetupThrownDetector() else CleanupThrownDetector() end
end)
AddBox(thrownSection, "Parts Folder Path", "ThrownPartsFolderPath", function()
    SetupThrownDetector()
end)
AddBox(thrownSection, "Monitored Part Names (CSV)", "_ThrownMonitoredParts", function(value)
    local names = ParseCommaSeparated(value)
    local newSet = {}
    for _, name in ipairs(names) do newSet[name] = true end
    CONFIG.ThrownMonitoredPartNames = newSet
    for part in pairs(ThrownPartConnections) do CheckThrownPart(part) end
end)
AddBox(thrownSection, "Ignored BrickColor Text", "ThrownIgnoredBrickColorText", function()
    for part in pairs(ThrownPartConnections) do CheckThrownPart(part) end
end)
AddSlider(thrownSection, "Fill Transparency", "ThrownHighlightFillTransparency", 0, 1, 0.01, "", function(value)
    for _, highlight in pairs(ThrownPartHighlights) do highlight.FillTransparency = value end
end)
AddSlider(thrownSection, "Outline Transparency", "ThrownHighlightOutlineTransparency", 0, 1, 0.01, "", function(value)
    for _, highlight in pairs(ThrownPartHighlights) do highlight.OutlineTransparency = value end
end)
local depthOptions = thrownSection:AddList({
    text = "Depth Mode",
    flag = "combat_ThrownHighlightDepthMode",
    values = { "AlwaysOnTop", "Occluded" },
    selected = "AlwaysOnTop",
    callback = function(value)
        CONFIG.ThrownHighlightDepthMode = value == "Occluded" and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop
        for _, highlight in pairs(ThrownPartHighlights) do highlight.DepthMode = CONFIG.ThrownHighlightDepthMode end
    end
})
end
