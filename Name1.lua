-- @module
-- Vespera UI | Built by Nyz
-- Vespera UI | Inspired by Obsidian UI, WindUI, Fluent UI, Rayfield & Rayfield Gen 2
-- Place as a ModuleScript (require it from a LocalScript), or paste into a LocalScript to run the instant demo.

--==================================================================--
-- 1. CORE ARCHITECTURE, FONTS, CLEANUP, EXTENSIONS, THEMES, ICONS
--==================================================================--

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

local Library = {
	Version = "1.0.0",
	Flags = {},
	Options = {},
	Windows = {},
	Themes = {},
	Components = {},
	Hooks = {},
	Overrides = {},
	Extensions = {},
	Commands = {},
	_flagSetters = {},
	_themed = {},
	_keybinds = {},
	_destroyed = false,
}
Library.__index = Library

-- Cleanup registry: every connection / tween / instance is tracked here.
local Cleanup = { _conns = {}, _tweens = {}, _insts = {} }

function Cleanup.Conn(conn)
	table.insert(Cleanup._conns, conn)
	return conn
end

function Cleanup.Inst(inst)
	table.insert(Cleanup._insts, inst)
	return inst
end

function Cleanup.All()
	for _, c in ipairs(Cleanup._conns) do
		pcall(function() c:Disconnect() end)
	end
	for tw in pairs(Cleanup._tweens) do
		pcall(function() tw:Cancel() end)
	end
	for _, i in ipairs(Cleanup._insts) do
		pcall(function() i:Destroy() end)
	end
	table.clear(Cleanup._conns)
	table.clear(Cleanup._tweens)
	table.clear(Cleanup._insts)
end

-- Minimal signal
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ _h = {} }, Signal)
end
function Signal:Connect(fn)
	local h = { fn = fn }
	table.insert(self._h, h)
	return {
		Disconnect = function()
			local i = table.find(self._h, h)
			if i then table.remove(self._h, i) end
		end,
	}
end
function Signal:Fire(...)
	for _, h in ipairs(table.clone(self._h)) do
		task.spawn(h.fn, ...)
	end
end

-- Device context & font detection
local Device = {}
do
	local ok, platform = pcall(function() return UserInputService:GetPlatform() end)
	Device.Platform = ok and platform or Enum.Platform.None
	Device.Touch = UserInputService.TouchEnabled
	Device.Keyboard = UserInputService.KeyboardEnabled
	Device.TenFoot = false
	pcall(function() Device.TenFoot = GuiService:IsTenFootInterface() end)
	Device.Mobile = Device.Touch and not Device.Keyboard
	Device.TextSize = Device.TenFoot and 18 or (Device.Mobile and 14 or 13)

	local function tryFont(path, weight)
		local ok2, f = pcall(function() return Font.new(path, weight, Enum.FontStyle.Normal) end)
		if ok2 and f then return f end
		return nil
	end
	local function enumFont(e)
		local ok2, f = pcall(function() return Font.fromEnum(e) end)
		if ok2 and f then return f end
		return nil
	end
	local fam = "rbxasset://fonts/families/GothamSSm.json"
	Device.Regular = tryFont(fam, Enum.FontWeight.Regular) or enumFont(Enum.Font.SourceSans) or Font.fromEnum(Enum.Font.Legacy)
	Device.Medium = tryFont(fam, Enum.FontWeight.Medium) or Device.Regular
	Device.Bold = tryFont(fam, Enum.FontWeight.Bold) or enumFont(Enum.Font.SourceSansBold) or Device.Regular
	Device.Mono = enumFont(Enum.Font.RobotoMono) or enumFont(Enum.Font.Code) or Device.Regular
end
Library.Device = Device

-- Extension / fork registry
local HOOK_EVENTS = { "OnWindowCreated", "OnTabSelected", "OnThemeChanged", "OnFlagChanged", "OnDestroy" }
for _, name in ipairs(HOOK_EVENTS) do
	Library.Hooks[name] = {}
end

function Library:Hook(event, fn)
	assert(self.Hooks[event], "Unknown hook event: " .. tostring(event))
	assert(type(fn) == "function", "Hook expects a function")
	table.insert(self.Hooks[event], fn)
	return function()
		local i = table.find(self.Hooks[event], fn)
		if i then table.remove(self.Hooks[event], i) end
	end
end

function Library:_fire(event, ...)
	local list = self.Hooks[event]
	if not list then return end
	for _, fn in ipairs(table.clone(list)) do
		local ok, err = pcall(fn, ...)
		if not ok then warn("[Vespera] hook " .. event .. " failed: " .. tostring(err)) end
	end
end

function Library:Override(name, fn)
	assert(type(name) == "string" and type(fn) == "function", "Override(name, fn)")
	local previous = self.Overrides[name]
	self.Overrides[name] = fn
	return previous
end

function Library:RegisterComponent(name, factory)
	assert(type(name) == "string" and type(factory) == "function", "RegisterComponent(name, factory)")
	self.Components[name] = factory
	return factory
end

function Library:RegisterTheme(name, tokens)
	assert(type(name) == "string" and type(tokens) == "table", "RegisterTheme(name, tokens)")
	local base = self.Themes["Vespera Stone"]
	local full = {}
	for k, v in pairs(base or {}) do full[k] = v end
	for k, v in pairs(tokens) do full[k] = v end
	self.Themes[name] = full
	return full
end

function Library:Extend(def)
	assert(type(def) == "table" and def.Name, "Extend({ Name = ... })")
	self.Extensions[def.Name] = def
	if def.Themes then
		for n, t in pairs(def.Themes) do self:RegisterTheme(n, t) end
	end
	if def.Components then
		for n, f in pairs(def.Components) do self:RegisterComponent(n, f) end
	end
	if def.Hooks then
		for e, fn in pairs(def.Hooks) do self:Hook(e, fn) end
	end
	if def.Overrides then
		for n, fn in pairs(def.Overrides) do self:Override(n, fn) end
	end
	if type(def.Init) == "function" then
		local ok, err = pcall(def.Init, self)
		if not ok then warn("[Vespera] extension init failed: " .. tostring(err)) end
	end
	return def
end

-- Themes
local function C(hex) return Color3.fromHex(hex) end
Library.Themes["Vespera Stone"] = {
	Background = C("1E1D1B"), Surface = C("262522"), SurfaceAlt = C("2F2E2A"), Stroke = C("3E3C37"),
	Text = C("EAE6DD"), SubText = C("9C978B"), Accent = C("D9A441"), AccentText = C("1E1D1B"),
	Good = C("7FB77E"), Warn = C("E0B050"), Bad = C("D26B5E"), Info = C("6FA8B4"),
}
Library.Themes["Vespera Dark"] = {
	Background = C("191A1C"), Surface = C("212325"), SurfaceAlt = C("2A2C2F"), Stroke = C("383B3F"),
	Text = C("E6E8EA"), SubText = C("8E949A"), Accent = C("5FA8A0"), AccentText = C("14201E"),
	Good = C("7FB77E"), Warn = C("E0B050"), Bad = C("D26B5E"), Info = C("6FA8B4"),
}
Library.Themes["Obsidian"] = {
	Background = C("0F0F10"), Surface = C("171718"), SurfaceAlt = C("202022"), Stroke = C("303033"),
	Text = C("F0F0F0"), SubText = C("85858A"), Accent = C("C8C8CC"), AccentText = C("0F0F10"),
	Good = C("6DB36D"), Warn = C("DDAA44"), Bad = C("CC5F55"), Info = C("6AA0B0"),
}
Library.Themes["Midnight Slate"] = {
	Background = C("14181F"), Surface = C("1B212B"), SurfaceAlt = C("242C38"), Stroke = C("334055"),
	Text = C("DDE4EE"), SubText = C("8392A8"), Accent = C("7A9CC6"), AccentText = C("101620"),
	Good = C("74B38A"), Warn = C("D9B15A"), Bad = C("CC6A66"), Info = C("6EA6C0"),
}
Library.Themes["Carbon"] = {
	Background = C("141414"), Surface = C("1C1C1C"), SurfaceAlt = C("262626"), Stroke = C("363636"),
	Text = C("ECECEC"), SubText = C("8A8A8A"), Accent = C("C9743A"), AccentText = C("141414"),
	Good = C("77B077"), Warn = C("DDAA44"), Bad = C("CF6459"), Info = C("6AA3B3"),
}
Library.Themes["Nordic"] = {
	Background = C("242933"), Surface = C("2B313D"), SurfaceAlt = C("343B49"), Stroke = C("444D5E"),
	Text = C("E5E9F0"), SubText = C("97A1B3"), Accent = C("88C0A8"), AccentText = C("1F252E"),
	Good = C("A3BE8C"), Warn = C("EBCB8B"), Bad = C("BF616A"), Info = C("81A1C1"),
}
Library.Themes["Frost Light"] = {
	Background = C("F1F0EC"), Surface = C("FAF9F6"), SurfaceAlt = C("E6E4DE"), Stroke = C("CFCBC2"),
	Text = C("23221F"), SubText = C("6B675E"), Accent = C("B07A1E"), AccentText = C("FAF9F6"),
	Good = C("3F8A4B"), Warn = C("A8741A"), Bad = C("B5473A"), Info = C("2F7684"),
}
Library.ThemeName = "Vespera Stone"
Library.Theme = Library.Themes["Vespera Stone"]

-- Lucide spritesheet atlas. Offsets are computed from list order on a grid.
-- Configure the asset id of your spritesheet with Library.Icons:Configure({ AssetId = "rbxassetid://..." }).
local Icons = {
	AssetId = "",
	CellSize = 48,
	Columns = 16,
	Aliases = {
		gear = "settings", cog = "settings", close = "x", tick = "check", search_icon = "search",
		bin = "trash", delete = "trash-2", reload = "refresh-cw", warning = "alert-triangle",
		error = "x-circle", success = "check-circle", dashboard = "layout-dashboard", person = "user",
	},
	Names = {
		"home", "layout-dashboard", "sliders", "sliders-horizontal", "toggle-left", "toggle-right", "check", "x",
		"plus", "minus", "search", "settings", "key", "key-round", "lock", "unlock",
		"shield", "shield-check", "eye", "eye-off", "terminal", "code", "code-2", "file-code",
		"folder", "folder-open", "save", "download", "upload", "copy", "clipboard", "trash",
		"trash-2", "refresh-cw", "rotate-ccw", "bell", "alert-triangle", "alert-circle", "info", "check-circle",
		"x-circle", "user", "users", "user-check", "activity", "cpu", "gauge", "zap",
		"flame", "layers", "box", "package", "compass", "crosshair", "target", "filter",
		"list", "chevron-down", "chevron-up", "chevron-left", "chevron-right", "chevrons-up-down", "arrow-right", "external-link",
		"link", "globe", "wifi", "clock", "timer", "calendar", "star", "heart",
		"bookmark", "tag", "hash", "command", "play", "pause", "square", "volume-2",
		"volume-x", "sun", "moon", "palette", "droplet", "maximize-2", "minimize-2", "move",
		"grip-vertical", "more-horizontal", "more-vertical", "arrow-left", "arrow-up", "arrow-down", "arrow-up-right", "arrow-down-left",
		"menu", "grid", "list-checks", "list-filter", "table", "database", "server", "hard-drive",
		"monitor", "smartphone", "tablet", "keyboard", "mouse", "mouse-pointer", "gamepad-2", "headphones",
		"mic", "camera", "image", "video", "music", "film", "file", "file-text",
		"file-plus", "file-minus", "file-check", "file-search", "files", "archive", "inbox", "send",
		"mail", "message-square", "message-circle", "phone", "share", "share-2", "at-sign", "paperclip",
		"edit", "edit-2", "edit-3", "pen-tool", "pencil", "eraser", "scissors", "ruler",
		"wrench", "hammer", "tool", "puzzle", "plug", "power", "battery", "bluetooth",
		"cloud", "cloud-off", "map", "map-pin", "navigation", "flag", "award", "trophy",
		"gift", "shopping-cart", "credit-card", "dollar-sign", "percent", "trending-up", "trending-down", "bar-chart",
		"bar-chart-2", "pie-chart", "line-chart", "circle", "circle-dot", "triangle", "hexagon", "octagon",
		"help-circle", "life-buoy", "book", "book-open", "graduation-cap", "lightbulb", "rocket", "sparkles",
		"wand", "bug", "git-branch", "git-commit", "git-merge", "git-pull-request", "braces", "brackets",
		"binary", "variable", "regex", "text", "type", "bold", "italic", "underline",
		"align-left", "align-center", "align-right", "indent", "outdent", "log-in", "log-out", "history",
	},
	_index = {},
}
for i, n in ipairs(Icons.Names) do Icons._index[n] = i end

