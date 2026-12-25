--[[
    Obsidian Atelier v1.0.0 — Full Showcase Script
    Demonstrates all 10 components, collapsible sections, Flags, ConfigManager,
    live Theme & Accent switching, Notifications, and responsive 4-tab layout.

    NOTE: cmo529/ObsidianAtelier is a private repository. For private use,
    either host dist/ObsidianAtelier.lua at your own URL, load it locally via
    loadfile/readfile, or fetch it with an authenticated request header.
]]

local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()

local Window = Obsidian:CreateWindow({
    Title = "Obsidian Atelier",
    Subtitle = "Showcase v" .. Obsidian.Version,
    Icon = "zap",
    Id = "ObsidianAtelier_Showcase",
    Folder = "ObsidianAtelier_Showcase",
    Size = UDim2.fromOffset(680, 460),
    MinSize = Vector2.new(300, 260),
    MaxSize = Vector2.new(980, 720),
    Theme = "Obsidian",
    ToggleKey = Enum.KeyCode.RightShift,
    Telemetry = true,
    Search = true,
    AutoShow = true,
    MinimizedText = "OA",
})

-- =========================================================================
-- TAB 1: FARMING
-- =========================================================================
local FarmingTab = Window:Tab({ Title = "Farming", Icon = "farming", Badge = "NEW" })

local LoopSection = FarmingTab:Section({
    Title = "Automation Loop",
    Icon = "wheat",
    Column = 1,
})

local AutoFarmToggle = LoopSection:Toggle({
    Title = "Auto Farm",
    Desc = "Automatically harvests and collects nearby resources.",
    Default = false,
    Flag = "AutoFarm",
    Callback = function(enabled)
        Obsidian:Notify({
            Title = "Auto Farm",
            Content = enabled and "Farming loop started." or "Farming loop paused.",
            Type = enabled and "Success" or "Info",
            Duration = 2.5,
        })
    end,
})

LoopSection:Slider({
    Title = "Collection Radius",
    Desc = "Maximum distance to scan for drops.",
    Min = 10,
    Max = 150,
    Default = 60,
    Step = 5,
    Precision = 0,
    Suffix = " studs",
    Flag = "CollectRadius",
    Callback = function(val)
        -- Hook your range logic here
        _ = val
    end,
})

LoopSection:Slider({
    Title = "Action Interval",
    Desc = "Delay between loop iterations.",
    Min = 0.05,
    Max = 2.0,
    Default = 0.25,
    Step = 0.05,
    Precision = 2,
    Suffix = "s",
    Flag = "ActionInterval",
})

LoopSection:Divider({ Text = "Filters" })

LoopSection:Dropdown({
    Title = "Resource Types",
    Desc = "Multi-select filter (returns an array of values).",
    Values = { "Wheat", "Ore", "Timber", "Herbs", "Chests", "Relics" },
    Default = { "Wheat", "Chests" },
    Multi = true,
    Searchable = true,
    Placeholder = "Select resources...",
    Flag = "ResourceTypes",
    Callback = function(selected)
        print("Active resource filters:", table.concat(selected, ", "))
    end,
})

local YieldSection = FarmingTab:Section({
    Title = "Session Status",
    Icon = "info",
    Column = 2,
})

YieldSection:Paragraph({
    Title = "Hardware Tip",
    Content = "Resize the window corner to preview Desktop (2-column), Compact (icon rail), and Mobile (bottom bar) layouts live.",
    Variant = "Info",
    Icon = "info",
})

local FarmStatusLabel = YieldSection:Label({
    Text = "Status: Waiting for Auto Farm",
})

AutoFarmToggle:OnChanged(function(state)
    FarmStatusLabel:SetText(state and "Status: Running loop..." or "Status: Waiting for Auto Farm")
end)

local BonusSection = FarmingTab:Section({
    Title = "Safety Controls",
    Icon = "shield",
    Collapsible = true,
    Collapsed = false,
    Column = 2,
})

