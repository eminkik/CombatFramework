-- CombatFramework / CombatUI / Tabs / Misc.lua
-- Builds the Misc tab, Legacy panel, State Detection editor, and Anim tab.
-- This module is loaded by the main Project Real controller.

return function(ctx)
    local CONFIG = ctx.CONFIG
    local library = ctx.Library
    local menu = ctx.Menu

    local LocalPlayer = ctx.LocalPlayer
    local Players = ctx.Players
    local Workspace = ctx.Workspace
    local MainConnections = ctx.MainConnections

    local AddToggle = ctx.AddToggle
    local AddSlider = ctx.AddSlider
    local AddBind = ctx.AddBind
    local AddBox = ctx.AddBox
    local AddColor = ctx.AddColor

    local ApplyWalkspeed = ctx.ApplyWalkspeed
    local RefreshWalkspeedEnforcement = ctx.RefreshWalkspeedEnforcement
    local GetCharacter = ctx.GetCharacter
    local GetAnimatorInstances = ctx.GetAnimatorInstances
    local NormalizeAnimationId = ctx.NormalizeAnimationId

    local runservice = ctx.RunService
    local utility = ctx.Utility

    local GetSetByConfig = ctx.GetSetByConfig

-- TAB 6: MISCELLANEOUS
local miscTab = menu:AddTab("Misc", 6)
-- Create Settings before optional panel builders run.
library.settingsTab = menu:AddTab("Settings", 7)
local miscWalkspeed = miscTab:AddSection("Walkspeed", 1)

local walkspeedBox
walkspeedBox = miscWalkspeed:AddBox({
    text = "Walkspeed",
    flag = "combat_text_WalkspeedValue",
    input = tostring(CONFIG.WalkspeedValue),
    callback = function(value)
        local parsed = tonumber(value)
        if parsed == nil or parsed ~= parsed or parsed == math.huge or parsed == -math.huge then
            if walkspeedBox then
                walkspeedBox:SetInput(tostring(CONFIG.WalkspeedValue), true)
            end
            return
        end

        CONFIG.WalkspeedValue = math.clamp(parsed, 0, 500)
        if walkspeedBox and CONFIG.WalkspeedValue ~= parsed then
            walkspeedBox:SetInput(tostring(CONFIG.WalkspeedValue), true)
        end
        ApplyWalkspeed()
    end
})

AddToggle(miscWalkspeed, "Loop Walkspeed", "LoopWalkspeed", function()
    RefreshWalkspeedEnforcement()
end)
AddToggle(miscWalkspeed, "Affect Run", "AffectRun", function()
    ApplyWalkspeed()
end)
AddSlider(miscWalkspeed, "Run Speed Increase", "RunSpeedIncrease", 0, 200, 1, "%", function()
    ApplyWalkspeed()
end)