function Icons:Configure(opts)
	if type(opts) ~= "table" then return end
	if opts.AssetId then self.AssetId = opts.AssetId end
	if opts.CellSize then self.CellSize = opts.CellSize end
	if opts.Columns then self.Columns = opts.Columns end
end

function Icons:HasIcon(name)
	if type(name) ~= "string" then return false end
	name = self.Aliases[name] or name
	return self._index[name] ~= nil
end

function Icons:GetIcon(name)
	if type(name) ~= "string" then return nil end
	name = self.Aliases[name] or name
	local idx = self._index[name]
	if not idx or self.AssetId == "" then return nil end
	local col = (idx - 1) % self.Columns
	local row = math.floor((idx - 1) / self.Columns)
	return {
		Image = self.AssetId,
		ImageRectOffset = Vector2.new(col * self.CellSize, row * self.CellSize),
		ImageRectSize = Vector2.new(self.CellSize, self.CellSize),
	}
end

-- Returns true when the icon was applied; hides the image otherwise.
function Icons:ApplyIcon(img, name)
	local data = self:GetIcon(name)
	if data then
		img.Image = data.Image
		img.ImageRectOffset = data.ImageRectOffset
		img.ImageRectSize = data.ImageRectSize
		img.Visible = true
		return true
	end
	if type(name) == "string" and name:find("rbxassetid://", 1, true) then
		img.Image = name
		img.ImageRectOffset = Vector2.zero
		img.ImageRectSize = Vector2.zero
		img.Visible = true
		return true
	end
	img.Visible = false
	return false
end
Library.Icons = Icons

--==================================================================--
-- 2. WINDOW SHELL, SIDEBAR, SEARCH, FLOATING TOGGLE, DRAG/RESIZE,
--    ACCESS GATE, NOTIFICATIONS, HUDS, DIALOGS, COMMAND PALETTE
--==================================================================--

local Util = {}

local TWEEN_EASE = Enum.EasingStyle.Quint
local TWEEN_DIR = Enum.EasingDirection.Out

function Util.New(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else inst[k] = v end
	end
	for _, child in ipairs(children or {}) do child.Parent = inst end
	if parent then inst.Parent = parent end
	return inst
end

function Util.Tween(inst, props, duration, style, dir)
	if not inst or not inst.Parent then
		for k, v in pairs(props) do pcall(function() inst[k] = v end) end
		return nil
	end
	local info = TweenInfo.new(duration or 0.18, style or TWEEN_EASE, dir or TWEEN_DIR)
	local tw = TweenService:Create(inst, info, props)
	Cleanup._tweens[tw] = true
	tw.Completed:Once(function() Cleanup._tweens[tw] = nil end)
	tw:Play()
	return tw
end

function Util.Corner(parent, radius)
	return Util.New("UICorner", { CornerRadius = UDim.new(0, radius or 5), Parent = parent })
end

function Util.Stroke(parent, color, transparency)
	return Util.New("UIStroke", {
		Color = color or Library.Theme.Stroke, Thickness = 1, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent,
	})
end

function Util.Pad(parent, t, r, b, l)
	return Util.New("UIPadding", {
		PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or t or 0),
		PaddingBottom = UDim.new(0, b or t or 0), PaddingLeft = UDim.new(0, l or r or t or 0), Parent = parent,
	})
end

function Util.List(parent, padding, dir, halign, valign)
	return Util.New("UIListLayout", {
		Padding = UDim.new(0, padding or 0), FillDirection = dir or Enum.FillDirection.Vertical,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = parent,
	})
end

function Util.Frame(props, children)
	props.BorderSizePixel = 0
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 0 end
	return Util.New("Frame", props, children)
end

function Util.Label(props)
	props.BackgroundTransparency = 1
	props.BorderSizePixel = 0
	props.FontFace = props.FontFace or Device.Regular
	props.TextSize = props.TextSize or Device.TextSize
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center
	return Util.New("TextLabel", props)
end

function Util.Button(props)
	props.BorderSizePixel = 0
	props.AutoButtonColor = false
	props.Text = props.Text or ""
	props.FontFace = props.FontFace or Device.Medium
	props.TextSize = props.TextSize or Device.TextSize
	return Util.New("TextButton", props)
end

function Util.Image(props)
	props.BackgroundTransparency = 1
	props.BorderSizePixel = 0
	return Util.New("ImageLabel", props)
end

function Util.Clamp2(v, lo, hi)
	return Vector2.new(math.clamp(v.X, lo.X, hi.X), math.clamp(v.Y, lo.Y, hi.Y))
end

function Util.Viewport()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end
Util.IsPointer, Util.IsMove = isPointer, isMove

-- Pointer drag: moves `target` (AnchorPoint 0,0, offset positioned) when `handle` is dragged.
function Util.Drag(handle, target, bounds)
	local state = { dragging = false, moved = false }
	local startPointer, startPos
	Cleanup.Conn(handle.InputBegan:Connect(function(input)
		if not isPointer(input) then return end
		state.dragging, state.moved = true, false
		startPointer = Vector2.new(input.Position.X, input.Position.Y)
		startPos = Vector2.new(target.Position.X.Offset, target.Position.Y.Offset)
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then state.dragging = false end
		end)
	end))
	Cleanup.Conn(UserInputService.InputChanged:Connect(function(input)
		if not state.dragging or not isMove(input) then return end
		local delta = Vector2.new(input.Position.X, input.Position.Y) - startPointer
		if delta.Magnitude > 4 then state.moved = true end
		if not state.moved then return end
		local screen = Util.Viewport()
		local size = target.AbsoluteSize
		local want = startPos + delta
		local lo = Vector2.new(-size.X + 60, 0)
		local hi = Vector2.new(screen.X - 60, math.max(0, screen.Y - 40))
		if bounds == "inside" then
			lo = Vector2.new(0, 0)
			hi = Vector2.new(math.max(0, screen.X - size.X), math.max(0, screen.Y - size.Y))
		end
		want = Util.Clamp2(want, lo, hi)
		target.Position = UDim2.fromOffset(want.X, want.Y)
	end))
	return state
end

-- Themed binding -------------------------------------------------------
function Library:Bind(inst, map)
	for prop, token in pairs(map) do
		local value
		if type(token) == "function" then value = token(self.Theme) else value = self.Theme[token] end
		if value ~= nil then pcall(function() inst[prop] = value end) end
	end
	table.insert(self._themed, { inst = inst, map = map })
	return inst
end

function Library:SetTheme(name)
	local theme = self.Themes[name]
	if not theme then return false end
	self.Theme, self.ThemeName = theme, name
	local alive = {}
	for _, entry in ipairs(self._themed) do
		if entry.inst and entry.inst.Parent then
			table.insert(alive, entry)
			local props = {}
			for prop, token in pairs(entry.map) do
				local value
				if type(token) == "function" then value = token(theme) else value = theme[token] end
				if value ~= nil then props[prop] = value end
			end
			Util.Tween(entry.inst, props, 0.25)
		end
	end
	self._themed = alive
	self:_fire("OnThemeChanged", name, theme)
	return true
end

function Library:ThemeNames()
	local out = {}
	for n in pairs(self.Themes) do table.insert(out, n) end
	table.sort(out)
	return out
end

-- Root GUI and container resolution ------------------------------------
function Library:_ensureGui()
	if self._gui and self._gui.Parent then return self._gui end
	local gui = Instance.new("ScreenGui")
	gui.Name = "VesperaUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 100
	gui.IgnoreGuiInset = true
	local parented = pcall(function() gui.Parent = game:GetService("CoreGui") end)
	if not parented or not gui.Parent then
		local pg = LocalPlayer and (LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10))
		gui.Parent = pg
	end
	Cleanup.Inst(gui)
	self._gui = gui

	self._overlay = Util.Frame({ Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50, Parent = gui })
	self._notifyHolder = Util.Frame({
		Name = "Notifications", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14),
		Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 80, Parent = gui,
	})
	Util.List(self._notifyHolder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	self._tooltip = Util.Frame({ Visible = false, Size = UDim2.fromOffset(10, 22), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 90, Parent = gui })
	Util.Corner(self._tooltip, 4)
	Util.Stroke(self._tooltip)
	self:Bind(self._tooltip, { BackgroundColor3 = "SurfaceAlt" })
	Util.Pad(self._tooltip, 0, 8, 0, 8)
	self._tooltipLabel = Util.Label({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 12, ZIndex = 91, Parent = self._tooltip })
	self:Bind(self._tooltipLabel, { TextColor3 = "Text" })
	return gui
end

function Library:AttachTooltip(inst, textFn)
	self:_ensureGui()
	Cleanup.Conn(inst.MouseEnter:Connect(function()
		local text = type(textFn) == "function" and textFn() or textFn
		if not text or text == "" then return end
		self._tooltipLabel.Text = text
		local p = inst.AbsolutePosition
		self._tooltip.Position = UDim2.fromOffset(p.X + inst.AbsoluteSize.X + 8, p.Y + inst.AbsoluteSize.Y / 2 - 11)
		self._tooltip.Visible = true
	end))
	Cleanup.Conn(inst.MouseLeave:Connect(function() self._tooltip.Visible = false end))
end

-- Notifications ---------------------------------------------------------
function Library:Notify(opts)
	if self.Overrides.Notify then return self.Overrides.Notify(self, opts) end
	opts = type(opts) == "table" and opts or { Content = tostring(opts) }
	self:_ensureGui()
	local kind = opts.Type or "Info"
	local tokenFor = { Info = "Info", Success = "Good", Warn = "Warn", Error = "Bad" }
	local accentToken = tokenFor[kind] or "Accent"
	local duration = opts.Duration or 4

	local card = Util.New("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
		GroupTransparency = 1, Parent = self._notifyHolder,
	})
	Util.Corner(card, 6)
	Util.Stroke(card)
	self:Bind(card, { BackgroundColor3 = "Surface" })
	local bar = Util.Frame({ Size = UDim2.new(0, 3, 1, 0), Parent = card })
	self:Bind(bar, { BackgroundColor3 = accentToken })
	local inner = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = card })
	Util.Pad(inner, 10, 12, 14, 14)
	Util.List(inner, 3)
	local title = Util.Label({
		Text = opts.Title or kind, FontFace = Device.Bold, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1, Parent = inner,
	})
	self:Bind(title, { TextColor3 = "Text" })
	local body = Util.Label({
		Text = opts.Content or "", TextWrapped = true, TextColor3 = self.Theme.SubText, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = inner,
	})
	self:Bind(body, { TextColor3 = "SubText" })
	local track = Util.Frame({ Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundTransparency = 0.6, Parent = card })
	self:Bind(track, { BackgroundColor3 = "Stroke" })
	local fill = Util.Frame({ Size = UDim2.fromScale(1, 1), Parent = track })
	self:Bind(fill, { BackgroundColor3 = accentToken })

	Util.Tween(card, { GroupTransparency = 0 }, 0.25)
	Util.Tween(fill, { Size = UDim2.fromScale(0, 1) }, duration, Enum.EasingStyle.Linear)
	local closed = false
	local function close()
		if closed then return end
		closed = true
		local tw = Util.Tween(card, { GroupTransparency = 1 }, 0.22)
		if tw then tw.Completed:Wait() end
		card:Destroy()
	end
	task.delay(duration, close)
	local hit = Util.Button({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = card })
	hit.MouseButton1Click:Connect(close)
	return { Close = close }
end