local EmergencyLock = BonusSection:Toggle({
    Title = "Overdrive Mode",
    Desc = "Unlock using the toggle below to test :Lock() / :Unlock().",
    Default = false,
    Locked = true,
    LockReason = "Enable safety override first",
    Flag = "OverdriveMode",
})

BonusSection:Toggle({
    Title = "Allow Safety Override",
    Desc = "Unlocks the Overdrive Mode control above.",
    Default = false,
    Flag = "SafetyOverride",
    Callback = function(allowed)
        if allowed then
            EmergencyLock:Unlock()
        else
            EmergencyLock:Set(false, true)
            EmergencyLock:Lock("Enable safety override first")
        end
    end,
})

BonusSection:Button({
    Title = "Reset Farm Defaults",
    Desc = "Restores radius and interval to defaults.",
    Variant = "Secondary",
    Icon = "refresh",
    Callback = function()
        if Obsidian.Flags.CollectRadius then
            Obsidian.Flags.CollectRadius:Set(60)
        end
        if Obsidian.Flags.ActionInterval then
            Obsidian.Flags.ActionInterval:Set(0.25)
        end
        Obsidian:Notify({
            Title = "Defaults Restored",
            Content = "Farming sliders reset to factory values.",
            Type = "Info",
            Duration = 2.5,
        })
    end,
})

-- =========================================================================
-- TAB 2: COMBAT
-- =========================================================================
local CombatTab = Window:Tab({ Title = "Combat", Icon = "swords" })

local TargetingSection = CombatTab:Section({
    Title = "Targeting",
    Icon = "target",
    Column = 1,
})

TargetingSection:Toggle({
    Title = "Silent Aim",
    Desc = "Redirects projectiles toward the selected target.",
    Default = false,
    Flag = "SilentAim",
})

TargetingSection:Dropdown({
    Title = "Target Priority",
    Values = { "Closest", "Lowest HP", "Highest Threat", "Boss Only", "Line of Sight" },
    Default = "Closest",
    Searchable = false,
    AllowNone = false,
    Flag = "TargetPriority",
    Callback = function(mode)
        print("Priority mode:", mode)
    end,
})

TargetingSection:Input({
    Title = "Whitelist Player",
    Desc = "Ignore a specific username during targeting.",
    Placeholder = "Enter username...",
    Default = "",
    Finished = true,
    ClearOnFocus = false,
    Flag = "WhitelistPlayer",
    Callback = function(name)
        if name ~= "" then
            Obsidian:Notify({
                Title = "Whitelist Updated",
                Content = "Ignoring: " .. name,
                Type = "Success",
                Duration = 2.5,
            })
        end
    end,
})

TargetingSection:Input({
    Title = "Max Hitbox Scale",
    Desc = "Numeric-only input example.",
    Placeholder = "1.0",
    Default = 1.0,
    Numeric = true,
    Finished = true,
    Flag = "HitboxScale",
})

local BindSection = CombatTab:Section({
    Title = "Keybinds & Visuals",
    Icon = "key",
    Column = 2,
})

BindSection:Keybind({
    Title = "Aim Hold Key",
    Desc = "Activates while held down.",
    Default = Enum.KeyCode.Q,
    Mode = "Hold",
    Flag = "AimHoldKey",
    Callback = function(active)
        print("Aim Hold active:", active)
    end,
    ChangedCallback = function(newKey)
        Obsidian:Notify({
            Title = "Keybind Updated",
            Content = "Aim Hold bound to " .. newKey.Name,
            Type = "Info",
            Duration = 2,
        })
    end,
})

BindSection:Keybind({
    Title = "Toggle Trigger",
    Desc = "Flips state on press.",
    Default = Enum.KeyCode.E,
    Mode = "Toggle",
    Flag = "TriggerKey",
    Callback = function(state)
        print("Trigger state:", state)
    end,
})

