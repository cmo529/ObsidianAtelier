# Responsiveness & Theming

Obsidian Atelier is engineered to remain crisp, readable, and touch-friendly from wide desktop monitors down to phone screens in both portrait and landscape orientations.

---

## Responsive Breakpoints

The breakpoint engine (`Window.Responsive`) evaluates **effective window dimensions** whenever the camera's `ViewportSize`, `CurrentCamera`, `GuiService:GetGuiInset()`, or the user's resize grip changes.

| Breakpoint | Trigger Rule | Navigation Chrome | Content Layout | Row Height | Resize Grip |
| --- | --- | --- | --- | --- | --- |
| **`desktop`** | `width >= 560` **and** `height > 360` | `148px` left sidebar (icon + label) | **2-column** balanced grid | `36px` | Visible |
| **`compact`** | (`400 <= width < 560`) **or** (`height <= 360`) | `46px` left icon-only dock rail | **1-column** stacked flow | `36px` | Visible |
| **`mobile`** | `width < 400` | `48px` bottom thumb-zone tab bar | **1-column** stacked flow | **`44px`** (touch target) | Hidden |

> [!NOTE]
> Mobile **landscape** viewports commonly have wide widths (`>= 560`) but very short heights (`<= 360`). Because `height <= 360` triggers `compact` (with `state.IsLandscapeCompact = true`), the window automatically switches to the `46px` icon-only dock rail to preserve vertical content space.

---

## Layout Diagrams

### Desktop (`width >= 560`, `height > 360`)

```text
+-----------------------------------------------------------------------+
| (*) Obsidian Atelier  v1.0    [60 FPS · 42ms · 2 ON]  [Q]  [_]  [x]   |  <- Header (#101215)
+---------------+-------------------------------------------------------+
| | Farming     |  +-- Section (Col 1) ---+   +-- Section (Col 2) ---+  |
|   Combat      |  | [Toggle]       [o ]  |   | [Slider]    [  45m ] |  |
|   Teleports   |  | [Dropdown]   [ v ]   |   | [Input]     [ ...  ] |  |
|   Config      |  +----------------------+   +----------------------+  |
|               |                                                    ///|  <- Resize grip
+---------------+-------------------------------------------------------+
   148px rail                 2-column balanced content
```

### Compact / Narrow Split (`400 <= width < 560`)

```text
+--------------------------------------------+
| (*) Obsidian Atelier  [60 FPS · 2 ON] [_][x]|
+------+-------------------------------------+
| [F]  |  +-- Section (1-Column Flow) -----+ |
| [C]  |  | [Toggle]                 [o ]  | |
| [T]  |  | [Slider]              [  45m ] | |
| [S]  |  | [Dropdown]              [ v ]  | |
|      |  +--------------------------------+ |
|      |                                  ///|
+------+-------------------------------------+
 46px             single column
```

### Mobile Landscape (`height <= 360`, `width >= 400`)

```text
+------------------------------------------------------------------+
| (*) Obsidian Atelier         [60 FPS · 2 ON]        [Q] [_] [x]  |
+------+-----------------------------------------------------------+
| [F]  |  +-- Section (Full-Width 1-Column, Max Vertical Room) --+ |
| [C]  |  | [Toggle]                                       [o ]  | |
| [T]  |  | [Slider]                                    [  45m ] | |
| [S]  |  +------------------------------------------------------+ |
+------+-----------------------------------------------------------+
 46px dock rail preserves precious vertical screen space
```

### Mobile Portrait (`width < 400`)

```text
+--------------------------------+
| (*) Obsidian     [Q] [_] [x]   |  <- Compact header
+--------------------------------+
| +-- Section (44px+ Rows) ----+ |
| | [Toggle]             [o ]  | |  <- >= 44px touch targets
| |                            | |
| | [Slider]          [ 45m ]  | |
| |                            | |
| | [Primary Button]           | |
| +----------------------------+ |
+--------------------------------+
|  [F]    [C]    [T]    [Cfg]    |  <- 48px bottom thumb-zone bar
|  Farm  Combat   TP    Config   |     (44px+ tap targets)
+--------------------------------+
```