-- Dialog -----------------------------------------------------------------
function Library:Dialog(opts)
	if self.Overrides.Dialog then return self.Overrides.Dialog(self, opts) end
	opts = opts or {}
	self:_ensureGui()
	local backdrop = Util.Button({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 60, Parent = self._overlay })
	Util.Tween(backdrop, { BackgroundTransparency = 0.45 }, 0.2)
	local box = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 61, Parent = backdrop,
	})
	Util.Corner(box, 9)
	Util.Stroke(box)
	self:Bind(box, { BackgroundColor3 = "Surface" })
	Util.Pad(box, 16)
	Util.List(box, 10)
	local head = Util.Label({ Text = opts.Title or "Notice", FontFace = Device.Bold, TextSize = Device.TextSize + 2, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, ZIndex = 62, Parent = box })
	self:Bind(head, { TextColor3 = "Text" })
	local msg = Util.Label({
		Text = opts.Content or "", TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, ZIndex = 62, Parent = box,
	})
	self:Bind(msg, { TextColor3 = "SubText" })
	local row = Util.Frame({ Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 3, ZIndex = 62, Parent = box })
	Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
	local function close()
		local tw = Util.Tween(box, { GroupTransparency = 1 }, 0.15)
		Util.Tween(backdrop, { BackgroundTransparency = 1 }, 0.15)
		task.delay(0.17, function() backdrop:Destroy() end)
		return tw
	end
	local buttons = opts.Buttons or { { Name = "OK", Primary = true } }
	for i, def in ipairs(buttons) do
		local b = Util.Button({ Text = def.Name or "OK", Size = UDim2.fromOffset(90, 30), LayoutOrder = i, ZIndex = 63, Parent = row })
		Util.Corner(b, 5)
		if def.Primary then
			self:Bind(b, { BackgroundColor3 = "Accent", TextColor3 = "AccentText" })
		else
			self:Bind(b, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text" })
			Util.Stroke(b)
		end
		b.MouseButton1Click:Connect(function()
			close()
			if def.Callback then task.spawn(def.Callback) end
		end)
	end
	Util.Tween(box, { GroupTransparency = 0 }, 0.2)
	return { Close = close }
end

-- Watermark and keybind HUDs -------------------------------------------
function Library:Watermark(opts)
	opts = opts or {}
	self:_ensureGui()
	local hud = Util.Frame({ Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(10, 26), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 70, Parent = self._gui })
	Util.Corner(hud, 5)
	Util.Stroke(hud)
	self:Bind(hud, { BackgroundColor3 = "Surface" })
	Util.Pad(hud, 0, 10, 0, 10)
	local label = Util.Label({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 12, ZIndex = 71, Parent = hud, Text = "" })
	self:Bind(label, { TextColor3 = "Text" })
	Util.Drag(hud, hud, "inside")
	local conn
	local frames, acc = 0, 0
	local title = opts.Title or "Vespera"
	local function render(fps)
		local ping = 0
		pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
		label.Text = string.format("%s  |  %d fps  |  %d ms  |  %s", title, fps, ping, os.date("%H:%M"))
	end
	local api = {}
	function api:SetVisible(v)
		hud.Visible = v
		if v and not conn then
			render(60)
			conn = RunService.Heartbeat:Connect(function(dt)
				frames += 1
				acc += dt
				if acc >= 0.5 then
					render(math.floor(frames / acc + 0.5))
					frames, acc = 0, 0
				end
			end)
			Cleanup.Conn(conn)
		elseif not v and conn then
			conn:Disconnect()
			conn = nil
		end
	end
	function api:Destroy() self:SetVisible(false) hud:Destroy() end
	api:SetVisible(opts.Visible ~= false)
	return api
end

function Library:KeybindList()
	self:_ensureGui()
	if self._kbHud then return self._kbHud end
	local hud = Util.Frame({
		Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(170, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 70, Parent = self._gui,
	})
	Util.Corner(hud, 5)
	Util.Stroke(hud)
	self:Bind(hud, { BackgroundColor3 = "Surface" })
	Util.Pad(hud, 6)
	Util.List(hud, 2)
	local head = Util.Label({ Text = "Keybinds", FontFace = Device.Bold, TextSize = 12, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 0, ZIndex = 71, Parent = hud })
	self:Bind(head, { TextColor3 = "Accent" })
	Util.Drag(hud, hud, "inside")
	local rows = {}
	local api = { Frame = hud }
	function api:Refresh()
		for _, r in pairs(rows) do r:Destroy() end
		table.clear(rows)
		local n = 0
		for _, kb in pairs(Library._keybinds) do
			if kb.Key ~= nil then
				n += 1
				local r = Util.Label({
					Text = string.format("%s  [%s]%s", kb.Name, Library._keyDisplay(kb.Key), kb.Active and "  •" or ""), TextSize = 12,
					Size = UDim2.new(1, 0, 0, 16), LayoutOrder = n, ZIndex = 71, Parent = hud,
				})
				r.TextColor3 = kb.Active and Library.Theme.Accent or Library.Theme.SubText
				table.insert(rows, r)
			end
		end
		hud.Visible = n > 0 and api.Enabled ~= false
	end
	function api:SetVisible(v) api.Enabled = v hud.Visible = v and next(Library._keybinds) ~= nil end
	self._kbHud = api
	api:Refresh()
	return api
end

function Library:_refreshKeybinds()
	if self._kbHud then self._kbHud:Refresh() end
end

-- Command palette --------------------------------------------------------
function Library:RegisterCommand(def)
	assert(type(def) == "table" and def.Name and type(def.Callback) == "function", "RegisterCommand({ Name, Callback })")
	self.Commands[def.Name] = def
	return def
end

function Library:OpenPalette()
	if self._paletteOpen then return end
	self._paletteOpen = true
	self:_ensureGui()
	local backdrop = Util.Button({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 60, Parent = self._overlay })
	local box = Util.Frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Size = UDim2.fromOffset(420, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 61, Parent = backdrop })
	Util.Corner(box, 8)
	Util.Stroke(box)
	self:Bind(box, { BackgroundColor3 = "Surface" })
	Util.Pad(box, 8)
	Util.List(box, 6)
	local input = Util.New("TextBox", {
		Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 0, BorderSizePixel = 0, PlaceholderText = "Type a command…", Text = "",
		ClearTextOnFocus = false, FontFace = Device.Regular, TextSize = Device.TextSize, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 62, LayoutOrder = 1, Parent = box,
	})
	Util.Corner(input, 5)
	Util.Pad(input, 0, 10, 0, 10)
	self:Bind(input, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
	local list = Util.New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.None, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 62, LayoutOrder = 2, Parent = box,
	})
	Util.List(list, 2)
	local function close()
		self._paletteOpen = false
		backdrop:Destroy()
	end
	local shown = {}
	local function rebuild()
		for _, b in ipairs(shown) do b:Destroy() end
		table.clear(shown)
		local q = input.Text:lower()
		local names = {}
		for n in pairs(self.Commands) do
			if q == "" or n:lower():find(q, 1, true) then table.insert(names, n) end
		end
		table.sort(names)
		for i, n in ipairs(names) do
			if i > 8 then break end
			local def = self.Commands[n]
			local b = Util.Button({ Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, Text = "", ZIndex = 63, LayoutOrder = i, Parent = list })
			Util.Corner(b, 4)
			local l = Util.Label({ Text = n .. (def.Desc and ("   —   " .. def.Desc) or ""), Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), ZIndex = 64, Parent = b })
			self:Bind(l, { TextColor3 = "Text" })
			b.MouseEnter:Connect(function() b.BackgroundTransparency = 0 b.BackgroundColor3 = self.Theme.SurfaceAlt end)
			b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
			b.MouseButton1Click:Connect(function() close() task.spawn(def.Callback) end)
			table.insert(shown, b)
		end
		list.Size = UDim2.new(1, 0, 0, math.min(#names, 8) * 30)
		return names
	end
	input:GetPropertyChangedSignal("Text"):Connect(rebuild)
	input.FocusLost:Connect(function(enter)
		if enter then
			local names = rebuild()
			local first = names[1] and self.Commands[names[1]]
			close()
			if first then task.spawn(first.Callback) end
		end
	end)
	backdrop.MouseButton1Click:Connect(close)
	rebuild()
	input:CaptureFocus()
end

--==================================================================--
-- WINDOW
--==================================================================--

local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab
local Page = {}
Page.__index = Page
local Section = {}
Section.__index = Section
Library._Section = Section

function Library:Window(opts)
	if self.Overrides.Window then return self.Overrides.Window(self, opts) end
	opts = opts or {}
	local gui = self:_ensureGui()
	local mobile = Device.Mobile
	local viewport = Util.Viewport()
	local defaultSize = mobile and Vector2.new(math.min(viewport.X - 24, 560), math.min(viewport.Y - 60, 340)) or Vector2.new(720, 470)
	local size = opts.Size and Vector2.new(opts.Size.X.Offset, opts.Size.Y.Offset) or defaultSize
	local minSize = opts.MinSize and Vector2.new(opts.MinSize.X.Offset, opts.MinSize.Y.Offset) or Vector2.new(360, 260)
	local maxSize = opts.MaxSize and Vector2.new(opts.MaxSize.X.Offset, opts.MaxSize.Y.Offset) or Vector2.new(1100, 760)
	size = Util.Clamp2(size, minSize, maxSize)

	local win = setmetatable({
		Library = self, Title = opts.Title or "Vespera", Subtitle = opts.Subtitle or "", Tabs = {}, _items = {},
		ConfigFolder = opts.ConfigFolder or "VesperaUI", MinSize = minSize, MaxSize = maxSize,
		_open = false, _sidebarCollapsed = false, _sidebarForced = nil, _keyPassed = not opts.KeySystem,
		Destroyed = Signal.new(),
	}, Window)
	win.Opts = opts

	local startPos = Vector2.new(math.floor((viewport.X - size.X) / 2), math.floor((viewport.Y - size.Y) / 2))
	local main = Util.New("CanvasGroup", {
		Name = "Main", AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(startPos.X, startPos.Y + 14),
		Size = UDim2.fromOffset(size.X, size.Y), BorderSizePixel = 0, GroupTransparency = 1, Visible = false, Parent = gui,
	})
	Util.Corner(main, 9)
	Util.Stroke(main)
	self:Bind(main, { BackgroundColor3 = "Background" })
	win.Main = main
	win._restPos = UDim2.fromOffset(startPos.X, startPos.Y)

	-- Header
	local header = Util.Frame({ Size = UDim2.new(1, 0, 0, 40), Parent = main })
	self:Bind(header, { BackgroundColor3 = "Surface" })
	local headLine = Util.Frame({ Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), Parent = header })
	self:Bind(headLine, { BackgroundColor3 = "Stroke" })
	local menuBtn = Util.Button({ Size = UDim2.fromOffset(32, 28), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, Text = "≡", TextSize = 18, Parent = header })
	self:Bind(menuBtn, { TextColor3 = "SubText" })
	local titleLbl = Util.Label({ Text = win.Title, FontFace = Device.Bold, TextSize = Device.TextSize + 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(44, 0), Parent = header })
	self:Bind(titleLbl, { TextColor3 = "Text" })
	local subLbl = Util.Label({
		Text = (win.Subtitle ~= "" and win.Subtitle .. "  " or "") .. (opts.Version and ("v" .. opts.Version) or ""),
		TextSize = 11, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = header,
	})
	self:Bind(subLbl, { TextColor3 = "SubText" })
	local headTitles = Util.Frame({ Size = UDim2.new(1, -140, 1, 0), Position = UDim2.fromOffset(44, 0), BackgroundTransparency = 1, Parent = header })
	titleLbl.Parent, subLbl.Parent = headTitles, headTitles
	titleLbl.Position = UDim2.fromOffset(0, 0)
	Util.List(headTitles, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local closeBtn = Util.Button({ Size = UDim2.fromOffset(32, 28), Position = UDim2.new(1, -38, 0, 6), BackgroundTransparency = 1, Text = "✕", TextSize = 14, Parent = header })
	self:Bind(closeBtn, { TextColor3 = "SubText" })
	local cmdBtn = Util.Button({ Size = UDim2.fromOffset(32, 28), Position = UDim2.new(1, -72, 0, 6), BackgroundTransparency = 1, Text = "⌘", TextSize = 15, Parent = header })
	self:Bind(cmdBtn, { TextColor3 = "SubText" })
	for _, b in ipairs({ menuBtn, closeBtn, cmdBtn }) do
		b.MouseEnter:Connect(function() Util.Tween(b, { TextColor3 = self.Theme.Text }, 0.12) end)
		b.MouseLeave:Connect(function() Util.Tween(b, { TextColor3 = self.Theme.SubText }, 0.12) end)
	end
	win.Header = header

	-- Sidebar
	local sidebar = Util.Frame({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(0, 188, 1, -40), ClipsDescendants = true, Parent = main })
	self:Bind(sidebar, { BackgroundColor3 = "Surface" })
	local sideLine = Util.Frame({ Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), Parent = sidebar })
	self:Bind(sideLine, { BackgroundColor3 = "Stroke" })
	local search = Util.New("TextBox", {
		Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 8), BorderSizePixel = 0, PlaceholderText = "Search…", Text = "",
		ClearTextOnFocus = false, FontFace = Device.Regular, TextSize = Device.TextSize - 1, TextXAlignment = Enum.TextXAlignment.Left, Parent = sidebar,
	})
	Util.Corner(search, 5)
	Util.Pad(search, 0, 8, 0, 8)
	self:Bind(search, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
	local tabScroll = Util.New("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar,
	})
	Util.Pad(tabScroll, 0, 8, 8, 8)
	Util.List(tabScroll, 2)
	win.Sidebar, win.TabScroll, win.Search = sidebar, tabScroll, search

	-- Content
	local content = Util.Frame({ Position = UDim2.fromOffset(188, 40), Size = UDim2.new(1, -188, 1, -40), BackgroundTransparency = 1, ClipsDescendants = true, Parent = main })
	win.Content = content

	-- Resize grip
	if opts.Resizable ~= false then
		local grip = Util.Button({ Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -18, 1, -18), BackgroundTransparency = 1, Text = "◢", TextSize = 11, ZIndex = 10, Parent = main })
		self:Bind(grip, { TextColor3 = "SubText" })
		local resizing, startPointer, startSize = false, Vector2.zero, Vector2.zero
		Cleanup.Conn(grip.InputBegan:Connect(function(input)
			if not isPointer(input) then return end
			resizing = true
			startPointer = Vector2.new(input.Position.X, input.Position.Y)
			startSize = Vector2.new(main.AbsoluteSize.X, main.AbsoluteSize.Y)
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then resizing = false end
			end)
		end))
		Cleanup.Conn(UserInputService.InputChanged:Connect(function(input)
			if not resizing or not isMove(input) then return end
			local want = startSize + (Vector2.new(input.Position.X, input.Position.Y) - startPointer)
			want = Util.Clamp2(want, win.MinSize, win.MaxSize)
			main.Size = UDim2.fromOffset(want.X, want.Y)
		end))
	end

	-- Drag by header
	Util.Drag(header, main)
	Cleanup.Conn(header:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
		if win._open then win._restPos = main.Position end
	end))

	-- Adaptive sidebar: collapse into an icon rail when narrow
	function win:SetSidebar(collapsed, force)
		self._sidebarCollapsed = collapsed
		if force then self._sidebarForced = collapsed end
		local w = collapsed and 54 or 188
		Util.Tween(sidebar, { Size = UDim2.new(0, w, 1, -40) }, 0.2)
		Util.Tween(content, { Position = UDim2.fromOffset(w, 40), Size = UDim2.new(1, -w, 1, -40) }, 0.2)
		search.Visible = not collapsed
		tabScroll.Position = UDim2.fromOffset(0, collapsed and 8 or 44)
		tabScroll.Size = UDim2.new(1, 0, 1, collapsed and -8 or -44)
		for _, t in ipairs(self.Tabs) do t:_layoutButton() end
	end
	Cleanup.Conn(main:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local narrow = main.AbsoluteSize.X < 520
		if win._sidebarForced == nil and narrow ~= win._sidebarCollapsed then win:SetSidebar(narrow) end
	end))
	menuBtn.MouseButton1Click:Connect(function() win:SetSidebar(not win._sidebarCollapsed, true) end)
	cmdBtn.MouseButton1Click:Connect(function() self:OpenPalette() end)
	closeBtn.MouseButton1Click:Connect(function() win:Close() end)
	if main.AbsoluteSize.X < 520 or mobile then task.defer(function() win:SetSidebar(main.AbsoluteSize.X < 520) end) end

	-- Live search across tabs and controls
	local function applySearch()
		local q = search.Text:lower()
		for _, item in ipairs(win._items) do
			item.Frame.Visible = q == "" or item.Name:find(q, 1, true) ~= nil
		end
		for _, t in ipairs(win.Tabs) do
			local show = q == "" or t.Name:lower():find(q, 1, true) ~= nil
			if not show then
				for _, item in ipairs(win._items) do
					if item.Tab == t and item.Name:find(q, 1, true) then show = true break end
				end
			end
			t.Button.Visible = show and t.Visible ~= false
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(applySearch)

	-- Floating toggle
	if opts.ShowFloatingButton ~= false then
		local fb = Util.Button({
			Name = "FloatingToggle", Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(18, math.floor(viewport.Y * 0.4)),
			Text = (win.Title:sub(1, 1)):upper(), FontFace = Device.Bold, TextSize = 17, ZIndex = 40, Parent = gui,
		})
		Util.Corner(fb, 21)
		Util.Stroke(fb)
		self:Bind(fb, { BackgroundColor3 = "Surface", TextColor3 = "Accent" })
		local fbDrag = Util.Drag(fb, fb)
		fb.MouseButton1Click:Connect(function()
			if fbDrag.moved then return end
			win:Toggle()
		end)
		fb.MouseEnter:Connect(function() Util.Tween(fb, { BackgroundColor3 = self.Theme.SurfaceAlt }, 0.12) end)
		fb.MouseLeave:Connect(function() Util.Tween(fb, { BackgroundColor3 = self.Theme.Surface }, 0.12) end)
		win.FloatingButton = fb
	end

	-- Open / close (position + transparency only)
	function win:Open()
		if not self._keyPassed then return end
		self._open = true
		main.Visible = true
		main.Position = UDim2.new(self._restPos.X.Scale, self._restPos.X.Offset, self._restPos.Y.Scale, self._restPos.Y.Offset + 14)
		Util.Tween(main, { Position = self._restPos, GroupTransparency = 0 }, 0.3, Enum.EasingStyle.Exponential)
	end
	function win:Close()
		if not self._open then return end
		self._open = false
		self._restPos = main.Position
		local tw = Util.Tween(main, {
			Position = UDim2.new(main.Position.X.Scale, main.Position.X.Offset, main.Position.Y.Scale, main.Position.Y.Offset + 14),
			GroupTransparency = 1,
		}, 0.22)
		if tw then
			tw.Completed:Once(function() if not win._open then main.Visible = false end end)
		else
			main.Visible = false
		end
	end
	function win:Toggle()
		if self._open then self:Close() else self:Open() end
	end
	function win:Destroy()
		Library:_fire("OnDestroy", self)
		self.Destroyed:Fire()
		main:Destroy()
		if self.FloatingButton then self.FloatingButton:Destroy() end
	end

	table.insert(self.Windows, win)
	self:RegisterCommand({ Name = "Toggle " .. win.Title, Desc = "Show or hide the window", Callback = function() win:Toggle() end })

	if opts.Theme and self.Themes[opts.Theme] then self:SetTheme(opts.Theme) end
	self:_fire("OnWindowCreated", win)

	if opts.KeySystem then
		self:_buildKeyGate(win, opts)
	else
		task.defer(function() win:Open() end)
	end
	return win
