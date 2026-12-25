# API Reference

Complete reference for Obsidian Atelier `v1.1.0`. All optional fields are marked with `?`.

---

## Library (`Obsidian`)

Returned by executing `dist/ObsidianAtelier.lua`.

### Properties

| Property | Type | Description |
| --- | --- | --- |
| `Obsidian.Version` | `string` | Library version string (`"1.1.0"`). |
| `Obsidian.Flags` | `table` | Live dictionary mapping `flagName (string) -> componentHandle`. Shared with windows and `ConfigManager`. |
| `Obsidian.Values` | `table` | Live metatable proxy over `Obsidian.Flags`. Read values directly (`Obsidian.Values.AutoFarm`) or assign (`Obsidian.Values.AutoFarm = true`) to invoke `:Set()`. |
| `Obsidian.Theme` | `table` | Theme controller module (see [Theme](#theme-obsidiantheme)). |
| `Obsidian.Icons` | `table` | Icon registry and renderer module (see [Icons](#icons-obsidianicons)). |

### Methods

| Method | Signature | Description |
| --- | --- | --- |
| `:CreateWindow` | `(optsOrTitle: table \| string, extraOpts?: table) -> Window` | Creates and registers a new window (destroys any existing window with the same `Id`). Supports shorthand `CreateWindow("Title", opts)`. |
| `:Notify` | `(optsOrTitle: table \| string, content?: string, type?: string, duration?: number, icon?: string)` | Displays a toast notification. Supports shorthand `Notify("Title", "Body", "Success", 3)`. |
| `:GetFlag` | `(name: string, default?: any) -> any` | Returns the current value of `name` from `Obsidian.Values`, or `default` if `nil`. |
| `:SetFlag` | `(name: string, value: any, silent?: boolean) -> boolean` | Updates a registered flag handle via `:Set()`, returning `true` if found. |
| `:WatchFlag` | `(name: string, fn: (val) -> ()) -> connection` | Watches a flag immediately if registered, or queues until it is registered. |
| `:OnUnload` | `(fn: () -> ()) -> connection` | Registers a cleanup callback invoked once during `Obsidian:DestroyAll()`. |
| `:SetTheme` | `(nameOrTable: string \| table)` | Switches the active theme preset or applies a full custom token table. |
| `:SetAccent` | `(color3: Color3)` | Updates the `Accent` token live across all bound elements. |
| `:CreateConfigManager` | `(folder?: string) -> ConfigManager` | Creates a `ConfigManager` bound to `Obsidian.Flags`. |
| `:DestroyAll` | `()` | Runs unload callbacks, destroys all active windows, and cleans up standalone notifications. |

#### `Obsidian:CreateWindow(opts)` Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | `"Obsidian Atelier"` | Primary title shown in the window header. |
| `Subtitle` | `string?` | `nil` | Optional muted subtitle beside the title. |
| `Icon` | `string?` | `nil` | Optional built-in icon name or `rbxassetid://` string for the header. |
| `Id` | `string?` | `"ObsidianAtelier_Default"` | Unique identifier used for re-execution cleanup via global registry. |
| `Folder` | `string?` | `"ObsidianAtelier"` | Default config folder passed to `Window.Config`. |
| `Size` | `UDim2?` | `UDim2.fromOffset(680, 460)` | Initial desired window size (clamped to viewport and `MinSize`/`MaxSize`). |
| `MinSize` | `Vector2?` | `Vector2.new(300, 260)` | Minimum resize dimensions in pixels. |
| `MaxSize` | `Vector2?` | `Vector2.new(980, 720)` | Maximum resize dimensions in pixels. |
| `Theme` | `string \| table?` | `"Obsidian"` | Preset name (`"Obsidian"`, `"Slate"`, `"Amber"`, `"Emerald"`, `"Crimson"`) or token table. |
| `Accent` | `Color3?` | `nil` | Optional accent color override applied immediately. |
| `ToggleKey` | `Enum.KeyCode?` | `Enum.KeyCode.RightShift` | Keybind that toggles window visibility. |
| `Telemetry` | `boolean?` | `true` | Shows FPS · ping · active count pill in header (pauses when hidden/minimized). |
| `Search` | `boolean?` | `true` | Enables live cross-tab search in the header. |
| `AutoShow` | `boolean?` | `true` | Shows the window immediately upon creation. |
| `AutoFlag` | `boolean?` | `false` | Automatically derives PascalCase `Flag` names from stateful control titles when `Flag` is omitted (e.g., `"Auto Farm"` → `"AutoFarm"`). |
| `MinimizedText` | `string?` | `"OA"` | Label shown inside the floating pill when minimized. |

---

## Window

Returned by `Obsidian:CreateWindow(opts)`.

### Properties

| Property | Type | Description |
| --- | --- | --- |
| `Window.ScreenGui` | `ScreenGui` | Root ScreenGui mounted in `gethui()` / `CoreGui` / `PlayerGui`. |
| `Window.MainFrame` | `Frame` | Primary window chassis frame. |
| `Window.OverlayLayer` | `Frame` | Top-level overlay container inside the ScreenGui. |
| `Window.Responsive` | `Responsive` | Responsive breakpoint and drag/resize manager instance. |
| `Window.Janitor` | `Janitor` | Cleanup manager owning all window connections and instances. |
| `Window.Config` | `ConfigManager` | Pre-configured `ConfigManager` bound to `Folder` and `Obsidian.Flags`. |
| `Window.Flags` | `table` | Reference to the window's flags dictionary. |
| `Window.Values` | `table` | Live metatable proxy over `Window.Flags` for direct value reads/writes. |
| `Window.Tabs` | `table` | Ordered array of `Tab` objects. |

### Methods

| Method | Signature | Description |
| --- | --- | --- |
| `:Tab` | `(optsOrTitle: table \| string, icon?: string, badge?: string\|number) -> Tab` | Adds a new tab. Supports shorthand `Window:Tab("Main", "home", "NEW")`. |
| `:SelectTab` | `(tabOrIndex: Tab \| number \| string)` | Switches the active tab by handle, 1-based index, or title. |
| `:Divider` | `()` | Adds a horizontal divider inside the tab navigation rail. |
| `:Notify` | `(optsOrTitle: table \| string, content?: string, type?: string, duration?: number, icon?: string)` | Displays a toast notification (supports shorthand args). |
| `:GetFlag` | `(name: string, default?: any) -> any` | Reads `Window.Values[name]` or returns `default`. |
| `:SetFlag` | `(name: string, value: any, silent?: boolean) -> boolean` | Writes a registered flag handle via `:Set()`. |
| `:WatchFlag` | `(name: string, fn: (val) -> ()) -> connection` | Watches a flag now or once registered. |
| `:OnUnload` | `(fn: () -> ()) -> connection` | Runs `fn` cleanly once when `Window:Destroy()` executes. |
| `:AddConfigSection` | `(tab: Tab, opts?: table) -> table` | Builds a complete Config Profiles section wired to `Window.Config`. Returns `{ Section, ProfileInput, ProfilePicker, AutoLoadLabel, AutoSaveToggle, Refresh }`. |
| `:AddThemeSection` | `(tab: Tab, opts?: table) -> table` | Builds an Appearance + optional Window Controls section. Returns `{ Section, ThemeDropdown, AccentPicker, ToggleKeybind, MinimizeButton, DestroyButton }`. |
| `:AddSettingsTab` | `(opts?: table) -> table` | Adds a ready-made 2-column Settings tab (`Title="Settings"`, `ShowConfig=true`, `ShowTheme=true`, `ShowWindowControls=true`, `AutoLoad=true`). Returns `{ Tab, Config, Theme }`. |
| `:Build` | `(schema: { table }) -> { Tabs, Sections, Controls }` | Builds tabs, sections, and controls declaratively from a Lua table schema. |
| `:Minimize` | `(bool?: boolean)` | Sets minimized state, or toggles it if `bool` is omitted. |
| `:Toggle` | `()` | Toggles window visibility. |
| `:SetVisible` | `(bool: boolean)` | Shows or hides the window (pauses telemetry while hidden). |
| `:SetToggleKey` | `(keyCode: Enum.KeyCode)` | Updates the visibility toggle keybind. |
| `:SetTitle` | `(str: string)` | Updates the header title text. |
| `:RegisterFlag` | `(name: string, handle: table)` | Registers a component handle in `Window.Flags` / `Obsidian.Flags`. |
| `:UpdateActiveCount` | `()` | Recomputes the active toggle counter (`N ON`) in telemetry and minimized pill. |
| `:ApplyResponsive` | `(state?: table)` | Re-evaluates and applies the responsive layout for the current or provided state. |
| `:Destroy` | `()` | Cleans up all instances, connections, and registry entry. |

---

## Tab

Returned by `Window:Tab(opts)`.

### Methods

| Method | Signature | Description |
| --- | --- | --- |
| `:Section` | `(optsOrTitle: table \| string, icon?: string, column?: 1\|2) -> Section` | Creates a grouped section card. Supports shorthand `Tab:Section("Title", "icon", 1)`. On `desktop`, auto-balances across 2 columns unless `Column` is specified. |
| `:Select` | `()` | Selects this tab. |
| `:SetVisible` | `(bool: boolean)` | Shows or hides the tab button and page. |
| `:SetTitle` | `(str: string)` | Updates the tab label. |
| `:ApplyResponsive` | `(bp: string, state: table)` | Reflows 2-column ↔ 1-column layout and updates child handles. |
| `:Destroy` | `()` | Destroys the tab and all child sections/components. |

Direct component factory methods available on **both** `Tab` and `Section`:
`:Toggle(opts)`, `:Slider(opts)`, `:Dropdown(opts)`, `:Button(opts)`, `:Input(opts)`, `:Keybind(opts)`, `:Colorpicker(opts)`, `:Paragraph(opts)`, `:Label(opts)`, `:Divider(opts)`.

---

## Section

Returned by `Tab:Section(opts)`.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | — | Section header label. |
| `Icon` | `string?` | `nil` | Optional header icon name or asset ID. |
| `Collapsible` | `boolean?` | `false` | Allows collapsing/expanding the section body via header click. |
| `Collapsed` | `boolean?` | `false` | Initial collapsed state (when `Collapsible = true`). |
| `Column` | `1 \| 2?` | `nil` | Forces column placement on `desktop`; auto-balanced when omitted. |

### Methods

| Method | Signature | Description |
| --- | --- | --- |
| `:SetTitle` | `(str: string)` | Updates the section header text. |
| `:SetCollapsed` | `(bool: boolean)` | Expands or collapses the section body. |
| `:SetVisible` | `(bool: boolean)` | Shows or hides the section. |
| `:ApplyResponsive` | `(bp: string, state: table)` | Updates layout density and propagates breakpoint to child components. |
| `:Destroy` | `()` | Destroys the section and all child components. |

Plus all 10 component factory methods: `:Toggle`, `:Slider`, `:Dropdown`, `:Button`, `:Input`, `:Keybind`, `:Colorpicker`, `:Paragraph`, `:Label`, `:Divider`.

---

## Common Component Handle API

Every component returned by a factory method exposes these base properties and methods. Component-specific options and extra methods are documented in [components.md](components.md).

| Member | Kind | Description |
| --- | --- | --- |
| `Type` | `string` | `"Toggle"`, `"Slider"`, `"Dropdown"`, `"Button"`, `"Input"`, `"Keybind"`, `"Colorpicker"`, `"Paragraph"`, `"Label"`, or `"Divider"`. |
| `Instance` | `GuiObject` | Root Roblox GUI instance of the component. |
| `Flag` | `string?` | Registered flag name, if any. |
| `Value` | `any` | Current value (`nil` for `Button` / display elements). |
| `:Get()` | method | Returns current value. |
| `:Set(val, silent?)` | method | Updates value and visuals; skips callbacks/`OnChanged` when `silent == true`. |
| `:OnChanged(fn)` | method | Connects a listener fired whenever the value changes; returns signal connection. |
| `:SetTitle(str)` | method | Updates the component title text. |
| `:SetDesc(str)` | method | Updates the component description text. |
| `:SetVisible(bool)` | method | Shows or hides the component. |
| `:Lock(reason?)` | method | Disables interaction and displays an optional lock reason badge. |
| `:Unlock()` | method | Re-enables interaction and clears the lock overlay. |
| `:ApplyResponsive(bp, state)` | method | Adjusts height and padding for `"desktop"`, `"compact"`, or `"mobile"`. |
| `:Destroy()` | method | Destroys GUI instances and disconnects all listeners. |

---

## ConfigManager

Accessed via `Window.Config` or created standalone via `Obsidian:CreateConfigManager(folder)`.

Uses executor filesystem APIs (`isfolder`, `makefolder`, `writefile`, `readfile`, `isfile`, `listfiles`, `delfile`) when available, and falls back to an in-memory store in Roblox Studio.

### Serialization Formats

| Luau Type | Serialized JSON Shape |
| --- | --- |
| `boolean`, `number`, `string`, array | Stored directly as JSON values (multi-select `Dropdown` stores an array of selected values). |
| `Color3` | `{ __type = "Color3", r = number, g = number, b = number }` |
| `Enum.KeyCode` | `{ __type = "KeyCode", name = string }` |

### Methods

| Method | Signature | Description |
| --- | --- | --- |
| `:Save` | `(name: string) -> boolean, string?` | Serializes all registered flags and writes `<folder>/<name>.json`. |
| `:Load` | `(name: string) -> boolean, string?` | Reads and deserializes `<folder>/<name>.json`, applying values to matching flags. |
| `:Delete` | `(name: string) -> boolean, string?` | Deletes `<folder>/<name>.json`. |
| `:List` | `() -> { string }` | Returns an array of saved profile names (without `.json`). |
| `:Exists` | `(name: string) -> boolean` | Checks whether a profile exists. |
| `:SetAutoLoad` | `(nameOrNil: string?)` | Sets (or clears when `nil`) the profile loaded by `:LoadAuto()`. |
| `:GetAutoLoad` | `() -> string?` | Returns the configured auto-load profile name, if any. |
| `:LoadAuto` | `() -> boolean, string?` | Loads the configured auto-load profile if set. |
| `:AttachAutoSave` | `(name: string, debounceSec?: number) -> () -> ()` | Watches registered flags and debounces automatic saves to `name`. Returns a disconnect function. |
| `:SetFolder` | `(path: string)` | Changes the storage folder path. |
| `:Serialize` | `() -> table` | Returns the current serialized flag payload as a Luau table. |
| `:Deserialize` | `(data: table)` | Applies a previously serialized table to matching registered flags. |

---

## Flags

Every component given a `Flag = "UniqueKey"` is automatically stored in `Obsidian.Flags["UniqueKey"]` (also accessible via `Window.Flags["UniqueKey"]`).

```lua
local speed = Obsidian.Flags.WalkSpeed:Get()
Obsidian.Flags.WalkSpeed:Set(32)         -- updates UI & fires Callback
Obsidian.Flags.WalkSpeed:Set(32, true)   -- updates UI silently
```

---

## Notifications

Available as `Obsidian:Notify(opts)` and `Window:Notify(opts)`.

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `Title` | `string` | `""` | Bold toast heading. |
| `Content` | `string` | `""` | Wrapped notification body text. |
| `Duration` | `number?` | `4` | Seconds before auto-dismiss (animated progress bar). |
| `Type` | `string?` | `"Info"` | `"Info"` \| `"Success"` \| `"Warning"` \| `"Danger"`. |
| `Icon` | `string?` | type default | Optional built-in icon name or `rbxassetid://` string. |

Click any toast to dismiss it immediately. Up to 4 toasts display simultaneously in the bottom-right corner (adapted safely for narrow mobile viewports).

---

## Theme (`Obsidian.Theme`)

| Member | Signature / Type | Description |
| --- | --- | --- |
| `Current` | `table<string, Color3>` | Live token dictionary of the active theme. |
| `Changed` | `Signal` | Fires with the new theme table whenever theme tokens change. |
| `Get` | `(tokenName: string) -> Color3` | Returns the active `Color3` for `tokenName`. |
| `Bind` | `(inst: Instance, propMap: table, janitor?: Janitor) -> conn` | Binds instance properties to token names or `(theme) -> Color3` functions; updates live on `Changed`. |
| `SetTheme` | `(nameOrTable: string \| table)` | Switches to a named preset or custom token table. |
| `SetAccent` | `(color3: Color3)` | Overrides `Accent` live. |
| `Override` | `(partialTable: table)` | Merges partial token overrides into the active theme and fires `Changed`. |
| `RegisterPreset` | `(name: string, tokenTable: table)` | Registers a custom named preset for `SetTheme`. |
| `GetPresets` | `() -> { string }` | Returns a sorted array of registered preset names. |
| `Hex` | `(str: string) -> Color3` | Parses `#RRGGBB` (or `RRGGBB`) into a `Color3`. |
| `ToHex` | `(color3: Color3) -> string` | Converts a `Color3` into `"#RRGGBB"`. |

See [responsiveness-and-theming.md](responsiveness-and-theming.md) for the full 16-token palette table and preset list.

---

## Icons (`Obsidian.Icons`)

| Method | Signature | Description |
| --- | --- | --- |
| `Register` | `(name: string, def: any)` | Registers or overrides a custom named icon definition. |
| `Create` | `(icon: string, props?: table, parent?: Instance) -> GuiObject` | Renders a built-in icon name, `rbxassetid://` URI, or numeric asset ID string. |
| `SetColor` | `(inst: GuiObject, color3: Color3)` | Updates the color of a created icon instance. |
| `List` | `() -> { string }` | Returns all registered built-in and custom icon names. |

Built-in icons include: `home`, `farming`, `wheat`, `combat`, `swords`, `target`, `teleport`, `map`, `pin`, `settings`, `sliders`, `search`, `minimize`, `close`, `x`, `check`, `chevronDown`, `chevronRight`, `bell`, `info`, `warning`, `danger`, `success`, `save`, `folder`, `trash`, `lock`, `unlock`, `key`, `palette`, `refresh`, `plus`, `minus`, `eye`, `zap`, `shield`, `star`, `user`, `code`, `menu`, `grip`.

---

## Responsive (`Window.Responsive`)

Tracks `CurrentCamera.ViewportSize`, camera swaps, and `GuiService:GetGuiInset()`.

| State Field | Type | Description |
| --- | --- | --- |
| `Breakpoint` | `"desktop" \| "compact" \| "mobile"` | Active layout tier. |
| `Width` / `Height` | `number` | Effective dimensions used for classification. |
| `ViewportSize` | `Vector2` | Current camera viewport size. |
| `GuiInset` | `Vector2` | Top-left GUI inset offset. |
| `IsLandscapeCompact` | `boolean` | `true` when `height <= 360 and width >= 400`. |
| `IsMobileDevice` | `boolean` | `true` when touch-enabled without keyboard. |
| `TouchRowHeight` | `number` | `44` on `mobile`, `36` otherwise. |
| `ContentColumns` | `number` | `2` on `desktop`, `1` otherwise. |
