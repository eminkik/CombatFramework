-- CombatFramework / CombatUI / Tabs / Defense.lua
return function(ctx)
    local CONFIG = ctx.CONFIG
    local menu = ctx.Menu
    local AddToggle, AddBind, AddSlider =
        ctx.AddToggle, ctx.AddBind, ctx.AddSlider
    local SetAutoBlockActive = ctx.SetAutoBlockActive
    local DisconnectCatchM1 = ctx.DisconnectCatchM1

-- TAB 3: DEFENSE
local defenseTab = menu:AddTab("Defense", 3)
local autoBlockSection = defenseTab:AddSection("Auto Block / Catch M1", 1)
local counterSection = defenseTab:AddSection("Counterattack", 2)

AddToggle(autoBlockSection, "Enable Auto Block", "AutoBlockEnabled", function(enabled)
    if not enabled then
        SetAutoBlockActive(false)
    elseif ctx.GetIsLocked() then
        SetAutoBlockActive(true)
    end
end)
AddBind(autoBlockSection, "Block Key", "BlockKey", "toggle")
AddSlider(autoBlockSection, "Block Range", "BlockRange", 1, 40, 0.5, " studs")
AddSlider(autoBlockSection, "Block Check Interval", "BlockCheckInterval", 0.01, 0.2, 0.01, " s")
AddToggle(autoBlockSection, "Enable Catch M1", "CatchM1", function(enabled)
    if not enabled then
        DisconnectCatchM1()
    end
end)
AddSlider(autoBlockSection, "Minimum Block Duration", "CatchM1BlockDuration", 0, 1, 0.01, " s")
AddSlider(autoBlockSection, "Counter Delay", "CatchM1CounterDelay", 0, 1, 0.01, " s")

AddToggle(counterSection, "Enable Counterattack", "CounterAttackEnabled")
AddBind(counterSection, "Counter Tool Key", "CounterAttackKey", "toggle")
AddSlider(counterSection, "Counterattack Range", "CounterAttackRange", 1, 40, 0.5, " studs")
AddSlider(counterSection, "Tool Key Hold", "CounterAttackKeyHoldDuration", 0, 0.5, 0.01, " s")
AddSlider(counterSection, "Input Delay", "CounterAttackInputDelay", 0, 1, 0.01, " s")
AddSlider(counterSection, "Detection Interval", "CounterAttackCheckInterval", 0.01, 0.2, 0.01, " s")
end
