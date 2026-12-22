-- CombatFramework / CombatUI / Tabs / Configs.lua
-- Builds the Informant configuration manager.

return function(ctx)
    local CONFIG = ctx.CONFIG
    local library = ctx.Library
    local ApplyWalkspeed = ctx.ApplyWalkspeed
    local http = ctx.HttpService
    local utility = ctx.Utility
    local inputservice = ctx.UserInputService

    local SetByConfig = ctx.SetByConfig

-- MISC: CONFIG MANAGER
-- Keep the config UI in its own function to release main-chunk registers.
library.BuildConfigManager = function()
    -- Keep these helpers in the config builder's scope as well as the state editor's.
    local function TrimStateText(value)
        return tostring(value or ""):match("^%s*(.-)%s*$") or ""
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

local configSection = library.settingsTab:AddSection("Configs", 2, 1)
local configFolderPath = tostring(library.cheatname or "octohook") .. "/" .. tostring(library.gamename or "universal") .. "/configs"
local configExtension = ".txt"
library.fileext = configExtension

local configFolderReady = false
local function EnsureConfigFolder()
    local madeFolder = false
    if type(makefolder) == "function" then
        local ok, err = pcall(makefolder, configFolderPath)
        madeFolder = ok
        if not ok and type(isfolder) ~= "function" then
            warn("[Configs] makefolder failed for " .. configFolderPath .. ": " .. tostring(err))
        end
    end

    if type(isfolder) == "function" then
        local ok, exists = pcall(isfolder, configFolderPath)
        if ok and exists == true then
            configFolderReady = true
            return true
        end
    end

    if madeFolder and type(isfolder) ~= "function" then
        configFolderReady = true
        return true
    end

    -- Real's writefile creates missing parent folders; use a temporary probe when makefolder is unavailable.
    if type(writefile) == "function" then
        local probePath = configFolderPath .. "/.__folder_probe.tmp"
        local ok = pcall(writefile, probePath, "")
        if ok then
            if type(delfile) == "function" then
                pcall(delfile, probePath)
            end
            configFolderReady = true
            return true
        end
    end

    configFolderReady = false
    return false
end

local configFiles = {}
local selectedConfigName = nil
local configScrollStart = 1
local configVisibleRows = 5
local configRowHeight = 18
local configListOption
local configListRows = {}
local configScrollThumb
local configScrollTrack
local configEmptyText
local configActions
local configNameInput = ""

local function GetConfigPath(name)
    return configFolderPath .. "/" .. name .. configExtension
end

local function SetSelectedConfig(name)
    selectedConfigName = name
    if configActions then
        configActions.enabled = selectedConfigName ~= nil
        configSection:UpdateOptions()
    end
end

local function RefreshConfigRows()
    local count = #configFiles
    if configEmptyText then
        configEmptyText.Visible = count == 0
    end
    local maxStart = math.max(1, count - configVisibleRows + 1)
    configScrollStart = math.clamp(configScrollStart, 1, maxStart)

    for slot, row in ipairs(configListRows) do
        local name = configFiles[configScrollStart + slot - 1]
        row.background.Visible = name ~= nil
        row.text.Visible = name ~= nil
        if name then
            row.text.Text = name .. configExtension
            local isSelected = name == selectedConfigName
            row.background.ThemeColor = isSelected and "Accent" or "Option Background"
            row.text.ThemeColor = isSelected and "Primary Text" or "Option Text 2"
        end
    end

    if configScrollTrack and configScrollThumb then
        configScrollTrack.Visible = count > configVisibleRows
        configScrollThumb.Visible = count > configVisibleRows
        if count > configVisibleRows then
            local trackHeight = configScrollTrack.Object.Size.Y
            local thumbHeight = math.max(12, trackHeight * configVisibleRows / count)
            local scrollRatio = (configScrollStart - 1) / math.max(1, count - configVisibleRows)
            configScrollThumb.Size = UDim2.new(1, 0, 0, thumbHeight)
            configScrollThumb.Position = UDim2.new(0, 0, 0, scrollRatio * (trackHeight - thumbHeight))
        end
    end
end