-- Isolated Legacy CoreGui module. External code is fetched only after explicit Apply.
library.BuildLegacyUI = function(targetTab)
    local legacySection = targetTab:AddSection("Legacy Roblox UI", 2, 1)
    local runtime = {
        Active = false,
        Starting = false,
        Suite = nil,
        LegacyContainer = nil,
        LegacyModule = nil,
        LegacyGui = nil,
        Connections = {},
        CreatedInstances = {},
        OriginalValues = setmetatable({}, { __mode = "k" }),
        OriginalParents = setmetatable({}, { __mode = "k" }),
        ConvertedObjects = setmetatable({}, { __mode = "k" }),
        ConsoleLoaded = false,
        OriginalHiddenTechnology = nil,
        HasOriginalHiddenTechnology = false,
        Environment = nil,
        OriginalLegacySettings = nil,
    }

    local function AddConnection(connection)
        if connection then
            table.insert(runtime.Connections, connection)
        end
        return connection
    end

    local function RememberProperty(object, property)
        if not object then return end
        local values = runtime.OriginalValues[object]
        if not values then
            values = {}
            runtime.OriginalValues[object] = values
        end
        if values[property] == nil then
            local ok, value = pcall(function() return object[property] end)
            if ok then
                values[property] = { Value = value }
            end
        end
    end

    local function RememberParent(object)
        if object and runtime.OriginalParents[object] == nil then
            local ok, parent = pcall(function() return object.Parent end)
            if ok then runtime.OriginalParents[object] = parent or false end
        end
    end

    local function SetManaged(object, properties, forced)
        if not object then return end
        for property, value in pairs(properties or {}) do
            local ok = pcall(function()
                RememberProperty(object, property)
                object[property] = value
            end)
            if not ok then
                -- CoreGui layouts vary by Roblox version; unsupported properties are skipped.
            elseif forced then
                local values = runtime.OriginalValues[object]
                local record = values and values[property]
                if record and not record.ForceConnection then
                    local signalOk, signal = pcall(function()
                        return object:GetPropertyChangedSignal(property)
                    end)
                    if signalOk and signal then
                        record.ForceConnection = AddConnection(signal:Connect(function()
                            if runtime.Active then
                                pcall(function()
                                    if object[property] ~= value then object[property] = value end
                                end)
                            end
                        end))
                    end
                end
            end
        end
    end

    local function CreateManaged(className, properties, parent)
        local object = Instance.new(className)
        table.insert(runtime.CreatedInstances, object)
        for property, value in pairs(properties or {}) do
            if property ~= "Parent" then
                pcall(function() object[property] = value end)
            end
        end
        if parent then object.Parent = parent end
        return object
    end

    local function DisconnectRuntime()
        for _, connection in ipairs(runtime.Connections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(runtime.Connections)

        for object, values in pairs(runtime.OriginalValues) do
            for _, record in pairs(values) do
                if record.ForceConnection then
                    pcall(function() record.ForceConnection:Disconnect() end)
                    record.ForceConnection = nil
                end
            end
        end
    end

    local function RestoreRuntime()
        runtime.Active = false
        DisconnectRuntime()

        -- Restore property values before restoring parents, including detached Atmosphere objects.
        for object, values in pairs(runtime.OriginalValues) do
            for property, record in pairs(values) do
                if record and record.Value ~= nil then
                    pcall(function() object[property] = record.Value end)
                end
            end
        end
        for object, originalParent in pairs(runtime.OriginalParents) do
            local restoreParent = originalParent
            if originalParent == false then restoreParent = nil end
            if object then
                pcall(function() object.Parent = restoreParent end)
            end
        end

        local legacyStop
        if runtime.LegacyModule then
            pcall(function() legacyStop = runtime.LegacyModule.Stop end)
        end
        if type(legacyStop) == "function" then
            pcall(function() legacyStop(runtime.LegacyModule) end)
        end
        if runtime.LegacyGui then
            pcall(function() runtime.LegacyGui:Destroy() end)
        end

        for index = #runtime.CreatedInstances, 1, -1 do
            local object = runtime.CreatedInstances[index]
            if object then
                pcall(function() object:Destroy() end)
            end
        end
        table.clear(runtime.CreatedInstances)

        if runtime.HasOriginalHiddenTechnology and runtime.OriginalHiddenTechnology ~= nil then
            local lighting = game:GetService("Lighting")
            if type(sethiddenproperty) == "function" then
                pcall(sethiddenproperty, lighting, "Technology", runtime.OriginalHiddenTechnology)
            else
                pcall(function() lighting.Technology = runtime.OriginalHiddenTechnology end)
            end
        end
        runtime.OriginalHiddenTechnology = nil
        runtime.HasOriginalHiddenTechnology = false
        runtime.OriginalValues = setmetatable({}, { __mode = "k" })
        runtime.OriginalParents = setmetatable({}, { __mode = "k" })
        runtime.ConvertedObjects = setmetatable({}, { __mode = "k" })
        runtime.LegacyGui = nil
        runtime.LegacyModule = nil
        runtime.LegacyContainer = nil

        if runtime.Environment then
            pcall(function() runtime.Environment.LegacySettings = runtime.OriginalLegacySettings end)
        end
        runtime.Environment = nil
        runtime.OriginalLegacySettings = nil
    end

    local function GetExecutorEnvironment()
        if type(getgenv) == "function" then
            local ok, environment = pcall(getgenv)
            if ok and type(environment) == "table" then return environment end
        end
        return _G
    end

    local function FetchAndRun(url)
        assert(type(loadstring) == "function", "loadstring is unavailable")
        local source = game:HttpGet(url)
        local chunk, compileError = loadstring(source)
        assert(type(chunk) == "function", tostring(compileError or "Remote source did not compile"))
        return chunk()
    end

    local function ApplyLegacyGraphics(lighting)
        local readOk, oldTechnology = pcall(function() return lighting.Technology end)
        if readOk then
            runtime.OriginalHiddenTechnology = oldTechnology
            runtime.HasOriginalHiddenTechnology = true
        end
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, lighting, "Technology", Enum.Technology.Compatibility)
        else
            pcall(function() lighting.Technology = Enum.Technology.Compatibility end)
        end

        for _, object in ipairs(lighting:GetDescendants()) do
            if object:IsA("Atmosphere") then
                RememberParent(object)
                pcall(function() object.Parent = nil end)
            elseif object:IsA("PostEffect") then
                SetManaged(object, { Enabled = false }, true)
            end
        end

        local retro = pcall(function()
            CreateManaged("ColorGradingEffect", {
                TonemapperPreset = Enum.TonemapperPreset.Retro
            }, lighting)
        end)
        if not retro then
            warn("[Legacy] Retro ColorGradingEffect is unavailable in this client build.")
        end
        pcall(function()
            CreateManaged("ColorCorrectionEffect", {
                Saturation = 0,
                Contrast = -0.1
            }, lighting)
        end)
    end

    local function ApplyLegacyBubbleChat(textChatService, coreGui)
        local bubbleConfiguration = textChatService:FindFirstChild("BubbleChatConfiguration")
            or textChatService:WaitForChild("BubbleChatConfiguration", 5)
        local experienceChat = coreGui:FindFirstChild("ExperienceChat")
            or coreGui:WaitForChild("ExperienceChat", 5)
        local chatBubbles = experienceChat and (experienceChat:FindFirstChild("bubbleChat")
            or experienceChat:WaitForChild("bubbleChat", 5))

        if not bubbleConfiguration then
            warn("[Legacy] BubbleChatConfiguration was not found; old bubble styling was skipped.")
            return
        end

        local sourceSans = Font.fromEnum(Enum.Font.SourceSans)
        local bubbleSize = UDim2.fromOffset(46, 35)
        local paddingData = {
            PaddingBottom = UDim.new(0, 4),
            PaddingTop = UDim.new(0, 4),
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
        }

        SetManaged(bubbleConfiguration, {
            FontFace = sourceSans,
            TextSize = 22,
            TextColor3 = Color3.fromRGB(60, 68, 75),
            BackgroundTransparency = 0,
            LocalPlayerStudsOffset = Vector3.new(0, 0.4, 0),
        }, true)

        if not bubbleConfiguration:FindFirstChildOfClass("UICorner") then
            CreateManaged("UICorner", { CornerRadius = UDim.new(0, 5) }, bubbleConfiguration)
        end
        if not bubbleConfiguration:FindFirstChildOfClass("UIPadding") then
            CreateManaged("UIPadding", paddingData, bubbleConfiguration)
        end

        local function ConvertTail(tail)
            if tail then
                SetManaged(tail, {
                    Size = UDim2.fromOffset(25, 10),
                    ImageTransparency = 0,
                    Image = "rbxassetid://89395716827984",
                }, false)
            end
        end

        local function ConvertDistantBubble(bubble)
            if not bubble or runtime.ConvertedObjects[bubble] then return end
            runtime.ConvertedObjects[bubble] = true

            local roundedFrame = bubble:FindFirstChild("RoundedFrame")
            local corner = roundedFrame and roundedFrame:FindFirstChildOfClass("UICorner")
            local contents = roundedFrame and roundedFrame:FindFirstChild("Contents")
            local padding = contents and contents:FindFirstChildOfClass("UIPadding")
            local ellipsis = contents and contents:FindFirstChildOfClass("TextLabel")

            ConvertTail(bubble:FindFirstChild("Carat") or bubble:FindFirstChild("Caret"))
            SetManaged(bubble, { Size = bubbleSize }, true)
            SetManaged(roundedFrame, { Size = bubbleSize }, true)
            SetManaged(contents, { Size = bubbleSize }, true)
            SetManaged(corner, { CornerRadius = UDim.new(0, 5) }, false)
            SetManaged(padding, paddingData, false)
            SetManaged(ellipsis, {
                FontFace = sourceSans,
                TextSize = 22,
                TextColor3 = Color3.fromRGB(60, 68, 75),
                TextTransparency = 0,
            }, true)
        end

        local function Convert(object)
            if not object then return end
            if object.Name == "Caret" then
                ConvertTail(object)
            elseif object.Name == "DistantBubble" then
                ConvertDistantBubble(object)
            end
        end

        if chatBubbles then
            for _, object in ipairs(chatBubbles:GetDescendants()) do
                Convert(object)
            end
            AddConnection(chatBubbles.DescendantAdded:Connect(Convert))
        else
            warn("[Legacy] ExperienceChat bubble container was not found; existing bubble styling was skipped.")
        end
    end

    local function ApplyDisplayNameChanges(players)
        local function updateCharacter(player, character)
            task.spawn(function()
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                    or character:WaitForChild("Humanoid", 10)
                if runtime.Active and humanoid and humanoid:IsA("Humanoid")
                    and humanoid.DisplayName == player.DisplayName then
                    SetManaged(humanoid, { DisplayName = player.Name }, false)
                end
            end)
        end

        local function trackPlayer(player)
            if player.Character then updateCharacter(player, player.Character) end
            AddConnection(player.CharacterAdded:Connect(function(character)
                updateCharacter(player, character)
            end))
        end

        for _, player in ipairs(players:GetPlayers()) do
            trackPlayer(player)
        end
        AddConnection(players.PlayerAdded:Connect(trackPlayer))
    end

    local function ApplyLegacyRuntime()
        if runtime.Starting then return false end
        runtime.Starting = true
        RestoreRuntime()
        runtime.Starting = true

        local ok, errorMessage = pcall(function()
            local environment = GetExecutorEnvironment()
            local oldSettings = environment.LegacySettings
            runtime.Environment = environment
            runtime.OriginalLegacySettings = oldSettings

            local settings = {
                Year = math.clamp(math.floor(tonumber(CONFIG.LegacyYear) or 2016), 2012, 2016),
                OldGraphics = CONFIG.LegacyOldGraphics == true,
                HideDisplayName = CONFIG.LegacyHideDisplayName == true,
                SafeChat = CONFIG.LegacySafeChat == true,
                OldConsole = CONFIG.LegacyOldConsole == true,
                OldBubbleChat = CONFIG.LegacyOldBubbleChat == true,
            }
            environment.LegacySettings = settings

            local suite = environment.Suite
            if type(suite) ~= "table" then
                suite = FetchAndRun("https://raw.githubusercontent.com/yeku/forks/refs/heads/main/Scripts/RBXMSuite.luau")
                assert(type(suite) == "table", "RBXMSuite did not return a table")
                environment.Suite = suite
            end
            runtime.Suite = suite

            local assetPath = "Legacy_Resaved.rbxm"
            assert(type(isfile) == "function" and isfile(assetPath), assetPath .. " not found in executor workspace")
            assert(type(suite.launch) == "function" and type(suite.require) == "function", "RBXMSuite is missing launch/require")

            runtime.LegacyContainer = suite.launch(assetPath, {
                runscripts = true,
                debug = true,
            })
            assert(runtime.LegacyContainer ~= nil, "RBXMSuite failed to launch Legacy_Resaved.rbxm")
            runtime.LegacyModule = suite.require(runtime.LegacyContainer)
            assert(runtime.LegacyModule and type(runtime.LegacyModule.Start) == "function", "Legacy module does not expose Start")
            runtime.LegacyGui = runtime.LegacyModule:Start(settings.Year, settings.SafeChat)
            assert(runtime.LegacyGui ~= nil, "Legacy Start did not return a GUI")

            runtime.Active = true

            local coreGui = game:GetService("CoreGui")
            local lighting = game:GetService("Lighting")
            local textChatService = game:GetService("TextChatService")
            local robloxGui = coreGui:FindFirstChild("RobloxGui") or coreGui:WaitForChild("RobloxGui", 10)
            assert(robloxGui, "CoreGui.RobloxGui was not found")

            local notificationFrame = robloxGui:FindFirstChild("NotificationFrame")
            if notificationFrame and runtime.LegacyGui then
                RememberParent(notificationFrame)
                pcall(function() notificationFrame.Parent = runtime.LegacyGui end)
            end
            SetManaged(robloxGui, { Enabled = false }, true)

            if settings.OldConsole and not runtime.ConsoleLoaded then
                local consoleOk, consoleError = pcall(function()
                    FetchAndRun("https://raw.githubusercontent.com/yeku/forks/refs/heads/main/Scripts/LegacyConsole.luau")
                end)
                if consoleOk then
                    runtime.ConsoleLoaded = true
                else
                    warn("[Legacy] Old console failed: " .. tostring(consoleError))
                end
            end

            if settings.OldGraphics then
                ApplyLegacyGraphics(lighting)
            end
            if settings.OldBubbleChat then
                ApplyLegacyBubbleChat(textChatService, coreGui)
            end
            if settings.HideDisplayName then
                ApplyDisplayNameChanges(game:GetService("Players"))
            end

            local topBarRoot = coreGui:FindFirstChild("TopBarApp") or coreGui:WaitForChild("TopBarApp", 10)
            local topBarApp = topBarRoot and (topBarRoot:FindFirstChild("TopBarApp")
                or topBarRoot:WaitForChild("TopBarApp", 5))
            if topBarApp then
                SetManaged(topBarApp, { Enabled = false }, true)
            end

            local clippingShield = robloxGui:FindFirstChild("SettingsClippingShield")
            local settingsShield = clippingShield and clippingShield:FindFirstChild("SettingsShield")
            local modal = settingsShield and settingsShield:FindFirstChild("Modal")
            if modal then
                SetManaged(modal, { Visible = false, Modal = false }, true)
            end

            local controlFrame = robloxGui:FindFirstChild("ControlFrame")
            if controlFrame then
                if controlFrame:IsA("GuiObject") then
                    SetManaged(controlFrame, { Visible = false }, true)
                elseif controlFrame:IsA("LayerCollector") then
                    SetManaged(controlFrame, { Enabled = false }, true)
                end
            end
        end)

        runtime.Starting = false
        if not ok then
            RestoreRuntime()
            CONFIG.LegacyEnabled = false
            local enabledOption = library.options.combat_LegacyEnabled
            if enabledOption then enabledOption:SetState(false, true) end
            warn("[Legacy] Apply failed: " .. tostring(errorMessage))
            return false
        end

        print("[Legacy] Applied Roblox " .. tostring(CONFIG.LegacyYear) .. " UI settings.")
        return true
    end

    library.ApplyLegacyUI = ApplyLegacyRuntime
    library.StopLegacyUI = function()
        CONFIG.LegacyEnabled = false
        local enabledOption = library.options.combat_LegacyEnabled
        if enabledOption then enabledOption:SetState(false, true) end
        RestoreRuntime()
        print("[Legacy] Restored the UI properties managed by Combat Control.")
    end
    library.ApplyLegacyFromConfig = function()
        if CONFIG.LegacyEnabled then
            ApplyLegacyRuntime()
        else
            RestoreRuntime()
        end
    end

    AddToggle(legacySection, "Enable Legacy UI", "LegacyEnabled", function(enabled)
        if GetSetByConfig() then return end
        if enabled then
            ApplyLegacyRuntime()
        else
            RestoreRuntime()
        end
    end)

    legacySection:AddList({
        text = "Roblox Version",
        flag = "combat_LegacyYear",
        values = { "2012", "2013", "2014", "2015", "2016" },
        selected = tostring(CONFIG.LegacyYear or 2016),
        callback = function(value)
            CONFIG.LegacyYear = math.clamp(math.floor(tonumber(value) or 2016), 2012, 2016)
        end,
    })
    AddToggle(legacySection, "Old Graphics", "LegacyOldGraphics")
    AddToggle(legacySection, "Hide Display Names", "LegacyHideDisplayName")
    AddToggle(legacySection, "Safe Chat", "LegacySafeChat")
    AddToggle(legacySection, "Old Console", "LegacyOldConsole")
    AddToggle(legacySection, "Old Bubble Chat", "LegacyOldBubbleChat")
    legacySection:AddText({ text = "Changes apply on Apply / Reload." })
    legacySection:AddText({ text = "Saved in Settings / Configs." })
    legacySection:AddText({ text = "Requires Legacy_Resaved.rbxm + internet." })
    legacySection:AddText({ text = "Old Console may persist until re-execution." })

    local legacyActions = legacySection:AddButton({
        text = "Apply / Reload",
        callback = function()
            CONFIG.LegacyEnabled = true
            local enabledOption = library.options.combat_LegacyEnabled
            if enabledOption then enabledOption:SetState(true, true) end
            ApplyLegacyRuntime()
        end,
    })
    legacyActions:AddButton({
        text = "Restore",
        callback = function()
            library.StopLegacyUI()
        end,
    })
