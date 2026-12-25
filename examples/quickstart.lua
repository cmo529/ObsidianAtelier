--[[
    Obsidian Atelier v1.1.0 — Minimal Quickstart Hub
    Shows AutoFlag, shorthand constructors, live Obsidian.Values proxy,
    Toggle autofarm Loop/Interval, Window:OnUnload, and 1-line AddSettingsTab().
]]

local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()

local Window = Obsidian:CreateWindow("Quickstart Hub", {
    Subtitle = "v" .. Obsidian.Version,
    Id = "ObsidianAtelier_Quickstart",
    Folder = "ObsidianAtelier_Quickstart",
    AutoFlag = true, -- auto-derives Flag names from control titles (e.g. "Auto Farm" -> "AutoFarm")
})

local Main = Window:Tab("Main", "home")
local Farm = Main:Section("Automation", "farming", 1)

-- Lifecycle-safe autofarm loop: auto-stops on toggle OFF, Destroy, or re-execution!
local AutoFarm = Farm:Toggle({
    Title = "Auto Farm",
    Desc = "Runs safely inside SafeCall; return false to auto-stop.",
    Interval = function()
        return Obsidian.Values.LoopDelay or 0.25
    end,
    Loop = function()
        local radius = Obsidian.Values.ScanRadius
        -- Put your farm step logic here
        _ = radius
    end,
})

Farm:Slider("Scan Radius", 10, 150, 60)
Farm:Slider("Loop Delay", 0.05, 2, 0.25)
Farm:Dropdown("Target Filter", { "Boss", "Elite", "Chests" }, "Boss")

local Actions = Main:Section("Actions", "zap", 2)
Actions:Button("Notify Current State", function()
    local active = Obsidian.Values.AutoFarm and "ON" or "OFF"
    Window:Notify("Status", "Auto Farm is " .. active .. " (" .. tostring(Obsidian.Values.ScanRadius) .. " studs)", "Info", 3)
end, "Primary")

Actions:Button("Pause Farm", function()
    Obsidian.Values.AutoFarm = false -- writing to .Values updates the UI & stops the loop
end)

-- Watch a flag reactively from anywhere
Window:WatchFlag("TargetFilter", function(val)
    print("Filter changed to:", val)
end)

-- Register cleanup run on Destroy / Close / re-execution
Window:OnUnload(function()
    print("Quickstart Hub unloaded cleanly.")
end)

-- Adds full Config Profiles + Theme Preset + Accent Color + Window Controls tab in 1 line
Window:AddSettingsTab({ AutoLoad = true })
Window:SelectTab(1)

Window:Notify("Ready", "Quickstart Hub loaded.", "Success", 3)