BindSection:Keybind({
    Title = "Quick Burst",
    Desc = "Always fires immediately on press.",
    Default = Enum.KeyCode.F,
    Mode = "Always",
    Flag = "BurstKey",
    Callback = function()
        Obsidian:Notify({
            Title = "Quick Burst",
            Content = "Burst key pressed.",
            Type = "Warning",
            Duration = 1.5,
        })
    end,
})

BindSection:Divider({ Text = "ESP Overlay" })

BindSection:Colorpicker({
    Title = "Enemy Highlight Color",
    Desc = "Full SV pad, Hue bar, presets, and hex entry.",
    Default = Color3.fromRGB(244, 63, 94),
    Presets = {
        Obsidian.Theme.Hex("#F43F5E"),
        Obsidian.Theme.Hex("#38BDF8"),
        Obsidian.Theme.Hex("#34D399"),
        Obsidian.Theme.Hex("#F59E0B"),
        Obsidian.Theme.Hex("#A78BFA"),
    },
    Flag = "EnemyColor",
    Callback = function(color)
        print("Enemy color:", Obsidian.Theme.ToHex(color))
    end,
})

BindSection:Paragraph({
    Title = "Combat Notice",
    Content = "Keybinds automatically ignore input while typing inside TextBoxes or when gameProcessedEvent is true.",
    Variant = "Warning",
    Icon = "warning",
})

-- =========================================================================
-- TAB 3: TELEPORTS
-- =========================================================================
local TeleportTab = Window:Tab({ Title = "Teleports", Icon = "teleport" })

local Locations = {
    ["Spawn Hub"] = Vector3.new(0, 5, 0),
    ["Market Plaza"] = Vector3.new(120, 8, -45),
    ["Iron Mine"] = Vector3.new(-210, 12, 85),
    ["Ancient Ruins"] = Vector3.new(340, 24, 190),
    ["Harbor Dock"] = Vector3.new(-90, 4, -260),
    ["Sky Shrine"] = Vector3.new(0, 180, 0),
}

local LocationNames = {}
for name in pairs(Locations) do
    table.insert(LocationNames, name)
end
table.sort(LocationNames)

local WaypointSection = TeleportTab:Section({
    Title = "Waypoints",
    Icon = "map",
    Column = 1,
})

local SelectedWaypoint = WaypointSection:Dropdown({
    Title = "Destination",
    Desc = "Auto-enables search when 6+ items exist.",
    Values = LocationNames,
    Default = "Spawn Hub",
    Searchable = true,
    Flag = "SelectedWaypoint",
})

WaypointSection:Button({
    Title = "Teleport to Selected",
    Variant = "Primary",
    Icon = "pin",
    Callback = function()
        local targetName = SelectedWaypoint:Get()
        local coords = targetName and Locations[targetName]
        if not coords then
            Obsidian:Notify({
                Title = "No Destination",
                Content = "Select a waypoint first.",
                Type = "Warning",
            })
            return
        end
        Obsidian:Notify({
            Title = "Teleported",
            Content = string.format("%s (%.0f, %.0f, %.0f)", targetName, coords.X, coords.Y, coords.Z),
            Type = "Success",
            Duration = 3,
        })
    end,
})

local CustomTpSection = TeleportTab:Section({
    Title = "Coordinates",
    Icon = "sliders",
    Collapsible = true,
    Collapsed = true,
    Column = 2,
})

local CoordX = CustomTpSection:Input({ Title = "X", Placeholder = "0", Default = 0, Numeric = true, Finished = true })
local CoordY = CustomTpSection:Input({ Title = "Y", Placeholder = "10", Default = 10, Numeric = true, Finished = true })
local CoordZ = CustomTpSection:Input({ Title = "Z", Placeholder = "0", Default = 0, Numeric = true, Finished = true })

CustomTpSection:Button({
    Title = "Jump to Coordinates",
    Variant = "Secondary",
    Icon = "zap",
    Callback = function()
        local x = tonumber(CoordX:Get()) or 0
        local y = tonumber(CoordY:Get()) or 10
        local z = tonumber(CoordZ:Get()) or 0
        Obsidian:Notify({
            Title = "Coordinate Jump",
            Content = string.format("Target: %.1f, %.1f, %.1f", x, y, z),
            Type = "Info",
        })
    end,
})