end

library.LegacyUIBuildResult = { pcall(library.BuildLegacyUI, miscTab) }
if not library.LegacyUIBuildResult[1] then
    warn("[Legacy] UI initialization failed: " .. tostring(library.LegacyUIBuildResult[2]))
end

-- Keep the state editor in a separate function to stay below Luau's 200-register limit.
library.StateDetectionUIBuildResult = { pcall(function()
    return (function(miscTab)
-- Shared state source and profile editor.
local stateDetectionSection = miscTab:AddSection("State Detection", 1)
local RefreshStateDetectionPanels
local folderStateSection = miscTab:AddSection("Folder States", 2)
local animationStateSection = miscTab:AddSection("Animation States", 2)
local stateChecksSection = miscTab:AddSection("State Checks", 1)

-- Keep advanced animation filters and the inspector on their own tab so Misc stays compact.
local animationTab = menu:AddTab("Anim", 7)
if library.settingsTab then library.settingsTab.order = 8 end
menu:UpdateTabs()
local animationFiltersSection = animationTab:AddSection("Profile Filters", 1)
local animationInspectorSection = animationTab:AddSection("Live Inspector", 2)

local stateProfileOptions = {
    { Label = "Lock / Rotation", Key = "LockSelection" },
    { Label = "Dash", Key = "DashRestrictions" },
    { Label = "Target Dash", Key = "TargetDashRagdoll" },
    { Label = "Auto Block", Key = "AutoBlockAttacks" },
    { Label = "Local Block", Key = "LocalBlocking" },
    { Label = "Counter Whitelist", Key = "CounterWhitelist" },
    { Label = "Counter Blacklist", Key = "CounterBlacklist" },
    { Label = "Counter Cooldown", Key = "CounterCooldown" },
    { Label = "Running", Key = "Running" },
    { Label = "Walkspeed Block", Key = "WalkspeedBlocklist" },
}

local stateProfileLabelToKey = {}
local stateProfileLabels = {}
for _, profile in ipairs(stateProfileOptions) do
    stateProfileLabelToKey[profile.Label] = profile.Key
    table.insert(stateProfileLabels, profile.Label)
end

local function TrimStateText(value)
    return tostring(value or ""):match("^%s*(.-)%s*$") or ""
end

local function FindStateEntry(entries, name)
    for index, entry in ipairs(entries or {}) do
        if entry.Name == name then
            return entry, index
        end
    end
    return nil, nil
end

local function GetAllStateNames()
    local seen = {}
    local names = {}
    for _, entry in ipairs(CONFIG.FolderStateEntries or {}) do
        if entry.Name and entry.Name ~= "" and not seen[entry.Name] then
            seen[entry.Name] = true
            table.insert(names, entry.Name)
        end
    end
    for _, entry in ipairs(CONFIG.AnimationStateEntries or {}) do
        if entry.Name and entry.Name ~= "" and not seen[entry.Name] then
            seen[entry.Name] = true
            table.insert(names, entry.Name)
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function CopyStringArray(values)
    local result = {}
    for key, value in pairs(values or {}) do
        if type(key) == "number" and type(value) == "string" and value ~= "" then
            table.insert(result, value)
        elseif type(key) == "string" and value == true then
            table.insert(result, key)
        end
    end
    return result
end

local stateModeList = stateDetectionSection:AddList({
    text = "State Type",
    flag = "combat_StateDetectionMode",
    values = { "Folder", "Animation" },
    selected = CONFIG.StateDetectionMode,
    callback = function(value)
        if value == "Folder" or value == "Animation" then
            CONFIG.StateDetectionMode = value
            if RefreshStateDetectionPanels then RefreshStateDetectionPanels() end
            ApplyWalkspeed()
        end
    end
})

AddToggle(stateDetectionSection, "Hybrid Detection", "StateDetectionHybrid", function()
    if RefreshStateDetectionPanels then RefreshStateDetectionPanels() end
    ApplyWalkspeed()
end)
AddToggle(stateDetectionSection, "Enable Detection", "StateDetectionEnabled", function()
    if RefreshStateDetectionPanels then RefreshStateDetectionPanels() end
    ApplyWalkspeed()
end)
stateDetectionSection:AddBox({
    text = "Animator Path",
    flag = "combat_StateDetectionAnimatorPath",
    input = tostring(CONFIG.StateDetectionAnimatorPath or ""),
    callback = function(value)
        CONFIG.StateDetectionAnimatorPath = tostring(value or "")
        ApplyWalkspeed()
    end
})
stateDetectionSection:AddText({ text = "Blank = scan all Animators" })
stateDetectionSection:AddSeparator({ text = "Humanoid Fallback" })
AddToggle(stateDetectionSection, "Enable Fallback", "HumanoidRagdollFallbackEnabled")
AddToggle(stateDetectionSection, "Ragdoll", "HumanoidRagdollStateRagdoll")
AddToggle(stateDetectionSection, "Falling Down", "HumanoidRagdollStateFallingDown")
AddToggle(stateDetectionSection, "Physics", "HumanoidRagdollStatePhysics")
AddToggle(stateDetectionSection, "Platform Standing", "HumanoidRagdollStatePlatformStanding")

local selectedFolderEntryName = nil
local folderDraftName = ""
local folderDraftValue = ""
local folderDraftActionDelay = 0
local folderEntryList
local folderEntryNameBox
local folderEntryValueBox
local folderActionDelaySlider

local function RefreshFolderEntryList(selectedName, keepEmpty)
    local names = {}
    for _, entry in ipairs(CONFIG.FolderStateEntries or {}) do
        table.insert(names, entry.Name)
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    folderEntryList:ClearValues()
    for _, name in ipairs(names) do folderEntryList:AddValue(name) end

    if selectedName and table.find(names, selectedName) then
        folderEntryList:Select(selectedName, true)
    elseif not keepEmpty and names[1] then
        folderEntryList:Select(names[1], true)
        selectedName = names[1]
    else
        selectedName = nil
        folderEntryList:Select("none", true)
    end

    selectedFolderEntryName = selectedName
    local entry = selectedName and FindStateEntry(CONFIG.FolderStateEntries, selectedName) or nil
    folderDraftName = entry and entry.Name or ""
    folderDraftValue = entry and entry.FolderName or ""
    folderDraftActionDelay = math.clamp(tonumber(entry and entry.ActionDelay) or 0, 0, 5)
    folderEntryNameBox:SetInput(folderDraftName, true)
    folderEntryValueBox:SetInput(folderDraftValue, true)
    if folderActionDelaySlider then
        folderActionDelaySlider:SetValue(folderDraftActionDelay, true)
    end
end

folderEntryList = folderStateSection:AddList({
    text = "Folder Entry",
    values = {},
    selected = nil,
    callback = function(value)
        selectedFolderEntryName = value
        local entry = FindStateEntry(CONFIG.FolderStateEntries, value)
        if entry then
            folderDraftName = entry.Name
            folderDraftValue = entry.FolderName
            folderDraftActionDelay = math.clamp(tonumber(entry.ActionDelay) or 0, 0, 5)
            folderEntryNameBox:SetInput(folderDraftName, true)
            folderEntryValueBox:SetInput(folderDraftValue, true)
            if folderActionDelaySlider then
                folderActionDelaySlider:SetValue(folderDraftActionDelay, true)
            end
        end
    end
})
folderEntryNameBox = folderStateSection:AddBox({
    text = "State Name",
    input = "",
    callback = function(value) folderDraftName = value end
})
folderEntryValueBox = folderStateSection:AddBox({
    text = "Folder Name",
    input = "",
    callback = function(value) folderDraftValue = value end
})
folderActionDelaySlider = folderStateSection:AddSlider({
    flag = "combat_StateFolderActionDelay",
    text = "Action Delay",
    value = 0,
    min = 0,
    max = 5,
    increment = 0.01,
    suffix = " s",
    callback = function(value)
        folderDraftActionDelay = value
        if selectedFolderEntryName then
            local entry = FindStateEntry(CONFIG.FolderStateEntries, selectedFolderEntryName)
            if entry
                and TrimStateText(folderDraftName) == selectedFolderEntryName
                and TrimStateText(folderDraftValue) == TrimStateText(entry.FolderName) then
                entry.ActionDelay = value
            end
        end
    end
})
folderStateSection:AddText({ text = "Ctrl+C / Ctrl+V supported" })

local function MigrateProfileStateName(oldName, newName)
    if not oldName or oldName == "" or oldName == newName then return end
    for profileKey, states in pairs(CONFIG.StateDetectionProfiles) do
        local updated = {}
        for _, stateName in ipairs(CopyStringArray(states)) do
            local replacement = stateName == oldName and newName or stateName
            if not table.find(updated, replacement) then table.insert(updated, replacement) end
        end
        CONFIG.StateDetectionProfiles[profileKey] = updated
    end
    local updatedSameKey = {}
    for _, stateName in ipairs(CopyStringArray(CONFIG.DashSameKeyStates)) do
        local replacement = stateName == oldName and newName or stateName
        if not table.find(updatedSameKey, replacement) then table.insert(updatedSameKey, replacement) end
    end
    CONFIG.DashSameKeyStates = updatedSameKey
end

local function RemoveStateReferences(stateName)
    for profileKey, states in pairs(CONFIG.StateDetectionProfiles) do
        local kept = {}
        for _, name in ipairs(CopyStringArray(states)) do
            if name ~= stateName then table.insert(kept, name) end
        end
        CONFIG.StateDetectionProfiles[profileKey] = kept
    end
    local keptSameKey = {}
    for _, name in ipairs(CopyStringArray(CONFIG.DashSameKeyStates)) do
        if name ~= stateName then table.insert(keptSameKey, name) end
    end
    CONFIG.DashSameKeyStates = keptSameKey
end

local profileSelector
local profileStatesList
local dashSameKeyStatesList
local animationProfileSelector
local RefreshAnimationFilterControls
local RefreshAnimationInspector
local selectedStateProfileKey = "LockSelection"

local function RefreshStateNameLists()
    local names = GetAllStateNames()
    if profileStatesList then
        profileStatesList:ClearValues()
        for _, name in ipairs(names) do profileStatesList:AddValue(name) end
        profileStatesList:Select(CopyStringArray(CONFIG.StateDetectionProfiles[selectedStateProfileKey]), true)
    end
    if dashSameKeyStatesList then
        dashSameKeyStatesList:ClearValues()
        for _, name in ipairs(names) do dashSameKeyStatesList:AddValue(name) end
        dashSameKeyStatesList:Select(CopyStringArray(CONFIG.DashSameKeyStates), true)
    end
end

local folderEntryActionButtons = folderStateSection:AddButton({
    text = "New",
    callback = function()
        selectedFolderEntryName = nil
        folderDraftName = ""
        folderDraftValue = ""
        folderDraftActionDelay = 0
        folderEntryList:Select("none", true)
        folderEntryNameBox:SetInput("", true)
        folderEntryValueBox:SetInput("", true)
        folderActionDelaySlider:SetValue(0, true)
    end
})
folderEntryActionButtons:AddButton({
    text = "Save",
    callback = function()
        local name = TrimStateText(folderDraftName)
        local folderName = TrimStateText(folderDraftValue)
        if name == "" or folderName == "" then
            warn("[State Detection] Enter a state and folder name.")
            return
        end

        -- Only update the selected row when its name is unchanged. A different name creates a new entry.
        local existing, index
        if selectedFolderEntryName and name == selectedFolderEntryName then
            existing, index = FindStateEntry(CONFIG.FolderStateEntries, selectedFolderEntryName)
        else
            existing, index = FindStateEntry(CONFIG.FolderStateEntries, name)
        end
        local oldName = existing and existing.Name or nil
        local newEntry = {
            Name = name,
            FolderName = folderName,
            ActionDelay = math.clamp(tonumber(folderDraftActionDelay) or 0, 0, 5),
        }
        if index then
            CONFIG.FolderStateEntries[index] = newEntry
        else
            table.insert(CONFIG.FolderStateEntries, newEntry)
        end
        if oldName and oldName ~= name then MigrateProfileStateName(oldName, name) end
        selectedFolderEntryName = name
        RefreshFolderEntryList(name)
        RefreshStateNameLists()
        ApplyWalkspeed()
    end
})
folderEntryActionButtons:AddButton({
    text = "Remove",
    callback = function()
        if not selectedFolderEntryName then return end
        local removedName = selectedFolderEntryName
        local _, index = FindStateEntry(CONFIG.FolderStateEntries, removedName)
        if index then table.remove(CONFIG.FolderStateEntries, index) end
        if not FindStateEntry(CONFIG.AnimationStateEntries, removedName) then
            RemoveStateReferences(removedName)
        end
        selectedFolderEntryName = nil
        RefreshFolderEntryList(nil, true)
        RefreshStateNameLists()
        ApplyWalkspeed()
    end
})
folderStateSection:AddButton({
    text = "Copy Value",
    callback = function()
        if type(setclipboard) == "function" then
            local ok, err = pcall(setclipboard, tostring(folderDraftValue or ""))
            if not ok then warn("[State Detection] Clipboard copy failed: " .. tostring(err)) end
        else
            warn("[State Detection] Clipboard API unavailable.")
        end
    end
})

local selectedAnimationEntryName = nil
local animationDraftName = ""
local animationDraftSource = "Asset ID"
local animationDraftValue = ""
local animationDraftActionDelay = 0
local animationEntryList
local animationEntryNameBox
local animationEntrySourceList
local animationEntryValueBox
local animationActionDelaySlider
local animationDurationText
local animationDraftDuration = nil
local animationDraftDurationSource = nil
local animationDraftDurationValue = nil
local animationDraftScanToken = 0

local function ScanAnimationDraftLength()
    local source = animationDraftSource == "Path" and "Path" or "Asset ID"
    local value = TrimStateText(animationDraftValue)
    if value == "" then
        animationDraftDuration = nil
        animationDraftDurationSource = nil
        animationDraftDurationValue = nil
        if animationDurationText then animationDurationText:SetText("Length: not scanned") end
        if animationActionDelaySlider then
            animationActionDelaySlider.max = 10
        end
        return
    end

    animationDraftScanToken += 1
    local scanToken = animationDraftScanToken
    animationDraftDuration = nil
    animationDraftDurationSource = source
    animationDraftDurationValue = value
    if animationDurationText then animationDurationText:SetText("Length: scanning...") end

    local previewEntry = {
        Name = TrimStateText(animationDraftName),
        SourceType = source,
        Value = value,
        ActionDelay = math.max(tonumber(animationDraftActionDelay) or 0, 0),
    }

    library.ScanStateAnimationDuration(previewEntry, LocalPlayer.Character, function(duration, status)
        if scanToken ~= animationDraftScanToken
            or animationDraftSource ~= source
            or TrimStateText(animationDraftValue) ~= value then
            return
        end

        animationDraftDuration = duration
        animationDraftDurationSource = source
        animationDraftDurationValue = value
        local maximum = duration and duration > 0 and math.max(duration, 0.01) or 10
        if duration and duration > 0 and animationDraftActionDelay > duration then
            animationDraftActionDelay = duration
        end
        if animationActionDelaySlider then
            animationActionDelaySlider.max = maximum
            animationActionDelaySlider:SetValue(math.clamp(animationDraftActionDelay, 0, maximum), true)
        end
        if animationDurationText then
            animationDurationText:SetText(duration and duration > 0
                and ("Length: " .. string.format("%.2f", duration) .. " s")
                or "Length: unavailable")
        end
        if not duration then
            warn("[State Detection] Animation length scan: " .. tostring(status))
        end
    end)
end

local function UpdateAnimationDelayControl(entry)
    local duration = tonumber(entry and entry.Duration) or tonumber(animationDraftDuration) or 0
    local maximum = duration > 0 and math.max(duration, 0.01) or 10
    local configuredDelay = tonumber(entry and entry.ActionDelay) or animationDraftActionDelay or 0
    if entry and duration > 0 and configuredDelay > duration then
        configuredDelay = duration
        entry.ActionDelay = duration
    end
    animationDraftActionDelay = math.clamp(configuredDelay, 0, maximum)
    if animationActionDelaySlider then
        animationActionDelaySlider.max = maximum
        animationActionDelaySlider:SetValue(animationDraftActionDelay, true)
    end
    if animationDurationText then
        animationDurationText:SetText(duration > 0
            and ("Length: " .. string.format("%.2f", duration) .. " s")
            or "Length: not scanned")
    end
end

local function RefreshAnimationEntryList(selectedName, keepEmpty)
    local names = {}
    for _, entry in ipairs(CONFIG.AnimationStateEntries or {}) do
        table.insert(names, entry.Name)
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    animationEntryList:ClearValues()
    for _, name in ipairs(names) do animationEntryList:AddValue(name) end

    if selectedName and table.find(names, selectedName) then
        animationEntryList:Select(selectedName, true)
    elseif not keepEmpty and names[1] then
        animationEntryList:Select(names[1], true)
        selectedName = names[1]
    else
        selectedName = nil
        animationEntryList:Select("none", true)
    end

    selectedAnimationEntryName = selectedName
    local entry = selectedName and FindStateEntry(CONFIG.AnimationStateEntries, selectedName) or nil
    animationDraftName = entry and entry.Name or ""
    animationDraftSource = entry and entry.SourceType or "Asset ID"
    animationDraftValue = entry and entry.Value or ""
    animationDraftActionDelay = tonumber(entry and entry.ActionDelay) or 0
    animationDraftDuration = tonumber(entry and entry.Duration)
    animationDraftDurationSource = entry and entry.SourceType or nil
    animationDraftDurationValue = entry and entry.Value or nil
    animationDraftScanToken += 1
    animationEntryNameBox:SetInput(animationDraftName, true)
    animationEntrySourceList:Select(animationDraftSource, true)
    animationEntryValueBox:SetInput(animationDraftValue, true)
    UpdateAnimationDelayControl(entry)
end

animationEntryList = animationStateSection:AddList({
    text = "Animation Entry",
    values = {},
    selected = nil,
    callback = function(value)
        selectedAnimationEntryName = value
        local entry = FindStateEntry(CONFIG.AnimationStateEntries, value)
        if entry then
            animationDraftName = entry.Name
            animationDraftSource = entry.SourceType
            animationDraftValue = entry.Value
            animationDraftActionDelay = tonumber(entry.ActionDelay) or 0
            animationDraftDuration = tonumber(entry.Duration)
            animationDraftDurationSource = entry.SourceType
            animationDraftDurationValue = entry.Value
            animationDraftScanToken += 1
            animationEntryNameBox:SetInput(animationDraftName, true)
            animationEntrySourceList:Select(animationDraftSource, true)
            animationEntryValueBox:SetInput(animationDraftValue, true)
            UpdateAnimationDelayControl(entry)
        end
    end
})
animationEntryNameBox = animationStateSection:AddBox({
    text = "State Name",
    input = "",
    callback = function(value) animationDraftName = value end
})
animationEntrySourceList = animationStateSection:AddList({
    text = "Source",
    values = { "Asset ID", "Path" },
    selected = "Asset ID",
    callback = function(value)
        animationDraftSource = value
        ScanAnimationDraftLength()
    end
})
animationEntryValueBox = animationStateSection:AddBox({
    text = "ID / Animation Path",
    input = "",
    callback = function(value)
        animationDraftValue = value
        ScanAnimationDraftLength()
    end
})
animationActionDelaySlider = animationStateSection:AddSlider({
    flag = "combat_StateAnimationActionDelay",
    text = "Action Delay",
    value = 0,
    min = 0,
    max = 10,
    increment = 0.01,
    suffix = " s",
    callback = function(value)
        animationDraftActionDelay = value
        if selectedAnimationEntryName then
            local entry = FindStateEntry(CONFIG.AnimationStateEntries, selectedAnimationEntryName)
            if entry
                and TrimStateText(animationDraftName) == selectedAnimationEntryName
                and animationDraftSource == entry.SourceType
                and TrimStateText(animationDraftValue) == TrimStateText(entry.Value) then
                entry.ActionDelay = value
            end
        end
    end
})
animationDurationText = animationStateSection:AddText({ text = "Length: not scanned" })
animationStateSection:AddText({ text = "Ctrl+C / Ctrl+V supported" })

local function ScanSelectedAnimationLength(entry)
    if not entry then return end
    animationDurationText:SetText("Length: scanning...")
    library.ScanStateAnimationDuration(entry, LocalPlayer.Character, function(duration, status)
        local stillEditingEntry = selectedAnimationEntryName == entry.Name
            and animationDraftSource == entry.SourceType
            and TrimStateText(animationDraftValue) == TrimStateText(entry.Value)
        if stillEditingEntry then
            if duration and duration > 0 and animationDraftActionDelay > duration then
                animationDraftActionDelay = duration
                entry.ActionDelay = duration
            end
            RefreshAnimationEntryList(entry.Name)
            if not duration then
                animationDurationText:SetText("Length: unavailable")
            end
        end
        if not duration then
            warn("[State Detection] Animation length scan: " .. tostring(status))
        end
    end)
end

local animationEntryActionButtons = animationStateSection:AddButton({
    text = "New",
    callback = function()
        selectedAnimationEntryName = nil
        animationDraftName = ""
        animationDraftSource = "Asset ID"
        animationDraftValue = ""
        animationDraftActionDelay = 0
        animationDraftDuration = nil
        animationDraftDurationSource = nil
        animationDraftDurationValue = nil
        animationDraftScanToken += 1
        animationEntryList:Select("none", true)
        animationEntryNameBox:SetInput("", true)
        animationEntrySourceList:Select("Asset ID", true)
        animationEntryValueBox:SetInput("", true)
        animationActionDelaySlider.max = 10
        animationActionDelaySlider:SetValue(0, true)
        animationDurationText:SetText("Length: not scanned")
    end
})
animationEntryActionButtons:AddButton({
    text = "Save",
    callback = function()
        local name = TrimStateText(animationDraftName)
        local value = TrimStateText(animationDraftValue)
        local source = animationDraftSource == "Path" and "Path" or "Asset ID"
        if name == "" or value == "" then
            warn("[State Detection] Enter a state and animation source.")
            return
        end
        if source == "Asset ID" and not NormalizeAnimationId(value) then
            warn("[State Detection] Enter a valid animation ID.")
            return
        end

        -- A changed name creates a separate row instead of overwriting the selected row.
        local existing, index
        if selectedAnimationEntryName and name == selectedAnimationEntryName then
            existing, index = FindStateEntry(CONFIG.AnimationStateEntries, selectedAnimationEntryName)
        else
            existing, index = FindStateEntry(CONFIG.AnimationStateEntries, name)
        end
        local sameSource = existing and existing.SourceType == source and existing.Value == value
        local newEntry = {
            Name = name,
            SourceType = source,
            Value = value,
            ActionDelay = math.max(tonumber(animationDraftActionDelay) or 0, 0),
            Duration = (sameSource and tonumber(existing.Duration))
                or ((animationDraftDurationSource == source and animationDraftDurationValue == value)
                    and tonumber(animationDraftDuration) or nil),
        }
        if index then
            CONFIG.AnimationStateEntries[index] = newEntry
        else
            table.insert(CONFIG.AnimationStateEntries, newEntry)
        end
        selectedAnimationEntryName = name
        RefreshAnimationEntryList(name)
        RefreshStateNameLists()
        ApplyWalkspeed()
        ScanSelectedAnimationLength(newEntry)
    end
})
animationEntryActionButtons:AddButton({
    text = "Remove",
    callback = function()
        if not selectedAnimationEntryName then return end
        local removedName = selectedAnimationEntryName
        local _, index = FindStateEntry(CONFIG.AnimationStateEntries, removedName)
        if index then table.remove(CONFIG.AnimationStateEntries, index) end
        if not FindStateEntry(CONFIG.FolderStateEntries, removedName) then
            RemoveStateReferences(removedName)
        end
        selectedAnimationEntryName = nil
        RefreshAnimationEntryList(nil, true)
        RefreshStateNameLists()
        ApplyWalkspeed()
    end
})
animationStateSection:AddButton({
    text = "Scan Length",
    callback = function()
        local entry = selectedAnimationEntryName and FindStateEntry(CONFIG.AnimationStateEntries, selectedAnimationEntryName)
        if entry then
            ScanSelectedAnimationLength(entry)
        end
    end
})
animationStateSection:AddButton({
    text = "Copy Value",
    callback = function()
        if type(setclipboard) == "function" then
            local ok, err = pcall(setclipboard, tostring(animationDraftValue or ""))
            if not ok then warn("[State Detection] Clipboard copy failed: " .. tostring(err)) end
        else
            warn("[State Detection] Clipboard API unavailable.")
        end
    end
})

profileSelector = stateChecksSection:AddList({
    text = "Ability",
    values = stateProfileLabels,
    selected = "Lock / Rotation",
    callback = function(label)
        selectedStateProfileKey = stateProfileLabelToKey[label] or "LockSelection"
        if profileStatesList then
            profileStatesList:Select(CopyStringArray(CONFIG.StateDetectionProfiles[selectedStateProfileKey]), true)
        end
        if animationProfileSelector then
            animationProfileSelector:Select(label, true)
        end
        if RefreshAnimationFilterControls then
            RefreshAnimationFilterControls()
        end
    end
})
profileStatesList = stateChecksSection:AddList({
    text = "Active States",
    values = GetAllStateNames(),
    selected = CopyStringArray(CONFIG.StateDetectionProfiles[selectedStateProfileKey]),
    multi = true,
    callback = function(values)
        CONFIG.StateDetectionProfiles[selectedStateProfileKey] = CopyStringArray(values)
        ApplyWalkspeed()
    end
})
dashSameKeyStatesList = stateChecksSection:AddList({
    text = "Dash Same-Key",
    values = GetAllStateNames(),
    selected = CopyStringArray(CONFIG.DashSameKeyStates),
    multi = true,
    callback = function(values)
        CONFIG.DashSameKeyStates = CopyStringArray(values)
    end
})
AddSlider(stateChecksSection, "Same-Key Window", "DashSameKeyStateWindow", 0, 0.5, 0.01, " s")

-- Per-profile name, duration and priority filters.
local function BuildAnimationFilterControls()
    local nameEnabledToggle
    local nameModeList
    local nameTermsBox
    local durationEnabledToggle
    local durationModeList
    local durationRangesBox
    local priorityEnabledToggle
    local priorityList
    local filterActionDelaySlider

    local function getCurrentFilter()
        return library.GetAnimationFilterConfig(selectedStateProfileKey)
    end

    RefreshAnimationFilterControls = function()
        local filter = getCurrentFilter()
        if nameEnabledToggle then nameEnabledToggle:SetState(filter.NameEnabled == true, true) end
        if nameModeList then nameModeList:Select(filter.NameMode, true) end
        if nameTermsBox then nameTermsBox:SetInput(table.concat(library.ParseAnimationNameTerms(table.concat(filter.NameTerms or {}, ",")), ", "), true) end
        if durationEnabledToggle then durationEnabledToggle:SetState(filter.DurationEnabled == true, true) end
        if durationModeList then
            durationModeList:Select(filter.DurationMode == "Playback" and "Playback Duration" or "Animation Length", true)
        end
        if durationRangesBox then
            durationRangesBox:SetInput(library.FormatAnimationDurationRanges(filter.DurationRanges), true)
        end
        if priorityEnabledToggle then priorityEnabledToggle:SetState(filter.PriorityEnabled == true, true) end
        if priorityList then priorityList:Select(CopyStringArray(filter.Priorities), true) end
        if filterActionDelaySlider then filterActionDelaySlider:SetValue(tonumber(filter.ActionDelay) or 0, true) end
    end

    animationProfileSelector = animationFiltersSection:AddList({
        text = "Ability",
        values = stateProfileLabels,
        selected = stateProfileOptions[1].Label,
        callback = function(label)
            selectedStateProfileKey = stateProfileLabelToKey[label] or "LockSelection"
            if profileSelector then profileSelector:Select(label, true) end
            if profileStatesList then
                profileStatesList:Select(CopyStringArray(CONFIG.StateDetectionProfiles[selectedStateProfileKey]), true)
            end
            RefreshAnimationFilterControls()
        end
    })

    nameEnabledToggle = animationFiltersSection:AddToggle({
        text = "Name Filter",
        state = false,
        callback = function(value)
            getCurrentFilter().NameEnabled = value == true
        end
    })
    nameModeList = animationFiltersSection:AddList({
        text = "Name Mode",
        values = { "Whitelist", "Blacklist" },
        selected = "Whitelist",
        callback = function(value)
            getCurrentFilter().NameMode = value == "Blacklist" and "Blacklist" or "Whitelist"
        end
    })
    nameTermsBox = animationFiltersSection:AddBox({
        text = "Name Terms (CSV)",
        input = "",
        callback = function(value)
            getCurrentFilter().NameTerms = library.ParseAnimationNameTerms(value)
        end
    })

    durationEnabledToggle = animationFiltersSection:AddToggle({
        text = "Duration Whitelist",
        state = false,
        callback = function(value)
            getCurrentFilter().DurationEnabled = value == true
        end
    })
    durationModeList = animationFiltersSection:AddList({
        text = "Duration Compare",
        values = { "Animation Length", "Playback Duration" },
        selected = "Animation Length",
        callback = function(value)
            getCurrentFilter().DurationMode = value == "Playback Duration" and "Playback" or "Length"
        end
    })
    durationRangesBox = animationFiltersSection:AddBox({
        text = "Duration Ranges (s)",
        input = "",
        callback = function(value)
            getCurrentFilter().DurationRanges = library.ParseAnimationDurationRanges(value)
        end
    })

    priorityEnabledToggle = animationFiltersSection:AddToggle({
        text = "Priority Filter",
        state = false,
        callback = function(value)
            getCurrentFilter().PriorityEnabled = value == true
        end
    })
    priorityList = animationFiltersSection:AddList({
        text = "Allowed Priority",
        values = { "Action4", "Action3", "Action2", "Action", "Movement", "Idle", "Core" },
        selected = { "Action", "Action2", "Action3", "Action4" },
        multi = true,
        callback = function(values)
            getCurrentFilter().Priorities = CopyStringArray(values)
        end
    })
    filterActionDelaySlider = animationFiltersSection:AddSlider({
        text = "Filter Action Delay",
        value = 0,
        min = 0,
        max = 10,
        increment = 0.01,
        suffix = " s",
        callback = function(value)
            getCurrentFilter().ActionDelay = math.clamp(tonumber(value) or 0, 0, 10)
        end
    })
    animationFiltersSection:AddText({ text = "Enabled filters use AND matching" })
    animationFiltersSection:AddText({ text = "Ranges: 0.7-1.2, 1.4-1.8" })

    RefreshAnimationFilterControls()
end

-- Persistent session log for local and currently locked-target animation tracks.
local function BuildAnimationInspector()
    local inspectorSource = "Locked Target"
    local inspectorList
    local inspectorDetail
    local inspectorLog = {}
    local inspectorByLabel = {}
    local selectedInspectorEntry = nil
    local selectedInspectorLogId = nil
    local nextInspectorLogId = 0
    local deduplicateSameAnimation = CONFIG.AnimationInspectorDeduplicate ~= false
    local dedupeIndex = setmetatable({}, { __mode = "k" })
    local inspectorObservedTracks = setmetatable({}, { __mode = "k" })
    local inspectorTrackToEntry = setmetatable({}, { __mode = "k" })
    local inspectorTrackStopConnections = setmetatable({}, { __mode = "k" })
    local inspectorAnimatorConnections = {}
    local inspectorBoundCharacter = nil
    local lastInspectorRefreshAt = 0
    local inspectorLastSignature = {}

    local function getSelectedCharacter()
        if inspectorSource == "Local Character" then
            return ctx.GetLocalCharacter()
        end
        if ctx.GetIsLocked() and ctx.GetLockedTarget() then
            return GetCharacter(ctx.GetLockedTarget())
        end
        return nil
    end

    local function getTrackInfo(track)
        local animation
        local ok = pcall(function() animation = track.Animation end)
        if not ok or not animation then return nil end

        local name, id, length, speed, priority, position, isPlaying
        pcall(function() name = animation.Name end)
        pcall(function() id = NormalizeAnimationId(animation.AnimationId) end)
        pcall(function() length = track.Length end)
        pcall(function() speed = track.Speed end)
        pcall(function() position = track.TimePosition end)
        pcall(function() priority = track.Priority end)
        pcall(function() isPlaying = track.IsPlaying end)

        local priorityName = typeof(priority) == "EnumItem" and priority.Name or tostring(priority or "Unknown")
        local normalizedName = tostring(name or ""):gsub("^%s*(.-)%s*$", "%1")
        if normalizedName == "" then normalizedName = "(unnamed)" end
        return {
            Name = normalizedName,
            Id = tostring(id or "unknown"),
            Length = math.max(tonumber(length) or 0, 0),
            Speed = tonumber(speed) or 0,
            Priority = priorityName,
            TimePosition = math.max(tonumber(position) or 0, 0),
            Status = isPlaying == false and "Stopped" or "Playing",
        }
    end

    local function getIdentityKey(info)
        if info.Id and info.Id ~= "" and info.Id ~= "unknown" then
            return "id:" .. info.Id
        end
        return "name:" .. tostring(info.Name or "(unnamed)"):lower()
    end

    local function refreshEntryFromTrack(entry, track)
        if not entry or not track then return end
        local info = getTrackInfo(track)
        if not info then return end
        entry.Name = info.Name
        if info.Id ~= "unknown" then entry.Id = info.Id end
        if info.Length > 0 then entry.Length = info.Length end
        entry.Speed = info.Speed
        entry.Priority = info.Priority
        entry.TimePosition = info.TimePosition
        entry.Status = info.Status
        entry.LastUpdatedAt = os.clock()
    end

    local function updateInspectorDetail(entry)
        if not inspectorDetail then return end
        if not entry then
            inspectorDetail:SetText("No animation selected")
            return
        end
        inspectorDetail:SetText(string.format(
            "%s | Pos %.2f/%.2fs | x%.2f | %s | Seen %d | %s",
            tostring(entry.Status or "Unknown"),
            tonumber(entry.TimePosition) or 0,
            tonumber(entry.Length) or 0,
            tonumber(entry.Speed) or 0,
            tostring(entry.Priority or "Unknown"),
            tonumber(entry.SeenCount) or 1,
            tostring(entry.Source or "Unknown")
        ))
    end

    local function selectInspectorEntry(label)
        selectedInspectorEntry = inspectorByLabel[label]
        selectedInspectorLogId = selectedInspectorEntry and selectedInspectorEntry.LogId or nil
        updateInspectorDetail(selectedInspectorEntry)
    end

    local function refreshInspectorList(force)
        if not inspectorList then return end

        local previousId = selectedInspectorLogId
        local nextEntries = {}
        local nextMap = {}
        local signatureParts = {}
        local labelCounts = {}

        -- Newest records appear first; records remain here after their tracks stop.
        for index = #inspectorLog, 1, -1 do
            local entry = inspectorLog[index]
            local baseLabel = string.format(
                "%s | %s | %.2fs",
                tostring(entry.Name or "(unnamed)"),
                tostring(entry.Id or "unknown"),
                tonumber(entry.Length) or 0
            )
            labelCounts[baseLabel] = (labelCounts[baseLabel] or 0) + 1
            local label = baseLabel
            if labelCounts[baseLabel] > 1 then
                label = baseLabel .. " (#" .. tostring(entry.LogId) .. ")"
            end
            if deduplicateSameAnimation and (tonumber(entry.SeenCount) or 1) > 1 then
                label = label .. " x" .. tostring(entry.SeenCount)
            end
            entry.Label = label
            table.insert(nextEntries, entry)
            nextMap[label] = entry
            table.insert(signatureParts, tostring(entry.LogId) .. "|" .. label .. "|" .. tostring(entry.Status))
        end

        local signature = table.concat(signatureParts, "\n")
        inspectorByLabel = nextMap
        local selectedStillExists = false
        if previousId then
            for _, entry in ipairs(nextEntries) do
                if entry.LogId == previousId then
                    selectedInspectorEntry = entry
                    selectedStillExists = true
                    break
                end
            end
        end

        if not force and signature == table.concat(inspectorLastSignature, "\n") then
            updateInspectorDetail(selectedStillExists and selectedInspectorEntry or nil)
            return
        end
        inspectorLastSignature = signatureParts
        inspectorList:ClearValues()
        for _, entry in ipairs(nextEntries) do
            inspectorList:AddValue(entry.Label)
        end

        if selectedStillExists and selectedInspectorEntry then
            inspectorList:Select(selectedInspectorEntry.Label, true)
            updateInspectorDetail(selectedInspectorEntry)
        elseif nextEntries[1] then
            selectedInspectorEntry = nextEntries[1]
            selectedInspectorLogId = selectedInspectorEntry.LogId
            inspectorList:Select(selectedInspectorEntry.Label, true)
            updateInspectorDetail(selectedInspectorEntry)
        else
            selectedInspectorEntry = nil
            selectedInspectorLogId = nil
            inspectorList:Select("none", true)
            inspectorDetail:SetText("No logged animations");
        end
    end

    local function addTrackToLog(track, character, fromPlayEvent)
        if not track or not character then return end
        local info = getTrackInfo(track)
        if not info then return end

        if not fromPlayEvent then
            if inspectorObservedTracks[track] then
                local existing = inspectorTrackToEntry[track]
                if existing and existing.Track == track then
                    refreshEntryFromTrack(existing, track)
                end
                return
            end
            inspectorObservedTracks[track] = true
        else
            inspectorObservedTracks[track] = true
        end

        local identityKey = getIdentityKey(info)
        local entry
        if deduplicateSameAnimation then
            local characterIndex = dedupeIndex[character]
            if not characterIndex then
                characterIndex = {}
                dedupeIndex[character] = characterIndex
            end
            entry = characterIndex[identityKey]
        end

        if entry then
            entry.SeenCount = (tonumber(entry.SeenCount) or 1) + 1
            entry.LastSeenAt = os.clock()
            entry.Track = track
            entry.Character = character
            entry.Source = character == ctx.GetLocalCharacter() and "Local" or "Target"
            entry.IdentityKey = identityKey
            entry.Status = "Playing"
            refreshEntryFromTrack(entry, track)
        else
            nextInspectorLogId += 1
            entry = {
                LogId = nextInspectorLogId,
                Track = track,
                Character = character,
                Name = info.Name,
                Id = info.Id,
                Length = info.Length,
                Speed = info.Speed,
                Priority = info.Priority,
                TimePosition = info.TimePosition,
                Status = info.Status,
                Source = character == ctx.GetLocalCharacter() and "Local" or "Target",
                IdentityKey = identityKey,
                FirstSeenAt = os.clock(),
                LastSeenAt = os.clock(),
                SeenCount = 1,
            }
            table.insert(inspectorLog, entry)
            if deduplicateSameAnimation then
                local characterIndex = dedupeIndex[character]
                if not characterIndex then
                    characterIndex = {}
                    dedupeIndex[character] = characterIndex
                end
                characterIndex[identityKey] = entry
            end
        end

        inspectorTrackToEntry[track] = entry
        if not inspectorTrackStopConnections[track] then
            local connected, connection = pcall(function()
                return track.Stopped:Connect(function()
                    local stoppedEntry = inspectorTrackToEntry[track]
                    if stoppedEntry and stoppedEntry.Track == track then
                        refreshEntryFromTrack(stoppedEntry, track)
                        stoppedEntry.Status = "Stopped"
                        stoppedEntry.Track = nil
                        stoppedEntry.LastSeenAt = os.clock()
                    end
                    inspectorTrackToEntry[track] = nil
                    local stoppedConnection = inspectorTrackStopConnections[track]
                    if stoppedConnection then
                        pcall(function() stoppedConnection:Disconnect() end)
                        inspectorTrackStopConnections[track] = nil
                    end
                end)
            end)
            if connected and connection then
                inspectorTrackStopConnections[track] = connection
                table.insert(MainConnections, connection)
            end
        end
    end

    local function collapseDuplicateLogEntries()
        if not deduplicateSameAnimation then return end
        local compact = {}
        local newIndex = setmetatable({}, { __mode = "k" })
        for _, entry in ipairs(inspectorLog) do
            local character = entry.Character
            local identityKey = entry.IdentityKey or ("name:" .. tostring(entry.Name or ""):lower())
            local characterIndex = newIndex[character]
            if not characterIndex then
                characterIndex = {}
                newIndex[character] = characterIndex
            end
            local existing = characterIndex[identityKey]
            if existing then
                existing.SeenCount = (tonumber(existing.SeenCount) or 1) + (tonumber(entry.SeenCount) or 1)
                existing.LastSeenAt = math.max(existing.LastSeenAt or 0, entry.LastSeenAt or 0)
                if (entry.LastSeenAt or 0) >= (existing.LastSeenAt or 0) then
                    existing.Track = entry.Track
                    if entry.Track then
                        inspectorTrackToEntry[entry.Track] = existing
                    end
                    existing.Name = entry.Name
                    existing.Id = entry.Id
                    existing.Length = entry.Length
                    existing.Speed = entry.Speed
                    existing.Priority = entry.Priority
                    existing.TimePosition = entry.TimePosition
                    existing.Status = entry.Status
                    existing.Source = entry.Source
                end
            else
                characterIndex[identityKey] = entry
                table.insert(compact, entry)
            end
        end
        inspectorLog = compact
        dedupeIndex = newIndex
    end

    local function bindInspectorCharacter(character)
        if character ~= inspectorBoundCharacter then
            for animator, connection in pairs(inspectorAnimatorConnections) do
                pcall(function() connection:Disconnect() end)
                inspectorAnimatorConnections[animator] = nil
            end
            inspectorBoundCharacter = character
        end
        if not character or not character.Parent then return end

        for _, animator in ipairs(GetAnimatorInstances(character)) do
            if not inspectorAnimatorConnections[animator] then
                local ok, connection = pcall(function()
                    return animator.AnimationPlayed:Connect(function(track)
                        addTrackToLog(track, character, true)
                    end)
                end)
                if ok and connection then
                    inspectorAnimatorConnections[animator] = connection
                    table.insert(MainConnections, connection)
                end

                -- Seed the log with tracks that were already playing when monitoring began.
                local tracksOk, tracks = pcall(function()
                    return animator:GetPlayingAnimationTracks()
                end)
                if tracksOk and type(tracks) == "table" then
                    for _, track in ipairs(tracks) do
                        addTrackToLog(track, character, false)
                    end
                end
            end
        end
    end

    local function copyInspectorValue(field)
        local entry = selectedInspectorEntry
        if not entry then return end
        local value = tostring(entry[field] or "")
        if type(setclipboard) == "function" then
            local ok, err = pcall(setclipboard, value)
            if not ok then warn("[State Detection] Inspector clipboard failed: " .. tostring(err)) end
        else
            warn("[State Detection] Clipboard API unavailable.")
        end
    end

    local function clearInspectorLog()
        table.clear(inspectorLog)
        inspectorByLabel = {}
        selectedInspectorEntry = nil
        selectedInspectorLogId = nil
        dedupeIndex = setmetatable({}, { __mode = "k" })
        -- Keep inspectorObservedTracks so tracks already playing do not immediately repopulate the cleared log.
        inspectorTrackToEntry = setmetatable({}, { __mode = "k" })
        refreshInspectorList(true)
    end

    local function setDeduplication(enabled)
        deduplicateSameAnimation = enabled == true
        CONFIG.AnimationInspectorDeduplicate = deduplicateSameAnimation
        dedupeIndex = setmetatable({}, { __mode = "k" })
        if deduplicateSameAnimation then
            collapseDuplicateLogEntries()
        end
        refreshInspectorList(true)
    end

    animationInspectorSection:AddList({
        text = "Character",
        values = { "Locked Target", "Local Character" },
        selected = inspectorSource,
        callback = function(value)
            inspectorSource = value
            bindInspectorCharacter(getSelectedCharacter())
            refreshInspectorList(true)
        end
    })
    inspectorList = animationInspectorSection:AddList({
        text = "Animation Log",
        values = {},
        selected = "none",
        callback = function(label)
            selectInspectorEntry(label)
        end
    })
    inspectorDetail = animationInspectorSection:AddText({ text = "No logged animations" })
    AddToggle(animationInspectorSection, "Deduplicate Same Animation", "AnimationInspectorDeduplicate", function(value)
        setDeduplication(value)
    end)
    animationInspectorSection:AddText({ text = "Session log; stopped tracks remain until cleared" })

    local inspectorButtons = animationInspectorSection:AddButton({
        text = "Refresh",
        callback = function()
            bindInspectorCharacter(getSelectedCharacter())
            refreshInspectorList(true)
        end
    })
    inspectorButtons:AddButton({
        text = "Clear Log",
        callback = clearInspectorLog
    })

    local copyButtons = animationInspectorSection:AddButton({
        text = "Copy Name",
        callback = function() copyInspectorValue("Name") end
    })
    copyButtons:AddButton({
        text = "Copy ID",
        callback = function() copyInspectorValue("Id") end
    })

    RefreshAnimationInspector = function()
        bindInspectorCharacter(getSelectedCharacter())
        refreshInspectorList(true)
    end

    -- Keep event listeners active during the session; UI refresh is throttled separately.
    utility:Connection(runservice.Heartbeat, function()
        local selectedCharacter = getSelectedCharacter()
        if selectedCharacter and not selectedCharacter.Parent then
            selectedCharacter = nil
        end
        -- Bind immediately when the selected character changes so short attacks are not missed.
        if selectedCharacter ~= inspectorBoundCharacter then
            bindInspectorCharacter(selectedCharacter)
        end

        local now = os.clock()
        if now - lastInspectorRefreshAt < 0.35 then return end
        lastInspectorRefreshAt = now

        -- Periodically discover Animators added after the character was first bound.
        bindInspectorCharacter(selectedCharacter)

        -- Update selected-track telemetry while it is active; completed records stay untouched.
        for _, entry in ipairs(inspectorLog) do
            if entry.Track then
                refreshEntryFromTrack(entry, entry.Track)
            end
        end

        if animationTab.selected and library.open then
            refreshInspectorList(false)
        end
    end)
end

-- Build the per-profile name, duration, and priority controls before the inspector.
-- The builder was defined above but never invoked, leaving Profile Filters empty.
BuildAnimationFilterControls()
BuildAnimationInspector()
library.RefreshAnimationFilterUI = RefreshAnimationFilterControls

RefreshStateDetectionPanels = function()
    local enabled = CONFIG.StateDetectionEnabled == true
    local showFolder = enabled and (CONFIG.StateDetectionHybrid == true or CONFIG.StateDetectionMode == "Folder")
    local showAnimation = enabled and (CONFIG.StateDetectionHybrid == true or CONFIG.StateDetectionMode == "Animation")
    folderStateSection:SetEnabled(showFolder)
    animationStateSection:SetEnabled(showAnimation)
end

local function RefreshStateDetectionUI()
    stateModeList:Select(CONFIG.StateDetectionMode, true)
    folderEntryList:ClearValues()
    for _, entry in ipairs(CONFIG.FolderStateEntries or {}) do folderEntryList:AddValue(entry.Name) end
    RefreshFolderEntryList(selectedFolderEntryName)
    animationEntryList:ClearValues()
    for _, entry in ipairs(CONFIG.AnimationStateEntries or {}) do animationEntryList:AddValue(entry.Name) end
    RefreshAnimationEntryList(selectedAnimationEntryName)
    for _, animationEntry in ipairs(CONFIG.AnimationStateEntries or {}) do
        if not (tonumber(animationEntry.Duration) and tonumber(animationEntry.Duration) > 0) then
            library.ScanStateAnimationDuration(animationEntry, LocalPlayer.Character, function(duration)
                if duration
                    and selectedAnimationEntryName == animationEntry.Name
                    and animationDraftSource == animationEntry.SourceType
                    and TrimStateText(animationDraftValue) == TrimStateText(animationEntry.Value) then
                    RefreshAnimationEntryList(animationEntry.Name)
                end
            end)
        end
    end
    RefreshStateNameLists()
    if profileSelector then
        for _, profile in ipairs(stateProfileOptions) do
            if profile.Key == selectedStateProfileKey then
                profileSelector:Select(profile.Label, true)
                if animationProfileSelector then animationProfileSelector:Select(profile.Label, true) end
                break
            end
        end
    end
    if RefreshAnimationFilterControls then RefreshAnimationFilterControls() end
    if RefreshAnimationInspector then RefreshAnimationInspector() end
    RefreshStateDetectionPanels()
end

RefreshFolderEntryList(nil)
RefreshAnimationEntryList(nil)
RefreshStateNameLists()
RefreshStateDetectionPanels()

    return RefreshStateDetectionUI
    end)(miscTab)
end) }
if library.StateDetectionUIBuildResult[1] then
    library.RefreshStateDetectionUI = library.StateDetectionUIBuildResult[2]
else
    warn("[State Detection] UI initialization failed: " .. tostring(library.StateDetectionUIBuildResult[2]))
end
end