end

-- Access gate -----------------------------------------------------------
function Library:_buildKeyGate(win, opts)
	local gate = type(opts.KeySystem) == "table" and opts.KeySystem or {}
	local validKey = gate.Key or opts.Key
	local keyLink = gate.KeyLink or opts.KeyLink
	local savePath = win.ConfigFolder .. "/access.key"
	local canFile = type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"

	local function validate(input)
		if type(validKey) == "function" then
			local ok, res = pcall(validKey, input)
			return ok and res == true
		elseif type(validKey) == "table" then
			return table.find(validKey, input) ~= nil
		elseif type(validKey) == "string" then
			return input == validKey
		end
		return false
	end

	local function pass(input)
		win._keyPassed = true
		if canFile then
			pcall(function()
				if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(win.ConfigFolder) then makefolder(win.ConfigFolder) end
				writefile(savePath, input)
			end)
		end
		win:Open()
	end

	if canFile then
		local ok, saved = pcall(function() return isfile(savePath) and readfile(savePath) or nil end)
		if ok and saved and validate(saved) then
			win._keyPassed = true
			task.defer(function() win:Open() end)
			return
		end
	end

	local backdrop = Util.Frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, ZIndex = 60, Parent = self._overlay })
	local box = Util.Frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 61, Parent = backdrop })
	Util.Corner(box, 9)
	Util.Stroke(box)
	self:Bind(box, { BackgroundColor3 = "Surface" })
	Util.Pad(box, 16)
	Util.List(box, 10)
	local head = Util.Label({ Text = gate.Title or "Access required", FontFace = Device.Bold, TextSize = Device.TextSize + 2, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, ZIndex = 62, Parent = box })
	self:Bind(head, { TextColor3 = "Text" })
	local note = Util.Label({ Text = gate.Note or "Enter your access key to continue.", TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, ZIndex = 62, Parent = box })
	self:Bind(note, { TextColor3 = "SubText" })
	local input = Util.New("TextBox", {
		Size = UDim2.new(1, 0, 0, 34), BorderSizePixel = 0, PlaceholderText = "Access key", Text = "", ClearTextOnFocus = false,
		FontFace = Device.Mono, TextSize = Device.TextSize, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 3, ZIndex = 62, Parent = box,
	})
	Util.Corner(input, 5)
	Util.Pad(input, 0, 10, 0, 10)
	self:Bind(input, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
	local status = Util.Label({ Text = "", Size = UDim2.new(1, 0, 0, 16), TextSize = 12, LayoutOrder = 4, ZIndex = 62, Parent = box })
	self:Bind(status, { TextColor3 = "Bad" })
	local row = Util.Frame({ Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 5, ZIndex = 62, Parent = box })
	Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
	local function mk(text, primary, order)
		local b = Util.Button({ Text = text, Size = UDim2.fromOffset(120, 30), LayoutOrder = order, ZIndex = 63, Parent = row })
		Util.Corner(b, 5)
		if primary then
			self:Bind(b, { BackgroundColor3 = "Accent", TextColor3 = "AccentText" })
		else
			self:Bind(b, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text" })
			Util.Stroke(b)
		end
		return b
	end
	local linkBtn = mk("Copy Key Link", false, 1)
	local checkBtn = mk("Continue", true, 2)

	local attempts, lockedUntil = 0, 0
	local function submit()
		if os.clock() < lockedUntil then return end
		local text = input.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if validate(text) then
			Util.Tween(backdrop, { BackgroundTransparency = 1 }, 0.2)
			Util.Tween(box, { BackgroundTransparency = 1 }, 0.2)
			task.delay(0.22, function() backdrop:Destroy() end)
			pass(text)
			return
		end
		attempts += 1
		status.Text = "That key is not valid."
		if attempts >= 3 then
			lockedUntil = os.clock() + 10
			attempts = 0
			task.spawn(function()
				for remaining = 10, 1, -1 do
					status.Text = "Too many attempts. Try again in " .. remaining .. "s"
					task.wait(1)
				end
				status.Text = ""
			end)
		end
	end
	checkBtn.MouseButton1Click:Connect(submit)
	input.FocusLost:Connect(function(enter) if enter then submit() end end)
	linkBtn.MouseButton1Click:Connect(function()
		local copier = rawget(_G, "toclipboard") or rawget(_G, "setclipboard")
		if keyLink and type(copier) == "function" and pcall(copier, keyLink) then
			status.Text = "Link copied."
			status.TextColor3 = self.Theme.Good
		else
			status.Text = keyLink and tostring(keyLink) or "No key link configured."
			status.TextColor3 = self.Theme.SubText
		end
	end)
end

--==================================================================--
-- 3. TABS, SUB-TABS, SECTIONS AND THE CORE CONTROL SUITE
--==================================================================--

local LINE = 22

local function emit(el, value, silent)
	if el.Flag then Library.Flags[el.Flag] = value end
	if not silent then
		if el.Callback then
			local ok, err = pcall(el.Callback, value)
			if not ok then warn("[Vespera] callback error in '" .. tostring(el.Name) .. "': " .. tostring(err)) end
		end
		if el.Flag then Library:_fire("OnFlagChanged", el.Flag, value) end
	end
	el.Changed:Fire(value)
end

local function registerFlag(el)
	if el.Flag then
		Library.Options[el.Flag] = el
		Library.Flags[el.Flag] = el:Get()
	end
end

-- Pages -----------------------------------------------------------------
function Page.new(tab, parent, name)
	local self = setmetatable({ Tab = tab, Window = tab.Window, Name = name }, Page)
	local sf = Util.New("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, Parent = parent,
	})
	Library:Bind(sf, { ScrollBarImageColor3 = "Stroke" })
	Util.Pad(sf, 10, 12, 12, 10)
	Util.List(sf, 10)
	local full = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = sf })
	Util.List(full, 10)
	local cols = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = sf })
	local colsList = Util.List(cols, 10, Enum.FillDirection.Horizontal)
	colsList.VerticalAlignment = Enum.VerticalAlignment.Top
	local function column(order)
		local f = Util.Frame({ Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, Parent = cols })
		Util.List(f, 10)
		return f
	end
	local left, right = column(1), column(2)
	self.Frame, self.Full, self.Left, self.Right = sf, full, left, right
	self._stacked = false
	local function reflow()
		local stack = sf.AbsoluteSize.X < 470
		if stack == self._stacked then return end
		self._stacked = stack
		colsList.FillDirection = stack and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
		local sz = stack and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -5, 0, 0)
		left.Size, right.Size = sz, sz
	end
	Cleanup.Conn(sf:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow))
	task.defer(reflow)
	return self
