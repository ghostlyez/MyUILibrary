--[[
	Nova UI v2 - modern Roblox UI library
	Icons: Molto (https://molto.pages.dev), 7 packs, drawn from spritesheets

	Icon strings:  "house" (Lucide, default), "ph:gear", "tabler:home",
	               "heroicons:...", "fluent:...", "solar:...", "material:..."
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local Nova = {}

local Theme = {
	Background = Color3.fromRGB(13, 13, 16),
	Sidebar = Color3.fromRGB(18, 18, 22),
	Card = Color3.fromRGB(23, 23, 28),
	Hover = Color3.fromRGB(32, 32, 39),
	Stroke = Color3.fromRGB(39, 39, 47),
	Text = Color3.fromRGB(240, 240, 244),
	Muted = Color3.fromRGB(140, 140, 154),
	Accent = Color3.fromRGB(124, 108, 255),
}
local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------- Icons
local PREFIXES = { ph = "phosphor", ["material-symbols"] = "material" }
local Molto
local fetching = false
local loading = {}

local function getMolto()
	while fetching do task.wait() end
	if Molto == nil then
		fetching = true
		local ok, result = pcall(function()
			return loadstring(game:HttpGet("https://molto.pages.dev/source.lua"))()
		end)
		Molto = ok and result or false
		fetching = false
		if not ok then warn("[Nova] icons unavailable:", result) end
	end
	return Molto
end

-- yields; returns the Molto asset (or nil) and the Molto library
function Nova.GetAsset(provider, name)
	local lib = getMolto()
	if not lib then return nil end
	while loading[provider] do task.wait() end
	loading[provider] = true
	local ok, asset = pcall(lib.GetAsset, name, provider)
	loading[provider] = nil
	return ok and asset or nil, lib
end

-- High resolution Lucide sources, pinned to fixed commits
local URLS = {
	footagesus = "https://raw.githubusercontent.com/Footagesus/Icons/46d30c19ba7bc601d6ec794a48dc3a89568b1eec/lucide/dist/Icons.lua",
	latte = "https://raw.githubusercontent.com/latte-soft/lucide-roblox/11213a3a4938c5594e0765d8671f2af52c5ab47e/lib/Icons.luau",
}
local cache, busy = {}, {}
-- latte-soft ships an older Lucide, so some newer names need their old one
local LATTE_NAMES = {
	house = "home", ["circle-alert"] = "alert-circle", ["triangle-alert"] = "alert-triangle",
	["circle-check"] = "check-circle-2", ["square-pen"] = "pen-square", ["circle-help"] = "help-circle", ["circle-x"] = "x-circle",
}
Nova.IconSource = "footagesus" -- "footagesus", "latte" or "molto"

function Nova.GetData(source)
	while busy[source] do task.wait() end
	if cache[source] == nil then
		busy[source] = true
		local ok, result = pcall(function()
			return loadstring(game:HttpGet(URLS[source]))()
		end)
		cache[source] = ok and result or false
		busy[source] = false
		if not ok then warn("[Nova] could not load " .. source, result) end
	end
	return cache[source]
end

-- yields; draws one icon from one source. "latte48" / "latte256" force a size
function Nova.ApplyIcon(image, source, name, pixels, stillWanted)
	local url, size, offset = nil, Vector2.zero, Vector2.zero
	if source == "footagesus" then
		local data = Nova.GetData(source)
		url = data and data[name]
	elseif string.sub(source, 1, 5) == "latte" then
		local data = Nova.GetData("latte")
		local key = source == "latte48" and "48px" or source == "latte256" and "256px" or ((pixels or 16) <= 24 and "48px" or "256px")
		local entry = data and (data[key][name] or data[key][LATTE_NAMES[name] or name])
		if entry then
			url = "rbxassetid://" .. entry[1]
			size = Vector2.new(entry[2][1], entry[2][2])
			offset = Vector2.new(entry[3][1], entry[3][2])
		end
	else
		local asset = Nova.GetAsset(source == "molto" and "lucide" or source, name)
		if asset then
			url, size, offset = asset.Url, asset.ImageRectSize, asset.ImageRectOffset
		end
	end
	if not url or (stillWanted and not stillWanted()) then return false end
	image.ImageRectSize = size
	image.ImageRectOffset = offset
	image.Image = url
	return true
end

-- "house", "latte:home", "foot:house", "molto:house", "ph:gear", ...
function Nova.SetIcon(image, spec)
	if not spec or spec == "" then return end
	image:SetAttribute("Icon", spec)
	task.spawn(function()
		local prefix, name = string.match(spec, "^([%w%-]+):(.+)$")
		name = name or spec
		if prefix == "foot" then prefix = "footagesus" end

		local chain
		if not prefix then
			chain = { Nova.IconSource, "latte", "molto" } -- next one fills in missing names
		elseif prefix == "footagesus" or prefix == "latte" or prefix == "molto" then
			chain = { prefix, "molto" }
		else
			chain = { PREFIXES[prefix] or prefix }
		end

		local function wanted()
			return image:GetAttribute("Icon") == spec
		end
		for _, source in chain do
			if not wanted() then return end
			if Nova.ApplyIcon(image, source, name, image.Size.X.Offset, wanted) then return end
		end
		warn("[Nova] icon unavailable:", spec)
	end)
end

---------------------------------------------------------------- Helpers
local function new(class, props, children)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then object.BorderSizePixel = 0 end
	local parent = props.Parent
	props.Parent = nil
	for key, value in props do object[key] = value end
	for _, child in children or {} do child.Parent = object end
	object.Parent = parent
	return object
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

local function stroke()
	return new("UIStroke", { Color = Theme.Stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function list(gap)
	return new("UIListLayout", { Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder })
end

local function padding(x, y)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y),
	})
end

local function tween(object, props, time, style, direction)
	local t = TweenService:Create(object, TweenInfo.new(time or 0.2, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function text(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextSize = props.TextSize or 13
	props.TextColor3 = props.TextColor3 or Theme.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextTruncate = props.TextTruncate or Enum.TextTruncate.AtEnd
	return new("TextLabel", props)
end

local function icon(spec, props)
	props.BackgroundTransparency = 1
	props.Size = props.Size or UDim2.fromOffset(16, 16)
	props.ImageColor3 = props.ImageColor3 or Theme.Muted
	local image = new("ImageLabel", props)
	Nova.SetIcon(image, spec)
	return image
end

local function button(props, children)
	props.Text = props.Text or ""
	props.AutoButtonColor = false
	return new("TextButton", props, children)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function call(callback, ...)
	if callback then task.spawn(callback, ...) end
end

---------------------------------------------------------------- Window
function Nova:CreateWindow(config)
	config = config or {}
	if config.Icons then Nova.IconSource = config.Icons end
	local accent = config.Accent or Theme.Accent
	local toggleKey = config.ToggleKey or Enum.KeyCode.RightControl
	local connections, painters = {}, {}
	local window = { Flags = {} }
	local binding = false

	local function connect(signal, fn)
		local connection = signal:Connect(fn)
		table.insert(connections, connection)
		return connection
	end

	-- runs now and again whenever the accent changes
	local function paint(fn)
		table.insert(painters, fn)
		fn()
	end

	local function drag(handle, onStart, onMove, onEnd)
		local active
		connect(handle.InputBegan, function(input)
			if not isPress(input) or active then return end
			active = input
			onStart(input)
			local moved, ended
			moved = UserInputService.InputChanged:Connect(function(change)
				if change == active or (active.UserInputType == Enum.UserInputType.MouseButton1 and change.UserInputType == Enum.UserInputType.MouseMovement) then
					onMove(change)
				end
			end)
			ended = UserInputService.InputEnded:Connect(function(finish)
				if finish == active or finish.UserInputType == Enum.UserInputType.MouseButton1 then
					active = nil
					moved:Disconnect()
					ended:Disconnect()
					if onEnd then onEnd() end
				end
			end)
		end)
	end

	local host = (typeof(gethui) == "function" and gethui()) or Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", {
		Name = "NovaUI", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50, Parent = host,
	})

	local size = config.Size or Vector2.new(600, 400)
	local full = UDim2.fromOffset(size.X, size.Y)
	-- static fit for small screens only, never animated
	local scale = new("UIScale", {})
	local main = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, 0), BackgroundColor3 = Theme.Background,
		ClipsDescendants = true, Parent = gui,
	}, { corner(12), stroke(), scale })

	local function fit()
		local view = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min((view.X - 24) / size.X, (view.Y - 24) / size.Y), 0.4, 1)
	end
	fit()
	connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), fit)

	-------------------------------------------------------- Sidebar
	local WIDE, NARROW, TOP = 160, 52, 52
	local sidebar = new("Frame", {
		Size = UDim2.new(0, WIDE, 1, 0), BackgroundColor3 = Theme.Sidebar, ClipsDescendants = true, Parent = main,
	}, { corner(12) })
	new("Frame", { Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 12, 1, 0), BackgroundColor3 = Theme.Sidebar, Parent = sidebar })

	local header = new("Frame", { Size = UDim2.new(1, 0, 0, TOP), BackgroundTransparency = 1, Active = true, Parent = sidebar })
	local logo = icon(config.Icon or "zap", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(20, 20), Parent = header })
	paint(function() logo.ImageColor3 = accent end)
	local title = text({
		Text = config.Title or "Nova", Font = Enum.Font.GothamBold, TextSize = 14,
		Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -52, 1, 0), Parent = header,
	})

	local tabList = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(1, 0, 1, -TOP - 88),
		BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar,
	}, { list(4), padding(8, 2) })

	local collapse = button({ Position = UDim2.new(0, 8, 1, -84), Size = UDim2.new(1, -16, 0, 30), BackgroundTransparency = 1, Parent = sidebar })
	local collapseIcon = icon("panel-left-close", { Position = UDim2.fromOffset(10, 7), Parent = collapse })

	-- player profile
	local player = Players.LocalPlayer
	new("Frame", { Position = UDim2.new(0, 8, 1, -49), Size = UDim2.new(1, -16, 0, 1), BackgroundColor3 = Theme.Stroke, Parent = sidebar })
	local avatar = new("ImageLabel", {
		Position = UDim2.new(0, 12, 1, -39), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Theme.Card, Parent = sidebar,
	}, { corner(14) })
	local who = text({ Text = player.DisplayName, TextSize = 12, Position = UDim2.new(0, 48, 1, -40), Size = UDim2.new(1, -54, 0, 16), Parent = sidebar })
	local handle = text({ Text = "@" .. player.Name, TextSize = 10, TextColor3 = Theme.Muted, Position = UDim2.new(0, 48, 1, -24), Size = UDim2.new(1, -54, 0, 14), Parent = sidebar })
	task.spawn(function()
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		if ok then avatar.Image = url end
	end)

	-------------------------------------------------------- Top bar
	local body = new("Frame", {
		Position = UDim2.fromOffset(WIDE, 0), Size = UDim2.new(1, -WIDE, 1, 0),
		BackgroundTransparency = 1, ClipsDescendants = true, Parent = main,
	})
	local topbar = new("Frame", { Size = UDim2.new(1, 0, 0, TOP), BackgroundTransparency = 1, Active = true, Parent = body })
	local heading = text({ Text = "", Font = Enum.Font.GothamBold, TextSize = 16, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -244, 1, 0), Parent = topbar })

	local searchBox = new("Frame", {
		Position = UDim2.new(1, -222, 0, 12), Size = UDim2.fromOffset(140, 28), BackgroundColor3 = Theme.Card, Parent = topbar,
	}, { corner(8), stroke() })
	icon("search", { Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(14, 14), Parent = searchBox })
	local search = new("TextBox", {
		Text = "", PlaceholderText = "Search", PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text,
		Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
		ClipsDescendants = true, BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -34, 1, 0), Parent = searchBox,
	})

	local function topButton(spec, offset, action)
		local b = button({
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, offset, 0.5, 0), Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Theme.Hover, BackgroundTransparency = 1, Parent = topbar,
		}, { corner(6) })
		local image = icon(spec, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b })
		connect(b.MouseEnter, function()
			tween(b, { BackgroundTransparency = 0 })
			tween(image, { ImageColor3 = Theme.Text })
		end)
		connect(b.MouseLeave, function()
			tween(b, { BackgroundTransparency = 1 })
			tween(image, { ImageColor3 = Theme.Muted })
		end)
		connect(b.Activated, action)
	end

	-------------------------------------------------------- Show / hide
	local opener = button({
		Visible = false, Position = UDim2.new(0, -60, 0.5, -22), Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Theme.Sidebar, Parent = gui,
	}, { corner(12), stroke() })
	local openerIcon = icon(config.Icon or "zap", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), Parent = opener })
	paint(function() openerIcon.ImageColor3 = accent end)

	local shown, token = true, 0
	function window:SetVisible(visible)
		if visible == shown then return end
		shown = visible
		token += 1
		local mine = token
		if visible then
			main.Visible = true
			opener.Visible = false
			tween(main, { Size = full }, 0.4)
		else
			tween(main, { Size = UDim2.fromOffset(size.X, 0) }, 0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			task.delay(0.25, function()
				if token ~= mine then return end
				main.Visible = false
				opener.Visible = true
				opener.Position = UDim2.new(0, -60, 0.5, -22)
				tween(opener, { Position = UDim2.new(0, 16, 0.5, -22) }, 0.4, Enum.EasingStyle.Back)
			end)
		end
	end

	local destroyed = false
	function window:Destroy()
		if destroyed then return end
		destroyed = true
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
		tween(main, { Size = UDim2.fromOffset(size.X, 0) }, 0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		task.delay(0.26, function() gui:Destroy() end)
	end

	topButton("x", -12, function() window:Destroy() end)
	topButton("minus", -44, function() window:SetVisible(false) end)
	connect(opener.Activated, function() window:SetVisible(true) end)
	connect(UserInputService.InputBegan, function(input, processed)
		if not processed and not binding and input.KeyCode == toggleKey then
			window:SetVisible(not shown)
		end
	end)

	for _, grip in { header, topbar } do
		local from, origin
		drag(grip, function(input)
			from, origin = input.Position, main.Position
		end, function(input)
			local delta = input.Position - from
			tween(main, { Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X, origin.Y.Scale, origin.Y.Offset + delta.Y) }, 0.12)
		end)
	end

	local tabs, selected, collapsed = {}, nil, false

	local function filter()
		if not selected then return end
		local query = string.lower(search.Text)
		for _, child in selected.page:GetChildren() do
			if child:IsA("GuiObject") then
				local key = child:GetAttribute("Search")
				child.Visible = query == "" or (key ~= nil and string.find(key, query, 1, true) ~= nil)
			end
		end
	end
	connect(search:GetPropertyChangedSignal("Text"), filter)

	connect(collapse.Activated, function()
		collapsed = not collapsed
		local width = collapsed and NARROW or WIDE
		tween(sidebar, { Size = UDim2.new(0, width, 1, 0) }, 0.3)
		tween(body, { Position = UDim2.fromOffset(width, 0), Size = UDim2.new(1, -width, 1, 0) }, 0.3)
		for _, label in { title, who, handle } do label.Visible = not collapsed end
		for _, tab in tabs do tab.label.Visible = not collapsed end
		Nova.SetIcon(collapseIcon, collapsed and "panel-left-open" or "panel-left-close")
	end)

	-------------------------------------------------------- Tabs
	function window:Tab(name, tabIcon)
		local tabButton = button({
			Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = #tabs + 1, Parent = tabList,
		}, { corner(8) })
		local bar = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 0), Parent = tabButton,
		}, { corner(2) })
		local image = icon(tabIcon or "circle", { Position = UDim2.fromOffset(10, 9), Parent = tabButton })
		local label = text({ Text = name, TextColor3 = Theme.Muted, Visible = not collapsed, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0), Parent = tabButton })

		local page = new("ScrollingFrame", {
			Visible = false, Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(1, 0, 1, -TOP),
			BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y, Parent = body,
		}, { list(8), padding(14, 4) })

		local entry = { label = label, page = page }
		table.insert(tabs, entry)

		local function refresh(animate)
			local on = selected == entry
			local t = animate and 0.25 or 0
			tabButton.BackgroundColor3 = accent
			bar.BackgroundColor3 = accent
			tween(tabButton, { BackgroundTransparency = on and 0.86 or 1 }, t)
			tween(bar, { Size = UDim2.fromOffset(3, on and 18 or 0) }, t, Enum.EasingStyle.Back)
			tween(image, { ImageColor3 = on and accent or Theme.Muted }, t)
			tween(label, { TextColor3 = on and Theme.Text or Theme.Muted }, t)
		end
		entry.refresh = refresh
		paint(function() refresh(false) end)

		local function select()
			if selected == entry then return end
			search.Text = ""
			selected = entry
			heading.Text = name
			for _, other in tabs do
				other.page.Visible = other == entry
				other.refresh(true)
			end
			page.Position = UDim2.fromOffset(0, TOP + 24)
			tween(page, { Position = UDim2.fromOffset(0, TOP) }, 0.35)
		end
		connect(tabButton.Activated, select)
		if not selected then select() end

		---------------------------------------------------- Elements
		local tab = {}
		local order = 0

		local function card(height, key, clickable)
			order += 1
			local props = { Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = Theme.Card, ClipsDescendants = true, LayoutOrder = order, Parent = page }
			local border = stroke()
			local frame = clickable and button(props, { corner(8), border }) or new("Frame", props, { corner(8), border })
			frame:SetAttribute("Search", string.lower(key or ""))
			connect(frame.MouseEnter, function()
				tween(border, { Color = accent:Lerp(Theme.Stroke, 0.45) })
				if clickable then tween(frame, { BackgroundColor3 = Theme.Hover }) end
			end)
			connect(frame.MouseLeave, function()
				tween(border, { Color = Theme.Stroke })
				if clickable then tween(frame, { BackgroundColor3 = Theme.Card }) end
			end)
			return frame
		end

		local function caption(parent, options, rightSpace)
			local x = 12
			if options.Icon then
				icon(options.Icon, { Position = UDim2.fromOffset(12, 12), Parent = parent })
				x = 36
			end
			return text({ Text = options.Text or "", Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - rightSpace, 0, 40), Parent = parent })
		end

		local function ripple(frame)
			connect(frame.InputBegan, function(input)
				if not isPress(input) then return end
				local x = (input.Position.X - frame.AbsolutePosition.X) / scale.Scale
				local y = (input.Position.Y - frame.AbsolutePosition.Y) / scale.Scale
				local circle = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(0, 0),
					BackgroundColor3 = accent, BackgroundTransparency = 0.7, Parent = frame,
				}, { corner(999) })
				local reach = frame.AbsoluteSize.X / scale.Scale * 2
				tween(circle, { Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1 }, 0.55)
				task.delay(0.56, function() circle:Destroy() end)
			end)
		end

		local function register(options, control)
			if options.Flag then window.Flags[options.Flag] = control end
			return control
		end

		-- empty card for your own content
		function tab:Custom(height, searchKey)
			return card(height, searchKey)
		end

		local function block(class, props, radius)
			local object = new(class, props)
			if radius then corner(radius).Parent = object end
			return object
		end

		-- animated bar chart: { Title, Unit, Series = { {Name, Color} }, Rows = { {Label, Values} } }
		function tab:Chart(options)
			local frame = card(40, options.Title)
			frame.AutomaticSize = Enum.AutomaticSize.Y
			list(4).Parent = frame
			padding(12, 10).Parent = frame
			local nextOrder = 0
			local function line(height)
				nextOrder += 1
				return block("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, LayoutOrder = nextOrder, Parent = frame })
			end
			local control = {}
			function control:Set(data)
				for _, child in frame:GetChildren() do
					if child:IsA("Frame") then child:Destroy() end
				end
				text({ Text = options.Title or "", Font = Enum.Font.GothamBold, Size = UDim2.fromScale(1, 1), Parent = line(18) })
				local top = 0
				for _, row in data do
					for _, v in row.Values do top = math.max(top, v) end
				end
				for _, row in data do
					text({ Text = row.Label, TextSize = 12, TextColor3 = Theme.Muted, Size = UDim2.fromScale(1, 1), Parent = line(18) })
					for i, series in options.Series do
						local v = row.Values[i]
						local holder = line(14)
						text({ Text = series.Name, TextSize = 11, TextColor3 = Theme.Muted, Size = UDim2.new(0, 80, 1, 0), Parent = holder })
						local track = block("Frame", { Position = UDim2.fromOffset(84, 2), Size = UDim2.new(1, -150, 0, 10), BackgroundColor3 = Theme.Background, Parent = holder }, 5)
						local bar = block("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = series.Color, Parent = track }, 5)
						text({
							Text = v and (tostring(math.floor(v * 10 + 0.5) / 10) .. (options.Unit or "")) or "n/a", TextSize = 11,
							TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -64, 0, 0), Size = UDim2.new(0, 64, 1, 0), Parent = holder,
						})
						if v and top > 0 then tween(bar, { Size = UDim2.fromScale(v / top, 1) }, 0.6) end
					end
				end
			end
			control:Set(options.Rows or {})
			return control
		end

		-- drag to move, buttons or mouse wheel to zoom; put content in .Content using scale sizes
		function tab:Viewer(options)
			local height = options.Height or 240
			local frame = card(height, options.Title)
			local content = block("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = frame })
			local surface = block("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = true, ZIndex = 2, Parent = frame })
			local zoom, pan = 1, Vector2.zero
			local function apply()
				tween(content, { Size = UDim2.fromScale(zoom, zoom), Position = UDim2.new(0.5, pan.X, 0.5, pan.Y) }, 0.15)
			end
			local function zoomBy(factor)
				local nextZoom = math.clamp(zoom * factor, 1, 8)
				pan *= nextZoom / zoom
				zoom = nextZoom
				if zoom == 1 then pan = Vector2.zero end
				apply()
			end
			local from, origin
			drag(surface, function(input)
				page.ScrollingEnabled = false
				from, origin = input.Position, pan
			end, function(input)
				local delta = input.Position - from
				pan = origin + Vector2.new(delta.X, delta.Y) / scale.Scale
				apply()
			end, function() page.ScrollingEnabled = true end)
			connect(surface.InputChanged, function(input)
				if input.UserInputType == Enum.UserInputType.MouseWheel then zoomBy(input.Position.Z > 0 and 1.25 or 0.8) end
			end)
			for i, spec in { { "plus", 1.5 }, { "minus", 1 / 1.5 } } do
				local b = button({ Position = UDim2.new(1, -36, 1, -36 * (3 - i)), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Theme.Hover, ZIndex = 3, Parent = frame })
				corner(8).Parent = b
				icon(spec[1], { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4, Parent = b })
				connect(b.Activated, function() zoomBy(spec[2]) end)
			end
			return { Content = content }
		end

		function tab:Section(label)
			order += 1
			text({ Text = string.upper(label), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Theme.Muted, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = order, Parent = page })
		end

		function tab:Label(options)
			local frame = card(40, options.Text)
			local label = caption(frame, options, 12)
			return { Set = function(_, value) label.Text = value end }
		end

		function tab:Paragraph(options)
			local frame = card(0, (options.Title or "") .. " " .. (options.Text or ""))
			frame.AutomaticSize = Enum.AutomaticSize.Y
			list(4).Parent = frame
			padding(12, 10).Parent = frame
			text({ Text = options.Title or "", Font = Enum.Font.GothamBold, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1, Parent = frame })
			local content = text({
				Text = options.Text or "", TextSize = 12, TextColor3 = Theme.Muted, TextWrapped = true, TextTruncate = Enum.TextTruncate.None,
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = frame,
			})
			return { Set = function(_, value) content.Text = value end }
		end

		function tab:Button(options)
			local frame = card(40, options.Text, true)
			caption(frame, options, 40)
			local arrow = icon("chevron-right", { Position = UDim2.new(1, -28, 0, 12), Parent = frame })
			ripple(frame)
			connect(frame.Activated, function()
				arrow.Position = UDim2.new(1, -22, 0, 12)
				tween(arrow, { Position = UDim2.new(1, -28, 0, 12) }, 0.4, Enum.EasingStyle.Back)
				call(options.Callback)
			end)
		end

		function tab:Toggle(options)
			local value = options.Default == true
			local frame = card(40, options.Text, true)
			caption(frame, options, 62)
			local track = new("Frame", { Position = UDim2.new(1, -50, 0, 10), Size = UDim2.fromOffset(38, 20), Parent = frame }, { corner(10) })
			local knob = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, Parent = track }, { corner(8) })
			local function render(t)
				tween(track, { BackgroundColor3 = value and accent or Theme.Stroke }, t)
				tween(knob, { Position = UDim2.new(0, value and 21 or 3, 0.5, 0) }, t, Enum.EasingStyle.Back)
				if t > 0 then
					knob.Size = UDim2.fromOffset(20, 12)
					tween(knob, { Size = UDim2.fromOffset(14, 14) }, t)
				end
			end
			paint(function() render(0) end)
			local control = {}
			function control:Set(state)
				value = state == true
				render(0.3)
				call(options.Callback, value)
			end
			function control:Get() return value end
			connect(frame.Activated, function() control:Set(not value) end)
			return register(options, control)
		end

		function tab:Slider(options)
			local low, high, step = options.Min or 0, options.Max or 100, options.Step or 1
			local value
			local frame = card(56, options.Text)
			caption(frame, options, 80)
			local readout = text({ Text = "", TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -82, 0, 0), Size = UDim2.fromOffset(70, 40), Parent = frame })
			local hit = new("Frame", { Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 20), BackgroundTransparency = 1, Active = true, Parent = frame })
			local rail = new("Frame", { Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Theme.Stroke, Parent = hit }, { corner(3) })
			local fill = new("Frame", { Size = UDim2.fromScale(0, 1), Parent = rail }, { corner(3) })
			local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = WHITE, Parent = fill }, { corner(10) })
			paint(function() fill.BackgroundColor3 = accent end)

			local control = {}
			local function apply(number, silent)
				number = math.clamp(low + math.floor((number - low) / step + 0.5) * step, low, high)
				if number == value then return end
				value = number
				tween(fill, { Size = UDim2.fromScale(high > low and (number - low) / (high - low) or 0, 1) }, silent and 0 or 0.12)
				readout.Text = tostring(math.floor(number * 1000 + 0.5) / 1000) .. (options.Suffix or "")
				if not silent then call(options.Callback, number) end
			end
			function control:Set(number) apply(number) end
			function control:Get() return value end
			apply(options.Default or low, true)

			local function follow(input)
				local alpha = math.clamp((input.Position.X - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
				apply(low + (high - low) * alpha)
			end
			drag(hit, function(input)
				page.ScrollingEnabled = false
				tween(knob, { Size = UDim2.fromOffset(16, 16) }, 0.2, Enum.EasingStyle.Back)
				follow(input)
			end, follow, function()
				page.ScrollingEnabled = true
				tween(knob, { Size = UDim2.fromOffset(10, 10) })
			end)
			return register(options, control)
		end

		-- set Multi = true to pick several
		function tab:Dropdown(options)
			local multi = options.Multi == true
			local chosen, choices, rows = {}, {}, {}
			local open = false
			local frame = card(40, options.Text)
			caption(frame, options, 170)
			local head = button({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = frame })
			local current = text({ Text = "Select", TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -166, 0, 0), Size = UDim2.fromOffset(130, 40), Parent = frame })
			local arrow = icon("chevron-down", { Position = UDim2.new(1, -28, 0, 12), Parent = frame })
			local holder = new("Frame", { Position = UDim2.fromOffset(6, 42), Size = UDim2.new(1, -12, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = frame }, { list(2) })

			local control = {}
			local function selection()
				local out = {}
				for _, choice in choices do
					if chosen[choice] then table.insert(out, choice) end
				end
				return out
			end
			local function render()
				local picked = selection()
				current.Text = #picked > 0 and table.concat(picked, ", ") or "Select"
				for choice, row in rows do
					row.TextColor3 = chosen[choice] and accent or Theme.Text
				end
			end
			local function setOpen(state)
				open = state
				tween(frame, { Size = UDim2.new(1, 0, 0, open and 46 + #choices * 30 or 40) }, 0.3)
				tween(arrow, { Rotation = open and 180 or 0 }, 0.3)
			end
			function control:Get()
				if multi then return selection() end
				return selection()[1]
			end
			function control:Set(value)
				table.clear(chosen)
				for _, choice in type(value) == "table" and value or { value } do
					chosen[choice] = true
				end
				render()
				call(options.Callback, control:Get())
			end
			function control:Refresh(list_)
				for _, row in rows do row:Destroy() end
				table.clear(rows)
				choices = list_
				for index, choice in choices do
					local row = button({
						Text = choice, Font = Enum.Font.GothamMedium, TextSize = 13, Size = UDim2.new(1, 0, 0, 28),
						LayoutOrder = index, BackgroundColor3 = Theme.Hover, BackgroundTransparency = 1, Parent = holder,
					}, { corner(6) })
					rows[choice] = row
					row.MouseEnter:Connect(function() tween(row, { BackgroundTransparency = 0 }, 0.12) end)
					row.MouseLeave:Connect(function() tween(row, { BackgroundTransparency = 1 }, 0.12) end)
					row.Activated:Connect(function()
						if multi then
							chosen[choice] = not chosen[choice] or nil
							render()
							call(options.Callback, selection())
						else
							control:Set(choice)
							setOpen(false)
						end
					end)
				end
				render()
				if open then setOpen(true) end
			end
			control:Refresh(options.Options or {})
			if options.Default then
				for _, choice in type(options.Default) == "table" and options.Default or { options.Default } do
					chosen[choice] = true
				end
			end
			paint(render)
			connect(head.Activated, function() setOpen(not open) end)
			return register(options, control)
		end

		function tab:Input(options)
			local frame = card(40, options.Text)
			caption(frame, options, 180)
			local border = stroke()
			local box = new("TextBox", {
				Text = options.Default or "", PlaceholderText = options.Placeholder or "Type...",
				Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Theme.Text, PlaceholderColor3 = Theme.Muted,
				ClearTextOnFocus = false, ClipsDescendants = true, BackgroundColor3 = Theme.Background,
				Position = UDim2.new(1, -168, 0, 7), Size = UDim2.fromOffset(160, 26), Parent = frame,
			}, { corner(6), border, padding(8, 0) })
			connect(box.Focused, function() tween(border, { Color = accent }) end)
			connect(box.FocusLost, function()
				tween(border, { Color = Theme.Stroke })
				call(options.Callback, box.Text)
			end)
			return register(options, {
				Set = function(_, v)
					box.Text = v
					call(options.Callback, v)
				end,
				Get = function() return box.Text end,
			})
		end

		function tab:Keybind(options)
			local key = options.Default or Enum.KeyCode.E
			local listening = false
			local frame = card(40, options.Text, true)
			caption(frame, options, 110)
			local chip = text({ Text = key.Name, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(1, -102, 0, 8), Size = UDim2.fromOffset(90, 24), Parent = frame })
			chip.BackgroundTransparency = 0
			chip.BackgroundColor3 = Theme.Background
			corner(6).Parent = chip
			local control = {}
			function control:Set(newKey)
				key = newKey
				chip.Text = key.Name
			end
			function control:Get() return key end
			connect(frame.Activated, function()
				listening, binding = true, true
				chip.Text = "..."
				tween(chip, { BackgroundColor3 = accent })
			end)
			connect(UserInputService.InputBegan, function(input, processed)
				if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
				if listening then
					listening = false
					if input.KeyCode ~= Enum.KeyCode.Escape then key = input.KeyCode end
					chip.Text = key.Name
					tween(chip, { BackgroundColor3 = Theme.Background })
					task.defer(function() binding = false end)
				elseif not processed and not binding and input.KeyCode == key then
					call(options.Callback, key)
				end
			end)
			return register(options, control)
		end

		function tab:ColorPicker(options)
			local hue, sat, val = (options.Default or accent):ToHSV()
			local open = false
			local frame = card(40, options.Text)
			caption(frame, options, 60)
			local head = button({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = frame })
			local swatch = new("Frame", { Position = UDim2.new(1, -40, 0, 10), Size = UDim2.fromOffset(28, 20), Parent = frame }, { corner(6), stroke() })

			local square = new("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 100), Active = true, Parent = frame }, { corner(6) })
			local whiteLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, Parent = square }, {
				corner(6), new("UIGradient", { Transparency = NumberSequence.new(0, 1) }),
			})
			new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), Parent = whiteLayer }, {
				corner(6), new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
			})
			local cursor = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = WHITE, ZIndex = 3, Parent = square }, {
				corner(10), new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5 }),
			})
			local points = {}
			for i = 0, 6 do
				table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
			end
			local hueBar = new("Frame", { Position = UDim2.fromOffset(12, 154), Size = UDim2.new(1, -24, 0, 12), BackgroundColor3 = WHITE, Active = true, Parent = frame }, {
				corner(6), new("UIGradient", { Color = ColorSequence.new(points) }),
			})
			local hueCursor = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 16), BackgroundColor3 = WHITE, Parent = hueBar }, { corner(3), stroke() })

			local control = {}
			local function render()
				local color = Color3.fromHSV(hue, sat, val)
				swatch.BackgroundColor3 = color
				square.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
				cursor.Position = UDim2.fromScale(sat, 1 - val)
				hueCursor.Position = UDim2.fromScale(hue, 0.5)
				return color
			end
			function control:Set(color)
				hue, sat, val = color:ToHSV()
				call(options.Callback, render())
			end
			function control:Get() return Color3.fromHSV(hue, sat, val) end
			local function ratio(input, target)
				local x = (input.Position.X - target.AbsolutePosition.X) / math.max(target.AbsoluteSize.X, 1)
				local y = (input.Position.Y - target.AbsolutePosition.Y) / math.max(target.AbsoluteSize.Y, 1)
				return math.clamp(x, 0, 1), math.clamp(y, 0, 1)
			end
			local function pick(target, apply)
				local function move(input)
					apply(ratio(input, target))
					call(options.Callback, render())
				end
				drag(target, function(input)
					page.ScrollingEnabled = false
					move(input)
				end, move, function() page.ScrollingEnabled = true end)
			end
			pick(square, function(x, y) sat, val = x, 1 - y end)
			pick(hueBar, function(x) hue = x end)
			render()
			connect(head.Activated, function()
				open = not open
				tween(frame, { Size = UDim2.new(1, 0, 0, open and 178 or 40) }, 0.3)
			end)
			return register(options, control)
		end

		return tab
	end

	-------------------------------------------------------- Accent and config
	function window:SetAccent(color)
		accent = color
		for _, fn in painters do fn() end
	end

	function window:SaveConfig(name)
		if not writefile then return false end
		local data = {}
		for flag, control in window.Flags do
			local value = control:Get()
			if typeof(value) == "Color3" then
				value = { color = value:ToHex() }
			elseif typeof(value) == "EnumItem" then
				value = { key = value.Name }
			end
			data[flag] = value
		end
		return pcall(writefile, name .. ".json", HttpService:JSONEncode(data))
	end

	function window:LoadConfig(name)
		if not readfile then return false end
		local ok, data = pcall(function() return HttpService:JSONDecode(readfile(name .. ".json")) end)
		if not ok then return false end
		for flag, value in data do
			local control = window.Flags[flag]
			if control then
				if type(value) == "table" and value.color then
					value = Color3.fromHex(value.color)
				elseif type(value) == "table" and value.key then
					value = Enum.KeyCode[value.key]
				end
				control:Set(value)
			end
		end
		return true
	end

	-------------------------------------------------------- Notifications
	local toasts = new("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.new(0, 270, 1, -32),
		BackgroundTransparency = 1, Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }) })
	local toastOrder = 0

	function window:Notify(options)
		if destroyed then return end
		toastOrder += 1
		local duration = options.Duration or 4
		local slot = new("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, LayoutOrder = toastOrder, Parent = toasts })
		local toast = new("Frame", { Position = UDim2.new(1, 40, 0, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Sidebar, ClipsDescendants = true, Parent = slot }, { corner(10), stroke() })
		icon(options.Icon or "info", { Position = UDim2.fromOffset(14, 20), Size = UDim2.fromOffset(18, 18), ImageColor3 = accent, Parent = toast })
		text({ Text = options.Title or "Notice", Font = Enum.Font.GothamBold, Position = UDim2.fromOffset(44, 11), Size = UDim2.new(1, -54, 0, 18), Parent = toast })
		text({ Text = options.Text or "", TextSize = 12, TextColor3 = Theme.Muted, Position = UDim2.fromOffset(44, 30), Size = UDim2.new(1, -54, 0, 16), Parent = toast })
		local timer = new("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = accent, Parent = toast })
		tween(toast, { Position = UDim2.fromOffset(0, 0) }, 0.45, Enum.EasingStyle.Back)
		tween(timer, { Size = UDim2.new(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)
		task.delay(duration, function()
			tween(toast, { Position = UDim2.new(1, 40, 0, 0) }, 0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			task.wait(0.3)
			slot.ClipsDescendants = true
			tween(slot, { Size = UDim2.new(1, 0, 0, 0) }, 0.2)
			task.wait(0.2)
			slot:Destroy()
		end)
	end

	tween(main, { Size = full }, 0.45)
	return window
end

return Nova