local AlertDemoSection = TeleportTab:Section({
    Title = "Notification Showcase",
    Icon = "bell",
    Column = 2,
})

AlertDemoSection:Button({
    Title = "Trigger Success Toast",
    Variant = "Secondary",
    Icon = "success",
    Callback = function()
        Window:Notify({ Title = "Success", Content = "Checkpoint saved cleanly.", Type = "Success" })
    end,
})

AlertDemoSection:Button({
    Title = "Trigger Danger Toast",
    Variant = "Danger",
    Icon = "danger",
    Callback = function()
        Window:Notify({ Title = "Danger", Content = "Unstable zone detected ahead.", Type = "Danger" })
    end,
})

-- =========================================================================
-- TAB 4: CONFIG & THEME
-- =========================================================================
local ConfigTab = Window:Tab({ Title = "Config", Icon = "settings" })

local ProfileSection = ConfigTab:Section({
    Title = "Profile Manager",
    Icon = "save",
    Column = 1,
})

local ProfileInput = ProfileSection:Input({
    Title = "Profile Name",
    Desc = "Name used when saving a new config.",
    Placeholder = "default",
    Default = "default",
    Finished = true,
})

local ProfileList = Window.Config:List()
local ProfilePicker = ProfileSection:Dropdown({
    Title = "Saved Profiles",
    Values = #ProfileList > 0 and ProfileList or { "default" },
    Default = ProfileList[1] or "default",
    Searchable = true,
    Placeholder = "Choose profile...",
})

local function RefreshProfiles(selectName)
    local names = Window.Config:List()
    if #names == 0 then
        names = { "default" }
    end
    ProfilePicker:Refresh(names)
    if selectName then
        ProfilePicker:Set(selectName, true)
    end
end

ProfileSection:Button({
    Title = "Save Profile",
    Variant = "Primary",
    Icon = "save",
    Callback = function()
        local name = ProfileInput:Get()
        if name == nil or name == "" then
            name = ProfilePicker:Get() or "default"
        end
        local ok, err = Window.Config:Save(name)
        RefreshProfiles(ok and name or nil)
        Obsidian:Notify({
            Title = ok and "Profile Saved" or "Save Failed",
            Content = ok and ("Saved '" .. name .. ".json'.") or tostring(err),
            Type = ok and "Success" or "Danger",
        })
    end,
})

ProfileSection:Button({
    Title = "Load Selected",
    Variant = "Secondary",
    Icon = "folder",
    Callback = function()
        local name = ProfilePicker:Get()
        if not name or name == "" then return end
        local ok, err = Window.Config:Load(name)
        Obsidian:Notify({
            Title = ok and "Profile Loaded" or "Load Failed",
            Content = ok and ("Loaded '" .. name .. "'.") or tostring(err),
            Type = ok and "Info" or "Danger",
        })
    end,
})

