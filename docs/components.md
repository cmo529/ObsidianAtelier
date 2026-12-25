# Components

Every component can be created on either a `Tab` or a `Section` using either the **options table** form (`Section:Toggle({ Title = ... })`) or **positional shorthand** (`Section:Toggle("Auto Farm", false, cb)`). Setting `AutoFlag = true` on `CreateWindow` (or `Flag = true` on any stateful control) automatically derives a PascalCase flag name from `Title`.

| Component | Shorthand Signature |
| --- | --- |
| `Toggle` | `:Toggle(title, defaultOrCb?, cb?)` |
| `Slider` | `:Slider(title, min, max, defaultOrCb?, cb?)` |
| `Dropdown` | `:Dropdown(title, values, defaultOrCb?, cb?)` |
| `Button` | `:Button(title, cb?, variant?)` |
| `Input` | `:Input(title, placeholderOrCb?, cb?)` |
| `Keybind` | `:Keybind(title, defaultOrCb?, cb?)` |
| `Colorpicker` | `:Colorpicker(title, defaultOrCb?, cb?)` |
| `Paragraph` | `:Paragraph(title, content?, variant?)` |
| `Label` | `:Label(text, color?)` |
| `Divider` | `:Divider(text?)` |

Callbacks are always executed safely inside `pcall` (`SafeCall`).

---

## Toggle

Mechanical rocker switch inside a recessed `#101215` well paired with a glowing mint micro-LED indicator. Active toggles switch to `KeycapActive` background and `RimActive` stroke, and automatically increment the window's active counter (`N ON`).

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional subtitle description. |
| `Default` / `Value` | `boolean?` | `false` | Initial on/off state. |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(value: boolean) -> ()?` | `nil` | Fired when toggled. |
| `Loop` | `(() -> boolean?)?` | `nil` | Optional autofarm loop run while enabled (wrapped in `SafeCall`). Stops cleanly on toggle OFF, `:Destroy()`, or if it returns `false`. |
| `Interval` | `(number \| () -> number)?` | `0.1` | Delay in seconds between `Loop` ticks (min `0.03s`), or a getter function called each tick. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock tooltip/badge text. |

### Extra Handle Methods

| Method | Description |
| --- | --- |
| `:BindLoop(intervalOrFn, fn?)` | Attaches or replaces the lifecycle-safe autofarm loop (`toggle:BindLoop(0.25, fn)` or `toggle:BindLoop(fn)`). |
| `:UnbindLoop()` | Removes and stops any bound loop immediately. |

### Example

```lua
local AutoLoot = Section:Toggle({
    Title = "Auto Loot",
    Desc = "Collects dropped items within range.",
    Default = false,
    Flag = "AutoLoot",
    Interval = 0.2,
    Loop = function()
        -- runs safely while Auto Loot is ON; return false to auto-stop
    end,
})

AutoLoot:Set(true, true) -- enable silently
```

**Mobile / Touch:** Enforces a `>= 44px` row height and expands the rocker switch from `36×20px` to `40×22px` for reliable thumb tapping.

---

## Slider

Recessed horizontal track with a Signal Cyan fill bar, circular top-lit thumb, and tabular numeric readout badge. Supports mouse and touch dragging with step/precision snapping.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional description. |
| `Min` | `number?` | `0` | Minimum allowed value. |
| `Max` | `number?` | `100` | Maximum allowed value. |
| `Default` / `Value` | `number?` | `Min` | Initial value (clamped to `[Min, Max]`). |
| `Step` | `number?` | `1` | Increment step (or derived from `Precision`). |
| `Precision` | `number?` | `0` | Decimal places shown in the readout badge. |
| `Prefix` | `string?` | `""` | Text displayed before the formatted number (e.g., `"$"`). |
| `Suffix` | `string?` | `""` | Text displayed after the formatted number (e.g., `"%"`, `" studs"`). |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(value: number) -> ()?` | `nil` | Fired on value change. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Example

```lua
local Range = Section:Slider({
    Title = "Attack Range",
    Min = 5,
    Max = 50,
    Default = 18.5,
    Step = 0.5,
    Precision = 1,
    Suffix = "m",
    Flag = "AttackRange",
    Callback = function(v)
        print("Range:", v)
    end,
})
```

**Mobile / Touch:** Uses full `UserInputService` touch drag handling and enlarged touch row height (`>= 44px`), cleanly ignoring unrelated touches and stopping on `InputEnded`.

---

## Dropdown

