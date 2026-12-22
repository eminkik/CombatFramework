-- CombatFramework / CombatUI / Tabs / Lock.lua
return function(ctx)
    local CONFIG = ctx.CONFIG
    local menu = ctx.Menu
    local library = ctx.Library
    local AddToggle, AddBind, AddSlider, AddBox =
        ctx.AddToggle, ctx.AddBind, ctx.AddSlider, ctx.AddBox
    local UnlockTarget = ctx.UnlockTarget
    local ToggleLock = ctx.ToggleLock

-- TAB 1: COMBAT LOCK
local lockTab = menu:AddTab("Lock", 1)
local lockAcquire = lockTab:AddSection("Target Acquisition", 1)
local lockRotation = lockTab:AddSection("Rotation", 2)
local lockPrediction = lockTab:AddSection("Prediction", 2)
local lockWindup = lockTab:AddSection("Windup", 1)

AddToggle(lockAcquire, "Enable Combat Lock", "LockEnabled", function(enabled)
    if not enabled and ctx.GetIsLocked() then
        UnlockTarget()
    end
end)
AddBind(lockAcquire, "Lock / Unlock", "ToggleKey", "toggle", function()
    ToggleLock()
end)
AddSlider(lockAcquire, "Maximum Distance", "MaxDistance", 10, 500, 5, " studs")
AddToggle(lockAcquire, "Target NPCs", "NPCsEnabled")
AddToggle(lockAcquire, "Ignore Local NPC Model", "PlayerIgnore")
AddBox(lockAcquire, "NPC Folder Path", "NPCFolderPath")
AddToggle(lockAcquire, "Validate Current Target", "LockValidationEnabled")

AddSlider(lockRotation, "Rotation Smoothness", "Smoothness", 0, 1, 0.01)
AddToggle(lockRotation, "Allow Character Tilt", "CharacterTilt")
AddToggle(lockRotation, "Enable Prediction", "PredictionEnabled")
AddSlider(lockPrediction, "Minimum Prediction", "MinPredictionTime", 0, 1, 0.01, " s", function(value)
    if CONFIG.MaxPredictionTime < value then
        CONFIG.MaxPredictionTime = value
        if library.options.combat_MaxPredictionTime then
            library.options.combat_MaxPredictionTime:SetValue(value, true)
        end
    end
end)
AddSlider(lockPrediction, "Maximum Prediction", "MaxPredictionTime", 0, 1, 0.01, " s", function(value)
    if CONFIG.MinPredictionTime > value then
        CONFIG.MinPredictionTime = value
        if library.options.combat_MinPredictionTime then
            library.options.combat_MinPredictionTime:SetValue(value, true)
        end
    end
end)
AddSlider(lockPrediction, "Maximum Prediction Offset", "MaxPredictionOffset", 0, 30, 0.5, " studs")
AddToggle(lockWindup, "Enable Windup", "WindupEnabled")
AddSlider(lockWindup, "Windup Duration", "WindupDuration", 0.1, 5, 0.1, " s")
AddToggle(lockWindup, "Windup Easing", "WindupEasing")

end
