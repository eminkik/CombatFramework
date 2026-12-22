-- CombatFramework / CombatUI / Tabs / Visuals.lua
return function(ctx)
    local CONFIG = ctx.CONFIG
    local menu = ctx.Menu
    local AddToggle, AddSlider, AddBox, AddColor =
        ctx.AddToggle, ctx.AddSlider, ctx.AddBox, ctx.AddColor

    local GetCharacter = ctx.GetCharacter
    local ShowHighlight = ctx.ShowHighlight
    local HideHighlight = ctx.HideHighlight
    local ShowTargetLabel = ctx.ShowTargetLabel
    local HideTargetLabel = ctx.HideTargetLabel

    local function RefreshTargetHighlight()
        local lockedTarget = ctx.GetLockedTarget()
        if not CONFIG.HighlightEnabled then
            HideHighlight()
        elseif ctx.GetIsLocked() and lockedTarget then
            local targetCharacter = GetCharacter(lockedTarget)
            if targetCharacter then
                ShowHighlight(targetCharacter)
            end
        end
    end

    local function RefreshTargetLabel()
        local lockedTarget = ctx.GetLockedTarget()
        if ctx.GetIsLocked() and lockedTarget then
            local targetCharacter = GetCharacter(lockedTarget)
            if targetCharacter then
                ShowTargetLabel(targetCharacter)
            end
        elseif not CONFIG.EnemyLabelEnabled then
            HideTargetLabel()
        end
    end

    local function GetTargetHighlight()
        return ctx.GetTargetHighlight()
    end

    local function GetTargetBillboard()
        return ctx.GetTargetBillboard()
    end

    local function GetPredictionMarker()
        return ctx.GetPredictionMarker()
    end

    local function GetDirectionLine()
        return ctx.GetDirectionLine()
    end

-- TAB 4: VISUALS
local visualsTab = menu:AddTab("Visuals", 4)
local targetVisuals = visualsTab:AddSection("Target Highlight", 1)
local enemyLabelSection = visualsTab:AddSection("Enemy Label", 1)
local debugSection = visualsTab:AddSection("Debug Visualization", 2)

AddToggle(targetVisuals, "Enable Target Highlight", "HighlightEnabled", RefreshTargetHighlight)
AddColor(targetVisuals, "Fill Color", "HighlightFillColor", nil, function()
    local targetHighlight = GetTargetHighlight()
    if targetHighlight then targetHighlight.FillColor = CONFIG.HighlightFillColor end
end)
AddColor(targetVisuals, "Outline Color", "HighlightOutlineColor", nil, function()
    local targetHighlight = GetTargetHighlight()
    if targetHighlight then targetHighlight.OutlineColor = CONFIG.HighlightOutlineColor end
end)
AddSlider(targetVisuals, "Fill Transparency", "HighlightFillTransparency", 0, 1, 0.01, "", function(value)
    local targetHighlight = GetTargetHighlight()
    if targetHighlight then targetHighlight.FillTransparency = value end
end)
AddSlider(targetVisuals, "Outline Transparency", "HighlightOutlineTransparency", 0, 1, 0.01, "", function(value)
    local targetHighlight = GetTargetHighlight()
    if targetHighlight then targetHighlight.OutlineTransparency = value end
end)

AddToggle(enemyLabelSection, "Enable Enemy Label", "EnemyLabelEnabled", RefreshTargetLabel)
AddBox(enemyLabelSection, "Label Text", "EnemyLabelText", RefreshTargetLabel)
AddColor(enemyLabelSection, "Label Color", "EnemyLabelColor", nil, function()
    local targetBillboard = GetTargetBillboard()
    if targetBillboard then
        local label = targetBillboard:FindFirstChild("EnemyText")
        if label then label.TextColor3 = CONFIG.EnemyLabelColor end
    end
end)
AddSlider(enemyLabelSection, "Label Height", "EnemyLabelHeight", 0, 10, 0.1, " studs", RefreshTargetLabel)
AddSlider(enemyLabelSection, "Label Text Size", "EnemyLabelSize", 8, 36, 1, "", RefreshTargetLabel)
AddSlider(enemyLabelSection, "Label Width", "EnemyLabelWidth", 50, 250, 5, "", RefreshTargetLabel)

AddToggle(debugSection, "Enable Debug", "Debug")
AddColor(debugSection, "Prediction Marker Color", "DebugPredictionColor", nil, function()
    local marker = GetPredictionMarker()
    if marker then marker.Color = CONFIG.DebugPredictionColor end
end)
AddColor(debugSection, "Direction Line Color", "DebugDirectionColor", nil, function()
    local line = GetDirectionLine()
    if line then line.Color = CONFIG.DebugDirectionColor end
end)
AddSlider(debugSection, "Marker Size", "DebugMarkerSize", 0.2, 4, 0.1, "", function(value)
    local marker = GetPredictionMarker()
    if marker then marker.Size = Vector3.new(value, value, value) end
end)
AddSlider(debugSection, "Line Thickness", "DebugLineThickness", 0.02, 1, 0.01, "", function(value)
    local line = GetDirectionLine()
    if line then line.Size = Vector3.new(value, value, line.Size.Z) end
end)
end