Recessed selector button with a smooth expandable option tray. Supports single-select, multi-select (returns an array of selected values for clean JSON serialization), and inline filtering. Search is automatically enabled when `Searchable = true` or when `#Values >= 6`.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional description. |
| `Values` | `{ any }` | `{}` | List of selectable options. Accepts plain values (`string`, `Instance`, etc.) or `{ Label = string, Value = any }` entries. Duplicate display names are tracked by row index so only the clicked row is selected. |
| `Default` / `Value` | `any` | `nil` / `{}` | Initial value (single value, or array for `Multi = true`). |
| `Multi` | `boolean?` | `false` | Enables multi-selection; `:Get()` returns an array of selected values. |
| `Searchable` | `boolean?` | auto (`#Values >= 6`) | Shows an inline search `TextBox` inside the tray. |
| `Placeholder` | `string?` | `"Select..."` | Text displayed when nothing is selected. |
| `AllowNone` | `boolean?` | `true` | Allows clearing the current selection. |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(value: any, index?: number \| { number }) -> ()?` | `nil` | Fired on selection change. Receives the selected row index (or index array for `Multi`) as an optional 2nd argument. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Extra Handle Methods

| Method | Description |
| --- | --- |
| `:GetIndex()` | Returns the selected row index (`number?`), or an ordered array of indices when `Multi = true`. |
| `:SetIndex(idxOrArray, silent?)` | Selects by exact 1-based row index (useful when multiple options share identical names). |
| `:SetValues(tbl)` | Replaces the available options list and updates tray rows (reconciling duplicate selections cleanly). |
| `:Refresh(tbl)` | Alias for `:SetValues(tbl)`. |
| `:Open()` | Expands the option tray. |
| `:Close()` | Collapses the option tray. |

### Example

```lua
local Targets = Section:Dropdown({
    Title = "Target Filters",
    Desc = "Choose one or more entity types.",
    Values = { "Boss", "Elite", "Normal", "Chests", "Ore", "Herbs" },
    Default = { "Boss", "Chests" },
    Multi = true,
    Searchable = true,
    Flag = "TargetFilters",
    Callback = function(selected)
        print("Selected:", table.concat(selected, ", "))
    end,
})

Targets:Refresh({ "Boss", "Miniboss", "Chest" })
```

**Mobile / Touch:** Trigger button and tray option rows maintain comfortable touch target heights (`>= 44px` on `mobile`) and scroll smoothly within constrained viewports.

---

## Button

Top-lit keycap action button with hover brightening and crisp press feedback. Supports three semantic visual variants.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Button label. |
| `Desc` | `string?` | `nil` | Optional helper description. |
| `Variant` | `string?` | `"Secondary"` | `"Secondary"` (keycap) \| `"Primary"` (Signal Cyan fill) \| `"Danger"` (rose border/tint). |
| `Icon` | `string?` | `nil` | Optional built-in icon name or `rbxassetid://` string. |
| `Callback` | `() -> ()?` | `nil` | Fired when clicked or triggered via `:Fire()`. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Extra Handle Methods

| Method | Description |
| --- | --- |
| `:Fire()` | Programmatically invokes the button's `Callback` (respects locked state). |

### Example

```lua
Section:Button({
    Title = "Execute Action",
    Desc = "Triggers immediately.",
    Variant = "Primary",
    Icon = "zap",
    Callback = function()
        print("Executed!")
    end,
})
```

**Mobile / Touch:** Expands to `>= 44px` touch height on `mobile` with full-width tap target.

---

## Input

Recessed `TextBox` well that highlights its rim to `Accent` while focused. Supports numeric sanitization and either live (`Finished = false`) or commit-on-blur/Enter (`Finished = true`) callbacks.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional description. |
| `Placeholder` | `string?` | `"Type here..."` | Placeholder string when empty. |
| `Default` / `Value` | `string \| number?` | `""` | Initial text or numeric value. |
| `Numeric` | `boolean?` | `false` | Restricts input to numbers (leading minus & single decimal) and parses via `tonumber`. |
| `Finished` | `boolean?` | `true` | `true` fires on `FocusLost`; `false` fires live on every text change. |
| `ClearOnFocus` | `boolean?` | `false` | Clears text when focused. |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(value: string \| number) -> ()?` | `nil` | Fired when committed or changed. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Example

```lua
Section:Input({
    Title = "Target Player",
    Placeholder = "Username...",
    Default = "",
    Finished = true,
    Flag = "TargetPlayer",
    Callback = function(text)
        print("Target set to:", text)
    end,
})
```

**Mobile / Touch:** Keeps the `TextBox` well tall enough (`>= 44px` row) for on-screen keyboard tapping without clipping.

---

## Keybind

Recessed keycap badge showing the assigned key name. Clicking enters a `"Press any key..."` listening state; pressing `Escape` or `Backspace` clears the binding to `Enum.KeyCode.None`. Automatically ignores `gameProcessedEvent` and focused `TextBox` inputs.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional description. |
| `Default` / `Value` | `Enum.KeyCode \| string?` | `Enum.KeyCode.None` | Initial key (`Enum.KeyCode` or key name like `"RightShift"`). |
| `Mode` | `string?` | `"Toggle"` | `"Toggle"` (flips active state), `"Hold"` (active while held), or `"Always"` (fires on press). |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(active: boolean) -> ()?` | `nil` | Fired when triggered/active state changes. |
| `ChangedCallback` | `(keyCode: Enum.KeyCode) -> ()?` | `nil` | Fired when the bound key itself is reassigned. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Extra Handle Methods

