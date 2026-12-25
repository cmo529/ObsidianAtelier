# Getting Started

This guide covers loading Obsidian Atelier in both Roblox executors and Roblox Studio, building your first complete hub script, compiling from source, and resolving common setup issues.

---

## Loading the Library

### Executor Usage

Obsidian Atelier ships as a single compiled Luau bundle at `dist/ObsidianAtelier.lua`.

> [!IMPORTANT]
> `cmo529/ObsidianAtelier` is a **private** repository. Calling `game:HttpGet` on the raw GitHub URL without authentication will return a `404` or `401`. Use one of the three patterns below depending on your setup:

**Option A — Hosted private/public mirror URL:**
```lua
local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()
```

**Option B — Local bundle in your executor's workspace folder:**
```lua
-- Place dist/ObsidianAtelier.lua inside your executor workspace
local Obsidian = loadstring(readfile("ObsidianAtelier.lua"))()
-- or, if supported:
local Obsidian = loadfile("ObsidianAtelier.lua")()
```

**Option C — Authenticated fetch (private GitHub repo):**
Use your executor's `request` / `http_request` function with an `Authorization: token <YOUR_TOKEN>` header targeting the raw URL, then pass `response.Body` to `loadstring(...)()`. Never commit personal access tokens into shared scripts.

---

### Roblox Studio Usage

Obsidian Atelier automatically detects missing executor globals and falls back cleanly:
- **GUI Parent:** falls back from `gethui()` → `CoreGui` → `LocalPlayer:WaitForChild("PlayerGui")`.
- **Filesystem (`ConfigManager`):** when `isfolder`/`makefolder`/`writefile`/`readfile`/`isfile`/`listfiles`/`delfile` are unavailable, configs are stored in an **in-memory fallback table** for the current playtest session without throwing errors.
- **Global Registry:** falls back from `getgenv()` → `shared` → `_G`.

To use in Studio:
1. Create a `ModuleScript` (e.g., `ReplicatedStorage.ObsidianAtelier`).
2. Paste the contents of `dist/ObsidianAtelier.lua` into it.
3. Require it from a `LocalScript`:

```lua
local Obsidian = require(game:GetService("ReplicatedStorage"):WaitForChild("ObsidianAtelier"))
```

---

## Re-Execution Safety (`Id`)

Always assign a unique `Id` to your window:

```lua
local Window = Obsidian:CreateWindow({
    Title = "My Hub",
    Id = "MyHub_v1",
    Folder = "MyHub",
})
```

When the script is re-executed, Obsidian Atelier looks up `Id` in the global registry (`getgenv()` / `shared` / `_G`) and automatically calls `:Destroy()` on the previous window instance before creating the new one—preventing duplicate GUIs, leaked connections, and stacked keybind listeners.

To tear down every window created in the current session programmatically:

```lua
Obsidian:DestroyAll()
```

---

## Your First Complete Hub Script

```lua
local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()

local Window = Obsidian:CreateWindow({
    Title = "Atelier Starter",
    Subtitle = "v1.0.0",
    Icon = "home",
    Id = "AtelierStarter_Main",
    Folder = "AtelierStarter",
    Size = UDim2.fromOffset(680, 460),
    Theme = "Obsidian",
    ToggleKey = Enum.KeyCode.RightShift,
    Telemetry = true,
    Search = true,
    AutoShow = true,
    MinimizedText = "AS",
})

-- Tab 1: Main controls
local MainTab = Window:Tab({ Title = "Main", Icon = "zap" })

local Actions = MainTab:Section({ Title = "Core", Icon = "sliders", Column = 1 })

local AutoFarm = Actions:Toggle({
    Title = "Auto Farm",
    Desc = "Runs the main collection loop.",
    Default = false,
    Flag = "AutoFarm",
    Callback = function(enabled)
        Obsidian:Notify({
            Title = "Auto Farm",
            Content = enabled and "Enabled." or "Disabled.",
            Type = enabled and "Success" or "Info",
            Duration = 2.5,
        })
    end,
})

Actions:Slider({
    Title = "Action Delay",
    Min = 0.05,
    Max = 2.0,
    Default = 0.25,
    Step = 0.05,
    Precision = 2,
    Suffix = "s",
    Flag = "ActionDelay",
})

Actions:Dropdown({
    Title = "Target Priority",
    Values = { "Nearest", "Lowest HP", "Highest Value", "Boss Only" },
    Default = "Nearest",
    Flag = "TargetPriority",
})

-- Tab 2: Settings & Persistence
local SettingsTab = Window:Tab({ Title = "Settings", Icon = "settings" })
local ConfigSec = SettingsTab:Section({ Title = "Profiles", Icon = "save", Column = 1 })

local ProfileName = ConfigSec:Input({
    Title = "Profile Name",
    Placeholder = "default",
    Default = "default",
    Finished = true,
})

ConfigSec:Button({
    Title = "Save Profile",
    Variant = "Primary",
    Icon = "save",
    Callback = function()
        local name = ProfileName:Get()
        if name == "" then name = "default" end
        local ok, err = Window.Config:Save(name)
        Window:Notify({
            Title = ok and "Config Saved" or "Save Error",
            Content = ok and ("Saved '" .. name .. "'.") or tostring(err),
            Type = ok and "Success" or "Danger",
        })
    end,
})

ConfigSec:Button({
    Title = "Load Profile",
    Variant = "Secondary",
    Icon = "folder",
    Callback = function()
        local name = ProfileName:Get()
        if name == "" then name = "default" end
        local ok, err = Window.Config:Load(name)
        Window:Notify({
            Title = ok and "Config Loaded" or "Load Error",
            Content = ok and ("Loaded '" .. name .. "'.") or tostring(err),
            Type = ok and "Info" or "Danger",
        })
    end,
})

-- Load auto-load profile if configured
Window.Config:LoadAuto()

-- Read a flag at any time
if AutoFarm:Get() then
    print("AutoFarm started enabled at delay:", Obsidian.Flags.ActionDelay:Get())
end
```

---

## Building From Source

Obsidian Atelier uses a zero-dependency Node.js bundler (`scripts/build.mjs`) that packs all `src/**/*.lua` modules into a single self-contained file (`dist/ObsidianAtelier.lua`) with an internal `__require` loader.

```bash
cd ObsidianAtelier
node scripts/build.mjs
# or via npm:
npm run build
```

Run verification after building:

```bash
npm run verify
```

---

## Troubleshooting

| Symptom | Cause & Fix |
| --- | --- |
| `404` / `401` on `game:HttpGet` | The GitHub repo is private. Load `dist/ObsidianAtelier.lua` via `readfile`/`loadfile`, host the bundle at an accessible URL, or authenticate your request header. |
| Duplicate windows after re-run | You omitted `Id` or changed it between runs. Pass a stable `Id` string in `Obsidian:CreateWindow({ Id = "..." })`. |
| Configs vanish after Studio stop | Expected behavior: Roblox Studio lacks executor filesystem APIs, so `ConfigManager` uses an in-memory fallback table for the session. |
| Toggle key does nothing | Keybinds intentionally ignore input when `gameProcessedEvent` is true or a `TextBox` is focused. Click outside any input field or verify via `Window:SetToggleKey(Enum.KeyCode.RightShift)`. |
| UI looks cramped on mobile | Ensure `MinSize` allows narrow widths (default `Vector2.new(300, 260)`) and avoid overriding window size above viewport dimensions. The `mobile` breakpoint activates automatically below `400px` width. |
| Callback errors silently | User callbacks run inside `SafeCall` (`pcall`) so a bug in one callback won't break the UI; check the F9 Developer Console for `warn` output. |
