--[[
	Nova UI - small, modern Roblox UI library
	Icons: Molto (https://molto.pages.dev), 7 packs behind one loader

	Icon strings:  "house"  (Lucide, default)
	               "ph:gear"  "tabler:home"  "heroicons:..."  "fluent:..."
	               "solar:..."  "material-symbols:..."  (or "material:...")
	Browse names:  https://molto.pages.dev/icons/
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Nova = {}

local Theme = {
	Background = Color3.fromRGB(14, 14, 17),
	Sidebar = Color3.fromRGB(19, 19, 23),
	Card = Color3.fromRGB(24, 24, 29),
	Hover = Color3.fromRGB(33, 33, 40),
	Stroke = Color3.fromRGB(40, 40, 48),
	Text = Color3.fromRGB(240, 240, 244),
	Muted = Color3.fromRGB(142, 142, 155),
	Accent = Color3.fromRGB(124, 108, 255),
}

---------------------------------------------------------------- Icons
local PREFIXES = { ph = "phosphor", ["material-symbols"] = "material" }
local Molto
local loading = {} -- provider -> true while its data downloads

local fetching = false

local function getMolto()
	while fetching do task.wait() end -- only one download of the loader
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

-- Puts any Molto icon on an ImageLabel. Never blocks the caller.
function Nova.SetIcon(image, spec)
	if not spec or spec == "" then return end
	image:SetAttribute("Icon", spec)
	task.spawn(function()
		local prefix, name = string.match(spec, "^([%w%-]+):(.+)$")
		local provider = prefix and (PREFIXES[prefix] or prefix) or "lucide"
		local lib = getMolto()
		if not lib then return end

		while loading[provider] do task.wait() end
		loading[provider] = true
		local ok, asset = pcall(lib.GetAsset, name or spec, provider)
		loading[provider] = nil

		if image:GetAttribute("Icon") ~= spec then return end -- changed meanwhile
		if ok and asset then
			image.Image = asset.Url
			image.ImageRectSize = asset.ImageRectSize
			image.ImageRectOffset = asset.ImageRectOffset
		else
			warn("[Nova] unknown icon:", spec)
		end
	end)
end

---------------------------------------------------------------- Helpers
local function new(class, props, children)
	local object = Instance.new(class)
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	local parent = props.Parent
	props.Parent = nil
	for key, value in props do
		object[key] = value
	end
	for _, child in children or {} do
		child.Parent = object
	end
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

local function tween(object, props, time)
	TweenService:Create(object, TweenInfo.new(time or 0.16, Enum.EasingStyle.Quint), props):Play()
end

local function text(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextSize = props.TextSize or 13
	props.TextColor3 = props.TextColor3 or Theme.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextTruncate = Enum.TextTruncate.AtEnd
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

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function call(callback, ...)
	if callback then task.spawn(callback, ...) end
end

---------------------------------------------------------------- Window
function Nova:CreateWindow(config)
	config = config or {}
	local accent = config.Accent or Theme.Accent
	local toggleKey = config.ToggleKey or Enum.KeyCode.RightControl
	local connections = {}
	local window = {}

	local function connect(signal, fn)
		local connection = signal:Connect(fn)
		table.insert(connections, connection)
		return connection
	end

	-- follows one press (mouse or finger) until it is released
	local function drag(handle, onStart, onMove, onEnd)
		local active, moved, ended
		connect(handle.InputBegan, function(input)
			if not isPress(input) or active then return end
			active = input
			onStart(input)
			moved = UserInputService.InputChanged:Connect(function(change)
				if change == active or change.UserInputType == Enum.UserInputType.MouseMovement then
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

	local host = (typeof(gethui) == "function" and gethui())
		or Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", {
		Name = "NovaUI", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50, Parent = host,
	})

	local size = config.Size or Vector2.new(580, 380)
	local scale = new("UIScale", {})
	local main = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Theme.Background,
		ClipsDescendants = true, Parent = gui,
	}, { corner(12), stroke(), scale })

	local function fit()
		local view = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(1, (view.X - 24) / size.X, (view.Y - 24) / size.Y)
	end
	fit()
	connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), fit)

	-- sidebar
	local WIDE, NARROW = 156, 52
	local sidebar = new("Frame", {
		Size = UDim2.new(0, WIDE, 1, 0), BackgroundColor3 = Theme.Sidebar,
		ClipsDescendants = true, Parent = main,
	}, { corner(12) })
	-- squares off the sidebar's right corners
	new("Frame", { Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 12, 1, 0), BackgroundColor3 = Theme.Sidebar, Parent = sidebar })

	local header = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Active = true, Parent = sidebar,
	})
	icon(config.Icon or "zap", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(20, 20), ImageColor3 = accent, Parent = header })
	local title = text({
		Text = config.Title or "Nova", Font = Enum.Font.GothamBold, TextSize = 14,
		Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -52, 1, 0), Parent = header,
	})

	local tabList = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 1, -96),
		BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar,
	}, { list(4), padding(8, 2) })

	local collapse = new("TextButton", {
		Text = "", AutoButtonColor = false, Position = UDim2.new(0, 8, 1, -40),
		Size = UDim2.new(1, -16, 0, 32), BackgroundTransparency = 1, Parent = sidebar,
	})
	local collapseIcon = icon("panel-left-close", { Position = UDim2.fromOffset(10, 8), Parent = collapse })

	-- top bar and pages
	local body = new("Frame", {
		Position = UDim2.fromOffset(WIDE, 0), Size = UDim2.new(1, -WIDE, 1, 0),
		BackgroundTransparency = 1, Parent = main,
	})
	local topbar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Active = true, Parent = body,
	})
	local heading = text({
		Text = "", Font = Enum.Font.GothamBold, TextSize = 16,
		Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -96, 1, 0), Parent = topbar,
	})

	local function topButton(spec, offset, action)
		local button = new("TextButton", {
			Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offset, 0.5, 0), Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Theme.Hover, BackgroundTransparency = 1, Parent = topbar,
		}, { corner(6) })
		icon(spec, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = button })
		connect(button.MouseEnter, function() tween(button, { BackgroundTransparency = 0 }) end)
		connect(button.MouseLeave, function() tween(button, { BackgroundTransparency = 1 }) end)
		connect(button.Activated, action)
	end

	-- floating button brings the window back (needed on phones)
	local opener = new("TextButton", {
		Text = "", AutoButtonColor = false, Visible = false, Position = UDim2.new(0, 16, 0.5, -22),
		Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Theme.Sidebar, Parent = gui,
	}, { corner(12), stroke() })
	icon(config.Icon or "zap", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), ImageColor3 = accent, Parent = opener })

	function window:SetVisible(visible)
		main.Visible = visible
		opener.Visible = not visible
	end

	function window:Destroy()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		gui:Destroy()
	end

	topButton("x", -12, function() window:Destroy() end)
	topButton("minus", -44, function() window:SetVisible(false) end)
	connect(opener.Activated, function() window:SetVisible(true) end)
	connect(UserInputService.InputBegan, function(input, processed)
		if not processed and input.KeyCode == toggleKey then
			window:SetVisible(not main.Visible)
		end
	end)

	for _, handle in { header, topbar } do
		local from, origin
		drag(handle, function(input)
			from, origin = input.Position, main.Position
		end, function(input)
			local delta = input.Position - from
			main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + delta.X, origin.Y.Scale, origin.Y.Offset + delta.Y)
		end)
	end

	local tabs, selected, collapsed = {}, nil, false

	connect(collapse.Activated, function()
		collapsed = not collapsed
		local width = collapsed and NARROW or WIDE
		tween(sidebar, { Size = UDim2.new(0, width, 1, 0) })
		tween(body, { Position = UDim2.fromOffset(width, 0), Size = UDim2.new(1, -width, 1, 0) })
		title.Visible = not collapsed
		for _, tab in tabs do
			tab.label.Visible = not collapsed
		end
		Nova.SetIcon(collapseIcon, collapsed and "panel-left-open" or "panel-left-close")
	end)

	-------------------------------------------------------- Tabs
	function window:Tab(name, tabIcon)
		local button = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = accent, BackgroundTransparency = 1, LayoutOrder = #tabs + 1, Parent = tabList,
		}, { corner(8) })
		local image = icon(tabIcon or "circle", { Position = UDim2.fromOffset(10, 9), Parent = button })
		local label = text({
			Text = name, TextColor3 = Theme.Muted, Visible = not collapsed,
			Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0), Parent = button,
		})

		local page = new("ScrollingFrame", {
			Visible = false, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 1, -52),
			BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y, Parent = body,
		}, { list(8), padding(14, 4) })

		local entry = { button = button, image = image, label = label, page = page, name = name }
		table.insert(tabs, entry)

		local function select()
			selected = entry
			heading.Text = name
			for _, other in tabs do
				local on = other == entry
				other.page.Visible = on
				tween(other.button, { BackgroundTransparency = on and 0.85 or 1 })
				tween(other.image, { ImageColor3 = on and accent or Theme.Muted })
				tween(other.label, { TextColor3 = on and Theme.Text or Theme.Muted })
			end
		end
		connect(button.Activated, select)
		if not selected then select() end

		---------------------------------------------------- Elements
		local tab = {}
		local order = 0

		local function card(height, clickable)
			order += 1
			local frame = new(clickable and "TextButton" or "Frame", {
				Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = Theme.Card,
				LayoutOrder = order, Parent = page,
			}, { corner(8), stroke() })
			if clickable then
				frame.Text = ""
				frame.AutoButtonColor = false
				connect(frame.MouseEnter, function() tween(frame, { BackgroundColor3 = Theme.Hover }) end)
				connect(frame.MouseLeave, function() tween(frame, { BackgroundColor3 = Theme.Card }) end)
			end
			return frame
		end

		-- left side shared by every element: optional icon + name
		local function caption(parent, options, rightSpace)
			local x = 12
			if options.Icon then
				icon(options.Icon, { Position = UDim2.fromOffset(12, 12), Parent = parent })
				x = 36
			end
			return text({
				Text = options.Text or "", Position = UDim2.fromOffset(x, 0),
				Size = UDim2.new(1, -x - rightSpace, 0, 40), Parent = parent,
			})
		end

		function tab:Section(label)
			order += 1
			text({
				Text = string.upper(label), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Theme.Muted,
				Size = UDim2.new(1, 0, 0, 20), LayoutOrder = order, Parent = page,
			})
		end

		function tab:Label(options)
			local frame = card(40)
			local label = caption(frame, options, 12)
			return { Set = function(_, value) label.Text = value end }
		end

		function tab:Button(options)
			local frame = card(40, true)
			caption(frame, options, 40)
			icon("chevron-right", { Position = UDim2.new(1, -28, 0, 12), Parent = frame })
			connect(frame.Activated, function() call(options.Callback) end)
		end

		function tab:Toggle(options)
			local value = options.Default == true
			local frame = card(40, true)
			caption(frame, options, 60)
			local track = new("Frame", {
				Position = UDim2.new(1, -48, 0, 10), Size = UDim2.fromOffset(36, 20),
				BackgroundColor3 = value and accent or Theme.Stroke, Parent = frame,
			}, { corner(10) })
			local knob = new("Frame", {
				Position = UDim2.fromOffset(value and 18 or 2, 2), Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = Color3.new(1, 1, 1), Parent = track,
			}, { corner(8) })
			local control = {}
			function control:Set(state)
				value = state == true
				tween(track, { BackgroundColor3 = value and accent or Theme.Stroke })
				tween(knob, { Position = UDim2.fromOffset(value and 18 or 2, 2) })
				call(options.Callback, value)
			end
			function control:Get() return value end
			connect(frame.Activated, function() control:Set(not value) end)
			return control
		end

		function tab:Slider(options)
			local low, high, step = options.Min or 0, options.Max or 100, options.Step or 1
			local value
			local frame = card(56)
			caption(frame, options, 70)
			local readout = text({
				Text = "", TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -72, 0, 0), Size = UDim2.fromOffset(60, 40), Parent = frame,
			})
			local hit = new("Frame", {
				Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 20),
				BackgroundTransparency = 1, Active = true, Parent = frame,
			})
			local rail = new("Frame", {
				Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, 0, 0, 6),
				BackgroundColor3 = Theme.Stroke, Parent = hit,
			}, { corner(3) })
			local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = accent, Parent = rail }, { corner(3) })

			local control = {}
			local function apply(number, silent)
				number = math.clamp(low + math.floor((number - low) / step + 0.5) * step, low, high)
				if number == value then return end
				value = number
				fill.Size = UDim2.fromScale(high > low and (number - low) / (high - low) or 0, 1)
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
				follow(input)
			end, follow, function()
				page.ScrollingEnabled = true
			end)
			return control
		end

		function tab:Dropdown(options)
			local value = options.Default
			local open = false
			local frame = card(40)
			frame.ClipsDescendants = true
			caption(frame, options, 160)
			local head = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = frame })
			local current = text({
				Text = value or "Select", TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -156, 0, 0), Size = UDim2.fromOffset(120, 40), Parent = frame,
			})
			local arrow = icon("chevron-down", { Position = UDim2.new(1, -28, 0, 12), Parent = frame })
			local holder = new("Frame", {
				Position = UDim2.fromOffset(6, 42), Size = UDim2.new(1, -12, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = frame,
			}, { list(2) })

			local rows = 0
			local function setOpen(state)
				open = state
				tween(frame, { Size = UDim2.new(1, 0, 0, open and 46 + rows * 30 or 40) })
				tween(arrow, { Rotation = open and 180 or 0 })
			end

			local control = {}
			function control:Set(choice)
				value = choice
				current.Text = choice or "Select"
				call(options.Callback, choice)
			end
			function control:Get() return value end
			function control:Refresh(choices)
				for _, child in holder:GetChildren() do
					if child:IsA("TextButton") then child:Destroy() end
				end
				rows = #choices
				for index, choice in choices do
					local row = new("TextButton", {
						Text = choice, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.Text,
						AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = index,
						BackgroundColor3 = Theme.Hover, BackgroundTransparency = 1, Parent = holder,
					}, { corner(6) })
					row.MouseEnter:Connect(function() row.BackgroundTransparency = 0 end)
					row.MouseLeave:Connect(function() row.BackgroundTransparency = 1 end)
					row.Activated:Connect(function()
						control:Set(choice)
						setOpen(false)
					end)
				end
				if open then setOpen(true) end
			end
			control:Refresh(options.Options or {})
			connect(head.Activated, function() setOpen(not open) end)
			return control
		end

		function tab:Input(options)
			local frame = card(40)
			caption(frame, options, 180)
			local box = new("TextBox", {
				Text = options.Default or "", PlaceholderText = options.Placeholder or "Type...",
				Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Theme.Text, PlaceholderColor3 = Theme.Muted,
				ClearTextOnFocus = false, ClipsDescendants = true, BackgroundColor3 = Theme.Background,
				Position = UDim2.new(1, -168, 0, 7), Size = UDim2.fromOffset(160, 26), Parent = frame,
			}, { corner(6), stroke(), padding(8, 0) })
			connect(box.FocusLost, function() call(options.Callback, box.Text) end)
			return { Set = function(_, v) box.Text = v end, Get = function() return box.Text end }
		end

		return tab
	end

	-------------------------------------------------------- Notifications
	local toasts = new("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0, 260, 1, -32), BackgroundTransparency = 1, Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }) })

	function window:Notify(options)
		local toast = new("Frame", {
			Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Theme.Sidebar, Parent = toasts,
		}, { corner(10), stroke() })
		icon(options.Icon or "info", { Position = UDim2.fromOffset(14, 20), Size = UDim2.fromOffset(18, 18), ImageColor3 = accent, Parent = toast })
		text({ Text = options.Title or "Notice", Font = Enum.Font.GothamBold, Position = UDim2.fromOffset(44, 11), Size = UDim2.new(1, -54, 0, 18), Parent = toast })
		text({ Text = options.Text or "", TextSize = 12, TextColor3 = Theme.Muted, Position = UDim2.fromOffset(44, 30), Size = UDim2.new(1, -54, 0, 16), Parent = toast })
		task.delay(options.Duration or 4, function() toast:Destroy() end)
	end

	return window
end

return Nova