| Method | Description |
| --- | --- |
| `:GetState()` | Returns the current active boolean state (for `"Toggle"` / `"Hold"`). |

### Example

```lua
local AimBind = Section:Keybind({
    Title = "Aim Assist Key",
    Default = Enum.KeyCode.Q,
    Mode = "Hold",
    Flag = "AimKey",
    Callback = function(active)
        print("Aim active:", active)
    end,
    ChangedCallback = function(newKey)
        print("Rebound to:", newKey.Name)
    end,
})
```

**Mobile / Touch:** Safe to include in cross-platform scripts; users can still inspect or clear the keycap cleanly with a single tap, and row height stays `>= 44px` on `mobile`.

---

## Colorpicker

Compact header row displaying a live color swatch button and `#RRGGBB` hex readout. Clicking expands an interactive panel featuring a **2D Saturation/Value pad**, **multi-stop Hue spectrum bar**, **5 quick preset swatches**, and an **editable hex `TextBox`**—all built purely with `UIGradient` frames (no external images).

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Control label. |
| `Desc` | `string?` | `nil` | Optional description. |
| `Default` / `Value` | `Color3?` | `Color3.fromRGB(56, 189, 248)` | Initial color. |
| `Presets` | `{ Color3 }?` | 5 curated accents | Custom quick-swatch array (`#38BDF8`, `#34D399`, `#F59E0B`, `#F43F5E`, `#A78BFA` by default). |
| `Flag` | `string?` | `nil` | Flag key for `Obsidian.Flags` and `ConfigManager`. |
| `Callback` | `(color: Color3) -> ()?` | `nil` | Fired whenever the color changes. |
| `Locked` | `boolean?` | `false` | Starts locked if `true`. |
| `LockReason` | `string?` | `nil` | Optional lock reason text. |

### Example

```lua
Section:Colorpicker({
    Title = "Highlight Color",
    Default = Obsidian.Theme.Hex("#38BDF8"),
    Flag = "HighlightColor",
    Callback = function(c)
        print("Hex:", Obsidian.Theme.ToHex(c))
    end,
})
```

**Mobile / Touch:** Both the SV pad and Hue bar support direct touch dragging via `UserInputService`, and header row height scales to `>= 44px` on `mobile`.

---

## Paragraph

Wrapped informational callout card with an optional semantic left accent bar and icon.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | `""` | Card heading. |
| `Desc` / `Content` | `string?` | `""` | Wrapped body text (`Content` and `Desc` are interchangeable). |
| `Variant` | `string?` | `"Default"` | `"Default"` \| `"Info"` \| `"Success"` \| `"Warning"` \| `"Danger"`. |
| `Icon` | `string?` | `nil` | Optional built-in icon name or `rbxassetid://` string. |

### Example

```lua
Section:Paragraph({
    Title = "Heads Up",
    Content = "Changes apply immediately to active sessions.",
    Variant = "Info",
    Icon = "info",
})
```

---

## Label

Lightweight single- or multi-line status/info text row.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string?` | `nil` | Alternative text field. |
| `Text` | `string?` | `""` | Displayed label text. |
| `Color` | `Color3?` | `TextMuted` | Optional custom text color. |

### Extra Handle Methods

| Method | Description |
| --- | --- |
| `:SetText(str)` | Updates the label text. |

### Example

```lua
local Status = Section:Label({ Text = "Status: Idle" })
Status:SetText("Status: Running")
```

---

## Divider

Crisp 1px horizontal `Rim` separator line with an optional centered muted caption.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Text` | `string?` | `nil` | Optional centered label placed across the rule. |

### Example

```lua
Section:Divider({ Text = "Advanced" })
```