---

## `ViewportSize`, `GuiInset`, Drag & Resize Clamping

- **Safe Viewport Tracking:** `Responsive` connects to both `CurrentCamera:GetPropertyChangedSignal("ViewportSize")` and `Workspace:GetPropertyChangedSignal("CurrentCamera")` so camera replacements never break layout updates. It also reads `GuiService:GetGuiInset()` so clamped windows never slip behind Roblox's top bar.
- **Automatic Window Sizing:** `ComputeWindowSize(desiredSize, minSize, maxSize)` scales the window down gracefully when the screen is smaller than `Size` while respecting `MinSize` and `MaxSize`.
- **Clamped Dragging:** Both the main window header and the minimized hardware pill (`OA · N ON`) support mouse **and** touch dragging, continuously clamped inside the visible viewport bounds.
- **Live Breakpoint Resizing:** Dragging the bottom-right resize grip on `desktop` or `compact` updates the window `Size` live and triggers `Window:ApplyResponsive(...)`, letting users drag directly between `desktop` ↔ `compact` ↔ `mobile` layouts in real time.

---

## Theme System

### Default `Obsidian` Palette Tokens

All UI elements bind dynamically to these 16 color tokens via `Obsidian.Theme.Bind(...)`:

| Token | Hex | Role |
| --- | --- | --- |
| `Chassis` | `#16181C` | Main window shell and toast background |
| `Recessed` | `#101215` | Header bar, sidebar well, slider tracks, inputs, dropdown triggers |
| `Keycap` | `#1E2128` | Standard top-lit control card and button surface |
| `KeycapHover` | `#252932` | Hover surface for tactile controls |
| `KeycapActive` | `#1B2427` | Active toggle card surface |
| `Rim` | `#2C313C` | Default 1px structural border (`UIStroke`) |
| `RimActive` | `#2A4F46` | Active toggle border |
| `Accent` | `#38BDF8` | Primary Signal Cyan highlight, active tab bar, slider fill |
| `AccentContrast` | `#082F49` | Foreground text/icon color rendered on top of `Accent` fills |
| `LedOn` | `#34D399` | Glowing mint LED indicator (active toggles, header status) |
| `LedOff` | `#4B5563` | Inactive micro-LED dot |
| `Danger` | `#F43F5E` | Danger buttons, error toasts, alert callouts |
| `Warning` | `#F59E0B` | Warning toasts and caution callouts |
| `TextPrimary` | `#EDF1F7` | Primary headings, labels, active values |
| `TextMuted` | `#8A94A6` | Secondary descriptions, inactive tabs, captions |
| `TextDim` | `#646E80` | Subtle metadata, placeholders, disabled text |

### Built-in Theme Presets

Switch between all 5 built-in presets at any time—every bound element updates immediately with zero rebuild:

| Preset | Character |
| --- | --- |
| `Obsidian` *(default)* | Deep charcoal hardware chassis with Signal Cyan (`#38BDF8`) accent and mint LEDs. |
| `Slate` | Cooler slate-toned dark neutral palette. |
| `Amber` | Dark console chassis paired with warm amber accents. |
| `Emerald` | Dark console chassis paired with crisp emerald accents. |
| `Crimson` | Dark console chassis paired with deep crimson accents. |

Inspect any preset's exact live hex values at runtime with:

```lua
for token, color in pairs(Obsidian.Theme.Current) do
    print(token, Obsidian.Theme.ToHex(color))
end
```

### Runtime Theming API

