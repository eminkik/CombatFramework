-- CombatFramework / CombatUI / Tabs / Settings.lua
-- Builds the Informant Settings tab.

return function(ctx)
    local library = ctx.Library
    local AddBind = ctx.AddBind
    local UnlockTarget = ctx.UnlockTarget
    local CleanupAll = ctx.CleanupAll

-- TAB 7: SETTINGS
library.BuildSettingsUI = function()
local settingsTab = library.settingsTab
local menuSection = settingsTab:AddSection("Interface", 1)
local infoSection = settingsTab:AddSection("System", 2)

AddBind(menuSection, "Open / Close Menu", "_MenuKey", "toggle", function()
    library:SetOpen(not library.open)
end)
menuSection:AddToggle({
    text = "Disable Movement While Menu Is Open",
    flag = "disablemenumovement",
    state = false,
    callback = function()
        library:UpdateMovementLock()
    end
})
menuSection:AddSeparator({ text = "Window Movement" })
menuSection:AddToggle({
    text = "Smooth Window Drag",
    flag = "combat_window_drag_tween",
    state = true,
    callback = function() end
})
menuSection:AddSlider({
    text = "Drag Responsiveness",
    flag = "combat_window_drag_smoothness",
    min = 1,
    max = 40,
    increment = 1,
    value = 18,
    suffix = "x"
})
menuSection:AddSlider({
    text = "Drag Snap Threshold",
    flag = "combat_window_drag_snap_threshold",
    min = 0,
    max = 10,
    increment = 0.25,
    value = 0.75,
    suffix = " px"
})
local themeNames = {}
for _, theme in ipairs(library.themes) do
    table.insert(themeNames, theme.name)
end
infoSection:AddList({
    text = "Theme Preset",
    flag = "combat_theme_preset",
    values = themeNames,
    selected = "Default",
    callback = function(themeName)
        for _, theme in ipairs(library.themes) do
            if theme.name == themeName then
                library:SetTheme(theme.theme)
                break
            end
        end
    end
})
infoSection:AddText({ text = "Client-side executor build" })
infoSection:AddText({ text = "Paths: Workspace.Folder" })
infoSection:AddButton({
    text = "Unlock Current Target",
    callback = function()
        UnlockTarget()
    end
})
infoSection:AddButton({
    text = "Unload / Cleanup",
    confirm = true,
    callback = function()
        if CleanupAll then CleanupAll() end
    end
})
end

library.BuildSettingsUI()
end