local function RefreshConfigFiles()
    local found = {}
    EnsureConfigFolder()
    if type(listfiles) == "function" then
        local ok, paths = pcall(listfiles, configFolderPath)
        if ok and type(paths) == "table" then
            for _, path in ipairs(paths) do
                local leaf = tostring(path):gsub("\\", "/"):match("([^/]+)$")
                if leaf and leaf:lower():sub(-#configExtension) == configExtension then
                    local name = leaf:sub(1, #leaf - #configExtension)
                    if name ~= "" then
                        table.insert(found, name)
                    end
                end
            end
        end
    end

    table.sort(found, function(a, b)
        return a:lower() < b:lower()
    end)
    configFiles = found

    if selectedConfigName and not table.find(configFiles, selectedConfigName) then
        SetSelectedConfig(nil)
    end

    RefreshConfigRows()
end

local function CopyConfigFolderPath()
    if not EnsureConfigFolder() then
        warn("[Configs] Could not create the config folder in the Real workspace: " .. configFolderPath)
        return
    end

    -- Use the documented clipboard API to expose the workspace-relative path.
    -- This avoids probing undocumented executor-specific shell integrations.
    local copied, copyError = pcall(setclipboard, configFolderPath)
    if copied then
        warn("[Configs] Config folder path copied to clipboard: " .. configFolderPath)
    else
        warn("[Configs] Config folder is in the Real workspace at: " .. configFolderPath
            .. " | Clipboard copy failed: " .. tostring(copyError))
    end

    RefreshConfigFiles()
end

local function NormalizeConfigName(value)
    local name = tostring(value or ""):match("^%s*(.-)%s*$") or ""
    if name:lower():sub(-#configExtension) == configExtension then
        name = name:sub(1, #name - #configExtension)
    end
    if name == "" or name:find("[^%w _%-]") then
        return nil
    end
    return name
end

local function CloneSerializableTable(source)
    local result = {}
    for key, value in pairs(source or {}) do
        if type(value) == "table" then
            result[key] = CloneSerializableTable(value)
        elseif type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
            result[key] = value
        end
    end
    return result
end

local function BuildConfigData()
    local data = {
        __StateDetection = {
            Enabled = CONFIG.StateDetectionEnabled,
            Mode = CONFIG.StateDetectionMode,
            Hybrid = CONFIG.StateDetectionHybrid,
            AnimatorPath = CONFIG.StateDetectionAnimatorPath,
            HumanoidFallbackEnabled = CONFIG.HumanoidRagdollFallbackEnabled,
            HumanoidRagdollStates = {
                Ragdoll = CONFIG.HumanoidRagdollStateRagdoll,
                FallingDown = CONFIG.HumanoidRagdollStateFallingDown,
                Physics = CONFIG.HumanoidRagdollStatePhysics,
                PlatformStanding = CONFIG.HumanoidRagdollStatePlatformStanding,
            },
            FolderEntries = CloneSerializableTable(CONFIG.FolderStateEntries),
            AnimationEntries = CloneSerializableTable(CONFIG.AnimationStateEntries),
            Profiles = CloneSerializableTable(CONFIG.StateDetectionProfiles),
            AnimationFilters = CloneSerializableTable(CONFIG.StateDetectionAnimationFilters),
            InspectorDeduplicate = CONFIG.AnimationInspectorDeduplicate,
            DashSameKeyStates = CloneSerializableTable(CONFIG.DashSameKeyStates),
            DashSameKeyStateWindow = CONFIG.DashSameKeyStateWindow,
        }
    }
    for flag, option in pairs(library.options) do
        if type(flag) == "string" and type(option) == "table" then
            if option.class == "toggle" then
                data[flag] = option.state and 1 or 0
            elseif option.class == "slider" then
                data[flag] = option.value
            elseif option.class == "bind" then
                data[flag] = typeof(option.bind) == "EnumItem" and option.bind.Name or tostring(option.bind)
            elseif option.class == "color" then
                data[flag] = { option.color.R, option.color.G, option.color.B, option.trans }
            elseif option.class == "list" then
                data[flag] = option.selected
            elseif option.class == "box" then
                data[flag] = option.input
            end
        end
    end
    return data
end

local function SaveConfigFile(name)
    local ok, err = pcall(function()
        if type(writefile) ~= "function" then
            error("writefile is not available in this executor")
        end
        EnsureConfigFolder()
        local path = GetConfigPath(name)
        writefile(path, http:JSONEncode(BuildConfigData()))
        if type(isfile) == "function" then
            local checkOk, exists = pcall(isfile, path)
            if checkOk and not exists then
                error("The config file was not found after writefile completed")
            end
        end
    end)
    if not ok then
        warn("[Configs] Save failed: " .. tostring(err))
        return false
    end
    return true
end

local function LoadConfigFile(name)
    local ok, err = pcall(function()
        local decoded = http:JSONDecode(readfile(GetConfigPath(name)))
        if type(decoded) ~= "table" then
            error("Invalid config data")
        end

        SetByConfig(true)
        CONFIG.StateDetectionAnimationFilters = {}

        local savedStates = decoded.__StateDetection
        if type(savedStates) == "table" then
            if savedStates.Enabled ~= nil then CONFIG.StateDetectionEnabled = savedStates.Enabled == true end
            if savedStates.Mode == "Folder" or savedStates.Mode == "Animation" then
                CONFIG.StateDetectionMode = savedStates.Mode
            end
            if savedStates.Hybrid ~= nil then CONFIG.StateDetectionHybrid = savedStates.Hybrid == true end
            if type(savedStates.AnimatorPath) == "string" then CONFIG.StateDetectionAnimatorPath = savedStates.AnimatorPath end
            if savedStates.HumanoidFallbackEnabled ~= nil then
                CONFIG.HumanoidRagdollFallbackEnabled = savedStates.HumanoidFallbackEnabled == true
            end
            if type(savedStates.HumanoidRagdollStates) == "table" then
                local savedHumanoidStates = savedStates.HumanoidRagdollStates
                if savedHumanoidStates.Ragdoll ~= nil then CONFIG.HumanoidRagdollStateRagdoll = savedHumanoidStates.Ragdoll == true end
                if savedHumanoidStates.FallingDown ~= nil then CONFIG.HumanoidRagdollStateFallingDown = savedHumanoidStates.FallingDown == true end
                if savedHumanoidStates.Physics ~= nil then CONFIG.HumanoidRagdollStatePhysics = savedHumanoidStates.Physics == true end
                if savedHumanoidStates.PlatformStanding ~= nil then CONFIG.HumanoidRagdollStatePlatformStanding = savedHumanoidStates.PlatformStanding == true end
            end

            if type(savedStates.FolderEntries) == "table" then
                local entries = {}
                for _, entry in ipairs(savedStates.FolderEntries) do
                    if type(entry) == "table" then
                        local name = TrimStateText(entry.Name)
                        local folderName = TrimStateText(entry.FolderName)
                        if name ~= "" and folderName ~= "" then
                            table.insert(entries, {
                                Name = name,
                                FolderName = folderName,
                                ActionDelay = math.clamp(tonumber(entry.ActionDelay) or 0, 0, 5),
                            })
                        end
                    end
                end
                CONFIG.FolderStateEntries = entries
            end

            if type(savedStates.AnimationEntries) == "table" then
                local entries = {}
                for _, entry in ipairs(savedStates.AnimationEntries) do
                    if type(entry) == "table" then
                        local name = TrimStateText(entry.Name)
                        local source = entry.SourceType == "Path" and "Path" or "Asset ID"
                        local value = TrimStateText(entry.Value)
                        if name ~= "" and value ~= "" then
                            local duration = tonumber(entry.Duration)
                            if not duration or duration <= 0 then duration = nil end
                            table.insert(entries, {
                                Name = name,
                                SourceType = source,
                                Value = value,
                                ActionDelay = math.max(tonumber(entry.ActionDelay) or 0, 0),
                                Duration = duration,
                            })
                        end
                    end
                end
                CONFIG.AnimationStateEntries = entries
            end

            if type(savedStates.Profiles) == "table" then
                for profileKey in pairs(CONFIG.StateDetectionProfiles) do
                    if type(savedStates.Profiles[profileKey]) == "table" then
                        CONFIG.StateDetectionProfiles[profileKey] = CopyStringArray(savedStates.Profiles[profileKey])
                    end
                end
            end

            CONFIG.StateDetectionAnimationFilters = {}
            if type(savedStates.AnimationFilters) == "table" then
                CONFIG.StateDetectionAnimationFilters = CloneSerializableTable(savedStates.AnimationFilters)
            end
            if savedStates.InspectorDeduplicate ~= nil then
                CONFIG.AnimationInspectorDeduplicate = savedStates.InspectorDeduplicate == true
            end
            for profileKey in pairs(CONFIG.StateDetectionProfiles) do
                library.GetAnimationFilterConfig(profileKey)
            end

            if type(savedStates.DashSameKeyStates) == "table" then
                CONFIG.DashSameKeyStates = CopyStringArray(savedStates.DashSameKeyStates)
            end
            local savedDashSameKeyWindow = tonumber(savedStates.DashSameKeyStateWindow)
            if savedDashSameKeyWindow then
                CONFIG.DashSameKeyStateWindow = math.clamp(savedDashSameKeyWindow, 0, 0.5)
            end
        end

        for flag, value in pairs(decoded) do
            local option = library.options[flag]
            if option then
                if option.class == "toggle" then
                    option:SetState(value == true or value == 1)
                elseif option.class == "slider" then
                    option:SetValue(tonumber(value) or option.min)
                elseif option.class == "bind" then
                    local bindValue = tostring(value or "none")
                    local key = utility:HasProperty(Enum.KeyCode, bindValue) and Enum.KeyCode[bindValue]
                        or (utility:HasProperty(Enum.UserInputType, bindValue) and Enum.UserInputType[bindValue])
                        or "none"
                    option:SetBind(key)
                elseif option.class == "color" and type(value) == "table" then
                    option:SetColor(Color3.new(tonumber(value[1]) or 1, tonumber(value[2]) or 1, tonumber(value[3]) or 1))
                    option:SetTrans(tonumber(value[4]) or 0)
                elseif option.class == "list" then
                    if value ~= nil then option:Select(value) end
                elseif option.class == "box" then
                    option:SetInput(tostring(value or ""))
                end
            end
        end
        SetByConfig(false)
        if library.RefreshStateDetectionUI then
            library.RefreshStateDetectionUI()
        end
        if library.RefreshAnimationFilterUI then
            library.RefreshAnimationFilterUI()
        end
        if library.RefreshAnimationInspector then
            library.RefreshAnimationInspector()
        end
    end)
    SetByConfig(false)

    if not ok then
        warn("[Configs] Load failed: " .. tostring(err))
        return false
    end

    ApplyWalkspeed()
    if library.ApplyLegacyFromConfig then
        task.spawn(function()
            local legacyOk, legacyError = pcall(library.ApplyLegacyFromConfig)
            if not legacyOk then
                warn("[Legacy] Config apply failed: " .. tostring(legacyError))
            end
        end)
    end
    return true
end

configSection:AddBox({
    text = "New Config Name",
    input = "",
    callback = function(value)
        configNameInput = value
    end
})

configSection:AddButton({
    text = "Copy Folder Path",
    callback = CopyConfigFolderPath
}):AddButton({
    text = "Refresh",
    callback = RefreshConfigFiles
})

configSection:AddText({ text = "Real workspace: " .. configFolderPath })

configSection:AddButton({
    text = "Create",
    callback = function()
        local name = NormalizeConfigName(configNameInput)
        if not name then
            warn("[Configs] Enter a valid config name.")
            return
        end
        if type(writefile) ~= "function" then
            warn("[Configs] File writing is unavailable in this executor.")
            return
        end
        if not EnsureConfigFolder() then
            warn("[Configs] Could not create the config directory in the Real workspace: " .. configFolderPath)
            return
        end

        local path = GetConfigPath(name)
        local exists = table.find(configFiles, name) ~= nil
        if not exists and type(isfile) == "function" then
            local ok, result = pcall(isfile, path)
            exists = ok and result == true
        end
        if exists then
            SetSelectedConfig(name)
            RefreshConfigRows()
            return
        end

        if SaveConfigFile(name) then
            RefreshConfigFiles()
            SetSelectedConfig(name)
            RefreshConfigRows()
        end
    end
})

configSection:AddSeparator({ text = "Saved Configs" })
configListOption = configSection:AddText({ text = "" })
configListOption.objects.holder.Size = UDim2.new(1, 0, 0, 112)
configListOption.objects.holder.Transparency = 1
configListOption.objects.holder.ZIndex = library.zindexOrder.window + 24

local configListBackground = utility:Draw("Square", {
    Size = UDim2.new(1, -4, 1, -2),
    Position = UDim2.new(0, 2, 0, 1),
    Color = Color3.fromRGB(8, 8, 8),
    Transparency = 0,
    ZIndex = library.zindexOrder.window + 26,
    Parent = configListOption.objects.holder
})
local configListBorder = utility:Draw("Square", {
    Size = UDim2.new(1, 2, 1, 2),
    Position = UDim2.new(0, -1, 0, -1),
    ThemeColor = "Option Border 1",
    ZIndex = library.zindexOrder.window + 25,
    Parent = configListBackground
})
configEmptyText = utility:Draw("Text", {
    Position = UDim2.new(0, 7, 0, 42),
    ThemeColor = "Option Text 3",
    Text = "No saved configs",
    Size = 13,
    Font = 2,
    Outline = true,
    ZIndex = library.zindexOrder.window + 27,
    Parent = configListBackground
})
local configRowsArea = utility:Draw("Square", {
    Size = UDim2.new(1, -12, 1, -8),
    Position = UDim2.new(0, 3, 0, 4),
    Transparency = 1,
    ZIndex = library.zindexOrder.window + 27,
    Parent = configListBackground
})

configScrollTrack = utility:Draw("Square", {
    Size = UDim2.new(0, 3, 1, -8),
    Position = UDim2.new(1, -8, 0, 4),
    ThemeColor = "Border 1",
    ZIndex = library.zindexOrder.window + 27,
    Parent = configListBackground
})
configScrollThumb = utility:Draw("Square", {
    Size = UDim2.new(1, 0, 0, 20),
    ThemeColor = "Accent",
    ZIndex = library.zindexOrder.window + 28,
    Parent = configScrollTrack
})

for slot = 1, configVisibleRows do
    local row = {}
    row.background = utility:Draw("Square", {
        Size = UDim2.new(1, 0, 0, configRowHeight - 1),
        Position = UDim2.new(0, 0, 0, (slot - 1) * configRowHeight),
        ThemeColor = "Option Background",
        ZIndex = library.zindexOrder.window + 28,
        Parent = configRowsArea
    })
    row.text = utility:Draw("Text", {
        Position = UDim2.new(0, 4, 0, 1),
        ThemeColor = "Option Text 2",
        Text = "",
        Size = 13,
        Font = 2,
        Outline = true,
        ZIndex = library.zindexOrder.window + 29,
        Parent = row.background
    })
    utility:Connection(row.background.MouseButton1Down, function()
        local name = configFiles[configScrollStart + slot - 1]
        if name then
            SetSelectedConfig(name)
            RefreshConfigRows()
        end
    end)
    table.insert(configListRows, row)
end

utility:Connection(inputservice.InputChanged, function(input)
    if input.UserInputType == Enum.UserInputType.MouseWheel
        and library.open
        and utility:MouseOver(configListBackground.Object)
        and #configFiles > configVisibleRows then
        configScrollStart = math.clamp(
            configScrollStart - math.sign(input.Position.Z),
            1,
            math.max(1, #configFiles - configVisibleRows + 1)
        )
        RefreshConfigRows()
    end
end)

configActions = configSection:AddButton({
    text = "Save",
    callback = function()
        if selectedConfigName and SaveConfigFile(selectedConfigName) then
            RefreshConfigFiles()
            RefreshConfigRows()
        end
    end
})
configActions:AddButton({
    text = "Load",
    callback = function()
        if selectedConfigName then
            LoadConfigFile(selectedConfigName)
        end
    end
})
configActions.enabled = false
configSection:UpdateOptions()
if not EnsureConfigFolder() then
    warn("[Configs] Config storage unavailable. Real stores these files inside its workspace: " .. configFolderPath)
end
RefreshConfigFiles()

end
-- Isolate config-panel setup; report failures without aborting Settings UI creation.
library.ConfigManagerBuildResult = { pcall(library.BuildConfigManager) }
if not library.ConfigManagerBuildResult[1] then
    warn("[Configs] UI initialization failed: " .. tostring(library.ConfigManagerBuildResult[2]))
end

end
