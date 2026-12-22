-- CombatFramework / CombatUI / Tabs / Dash.lua
return function(ctx)
    local CONFIG = ctx.CONFIG
    local menu = ctx.Menu
    local AddToggle, AddBind, AddSlider =
        ctx.AddToggle, ctx.AddBind, ctx.AddSlider
    local StartDash = ctx.StartDash

-- TAB 2: DASH
local dashTab = menu:AddTab("Dash", 2)
local dashMain = dashTab:AddSection("Dash Movement", 1)
local dashStick = dashTab:AddSection("Stick / Offset", 2)

AddToggle(dashMain, "Enable Dash", "DashEnabled")
AddBind(dashMain, "Dash Key", "DashKey", "hold", function(pressed)
    if pressed then
        StartDash()
    end
end)
AddSlider(dashMain, "Dash Duration", "DashDuration", 0.1, 2, 0.05, " s")
AddSlider(dashMain, "Maximum Distance", "DashMaxDistance", 1, 30, 0.5, " studs")
AddSlider(dashMain, "Cooldown", "DashCooldown", 0, 10, 0.1, " s")
AddSlider(dashMain, "Distance Behind Target", "DashDistanceBehind", 0, 8, 0.1, " studs")
AddSlider(dashMain, "Dash Smoothness", "DashSmoothness", 0, 1, 0.01)

AddToggle(dashStick, "Enable Stick Dash", "DashStickEnabled")
AddSlider(dashStick, "Travel Portion (0-1)", "DashTravelPercentage", 0.05, 1, 0.01)
AddSlider(dashStick, "Free Movement Portion (0-1)", "DashFreeMovementPercentage", 0, 1, 0.01)
AddSlider(dashStick, "Stick Cancel Radius", "DashStickMaxTargetRadius", 0, 20, 0.5, " studs")
AddSlider(dashStick, "Dash Offset", "DashOffsetPercent", 0, 100, 1, "%")
dashStick:AddText({ text = "100% = 360° orbit" })
end
