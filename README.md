# Obsidian Atelier

A tactile, hardware-inspired **responsive Roblox Luau UI library** built on native Roblox GUI primitives—zero blur shaders, zero external runtime HTTP dependencies, and instant layout adaptation across desktop, compact/landscape, and mobile portrait viewports.

![Version](https://img.shields.io/badge/version-1.1.0-38BDF8?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-34D399?style=flat-square)
![Runtime](https://img.shields.io/badge/runtime-Luau%20%2F%20Roblox-1E2128?style=flat-square)

---

## Why Obsidian Atelier

- **True Responsiveness** — Live breakpoint engine (`desktop`, `compact`, `mobile`) evaluates both `ViewportSize` (respecting `GuiInset`) and live window resizing. Switches seamlessly between a 148px sidebar + 2-column grid, a 46px icon-only dock rail, and a 48px bottom thumb-zone tab bar with 44px+ touch targets.
- **Performance First** — Pure native Roblox GUI (`Frame`, `UIGradient`, `UIStroke`, `UICorner`), cancellable tweens via `Animator`, `Janitor`-backed lifecycle cleanup, zero `BlurEffect`/backdrop shaders, and throttled telemetry that automatically pauses while hidden or minimized.
- **Ease of Implementation** — Shorthand positional constructors, `AutoFlag`, live `Obsidian.Values` read/write proxy, lifecycle-safe `Toggle` loops (`Loop` / `Interval` / `:BindLoop`), 1-line `Window:AddSettingsTab()`, declarative `Window:Build(schema)`, consistent handle API across all 10 components, built-in `ConfigManager`, and re-execution safety via window `Id`.
- **Complete Documentation** — Practical guides, full API reference, per-component specifications, responsive architecture diagrams, and a full 4-tab showcase script.

---

## Feature Matrix

| Category | Capability |
| --- | --- |
| **Layout & Navigation** | `desktop` (148px sidebar, 2-col), `compact` / landscape (46px dock rail, 1-col), `mobile` (48px bottom bar, 1-col, 44px rows) |
| **Window Shell** | Hardware chassis, live telemetry pill (FPS · ping · active count), cross-tab search, minimize pill, close/toggle keybind, clamped drag & resize |
| **Components (10)** | `Toggle`, `Slider`, `Dropdown` (single & multi + searchable), `Button` (3 variants), `Input` (text & numeric), `Keybind` (Toggle/Hold/Always), `Colorpicker` (2D SV pad + hue bar + hex), `Paragraph`, `Label`, `Divider` |
| **State & Persistence** | Live `Obsidian.Flags` + `Obsidian.Values` proxy, `GetFlag`/`SetFlag`/`WatchFlag`, `ConfigManager` (`Save`, `Load`, `Delete`, `List`, `Exists`, auto-load, debounced auto-save), Studio in-memory fallback |
| **Ergonomics (v1.1)** | Positional shorthand constructors, `AutoFlag`, `Toggle` `Loop`/`Interval`/`:BindLoop`, `Window:AddSettingsTab()`, `Window:Build(schema)`, `OnUnload` cleanup |
| **Theming & Icons** | 5 built-in presets (`Obsidian`, `Slate`, `Amber`, `Emerald`, `Crimson`), live `SetTheme` / `SetAccent` / `Override` / `RegisterPreset`, 40+ native/glyph icons + `rbxassetid://` |
| **Notifications** | Animated toast stack (`Info`, `Success`, `Warning`, `Danger`) with progress bar and click-to-dismiss |
| **Safety & Cleanup** | `Janitor` teardown, `Id`-based re-execution replacement, `SafeCall` callback guards, `Obsidian:DestroyAll()` |

---

## Quickstart

```lua
local Obsidian = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/cmo529/ObsidianAtelier/main/dist/ObsidianAtelier.lua"
))()

local Window = Obsidian:CreateWindow("My Hub", {
    Id = "MyHub_Main",
    Folder = "MyHub",
    AutoFlag = true, -- auto-derives flags from control titles
})

local Main = Window:Tab("Main", "home")
local Farm = Main:Section("Automation", "zap", 1)

Farm:Toggle({
    Title = "Auto Collect",
    Desc = "Gathers nearby drops automatically.",
    Interval = 0.25,
    Loop = function()
        local radius = Obsidian.Values.ScanRadius
        -- Loop auto-stops on toggle OFF, Destroy, or re-execution
        _ = radius
    end,
})

Farm:Slider("Scan Radius", 10, 120, 45)

-- Full Config Profiles + Theme Preset + Accent + Window Controls in 1 line
Window:AddSettingsTab({ AutoLoad = true })
Window:Notify("Loaded", "Press RightShift to toggle the UI.", "Success", 3)
```

See [examples/quickstart.lua](examples/quickstart.lua) for a concise ~55-line hub, or [examples/showcase.lua](examples/showcase.lua) for a full 4-tab showcase of every component, collapsible sections, `Flags`, `ConfigManager`, live theme switching, and notifications.

---

## Documentation

| Guide | Contents |
| --- | --- |
| [Getting Started](docs/getting-started.md) | Executor vs. Studio setup, re-execution safety (`Id`), complete starter hub, building from `src/`, troubleshooting |
| [API Reference](docs/api-reference.md) | Complete signatures and option tables for Library, Window, Tab, Section, ConfigManager, Flags, Notifications, Icons, Theme, and Responsive |
| [Components](docs/components.md) | All 10 components with option tables, handle methods, code examples, and mobile/touch behavior |
| [Responsiveness & Theming](docs/responsiveness-and-theming.md) | Breakpoint rules, editable draw.io layout diagrams (`docs/diagrams/*.drawio.svg`), drag/resize clamping, palette tokens, presets, custom icons, performance notes |

---

## Repository Layout

```text
ObsidianAtelier/
├── dist/
│   └── ObsidianAtelier.lua          # Compiled single-file bundle
├── docs/
│   ├── diagrams/                    # Editable draw.io SVG layout diagrams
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