```lua
-- Switch to a built-in preset
Obsidian:SetTheme("Emerald")

-- Override just the accent color live
Obsidian:SetAccent(Obsidian.Theme.Hex("#A78BFA"))

-- Patch specific tokens without replacing the whole preset
Obsidian.Theme.Override({
    Chassis = Obsidian.Theme.Hex("#121418"),
    Rim = Obsidian.Theme.Hex("#303642"),
})

-- Register and activate a custom reusable preset
Obsidian.Theme.RegisterPreset("Midnight", {
    Chassis = Obsidian.Theme.Hex("#0D1117"),
    Recessed = Obsidian.Theme.Hex("#080B0F"),
    Keycap = Obsidian.Theme.Hex("#161B22"),
    KeycapHover = Obsidian.Theme.Hex("#1F2630"),
    KeycapActive = Obsidian.Theme.Hex("#12232B"),
    Rim = Obsidian.Theme.Hex("#262D38"),
    RimActive = Obsidian.Theme.Hex("#255A6E"),
    Accent = Obsidian.Theme.Hex("#58A6FF"),
    AccentContrast = Obsidian.Theme.Hex("#08203E"),
    LedOn = Obsidian.Theme.Hex("#3FB950"),
    LedOff = Obsidian.Theme.Hex("#484F58"),
    Danger = Obsidian.Theme.Hex("#F85149"),
    Warning = Obsidian.Theme.Hex("#D29922"),
    TextPrimary = Obsidian.Theme.Hex("#F0F6FC"),
    TextMuted = Obsidian.Theme.Hex("#8B949E"),
    TextDim = Obsidian.Theme.Hex("#6E7681"),
})

Obsidian:SetTheme("Midnight")
print("Presets:", table.concat(Obsidian.Theme.GetPresets(), ", "))
```

---

## Custom Icons

`Obsidian.Icons.Create` accepts:
1. Any built-in icon name (e.g., `"home"`, `"swords"`, `"target"`, `"settings"`, `"palette"`).
2. Full Roblox asset URIs (e.g., `"rbxassetid://1234567890"`).
3. Numeric asset ID strings (e.g., `"1234567890"`).

You can also register custom named icons:

```lua
Obsidian.Icons.Register("crown", "rbxassetid://1234567890")
local Tab = Window:Tab({ Title = "VIP", Icon = "crown" })
```

Call `Obsidian.Icons.List()` to inspect every registered icon name.

---

## Performance Engineering

- **Zero Blur Shaders:** Uses pure native Roblox GUI primitives (`Frame`, `UIGradient`, `UICorner`, `UIStroke`)—no `BlurEffect` or heavy post-processing passes.
- **Zero External HTTP:** Built-in icons, color picker gradients, and toast styling require zero external image downloads or web requests at runtime.
- **Zero Idle Input Overhead:** `Slider`, `Colorpicker`, and `Responsive` drag/resize handlers connect global `UserInputService.InputChanged` / `InputEnded` listeners **only while actively dragging**, disconnecting them immediately on release, lock, close, or destroy.
- **Lifecycle-Gated Telemetry:** The header FPS · ping · active count readout updates every `0.5s` via an accumulator and **disconnects `RenderStepped` completely** when the window is hidden, minimized, or telemetry is disabled.
- **Centralized Weak-Keyed Theme Registry:** `Theme.Bind` stores property bindings in a single weak-keyed table (`__mode = "k"`) instead of creating per-instance `Theme.Changed` + `Destroying` `RBXScriptConnection`s, and ephemeral search result rows use static resolved colors.
- **Allocation-Light Signal & Animator:** `Signal:Fire` uses an allocation-free fast path for zero or single listeners; `Animator` caches `TweenService` and avoids per-tween closure allocations in `pcall`.
- **Breakpoint Short-Circuiting:** `Window:ApplyResponsive` skips full navigation/component broadcasts when the breakpoint hasn't changed, and `Tab:_reflowColumns` skips redundant section re-parenting when column count is unchanged.
- **Lazy Dropdown Rows:** `Dropdown` constructs option row instances on first `:Open()` (and defers rebuilds when closed during `:SetValues()`), dramatically reducing startup time and instance count on large hubs.
- **Strict Cleanup (`Janitor`):** Every window, tab, section, and component owns a `Janitor` that disconnects `RBXScriptConnection`s, destroys child instances, and clears registry entries on `:Destroy()` or script re-execution.
- **Safe Callbacks:** User callbacks execute through `SafeCall` (`pcall`) so runtime errors are logged cleanly without wedging UI state.
