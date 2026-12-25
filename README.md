# Obsidian Atelier

A tactile, hardware-inspired **responsive Roblox Luau UI library** built on native Roblox GUI primitives—zero blur shaders, zero external runtime HTTP dependencies, and instant layout adaptation across desktop, compact/landscape, and mobile portrait viewports.

![Version](https://img.shields.io/badge/version-1.0.0-38BDF8?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-34D399?style=flat-square)
![Runtime](https://img.shields.io/badge/runtime-Luau%20%2F%20Roblox-1E2128?style=flat-square)

---

## Why Obsidian Atelier

- **True Responsiveness** — Live breakpoint engine (`desktop`, `compact`, `mobile`) evaluates both `ViewportSize` (respecting `GuiInset`) and live window resizing. Switches seamlessly between a 148px sidebar + 2-column grid, a 46px icon-only dock rail, and a 48px bottom thumb-zone tab bar with 44px+ touch targets.
- **Performance First** — Pure native Roblox GUI (`Frame`, `UIGradient`, `UIStroke`, `UICorner`), cancellable tweens via `Animator`, `Janitor`-backed lifecycle cleanup, zero `BlurEffect`/backdrop shaders, and throttled telemetry that automatically pauses while hidden or minimized.
- **Ease of Implementation** — Consistent handle API across all 10 components, direct `Tab` or `Section` factories, live `Flags` map, built-in `ConfigManager` with `Color3` and `Enum.KeyCode` serialization, and re-execution safety via window `Id`.
- **Complete Documentation** — Practical guides, full API reference, per-component specifications, responsive architecture diagrams, and a full 4-tab showcase script.

---

## Feature Matrix

| Category | Capability |
| --- | --- |
| **Layout & Navigation** | `desktop` (148px sidebar, 2-col), `compact` / landscape (46px dock rail, 1-col), `mobile` (48px bottom bar, 1-col, 44px rows) |
| **Window Shell** | Hardware chassis, live telemetry pill (FPS · ping · active count), cross-tab search, minimize pill, close/toggle keybind, clamped drag & resize |
| **Components (10)** | `Toggle`, `Slider`, `Dropdown` (single & multi + searchable), `Button` (3 variants), `Input` (text & numeric), `Keybind` (Toggle/Hold/Always), `Colorpicker` (2D SV pad + hue bar + hex), `Paragraph`, `Label`, `Divider` |
| **State & Persistence** | Live `Obsidian.Flags` map, `ConfigManager` (`Save`, `Load`, `Delete`, `List`, `Exists`, auto-load, debounced auto-save), Studio in-memory fallback |
| **Theming & Icons** | 5 built-in presets (`Obsidian`, `Slate`, `Amber`, `Emerald`, `Crimson`), live `SetTheme` / `SetAccent` / `Override` / `RegisterPreset`, 40+ native/glyph icons + `rbxassetid://` |
| **Notifications** | Animated toast stack (`Info`, `Success`, `Warning`, `Danger`) with progress bar and click-to-dismiss |
| **Safety & Cleanup** | `Janitor` teardown, `Id`-based re-execution replacement, `SafeCall` callback guards, `Obsidian:DestroyAll()` |

---

## Quickstart

> [!IMPORTANT]
> The repository `cmo529/ObsidianAtelier` is **private**. Executors cannot fetch `raw.githubusercontent.com` anonymously while it remains private—either authenticate the request with a GitHub token, load a local copy of `dist/ObsidianAtelier.lua` (`loadfile` / `readfile`), or host the compiled bundle privately at your own URL.

```lua
local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()

local Window = Obsidian:CreateWindow({
    Title = "My Hub",
    Subtitle = "v1.0",
    Id = "MyHub_Main",
    Folder = "MyHub",
    Theme = "Obsidian",
    ToggleKey = Enum.KeyCode.RightShift,
})

local MainTab = Window:Tab({ Title = "Main", Icon = "home" })
local General = MainTab:Section({ Title = "Automation", Icon = "zap", Column = 1 })

General:Toggle({
    Title = "Auto Collect",
    Desc = "Gathers nearby drops automatically.",
    Default = false,
    Flag = "AutoCollect",
    Callback = function(enabled)
        print("Auto Collect:", enabled)
    end,
})

General:Slider({
    Title = "Scan Radius",
    Min = 10,
    Max = 120,
    Default = 45,
    Suffix = " studs",
    Flag = "ScanRadius",
})

General:Button({
    Title = "Save Config",
    Variant = "Primary",
    Icon = "save",
    Callback = function()
        local ok, err = Window.Config:Save("default")
        Obsidian:Notify({
            Title = ok and "Saved" or "Save Failed",
            Content = ok and "Profile 'default' written." or tostring(err),
            Type = ok and "Success" or "Danger",
        })
    end,
})
```

See [examples/showcase.lua](examples/showcase.lua) for a complete 4-tab script demonstrating every component, collapsible sections, `Flags`, `ConfigManager`, live theme switching, and notifications.

---

## Documentation

| Guide | Contents |
| --- | --- |
| [Getting Started](docs/getting-started.md) | Executor vs. Studio setup, re-execution safety (`Id`), complete starter hub, building from `src/`, troubleshooting |
| [API Reference](docs/api-reference.md) | Complete signatures and option tables for Library, Window, Tab, Section, ConfigManager, Flags, Notifications, Icons, Theme, and Responsive |
| [Components](docs/components.md) | All 10 components with option tables, handle methods, code examples, and mobile/touch behavior |
| [Responsiveness & Theming](docs/responsiveness-and-theming.md) | Breakpoint rules, ASCII layout diagrams, drag/resize clamping, palette tokens, presets, custom icons, performance notes |

---

## Repository Layout

```text
ObsidianAtelier/
├── dist/
│   └── ObsidianAtelier.lua          # Compiled single-file bundle
├── docs/
│   ├── api-reference.md
│   ├── components.md
│   ├── getting-started.md
│   └── responsiveness-and-theming.md
├── examples/
│   └── showcase.lua                 # Full 4-tab interactive showcase
├── scripts/
│   ├── build.mjs                    # Zero-dependency bundler
│   └── verify.mjs                   # Bundle & static verification script
├── src/
│   ├── init.lua                     # Public library entry point
│   ├── core/                        # Signal, Janitor, Environment, Theme, Icons, Animator, Creator, Responsive, ConfigManager
│   ├── shell/                       # Window, Tab, Section, Notifications
│   └── components/                  # Toggle, Slider, Dropdown, Button, Input, Keybind, Colorpicker, Display
├── LICENSE                          # MIT License
├── package.json
└── README.md
```

---

## Building & Verifying

Requires Node.js (zero external npm dependencies).

```bash
npm run build   # runs: node scripts/build.mjs  -> outputs dist/ObsidianAtelier.lua
npm run verify  # runs: node scripts/verify.mjs -> verifies bundle & module integrity
```

---

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 cmo529.