ProfileSection:Button({
    Title = "Refresh Profiles",
    Variant = "Secondary",
    Icon = "refresh",
    Callback = function()
        RefreshProfiles()
        Obsidian:Notify({
            Title = "Refreshed",
            Content = "Found " .. tostring(#Window.Config:List()) .. " saved profile(s).",
            Type = "Info",
            Duration = 2,
        })
    end,
})

ProfileSection:Button({
    Title = "Delete Selected",
    Variant = "Danger",
    Icon = "trash",
    Callback = function()
        local name = ProfilePicker:Get()
        if not name or name == "" then return end
        local ok, err = Window.Config:Delete(name)
        RefreshProfiles()
        Obsidian:Notify({
            Title = ok and "Profile Deleted" or "Delete Failed",
            Content = ok and ("Removed '" .. name .. "'.") or tostring(err),
            Type = ok and "Warning" or "Danger",
        })
    end,
})

ProfileSection:Divider({ Text = "Automation" })

local AutoLoadLabel = ProfileSection:Label({
    Text = "Auto-Load: " .. (Window.Config:GetAutoLoad() or "None"),
})

ProfileSection:Button({
    Title = "Set Selected as Auto-Load",
    Variant = "Secondary",
    Icon = "star",
    Callback = function()
        local name = ProfilePicker:Get()
        Window.Config:SetAutoLoad(name)
        AutoLoadLabel:SetText("Auto-Load: " .. (Window.Config:GetAutoLoad() or "None"))
        Obsidian:Notify({
            Title = "Auto-Load Set",
            Content = "Startup profile: " .. tostring(name),
            Type = "Success",
            Duration = 2.5,
        })
    end,
})

ProfileSection:Button({
    Title = "Clear Auto-Load",
    Variant = "Secondary",
    Icon = "x",
    Callback = function()
        Window.Config:SetAutoLoad(nil)
        AutoLoadLabel:SetText("Auto-Load: None")
    end,
})

local AutoSaveDisconnect = nil
ProfileSection:Toggle({
    Title = "Auto-Save Active Profile",
    Desc = "Debounces saves (1.5s) whenever any flag changes.",
    Default = false,
    Callback = function(enabled)
        if AutoSaveDisconnect then
            AutoSaveDisconnect()
            AutoSaveDisconnect = nil
        end
        if enabled then
            local name = ProfilePicker:Get() or "default"
            AutoSaveDisconnect = Window.Config:AttachAutoSave(name, 1.5)
            Obsidian:Notify({
                Title = "Auto-Save Enabled",
                Content = "Watching flags for '" .. name .. "'.",
                Type = "Info",
                Duration = 2,
            })
        end
    end,
})

-- Right column: Live Theme & Accent switcher
local ThemeSection = ConfigTab:Section({
    Title = "Appearance",
    Icon = "palette",
    Column = 2,
})

ThemeSection:Dropdown({
    Title = "Theme Preset",
    Desc = "Switches all bound tokens live with zero rebuild.",
    Values = Obsidian.Theme.GetPresets(),
    Default = "Obsidian",
    AllowNone = false,
    Callback = function(preset)
        Obsidian:SetTheme(preset)
        Obsidian:Notify({
            Title = "Theme Applied",
            Content = "Switched to " .. preset .. ".",
            Type = "Info",
            Duration = 2,
        })
    end,
})

ThemeSection:Colorpicker({
    Title = "Accent Color",
    Desc = "Override the Signal Cyan accent token live.",
    Default = Obsidian.Theme.Get("Accent"),
    Presets = {
        Obsidian.Theme.Hex("#38BDF8"),
        Obsidian.Theme.Hex("#34D399"),
        Obsidian.Theme.Hex("#F59E0B"),
        Obsidian.Theme.Hex("#F43F5E"),
        Obsidian.Theme.Hex("#A78BFA"),
    },
    Callback = function(color)
        Obsidian:SetAccent(color)
    end,
})

ThemeSection:Divider({ Text = "Window Controls" })

ThemeSection:Button({
    Title = "Minimize Window",
    Variant = "Secondary",
    Icon = "minimize",
    Callback = function()
        Window:Minimize(true)
    end,
})

ThemeSection:Button({
    Title = "Destroy UI",
    Variant = "Danger",
    Icon = "close",
    Callback = function()
        Obsidian:DestroyAll()
    end,
})

ThemeSection:Paragraph({
    Title = "Toggle Shortcut",
    Content = "Press RightShift at any time to hide or show Obsidian Atelier. Drag the header or minimized pill to reposition.",
    Variant = "Success",
    Icon = "check",
})

-- Load auto-load profile if configured
Window.Config:LoadAuto()

-- Select the first tab and greet the user
Window:SelectTab(1)
Obsidian:Notify({
    Title = "Obsidian Atelier Ready",
    Content = "Showcase loaded (v" .. Obsidian.Version .. "). Press RightShift to toggle.",
    Type = "Success",
    Duration = 4,
})