end

function Page:Section(opts)
	opts = type(opts) == "table" and opts or { Name = tostring(opts) }
	local side = opts.Side or "Full"
	local parent = side == "Left" and self.Left or side == "Right" and self.Right or self.Full
	return Section.new(self, parent, opts)
end

-- Tabs ------------------------------------------------------------------
function Window:Tab(opts)
	if Library.Overrides.Tab then return Library.Overrides.Tab(self, opts) end
	opts = type(opts) == "table" and opts or { Name = tostring(opts) }
	local win = self
	local tab = setmetatable({ Window = self, Name = opts.Name or "Tab", Icon = opts.Icon, Visible = true, Subs = {}, _badge = opts.Badge }, Tab)

	local btn = Util.Button({ Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = #self.Tabs + 1, Parent = self.TabScroll })
	Util.Corner(btn, 5)
	local bar = Util.Frame({ Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 0, 0.5, -8), BackgroundTransparency = 1, Parent = btn })
	Util.Corner(bar, 2)
	Library:Bind(bar, { BackgroundColor3 = "Accent" })
	local icon = Util.Image({ Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(10, 8), Parent = btn })
	local letter = Util.Label({
		Text = (tab.Name:sub(1, 1)):upper(), FontFace = Device.Bold, Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(10, 8),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
	})
	local hasIcon = Icons:ApplyIcon(icon, opts.Icon)
	letter.Visible = not hasIcon
	local nameLbl = Util.Label({ Text = tab.Name, Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(36, 0), Parent = btn })
	local badge = Util.Label({
		Text = "", TextSize = 11, FontFace = Device.Bold, Size = UDim2.fromOffset(24, 16), Position = UDim2.new(1, -30, 0.5, -8),
		TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, Visible = false, Parent = btn,
	})
	Util.Corner(badge, 8)
	Library:Bind(badge, { BackgroundColor3 = "Accent", TextColor3 = "AccentText" })
	tab.Button, tab.Icon_, tab.Letter, tab.NameLabel, tab.BadgeLabel, tab.Bar = btn, icon, letter, nameLbl, badge, bar

	local root = Util.New("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, GroupTransparency = 1, Visible = false, Parent = self.Content })
	local subBar = Util.Frame({ Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Visible = false, Parent = root })
	Util.Pad(subBar, 6, 10, 0, 10)
	Util.List(subBar, 6, Enum.FillDirection.Horizontal)
	local area = Util.Frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = root })
	tab.Root, tab.SubBar, tab.Area = root, subBar, area
	tab.Default = Page.new(tab, area, "Main")
	tab.ActivePage = tab.Default

	function tab:_colors(active)
		Util.Tween(btn, { BackgroundTransparency = active and 0 or 1, BackgroundColor3 = Library.Theme.SurfaceAlt }, 0.15)
		Util.Tween(bar, { BackgroundTransparency = active and 0 or 1 }, 0.15)
		local c = active and Library.Theme.Text or Library.Theme.SubText
		Util.Tween(nameLbl, { TextColor3 = c }, 0.15)
		Util.Tween(letter, { TextColor3 = c }, 0.15)
		Util.Tween(icon, { ImageColor3 = c }, 0.15)
	end
	function tab:_layoutButton()
		local collapsed = win._sidebarCollapsed
		nameLbl.Visible = not collapsed
		badge.Visible = (not collapsed) and (self._badge ~= nil and self._badge ~= "")
		local x = collapsed and 15 or 10
		icon.Position = UDim2.fromOffset(x, 8)
		letter.Position = UDim2.fromOffset(x, 8)
	end
	function tab:SetBadge(text)
		self._badge = text
		badge.Text = tostring(text or "")
		badge.Size = UDim2.fromOffset(math.max(24, #badge.Text * 8 + 10), 16)
		self:_layoutButton()
	end
	function tab:SetVisible(v)
		self.Visible = v
		btn.Visible = v
	end
	function tab:Section(o) return self.ActivePage:Section(o) end
	function tab:SubTab(o)
		o = type(o) == "table" and o or { Name = tostring(o) }
		local page = Page.new(self, area, o.Name)
		local first = #self.Subs == 0
		table.insert(self.Subs, page)
		subBar.Visible = true
		area.Position = UDim2.fromOffset(0, 34)
		area.Size = UDim2.new(1, 0, 1, -34)
		local b = Util.Button({ Text = o.Name or "Sub", AutoButtonColor = false, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = #self.Subs, Parent = subBar })
		Util.Corner(b, 5)
		Util.Pad(b, 0, 12, 0, 12)
		page.Button = b
		local function paint()
			for _, p in ipairs(self.Subs) do
				local active = p == self.ActivePage
				Util.Tween(p.Button, { BackgroundTransparency = active and 0 or 1, BackgroundColor3 = Library.Theme.SurfaceAlt, TextColor3 = active and Library.Theme.Text or Library.Theme.SubText }, 0.15)
			end
		end
		b.MouseButton1Click:Connect(function()
			self.ActivePage.Frame.Visible = false
			self.ActivePage = page
			page.Frame.Visible = true
			paint()
		end)
		if first then
			self.Default.Frame.Visible = false
			self.ActivePage = page
			if self.Window.ActiveTab == self then page.Frame.Visible = true end
		end
		task.defer(paint)
		return page
	end

	btn.MouseButton1Click:Connect(function() win:SelectTab(tab) end)
	Library:AttachTooltip(btn, function() return win._sidebarCollapsed and tab.Name or nil end)
	table.insert(self.Tabs, tab)
	Library:RegisterCommand({ Name = "Go to " .. tab.Name, Desc = "Open tab", Callback = function() win:SelectTab(tab) end })
	tab:_colors(false)
	tab:_layoutButton()
	if opts.Badge then tab:SetBadge(opts.Badge) end
	if #self.Tabs == 1 then task.defer(function() win:SelectTab(tab) end) end
	return tab
end

function Window:SelectTab(tab)
	local prev = self.ActiveTab
	if prev == tab then return end
	if prev then
		prev:_colors(false)
		local old = prev.Root
		Util.Tween(old, { GroupTransparency = 1 }, 0.12)
		task.delay(0.13, function() if self.ActiveTab ~= prev then old.Visible = false end end)
		prev.ActivePage.Frame.Visible = false
	end
	self.ActiveTab = tab
	tab:_colors(true)
	tab.Root.Visible = true
	tab.ActivePage.Frame.Visible = true
	tab.Root.Position = UDim2.fromOffset(0, 8)
	Util.Tween(tab.Root, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, 0.25)
	Library:_fire("OnTabSelected", self, tab)
end

-- Sections --------------------------------------------------------------
function Section.new(page, parent, opts)
	local self = setmetatable({ Page = page, Tab = page.Tab, Window = page.Window, Name = opts.Name or "Section", _order = 1 }, Section)
	local frame = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	Util.Corner(frame, 6)
	local stroke = Util.Stroke(frame)
	Library:Bind(frame, { BackgroundColor3 = "Surface" })
	Library:Bind(stroke, { Color = "Stroke" })
	frame.LayoutOrder = (#parent:GetChildren())
	local head = Util.Button({ Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = frame })
	local title = Util.Label({ Text = self.Name, FontFace = Device.Bold, Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = head })
	Library:Bind(title, { TextColor3 = "Text" })
	local chevron = Util.Label({ Text = "⌄", TextSize = 16, Size = UDim2.fromOffset(24, 30), Position = UDim2.new(1, -28, 0, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = head })
	Library:Bind(chevron, { TextColor3 = "SubText" })
	chevron.Visible = opts.Collapsible ~= false
	local line = Util.Frame({ Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 30), Parent = frame })
	Library:Bind(line, { BackgroundColor3 = "Stroke" })
	local body = Util.Frame({ Position = UDim2.fromOffset(0, 31), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ClipsDescendants = true, Parent = frame })
	Util.Pad(body, 6, 12, 8, 12)
	local list = Util.List(body, 6)
	self.Frame, self.Body, self.List = frame, body, list
	frame.AutomaticSize = Enum.AutomaticSize.Y
	-- Keep header + body stacked in an auto-sized frame
	Util.List(frame, 0)
	head.LayoutOrder, line.LayoutOrder, body.LayoutOrder = 1, 2, 3
	body.Position = UDim2.new()
	self._collapsed = false

	function self:SetCollapsed(state)
		if self._collapsed == state then return end
		self._collapsed = state
		Util.Tween(chevron, { Rotation = state and -90 or 0 }, 0.2)
		if state then
			local h = body.AbsoluteSize.Y
			body.AutomaticSize = Enum.AutomaticSize.None
			body.Size = UDim2.new(1, 0, 0, h)
			Util.Tween(body, { Size = UDim2.new(1, 0, 0, 0) }, 0.22)
			line.Visible = false
		else
			line.Visible = true
			local target = list.AbsoluteContentSize.Y + 14
			local tw = Util.Tween(body, { Size = UDim2.new(1, 0, 0, target) }, 0.22)
			local function finish()
				if not self._collapsed then
					body.AutomaticSize = Enum.AutomaticSize.Y
					body.Size = UDim2.new(1, 0, 0, 0)
				end
			end
			if tw then tw.Completed:Once(finish) else finish() end
		end
	end
	if opts.Collapsible ~= false then
		head.MouseButton1Click:Connect(function() self:SetCollapsed(not self._collapsed) end)
	end
	if opts.Collapsed then task.defer(function() self:SetCollapsed(true) end) end
	return self
end

function Section:_register(name, frame)
	table.insert(self.Window._items, { Name = (tostring(name or "")):lower(), Frame = frame, Tab = self.Tab })
end

function Section:_row(opts, stack)
	local row = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	Util.Pad(row, 3, 0, 3, 0)
	local api = { Row = row, Changed = Signal.new(), Name = opts.Name or "", Callback = opts.Callback, Flag = opts.Flag, Section = self }
	local textWrap = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = row })
	Util.List(textWrap, 2)
	local title = Util.Label({ Text = opts.Name or "", FontFace = Device.Medium, Size = UDim2.new(1, 0, 0, LINE), TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 1, Parent = textWrap })
	Library:Bind(title, { TextColor3 = "Text" })
	local desc
	if opts.Desc and opts.Desc ~= "" then
		desc = Util.Label({
			Text = opts.Desc, TextSize = Device.TextSize - 2, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = textWrap,
		})
		Library:Bind(desc, { TextColor3 = "SubText" })
	end
	api.TitleLabel, api.DescLabel = title, desc
	if stack then
		Util.List(row, 6)
		local body = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = row })
		api.Body = body
	else
		local right = Util.Frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 0, 0, LINE), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 3, Parent = row })
		Util.List(right, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
		api.Right = right
		local function fit() textWrap.Size = UDim2.new(1, -(right.AbsoluteSize.X + 10), 0, 0) end
		Cleanup.Conn(right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
		task.defer(fit)
	end
	function api:SetName(t) title.Text = t self.Name = t end
	function api:SetDesc(t) if desc then desc.Text = t end end
	function api:SetVisible(v) row.Visible = v end
	function api:Destroy() row:Destroy() end
	self:_register((opts.Name or "") .. " " .. (opts.Desc or ""), row)
	return api
end

function Section:Divider(label)
	local f = Util.Frame({ Size = UDim2.new(1, 0, 0, label and 16 or 1), BackgroundTransparency = label and 1 or 0, LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	if label then
		local l = Util.Label({ Text = label:upper(), TextSize = 10, FontFace = Device.Bold, Size = UDim2.fromScale(1, 1), Parent = f })
		Library:Bind(l, { TextColor3 = "SubText" })
	else
		Library:Bind(f, { BackgroundColor3 = "Stroke" })
	end
	return f
end

function Section:Label(text, icon)
	local row = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	local img = Util.Image({ Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(0, 3), Parent = row })
	local has = Icons:ApplyIcon(img, icon)
	local l = Util.Label({
		Text = text or "", TextWrapped = true, Size = UDim2.new(1, has and -22 or 0, 0, 0), Position = UDim2.fromOffset(has and 22 or 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, Parent = row,
	})
	Library:Bind(l, { TextColor3 = "SubText" })
	Library:Bind(img, { ImageColor3 = "SubText" })
	self:_register(text, row)
	return { SetText = function(_, t) l.Text = t end, Row = row }
end

function Section:BadgeRow(items)
	local row = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	local layout = Util.List(row, 6, Enum.FillDirection.Horizontal)
	layout.Wraps = true
	for _, item in ipairs(items or {}) do
		local text = type(item) == "table" and item.Text or tostring(item)
		local kind = type(item) == "table" and item.Type or "Accent"
		local b = Util.Label({ Text = text, TextSize = 11, FontFace = Device.Bold, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		Util.Corner(b, 10)
		Util.Pad(b, 0, 10, 0, 10)
		local token = ({ Accent = "Accent", Good = "Good", Warn = "Warn", Bad = "Bad", Info = "Info" })[kind] or "Accent"
		Library:Bind(b, { BackgroundColor3 = token, TextColor3 = "AccentText" })
	end
	return row
end

function Section:Add(name, opts)
	local factory = Library.Components[name]
	assert(factory, "No component registered as '" .. tostring(name) .. "'")
	return factory(self, opts or {}, { Util = Util, Library = Library, Signal = Signal, Cleanup = Cleanup, Device = Device })
end

-- Button -----------------------------------------------------------------
function Section:Button(opts)
	opts = opts or {}
	local api = self:_row({ Name = "", Desc = nil }, false)
	api.Row.Size = UDim2.new(1, 0, 0, 0)
	api.TitleLabel.Visible = false
	local b = Util.Button({
		Text = "", Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 0, Parent = api.Row,
	})
	api.TitleLabel.Parent.Visible = false
	api.Right.Visible = false
	Util.Corner(b, 5)
	local stroke = Util.Stroke(b)
	Library:Bind(b, { BackgroundColor3 = "SurfaceAlt" })
	Library:Bind(stroke, { Color = "Stroke" })
	local img = Util.Image({ Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -28, 0.5, -8), Parent = b })
	Icons:ApplyIcon(img, opts.Icon)
	Library:Bind(img, { ImageColor3 = "SubText" })
	local label = Util.Label({ Text = opts.Name or "Button", FontFace = Device.Medium, Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = b })
	Library:Bind(label, { TextColor3 = "Text" })
	api.Name = opts.Name or "Button"
	local armed = false
	api.Frame = b
	local function reset()
		armed = false
		label.Text = opts.Name or "Button"
		Util.Tween(label, { TextColor3 = Library.Theme.Text }, 0.12)
	end
	b.MouseEnter:Connect(function() Util.Tween(b, { BackgroundColor3 = Library.Theme.Stroke }, 0.12) end)
	b.MouseLeave:Connect(function() Util.Tween(b, { BackgroundColor3 = Library.Theme.SurfaceAlt }, 0.12) end)
	b.MouseButton1Down:Connect(function() Util.Tween(b, { BackgroundColor3 = Library.Theme.Accent }, 0.08) end)
	b.MouseButton1Up:Connect(function() Util.Tween(b, { BackgroundColor3 = Library.Theme.Stroke }, 0.15) end)
	b.MouseButton1Click:Connect(function()
		if opts.ConfirmText and not armed then
			armed = true
			label.Text = opts.ConfirmText
			Util.Tween(label, { TextColor3 = Library.Theme.Warn }, 0.12)
			task.delay(3, function() if armed then reset() end end)
			return
		end
		if armed then reset() end
		if opts.Callback then
			local ok, err = pcall(opts.Callback)
			if not ok then warn("[Vespera] button error: " .. tostring(err)) end
		end
		api.Changed:Fire()
	end)
	function api:SetText(t) opts.Name = t label.Text = t end
	function api:Fire() b.MouseButton1Click:Fire() end
	self:_register(opts.Name .. " " .. (opts.Desc or ""), api.Row)
	return api
end

-- Key helpers -------------------------------------------------------------
local function keyToString(key)
	if typeof(key) == "EnumItem" then return tostring(key.EnumType) .. ":" .. key.Name end
	return "None"
end

local function keyFromString(s)
	if type(s) ~= "string" or s == "None" then return nil end
	local kind, name = s:match("^(%w+):(%w+)$")
	if kind == "KeyCode" and Enum.KeyCode[name] then return Enum.KeyCode[name] end
	if kind == "UserInputType" and Enum.UserInputType[name] then return Enum.UserInputType[name] end
	return nil
end

local function keyDisplay(key)
	if typeof(key) ~= "EnumItem" then return "None" end
	local n = key.Name
	if n == "MouseButton1" then return "M1" elseif n == "MouseButton2" then return "M2" elseif n == "MouseButton3" then return "M3" end
	return n
end

local function inputMatches(input, key)
	if typeof(key) ~= "EnumItem" then return false end
	if key.EnumType == Enum.KeyCode then return input.KeyCode == key end
	return input.UserInputType == key
end

-- Builds a key chip inside `holder`; onState(active) fires on state changes.
local function makeKeybind(section, holder, opts, onState)
	local kb = {
		Name = opts.Name or "Keybind", Key = nil, Mode = opts.Mode or "Toggle", Active = false, Listening = false,
		Changed = Signal.new(),
	}
	local default = opts.Default
	if type(default) == "string" then default = keyFromString(default) or Enum.KeyCode[default] end
	kb.Key = default
	local chip = Util.Button({ Size = UDim2.fromOffset(0, LINE - 2), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Text = keyDisplay(default), LayoutOrder = 5, Parent = holder })
	Util.Corner(chip, 4)
	Util.Pad(chip, 0, 8, 0, 8)
	local stroke = Util.Stroke(chip)
	Library:Bind(chip, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text" })
	Library:Bind(stroke, { Color = "Stroke" })
	kb.Chip = chip
	Library._keybinds[kb] = kb

	local function setActive(v)
		if kb.Active == v then return end
		kb.Active = v
		Library:_refreshKeybinds()
		if onState then onState(v) end
	end
	function kb:SetKey(k, silent)
		self.Key = k
		chip.Text = keyDisplay(k)
		keyToString(k)
		Library:_refreshKeybinds()
		if not silent and opts.OnChanged then pcall(opts.OnChanged, k) end
		self.Changed:Fire(k)
	end
	function kb:SetMode(m)
		self.Mode = m
		if m == "Always" then setActive(true) elseif not self.Active then return else setActive(false) end
	end
	function kb:GetKey() return self.Key end
	function kb:SetActive(v) setActive(v) end
	function kb:Destroy() Library._keybinds[kb] = nil Library:_refreshKeybinds() chip:Destroy() end

	chip.MouseButton1Click:Connect(function()
		kb.Listening = true
		chip.Text = "…"
		Util.Tween(chip, { BackgroundColor3 = Library.Theme.Accent, TextColor3 = Library.Theme.AccentText }, 0.12)
	end)
	chip.MouseButton2Click:Connect(function()
		local modes = { "Toggle", "Hold", "Always" }
		local idx = table.find(modes, kb.Mode) or 1
		kb:SetMode(modes[idx % #modes + 1])
		Library:Notify({ Title = kb.Name, Content = "Mode: " .. kb.Mode, Duration = 1.5, Type = "Info" })
	end)
	Cleanup.Conn(UserInputService.InputBegan:Connect(function(input, processed)
		if kb.Listening then
			local k
			if input.UserInputType == Enum.UserInputType.Keyboard then
				k = input.KeyCode == Enum.KeyCode.Escape and nil or input.KeyCode
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
				if input.UserInputType == Enum.UserInputType.MouseButton1 and chip.AbsolutePosition.X <= input.Position.X and input.Position.X <= chip.AbsolutePosition.X + chip.AbsoluteSize.X then
					return
				end
				k = input.UserInputType
			else
				return
			end
			kb.Listening = false
			Util.Tween(chip, { BackgroundColor3 = Library.Theme.SurfaceAlt, TextColor3 = Library.Theme.Text }, 0.12)
			kb:SetKey(k)
			return
		end
		if processed or kb.Mode == "Always" or not inputMatches(input, kb.Key) then return end
		if kb.Mode == "Toggle" then setActive(not kb.Active) else setActive(true) end
	end))
	Cleanup.Conn(UserInputService.InputEnded:Connect(function(input)
		if kb.Mode == "Hold" and inputMatches(input, kb.Key) then setActive(false) end
	end))
	if kb.Mode == "Always" then setActive(true) end
	return kb
end

-- Toggle -----------------------------------------------------------------
function Section:Toggle(opts)
	opts = opts or {}
	local api = self:_row(opts, false)
	api.Type = "Toggle"
	local value = opts.Default == true
	local track = Util.Button({ Size = UDim2.fromOffset(38, 20), LayoutOrder = 10, Parent = api.Right })
	Util.Corner(track, 10)
	local stroke = Util.Stroke(track)
	local thumb = Util.Frame({ Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), Parent = track })
	Util.Corner(thumb, 7)
	Library:Bind(stroke, { Color = "Stroke" })
	local function paint(animate)
		local t = animate and 0.18 or 0
		Util.Tween(track, { BackgroundColor3 = value and Library.Theme.Accent or Library.Theme.SurfaceAlt }, t)
		Util.Tween(thumb, { Position = value and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3), BackgroundColor3 = value and Library.Theme.AccentText or Library.Theme.SubText }, t)
	end
	paint(false)
	table.insert(Library._themed, { inst = track, map = { BackgroundColor3 = function(th) return value and th.Accent or th.SurfaceAlt end } })
	table.insert(Library._themed, { inst = thumb, map = { BackgroundColor3 = function(th) return value and th.AccentText or th.SubText end } })

	function api:Get() return value end
	function api:Set(v, silent)
		v = v == true
		if v == value then return end
		value = v
		paint(true)
		emit(self, value, silent)
	end
	function api:Toggle() self:Set(not value) end
	function api:Serialize() return value end
	function api:Deserialize(d) self:Set(d == true, false) end
	local hit = Util.Button({ Size = UDim2.new(1, 0, 0, LINE), BackgroundTransparency = 1, Text = "", ZIndex = 1, Parent = api.Row })
	hit.MouseButton1Click:Connect(function() api:Toggle() end)
	track.MouseButton1Click:Connect(function() api:Toggle() end)

	function api:Keybind(kopts)
		kopts = kopts or {}
		kopts.Name = kopts.Name or opts.Name
		local mode = kopts.Mode or "Toggle"
		local kb
		kb = makeKeybind(self.Section, api.Right, kopts, function(active)
			if kb.Mode == "Toggle" then api:Set(active) elseif kb.Mode == "Hold" then api:Set(active) else api:Set(true) end
			if kopts.Callback then pcall(kopts.Callback, active) end
		end)
		kb.Mode = mode
		if mode == "Always" then api:Set(true) end
		return kb
	end
	function api:ColorPicker(copts)
		copts = copts or {}
		copts.Name = copts.Name or opts.Name
		return Section._attachColor(self.Section, api.Right, copts)
	end
	registerFlag(api)
	if opts.Default then emit(api, value, true) end
	return api
end

-- Color picker -------------------------------------------------------------
local SWATCHES = {
	"D9A441", "D26B5E", "7FB77E", "6FA8B4", "7A9CC6", "B58AC4", "EAE6DD", "3E3C37",
}

local function dragArea(frame, fn, conns)
	local active = false
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if not isPointer(input) then return end
		active = true
		fn(input.Position)
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then active = false end
		end)
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if active and isMove(input) then fn(input.Position) end
	end))
end

local function openPicker(anchor, state, onChange)
	Library:_ensureGui()
	if Library._picker then Library._picker.Close() end
	local conns = {}
	local catcher = Util.Button({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 70, Parent = Library._overlay })
	local pop = Util.Frame({ Size = UDim2.fromOffset(188, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 71, Parent = catcher })
	Util.Corner(pop, 7)
	Util.Stroke(pop)
	Library:Bind(pop, { BackgroundColor3 = "Surface" })
	Util.Pad(pop, 8)
	Util.List(pop, 8)

	local viewport = Util.Viewport()
	local p = anchor.AbsolutePosition
	local px = math.clamp(p.X, 6, math.max(6, viewport.X - 200))
	local py = math.clamp(p.Y + anchor.AbsoluteSize.Y + 6, 6, math.max(6, viewport.Y - 290))
	pop.Position = UDim2.fromOffset(px, py)

	local h, s, v = state.Color:ToHSV()
	local alpha = state.Alpha or 0

	local sv = Util.Frame({ Size = UDim2.new(1, 0, 0, 116), ClipsDescendants = true, LayoutOrder = 1, ZIndex = 72, Parent = pop })
	Util.Corner(sv, 4)
	local white = Util.Frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 73, Parent = sv })
	Util.New("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
	local black = Util.Frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 74, Parent = sv })
	Util.New("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90, Parent = black })
	local cursor = Util.Frame({ Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 75, Parent = sv })
	Util.Corner(cursor, 5)
	Util.New("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = cursor })

	local hueBar = Util.Frame({ Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = 2, ZIndex = 72, Parent = pop })
	Util.Corner(hueBar, 4)
	Util.New("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
			ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
			ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
		}),
		Parent = hueBar,
	})
	local hueCursor = Util.Frame({ Size = UDim2.fromOffset(4, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 73, Parent = hueBar })
	Util.Corner(hueCursor, 2)
	Util.New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.5, Parent = hueCursor })

	local alphaBar, alphaFill, alphaCursor
	if state.HasAlpha then
		alphaBar = Util.Frame({ Size = UDim2.new(1, 0, 0, 12), LayoutOrder = 3, ZIndex = 72, Parent = pop })
		Util.Corner(alphaBar, 4)
		Library:Bind(alphaBar, { BackgroundColor3 = "SurfaceAlt" })
		alphaFill = Util.Frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = state.Color, ZIndex = 73, Parent = alphaBar })
		Util.Corner(alphaFill, 4)
		Util.New("UIGradient", { Transparency = NumberSequence.new(1, 0), Parent = alphaFill })
		alphaCursor = Util.Frame({ Size = UDim2.fromOffset(4, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 74, Parent = alphaBar })
		Util.Corner(alphaCursor, 2)
		Util.New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.5, Parent = alphaCursor })
	end

	local inputs = Util.Frame({ Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 4, ZIndex = 72, Parent = pop })
	Util.List(inputs, 4, Enum.FillDirection.Horizontal)
	local function box(width, ph)
		local b = Util.New("TextBox", {
			Size = UDim2.fromOffset(width, 24), BorderSizePixel = 0, Text = "", PlaceholderText = ph, ClearTextOnFocus = false,
			FontFace = Device.Mono, TextSize = 11, ZIndex = 73, Parent = inputs,
		})
		Util.Corner(b, 4)
		Library:Bind(b, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
		return b
	end
	local hexBox = box(64, "HEX")
	local rBox, gBox, bBox = box(32, "R"), box(32, "G"), box(32, "B")

	local sw = Util.Frame({ Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 5, ZIndex = 72, Parent = pop })
	Util.List(sw, 4, Enum.FillDirection.Horizontal)

	local refreshing = false
	local function refresh(fire)
		refreshing = true
		local color = Color3.fromHSV(h, s, v)
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cursor.Position = UDim2.fromScale(s, 1 - v)
		hueCursor.Position = UDim2.fromScale(h, 0.5)
		if alphaFill then
			alphaFill.BackgroundColor3 = color
			alphaCursor.Position = UDim2.fromScale(1 - alpha, 0.5)
		end
		hexBox.Text = color:ToHex():upper()
		rBox.Text, gBox.Text, bBox.Text = tostring(math.floor(color.R * 255 + 0.5)), tostring(math.floor(color.G * 255 + 0.5)), tostring(math.floor(color.B * 255 + 0.5))
		refreshing = false
		if fire then onChange(color, alpha) end
	end

	dragArea(sv, function(pos)
		s = math.clamp((pos.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1)
		v = 1 - math.clamp((pos.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1)
		refresh(true)
	end, conns)
	dragArea(hueBar, function(pos)
		h = math.clamp((pos.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 0.999)
		refresh(true)
	end, conns)
	if alphaBar then
		dragArea(alphaBar, function(pos)
			alpha = 1 - math.clamp((pos.X - alphaBar.AbsolutePosition.X) / alphaBar.AbsoluteSize.X, 0, 1)
			refresh(true)
		end, conns)
	end
	hexBox.FocusLost:Connect(function()
		if refreshing then return end
		local ok, c = pcall(Color3.fromHex, hexBox.Text:gsub("#", ""))
		if ok and c then h, s, v = c:ToHSV() end
		refresh(true)
	end)
	local function rgbCommit()
		if refreshing then return end
		local r, g, b = tonumber(rBox.Text), tonumber(gBox.Text), tonumber(bBox.Text)
		if r and g and b then
			h, s, v = Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255)):ToHSV()
		end
		refresh(true)
	end
	rBox.FocusLost:Connect(rgbCommit)
	gBox.FocusLost:Connect(rgbCommit)
	bBox.FocusLost:Connect(rgbCommit)
	for i, hex in ipairs(SWATCHES) do
		local b = Util.Button({ Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromHex(hex), LayoutOrder = i, ZIndex = 73, Parent = sw })
		Util.Corner(b, 4)
		b.MouseButton1Click:Connect(function()
			h, s, v = Color3.fromHex(hex):ToHSV()
			refresh(true)
		end)
	end

	local function close()
		Library._picker = nil
		for _, c in ipairs(conns) do c:Disconnect() end
		catcher:Destroy()
	end
	catcher.MouseButton1Click:Connect(function()
		local m = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		local mx, my = m.X, m.Y - inset.Y
		local a, sz = pop.AbsolutePosition, pop.AbsoluteSize
		if not (mx >= a.X and mx <= a.X + sz.X and my >= a.Y and my <= a.Y + sz.Y) then close() end
	end)
	Library._picker = { Close = close }
	refresh(false)
	return close
end

function Section._attachColor(section, holder, copts)
	local cp = { Name = copts.Name or "Color", Flag = copts.Flag, Callback = copts.Callback, Changed = Signal.new(), Type = "ColorPicker" }
	local state = { Color = copts.Default or Color3.fromRGB(217, 164, 65), Alpha = copts.Transparency or 0, HasAlpha = copts.Transparency ~= nil }
	local chip = Util.Button({ Size = UDim2.fromOffset(30, LINE - 6), BackgroundColor3 = state.Color, LayoutOrder = 3, Parent = holder })
	Util.Corner(chip, 4)
	local stroke = Util.Stroke(chip)
	Library:Bind(stroke, { Color = "Stroke" })
	function cp:Get() return state.Color end
	function cp:GetAlpha() return state.Alpha end
	function cp:Set(color, alpha, silent)
		if typeof(color) == "Color3" then state.Color = color end
		if alpha then state.Alpha = alpha end
		chip.BackgroundColor3 = state.Color
		if self.Flag then Library.Flags[self.Flag] = state.Color end
		if not silent then
			if self.Callback then
				local ok, err = pcall(self.Callback, state.Color, state.Alpha)
				if not ok then warn("[Vespera] color callback error: " .. tostring(err)) end
			end
			if self.Flag then Library:_fire("OnFlagChanged", self.Flag, state.Color) end
		end
		self.Changed:Fire(state.Color, state.Alpha)
	end
	function cp:Serialize() return { Color = state.Color:ToHex(), Alpha = state.Alpha } end
	function cp:Deserialize(d)
		if type(d) == "table" and d.Color then
			local ok, c = pcall(Color3.fromHex, d.Color)
			if ok then self:Set(c, d.Alpha) end
		end
	end
	function cp:SetVisible(v) chip.Visible = v end
	chip.MouseButton1Click:Connect(function()
		openPicker(chip, state, function(color, a) cp:Set(color, a) end)
	end)
	registerFlag(cp)
	return cp
end

function Section:ColorPicker(opts)
	opts = opts or {}
	local api = self:_row(opts, false)
	local cp = Section._attachColor(self, api.Right, opts)
	cp.Row, cp.Name = api.Row, opts.Name
	function cp:SetName(t) api:SetName(t) end
	return cp
end

-- Keybind element -----------------------------------------------------------
function Section:Keybind(opts)
	opts = opts or {}
	local api = self:_row(opts, false)
	api.Type = "Keybind"
	local kb
	kb = makeKeybind(self, api.Right, opts, function(active)
		if api.Flag then Library.Flags[api.Flag] = active end
		if opts.Callback then
			local ok, err = pcall(opts.Callback, active)
			if not ok then warn("[Vespera] keybind error: " .. tostring(err)) end
		end
		if api.Flag then Library:_fire("OnFlagChanged", api.Flag, active) end
		api.Changed:Fire(active)
	end)
	kb.Name = opts.Name or "Keybind"
	api.Keybind = kb
	function api:Get() return kb.Active end
	function api:GetKey() return kb.Key end
	function api:Set(key) kb:SetKey(type(key) == "string" and (Enum.KeyCode[key] or keyFromString(key)) or key) end
	function api:SetMode(m) kb:SetMode(m) end
	function api:Serialize() return { Key = keyToString(kb.Key), Mode = kb.Mode } end
	function api:Deserialize(d)
		if type(d) ~= "table" then return end
		kb:SetKey(keyFromString(d.Key), true)
		if d.Mode then kb.Mode = d.Mode end
	end
	registerFlag(api)
	return api
end

-- Slider ----------------------------------------------------------------------
function Section:Slider(opts)
	opts = opts or {}
	local api = self:_row(opts, true)
	api.Type = "Slider"
	local min, max = opts.Min or 0, opts.Max or 100
	local step = opts.Step or 1
	local suffix = opts.Suffix or ""
	local decimals = 0
	local frac = tostring(step):match("%.(%d+)")
	if frac then decimals = #frac end
	local value = math.clamp(opts.Default or min, min, max)

	local function snap(x)
		x = math.clamp(x, min, max)
		x = min + math.floor((x - min) / step + 0.5) * step
		local m = 10 ^ decimals
		return math.clamp(math.floor(x * m + 0.5) / m, min, max)
	end
	value = snap(value)

	local body = api.Body
	body.Size = UDim2.new(1, 0, 0, 22)
	body.AutomaticSize = Enum.AutomaticSize.None
	local track = Util.Frame({ Size = UDim2.new(1, -64, 0, 6), Position = UDim2.new(0, 0, 0.5, -3), Parent = body })
	Util.Corner(track, 3)
	Library:Bind(track, { BackgroundColor3 = "SurfaceAlt" })
	local fill = Util.Frame({ Size = UDim2.fromScale(0, 1), Parent = track })
	Util.Corner(fill, 3)
	Library:Bind(fill, { BackgroundColor3 = "Accent" })
	local thumb = Util.Frame({ Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), ZIndex = 3, Parent = track })
	Util.Corner(thumb, 6)
	Library:Bind(thumb, { BackgroundColor3 = "Text" })
	local box = Util.New("TextBox", {
		Size = UDim2.fromOffset(56, 22), Position = UDim2.new(1, -56, 0, 0), BorderSizePixel = 0, ClearTextOnFocus = false,
		FontFace = Device.Mono, TextSize = Device.TextSize - 1, Text = "", Parent = body,
	})
	Util.Corner(box, 4)
	Library:Bind(box, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text" })

	local function fmt(x) return string.format("%." .. decimals .. "f", x) .. suffix end
	local function paint(animate)
		local r = max == min and 0 or (value - min) / (max - min)
		local t = animate and 0.08 or 0
		Util.Tween(fill, { Size = UDim2.fromScale(r, 1) }, t)
		Util.Tween(thumb, { Position = UDim2.fromScale(r, 0.5) }, t)
		box.Text = fmt(value)
	end
	paint(false)

	function api:Get() return value end
	function api:Set(v, silent)
		v = tonumber(v)
		if not v then return end
		v = snap(v)
		if v == value then paint(false) return end
		value = v
		paint(true)
		emit(self, value, silent)
	end
	function api:SetRange(newMin, newMax) min, max = newMin, newMax value = snap(value) paint(false) end
	function api:Serialize() return value end
	function api:Deserialize(d) self:Set(d) end

	local conns = {}
	dragArea(track, function(pos)
		local r = math.clamp((pos.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		api:Set(min + (max - min) * r)
	end, conns)
	for _, c in ipairs(conns) do Cleanup.Conn(c) end
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text:match("-?%d+%.?%d*"))
		if n then api:Set(n) else paint(false) end
	end)
	registerFlag(api)
	if opts.Default then emit(api, value, true) end
	return api
end

-- Dropdown ----------------------------------------------------------------------
function Section:Dropdown(opts)
	opts = opts or {}
	local api = self:_row(opts, true)
	api.Type = "Dropdown"
	local multi = opts.Multi == true
	local options = table.clone(opts.Options or {})
	local selected = {}
	local single = nil
	local function initDefault()
		local d = opts.Default
		if multi then
			selected = {}
			if type(d) == "table" then
				for _, k in ipairs(d) do selected[k] = true end
			elseif d ~= nil then
				selected[d] = true
			end
		else
			single = type(d) == "table" and d[1] or d
		end
	end
	initDefault()

	local btn = Util.Button({ Size = UDim2.new(1, 0, 0, 30), Parent = api.Body })
	Util.Corner(btn, 5)
	local stroke = Util.Stroke(btn)
	Library:Bind(btn, { BackgroundColor3 = "SurfaceAlt" })
	Library:Bind(stroke, { Color = "Stroke" })
	local label = Util.Label({ Text = "", Size = UDim2.new(1, -34, 1, 0), Position = UDim2.fromOffset(10, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn })
	Library:Bind(label, { TextColor3 = "Text" })
	local arrow = Util.Label({ Text = "⌄", TextSize = 15, Size = UDim2.fromOffset(24, 30), Position = UDim2.new(1, -26, 0, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = btn })
	Library:Bind(arrow, { TextColor3 = "SubText" })

	local function list()
		local out = {}
		for _, o in ipairs(options) do
			if selected[o] then table.insert(out, o) end
		end
		return out
	end
	local function text()
		if multi then
			local l = list()
			return #l == 0 and (opts.Placeholder or "None") or table.concat(l, ", ")
		end
		return single ~= nil and tostring(single) or (opts.Placeholder or "Select…")
	end
	label.Text = text()

	function api:Get() if multi then return list() end return single end
	function api:Set(v, silent)
		if multi then
			selected = {}
			if type(v) == "table" then
				for _, k in ipairs(v) do selected[k] = true end
			elseif v ~= nil then
				selected[v] = true
			end
		else
			single = v
		end
		label.Text = text()
		emit(self, self:Get(), silent)
	end
	function api:Refresh(newOptions, keep)
		options = table.clone(newOptions or {})
		if keep then
			if multi then
				for k in pairs(selected) do if not table.find(options, k) then selected[k] = nil end end
			elseif single ~= nil and not table.find(options, single) then
				single = nil
			end
		else
			initDefault()
		end
		label.Text = text()
	end
	function api:Add(o) if not table.find(options, o) then table.insert(options, o) end end
	function api:Remove(o)
		local i = table.find(options, o)
		if i then table.remove(options, i) end
		if multi then selected[o] = nil elseif single == o then single = nil end
		label.Text = text()
	end
	function api:Serialize() return self:Get() end
	function api:Deserialize(d) self:Set(d) end

	local function close()
		if api._close then api._close() end
	end
	btn.MouseButton1Click:Connect(function()
		if api._close then close() return end
		Library:_ensureGui()
		local catcher = Util.Button({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 70, Parent = Library._overlay })
		local viewport = Util.Viewport()
		local rowH, searchH = 28, opts.Search and 32 or 0
		local height = math.min(#options, 7) * rowH + searchH + 8
		local ap, asz = btn.AbsolutePosition, btn.AbsoluteSize
		local below = ap.Y + asz.Y + 4
		if below + height > viewport.Y - 6 then below = math.max(6, ap.Y - height - 4) end
		local pop = Util.Frame({ Position = UDim2.fromOffset(ap.X, below), Size = UDim2.fromOffset(asz.X, 0), ClipsDescendants = true, ZIndex = 71, Parent = catcher })
		Util.Corner(pop, 5)
		Util.Stroke(pop)
		Library:Bind(pop, { BackgroundColor3 = "Surface" })
		Util.Tween(pop, { Size = UDim2.fromOffset(asz.X, height) }, 0.16)
		local query = ""
		local scroll = Util.New("ScrollingFrame", {
			Position = UDim2.fromOffset(4, searchH + 4), Size = UDim2.new(1, -8, 1, -searchH - 8), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 72, Parent = pop,
		})
		Util.List(scroll, 0)
		local rows = {}
		local function build()
			for _, r in ipairs(rows) do r:Destroy() end
			table.clear(rows)
			for i, o in ipairs(options) do
				if query == "" or tostring(o):lower():find(query, 1, true) then
					local isSel = multi and selected[o] or (not multi and single == o)
					local b = Util.Button({ Size = UDim2.new(1, 0, 0, rowH), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 73, Parent = scroll })
					Util.Corner(b, 4)
					local l = Util.Label({ Text = tostring(o), Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(8, 0), ZIndex = 74, Parent = b })
					l.TextColor3 = isSel and Library.Theme.Accent or Library.Theme.Text
					local ck = Util.Label({ Text = isSel and "✓" or "", Size = UDim2.fromOffset(20, rowH), Position = UDim2.new(1, -24, 0, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 74, Parent = b })
					ck.TextColor3 = Library.Theme.Accent
					b.MouseEnter:Connect(function() b.BackgroundTransparency = 0 b.BackgroundColor3 = Library.Theme.SurfaceAlt end)
					b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
					b.MouseButton1Click:Connect(function()
						if multi then
							selected[o] = not selected[o] or nil
							label.Text = text()
							emit(api, api:Get())
							build()
						else
							api:Set(o)
							close()
						end
					end)
					table.insert(rows, b)
				end
			end
		end
		if opts.Search then
			local sb = Util.New("TextBox", {
				Size = UDim2.new(1, -8, 0, 26), Position = UDim2.fromOffset(4, 4), BorderSizePixel = 0, PlaceholderText = "Search…", Text = "",
				ClearTextOnFocus = false, FontFace = Device.Regular, TextSize = Device.TextSize - 1, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 73, Parent = pop,
			})
			Util.Corner(sb, 4)
			Util.Pad(sb, 0, 6, 0, 6)
			Library:Bind(sb, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
			sb:GetPropertyChangedSignal("Text"):Connect(function() query = sb.Text:lower() build() end)
		end
		build()
		Util.Tween(arrow, { Rotation = 180 }, 0.15)
		api._close = function()
			api._close = nil
			Util.Tween(arrow, { Rotation = 0 }, 0.15)
			catcher:Destroy()
		end
		catcher.MouseButton1Click:Connect(function()
			local m = UserInputService:GetMouseLocation()
			local inset = GuiService:GetGuiInset()
			local mx, my = m.X, m.Y - inset.Y
			local a, s = pop.AbsolutePosition, pop.AbsoluteSize
			if not (mx >= a.X and mx <= a.X + s.X and my >= a.Y and my <= a.Y + s.Y) then close() end
		end)
	end)
	registerFlag(api)
	if opts.Default ~= nil then emit(api, api:Get(), true) end
	return api
end

-- Input -----------------------------------------------------------------------------
function Section:Input(opts)
	opts = opts or {}
	local api = self:_row(opts, true)
	api.Type = "Input"
	local value = tostring(opts.Default or "")
	local height = opts.Multiline and (opts.Height or 72) or 30
	local box = Util.New("TextBox", {
		Size = UDim2.new(1, 0, 0, height), BorderSizePixel = 0, Text = value, PlaceholderText = opts.Placeholder or "",
		ClearTextOnFocus = opts.ClearOnFocus == true, MultiLine = opts.Multiline == true, TextWrapped = opts.Multiline == true,
		FontFace = Device.Regular, TextSize = Device.TextSize, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = opts.Multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center, Parent = api.Body,
	})
	Util.Corner(box, 5)
	Util.Pad(box, opts.Multiline and 6 or 0, 10, 0, 10)
	local stroke = Util.Stroke(box)
	Library:Bind(box, { BackgroundColor3 = "SurfaceAlt", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
	Library:Bind(stroke, { Color = "Stroke" })
	box.Focused:Connect(function() Util.Tween(stroke, { Color = Library.Theme.Accent }, 0.12) end)
	if opts.Numeric then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local t = box.Text
			local cleaned = t:gsub("[^%d%.%-]", "")
			cleaned = cleaned:gsub("(%-)", function(m, pos) return m end)
			if cleaned ~= t then box.Text = cleaned end
		end)
	end
	function api:Get() return opts.Numeric and tonumber(value) or value end
	function api:Set(v, silent)
		value = tostring(v == nil and "" or v)
		box.Text = value
		emit(self, self:Get(), silent)
	end
	function api:Serialize() return value end
	function api:Deserialize(d) self:Set(d) end
	box.FocusLost:Connect(function()
		Util.Tween(stroke, { Color = Library.Theme.Stroke }, 0.12)
		if box.Text == value then return end
		value = box.Text
		emit(api, api:Get())
	end)
	registerFlag(api)
	return api
end

--==================================================================--
-- 4. OPERATIONAL WIDGETS, NYZ TOOLS AND CONFIG MANAGER
--==================================================================--

-- Paragraph / status card -----------------------------------------------------
function Section:Paragraph(opts)
	opts = opts or {}
	local card = Util.Frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	Util.Corner(card, 5)
	local stroke = Util.Stroke(card)
	Library:Bind(card, { BackgroundColor3 = "SurfaceAlt" })
	Library:Bind(stroke, { Color = "Stroke" })
	Util.Pad(card, 8, 10, 8, 10)
	local img = Util.Image({ Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(0, 2), Parent = card })
	Library:Bind(img, { ImageColor3 = "Accent" })
	local has = Icons:ApplyIcon(img, opts.Icon)
	local textWrap = Util.Frame({ Size = UDim2.new(1, has and -22 or 0, 0, 0), Position = UDim2.fromOffset(has and 22 or 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = card })
	Util.List(textWrap, 3)
	local title = Util.Label({ Text = opts.Title or "", FontFace = Device.Bold, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1, Parent = textWrap })
	Library:Bind(title, { TextColor3 = "Text" })
	local body = Util.Label({ Text = opts.Content or "", TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = textWrap })
	Library:Bind(body, { TextColor3 = "SubText" })
	local api = { Row = card }
	function api:SetTitle(t) title.Text = t end
	function api:SetContent(t) body.Text = t end
	function api:SetIcon(n)
		has = Icons:ApplyIcon(img, n)
		textWrap.Position = UDim2.fromOffset(has and 22 or 0, 0)
		textWrap.Size = UDim2.new(1, has and -22 or 0, 0, 0)
	end
	function api:SetVisible(v) card.Visible = v end
	self:_register((opts.Title or "") .. " " .. (opts.Content or ""), card)
	return api
end

-- Console / log viewer ------------------------------------------------------------
function Section:Console(opts)
	opts = opts or {}
	local maxLines = opts.MaxLines or 200
	local autoScroll = opts.AutoScroll ~= false
	local frame = Util.Frame({ Size = UDim2.new(1, 0, 0, opts.Height or 150), LayoutOrder = self._order, Parent = self.Body })
	self._order += 1
	Util.Corner(frame, 5)
	local stroke = Util.Stroke(frame)
	Library:Bind(frame, { BackgroundColor3 = "Background" })
	Library:Bind(stroke, { Color = "Stroke" })
	local scroll = Util.New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = frame,
	})
	Util.Pad(scroll, 6, 8, 6, 8)
	Util.List(scroll, 1)
	local lines, plain, count = {}, {}, 0
	local colorFor = { Info = "Info", Success = "Good", Warn = "Warn", Error = "Bad" }
	local api = { Row = frame }
	function api:Log(level, text)
		level = colorFor[level] and level or "Info"
		count += 1
		local stamp = os.date("%H:%M:%S")
		local l = Util.Label({
			Text = string.format("[%s] %s  %s", stamp, level:upper(), tostring(text)), TextWrapped = true, FontFace = Device.Mono, TextSize = 12,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = count, Parent = scroll,
		})
		Library:Bind(l, { TextColor3 = colorFor[level] })
		table.insert(lines, l)
		table.insert(plain, l.Text)
		if #lines > maxLines then
			lines[1]:Destroy()
			table.remove(lines, 1)
			table.remove(plain, 1)
		end
		if autoScroll then
			task.defer(function() scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.AbsoluteCanvasSize.Y)) end)
		end
	end
	function api:Info(t) self:Log("Info", t) end
	
