-- MoltoHub UI Library (Standalone, No UIScale, Mobile-Friendly, Wind/Rayfield-Inspired)
-- Host this file as MoltoUI.lua (or .txt) and load via loadstring.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

local MoltoUI = {
	Version = "1.0.0",
	Icons = {
		BaseUrl = "https://molto.pages.dev",
		Registry = {
			home = "rbxassetid://10723407389",
			eye = "rbxassetid://10723346959",
			target = "rbxassetid://10734975486",
			sliders = "rbxassetid://10734972234",
			settings = "rbxassetid://10734950309",
			list = "rbxassetid://10723375250",
			check = "rbxassetid://10709790644",
			search = "rbxassetid://10734943674",
			sparkles = "rbxassetid://10734966248",
			user = "rbxassetid://10747373176",
			refresh = "rbxassetid://10734933222",
			bell = "rbxassetid://10709775704",
			chevron = "rbxassetid://10709791523",
		},
	},
	Theme = {
		Background = Color3.fromRGB(17, 19, 24),
		Sidebar = Color3.fromRGB(22, 25, 32),
		Surface = Color3.fromRGB(28, 32, 41),
		SurfaceHover = Color3.fromRGB(36, 41, 53),
		Border = Color3.fromRGB(48, 54, 68),
		Accent = Color3.fromRGB(66, 135, 245),
		AccentSoft = Color3.fromRGB(42, 74, 128),
		Text = Color3.fromRGB(238, 242, 248),
		TextMuted = Color3.fromRGB(154, 164, 182),
		Success = Color3.fromRGB(72, 199, 142),
		Warning = Color3.fromRGB(240, 180, 65),
		Error = Color3.fromRGB(235, 87, 87),
	},
	ActiveWindows = {},
}

local function safeParent()
	local ok, res = pcall(function()
		return gethui and gethui() or CoreGui
	end)
	if ok and res then
		return res
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return pg or CoreGui
end

local function create(className, props, children)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then
				inst[k] = v
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent, radius)
	return create("UICorner", {
		CornerRadius = UDim.new(0, radius or 8),
		Parent = parent,
	})
end

local function stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Color = color or MoltoUI.Theme.Border,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function tween(obj, info, goal)
	local tw = TweenService:Create(obj, info or TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- Icon resolver supporting molto.pages.dev names, rbxassetid://, or numeric IDs
function MoltoUI:ResolveIcon(icon)
	if not icon or icon == "" then
		return ""
	end
	if typeof(icon) == "number" then
		return "rbxassetid://" .. tostring(icon)
	end
	local s = tostring(icon)
	if s:sub(1, 13) == "rbxassetid://" or s:sub(1, 13) == "rbxasset://" then
		return s
	end
	if tonumber(s) then
		return "rbxassetid://" .. s
	end
	local key = s:lower():gsub("^lucide%-", ""):gsub("^tabler%-", "")
	if self.Icons.Registry[key] then
		return self.Icons.Registry[key]
	end
	-- Optional manifest sync from molto.pages.dev (safe pcall, never blocks UI)
	if not self.Icons._ManifestLoaded and typeof(syn) == "table" or typeof(request) == "function" or typeof(game.HttpGet) == "function" then
		self.Icons._ManifestLoaded = true
		task.spawn(function()
			local ok, body = pcall(function()
				if game.HttpGet then
					return game:HttpGet(self.Icons.BaseUrl .. "/icons.json", true)
				end
			end)
			if ok and type(body) == "string" and body:sub(1, 1) == "{" then
				local okJson, decoded = pcall(function()
					return HttpService:JSONDecode(body)
				end)
				if okJson and type(decoded) == "table" then
					for name, id in pairs(decoded) do
						if typeof(id) == "number" then
							self.Icons.Registry[tostring(name):lower()] = "rbxassetid://" .. tostring(id)
						elseif typeof(id) == "string" then
							self.Icons.Registry[tostring(name):lower()] = id
						end
					end
				end
			end
		end)
	end
	return self.Icons.Registry.sparkles or ""
end

function MoltoUI:RegisterIcons(map)
	if type(map) ~= "table" then return end
	for name, id in pairs(map) do
		if typeof(id) == "number" then
			self.Icons.Registry[tostring(name):lower()] = "rbxassetid://" .. tostring(id)
		elseif typeof(id) == "string" then
			self.Icons.Registry[tostring(name):lower()] = id
		end
	end
end

-- Responsive sizing without UIScale
local function computeWindowSize(viewportSize, requested)
	local reqW = requested and requested.X or 460
	local reqH = requested and requested.Y or 310
	local maxW = math.max(300, viewportSize.X - 24)
	local maxH = math.max(220, viewportSize.Y - 76)
	local w = math.min(reqW, maxW)
	local h = math.min(reqH, maxH)
	local sidebarW = (viewportSize.X < 560) and 112 or 136
	return Vector2.new(w, h), sidebarW
end

-- Drag utility using InputChanged (works on PC & Mobile without legacy Draggable)
local function makeDraggable(dragHandle, targetFrame, boundsParent)
	local dragging = false
	local dragInput = nil
	local dragStart = Vector2.zero
	local startPos = UDim2.new()

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = targetFrame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			local delta = cur - dragStart
			local nextX = startPos.X.Offset + delta.X
			local nextY = startPos.Y.Offset + delta.Y

			if boundsParent then
				local vp = boundsParent.AbsoluteSize
				local sz = targetFrame.AbsoluteSize
				nextX = math.clamp(nextX, 6, math.max(6, vp.X - sz.X - 6))
				nextY = math.clamp(nextY, 6, math.max(6, vp.Y - sz.Y - 6))
			end

			targetFrame.Position = UDim2.fromOffset(nextX, nextY)
		end
	end)
end

function MoltoUI:CreateWindow(opts)
	opts = opts or {}
	local titleText = opts.Title or "Molto Hub"
	local subtitleText = opts.Subtitle or "v1.0"
	local theme = self.Theme

	local parent = safeParent()
	local guiName = opts.Name or "MoltoHubUI"
	local old = parent:FindFirstChild(guiName)
	if old then old:Destroy() end

	local screen = create("ScreenGui", {
		Name = guiName,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		Parent = parent,
	})

	-- Notifications container
	local notifyHolder = create("Frame", {
		Name = "Notifications",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -14),
		Size = UDim2.fromOffset(250, 220),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	create("UIListLayout", {
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Parent = notifyHolder,
	})

	local function notify(nOpts)
		nOpts = type(nOpts) == "table" and nOpts or { Title = "Notice", Content = tostring(nOpts) }
		local card = create("Frame", {
			Size = UDim2.new(1, 0, 0, 54),
			BackgroundColor3 = theme.Surface,
			BorderSizePixel = 0,
			Parent = notifyHolder,
		})
		corner(card, 8)
		stroke(card, theme.Border, 1, 0)

		local accent = create("Frame", {
			Size = UDim2.new(0, 3, 1, -10),
			Position = UDim2.fromOffset(5, 5),
			BackgroundColor3 = nOpts.Color or theme.Accent,
			BorderSizePixel = 0,
			Parent = card,
		})
		corner(accent, 2)

		create("TextLabel", {
			Size = UDim2.new(1, -20, 0, 18),
			Position = UDim2.fromOffset(14, 6),
			BackgroundTransparency = 1,
			Text = nOpts.Title or "Notification",
			TextColor3 = theme.Text,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		create("TextLabel", {
			Size = UDim2.new(1, -20, 0, 24),
			Position = UDim2.fromOffset(14, 24),
			BackgroundTransparency = 1,
			Text = nOpts.Content or "",
			TextColor3 = theme.TextMuted,
			Font = Enum.Font.Gotham,
			TextSize = 10,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})

		task.delay(nOpts.Duration or 3, function()
			if card and card.Parent then
				local tw = tween(card, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
				tw.Completed:Once(function()
					if card then card:Destroy() end
				end)
			end
		end)
	end

	-- Top-right toggle orb (opens/closes without destroying UI)
	local orb = create("TextButton", {
		Name = "ToggleOrb",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -54, 0, 14),
		BackgroundColor3 = theme.Surface,
		Text = "",
		AutoButtonColor = false,
		Parent = screen,
	})
	corner(orb, 999)
	local orbStroke = stroke(orb, theme.Accent, 1.2, 0)
	local orbIcon = create("ImageLabel", {
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(0.5, -10, 0.5, -10),
		BackgroundTransparency = 1,
		Image = self:ResolveIcon(opts.OrbIcon or "sparkles"),
		ImageColor3 = theme.Text,
		Parent = orb,
	})

	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local winSize, sidebarWidth = computeWindowSize(vp, opts.Size or Vector2.new(470, 315))

	local main = create("Frame", {
		Name = "MainWindow",
		Size = UDim2.fromOffset(winSize.X, winSize.Y),
		Position = UDim2.fromOffset(20, 70),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = screen,
	})
	corner(main, 10)
	stroke(main, theme.Border, 1, 0)

	-- Topbar
	local topbar = create("Frame", {
		Name = "Topbar",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = theme.Sidebar,
		BorderSizePixel = 0,
		Parent = main,
	})
	create("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = theme.Border,
		BorderSizePixel = 0,
		Parent = topbar,
	})

	local titleIcon = create("ImageLabel", {
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Image = self:ResolveIcon(opts.Icon or "target"),
		ImageColor3 = theme.Accent,
		Parent = topbar,
	})

	create("TextLabel", {
		Size = UDim2.new(0.55, 0, 1, 0),
		Position = UDim2.fromOffset(34, 0),
		BackgroundTransparency = 1,
		Text = titleText,
		TextColor3 = theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = topbar,
	})

	create("TextLabel", {
		Size = UDim2.new(0.35, -14, 1, 0),
		Position = UDim2.new(0.65, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = subtitleText,
		TextColor3 = theme.TextMuted,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = topbar,
	})

	makeDraggable(topbar, main, screen)

	-- Sidebar
	local sidebar = create("ScrollingFrame", {
		Name = "Sidebar",
		Size = UDim2.new(0, sidebarWidth, 1, -46),
		Position = UDim2.fromOffset(6, 42),
		BackgroundColor3 = theme.Sidebar,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = main,
	})
	corner(sidebar, 8)
	stroke(sidebar, theme.Border, 1, 0.35)
	create("UIListLayout", {
		Padding = UDim.new(0, 4),
		Parent = sidebar,
	})
	create("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = sidebar,
	})

	-- Content area
	local content = create("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -(sidebarWidth + 18), 1, -46),
		Position = UDim2.fromOffset(sidebarWidth + 12, 42),
		BackgroundTransparency = 1,
		Parent = main,
	})

	-- Responsive resize listener (no UIScale)
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local newVp = workspace.CurrentCamera.ViewportSize
			local newSize, newSideW = computeWindowSize(newVp, opts.Size or Vector2.new(470, 315))
			main.Size = UDim2.fromOffset(newSize.X, newSize.Y)
			sidebar.Size = UDim2.new(0, newSideW, 1, -46)
			content.Size = UDim2.new(1, -(newSideW + 18), 1, -46)
			content.Position = UDim2.fromOffset(newSideW + 12, 42)
		end)
	end

	-- Open / close toggle via orb (no UIScale)
	local isOpen = true
	local function setOpen(state)
		isOpen = state
		if isOpen then
			main.Visible = true
			tween(main, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(math.max(8, main.Position.X.Offset), math.max(8, main.Position.Y.Offset)),
				BackgroundTransparency = 0,
			})
			tween(orbStroke, TweenInfo.new(0.15), { Color = theme.Accent })
		else
			local hidePos = UDim2.fromOffset(main.Position.X.Offset - (main.AbsoluteSize.X + 40), main.Position.Y.Offset)
			local tw = tween(main, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
				Position = hidePos,
				BackgroundTransparency = 1,
			})
			tw.Completed:Once(function()
				if not isOpen then
					main.Visible = false
				end
			end)
			tween(orbStroke, TweenInfo.new(0.15), { Color = theme.Border })
		end
	end

	orb.MouseButton1Click:Connect(function()
		setOpen(not isOpen)
	end)

	local windowObj = {
		ScreenGui = screen,
		MainFrame = main,
		Notify = notify,
		SetOpen = setOpen,
		Tabs = {},
		ActiveTab = nil,
	}

	function windowObj:CreateTab(tOpts)
		tOpts = type(tOpts) == "table" and tOpts or { Title = tostring(tOpts) }
		local tabName = tOpts.Title or "Tab"
		local tabIcon = MoltoUI:ResolveIcon(tOpts.Icon or "list")

		local btn = create("TextButton", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundColor3 = theme.Surface,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Parent = sidebar,
		})
		corner(btn, 6)

		local ic = create("ImageLabel", {
			Size = UDim2.fromOffset(15, 15),
			Position = UDim2.fromOffset(8, 7.5),
			BackgroundTransparency = 1,
			Image = tabIcon,
			ImageColor3 = theme.TextMuted,
			Parent = btn,
		})

		local lbl = create("TextLabel", {
			Size = UDim2.new(1, -30, 1, 0),
			Position = UDim2.fromOffset(28, 0),
			BackgroundTransparency = 1,
			Text = tabName,
			TextColor3 = theme.TextMuted,
			Font = Enum.Font.GothamSemibold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = btn,
		})

		local page = create("ScrollingFrame", {
			Name = tabName .. "Page",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
			Parent = content,
		})
		create("UIListLayout", {
			Padding = UDim.new(0, 6),
			Parent = page,
		})
		create("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 4),
			Parent = page,
		})

		local tabObj = { Button = btn, Page = page }

		local function activate()
			for _, other in ipairs(windowObj.Tabs) do
				other.Page.Visible = false
				tween(other.Button, TweenInfo.new(0.14), { BackgroundTransparency = 1 })
				other.Label.TextColor3 = theme.TextMuted
				other.Icon.ImageColor3 = theme.TextMuted
			end
			page.Visible = true
			tween(btn, TweenInfo.new(0.14), { BackgroundTransparency = 0.2 })
			lbl.TextColor3 = theme.Text
			ic.ImageColor3 = theme.Accent
			windowObj.ActiveTab = tabObj
		end

		tabObj.Label = lbl
		tabObj.Icon = ic
		btn.MouseButton1Click:Connect(activate)

		table.insert(windowObj.Tabs, tabObj)
		if #windowObj.Tabs == 1 then
			activate()
		end

		-- Elements
		function tabObj:Section(text)
			create("TextLabel", {
				Size = UDim2.new(1, 0, 0, 20),
				BackgroundTransparency = 1,
				Text = string.upper(tostring(text)),
				TextColor3 = theme.TextMuted,
				Font = Enum.Font.GothamBold,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = page,
			})
		end

		function tabObj:Label(text)
			local lblObj = create("TextLabel", {
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundColor3 = theme.Surface,
				BackgroundTransparency = 0.45,
				Text = "  " .. tostring(text),
				TextColor3 = theme.TextMuted,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = page,
			})
			corner(lblObj, 6)
			return {
				Set = function(_, newText)
					lblObj.Text = "  " .. tostring(newText)
				end,
			}
		end

		function tabObj:Button(bOpts)
			bOpts = bOpts or {}
			local row = create("TextButton", {
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundColor3 = theme.Surface,
				Text = "",
				AutoButtonColor = false,
				Parent = page,
			})
			corner(row, 7)
			stroke(row, theme.Border, 1, 0.25)

			create("TextLabel", {
				Size = UDim2.new(1, -18, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				BackgroundTransparency = 1,
				Text = bOpts.Title or "Button",
				TextColor3 = theme.Text,
				Font = Enum.Font.GothamSemibold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})

			row.MouseButton1Click:Connect(function()
				tween(row, TweenInfo.new(0.08), { BackgroundColor3 = theme.AccentSoft })
				task.delay(0.12, function()
					if row then
						tween(row, TweenInfo.new(0.14), { BackgroundColor3 = theme.Surface })
					end
				end)
				if bOpts.Callback then
					bOpts.Callback()
				end
			end)
			return row
		end

		function tabObj:Toggle(tOpts)
			tOpts = tOpts or {}
			local value = tOpts.Default == true

			local row = create("Frame", {
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = theme.Surface,
				BorderSizePixel = 0,
				Parent = page,
			})
			corner(row, 7)
			stroke(row, theme.Border, 1, 0.25)

			create("TextLabel", {
				Size = UDim2.new(1, -66, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				BackgroundTransparency = 1,
				Text = tOpts.Title or "Toggle",
				TextColor3 = theme.Text,
				Font = Enum.Font.GothamSemibold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})

			local pill = create("TextButton", {
				Size = UDim2.fromOffset(40, 20),
				Position = UDim2.new(1, -48, 0.5, -10),
				BackgroundColor3 = value and theme.Accent or theme.Border,
				Text = "",
				AutoButtonColor = false,
				Parent = row,
			})
			corner(pill, 999)

			local knob = create("Frame", {
				Size = UDim2.fromOffset(16, 16),
				Position = value and UDim2.new(1, -18, 0.5, -8) or UDim2.fromOffset(2, 2),
				BackgroundColor3 = theme.Text,
				BorderSizePixel = 0,
				Parent = pill,
			})
			corner(knob, 999)

			local function setValue(v, fire)
				value = v == true
				tween(pill, TweenInfo.new(0.14), { BackgroundColor3 = value and theme.Accent or theme.Border })
				tween(knob, TweenInfo.new(0.14), { Position = value and UDim2.new(1, -18, 0.5, -8) or UDim2.fromOffset(2, 2) })
				if fire and tOpts.Callback then
					tOpts.Callback(value)
				end
			end

			pill.MouseButton1Click:Connect(function()
				setValue(not value, true)
			end)

			return {
				Set = function(_, v) setValue(v, false) end,
				Get = function() return value end,
			}
		end

		function tabObj:Slider(sOpts)
			sOpts = sOpts or {}
			local minVal = sOpts.Min or 0
			local maxVal = sOpts.Max or 100
			local value = math.clamp(sOpts.Default or minVal, minVal, maxVal)
			local suffix = sOpts.Suffix or ""

			local row = create("Frame", {
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundColor3 = theme.Surface,
				BorderSizePixel = 0,
				Parent = page,
			})
			corner(row, 7)
			stroke(row, theme.Border, 1, 0.25)

			create("TextLabel", {
				Size = UDim2.new(0.65, -10, 0, 18),
				Position = UDim2.fromOffset(10, 4),
				BackgroundTransparency = 1,
				Text = sOpts.Title or "Slider",
				TextColor3 = theme.Text,
				Font = Enum.Font.GothamSemibold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})

			local valLbl = create("TextLabel", {
				Size = UDim2.new(0.35, -10, 0, 18),
				Position = UDim2.new(0.65, 0, 0, 4),
				BackgroundTransparency = 1,
				Text = tostring(value) .. suffix,
				TextColor3 = theme.Accent,
				Font = Enum.Font.GothamBold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			})

			local track = create("Frame", {
				Size = UDim2.new(1, -20, 0, 6),
				Position = UDim2.fromOffset(10, 30),
				BackgroundColor3 = theme.Border,
				BorderSizePixel = 0,
				Parent = row,
			})
			corner(track, 999)

			local alpha0 = (maxVal > minVal) and ((value - minVal) / (maxVal - minVal)) or 0
			local fill = create("Frame", {
				Size = UDim2.fromScale(math.clamp(alpha0, 0, 1), 1),
				BackgroundColor3 = theme.Accent,
				BorderSizePixel = 0,
				Parent = track,
			})
			corner(fill, 999)

			local dragging = false
			local function updateFromInput(input)
				local a = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				value = math.floor(minVal + a * (maxVal - minVal))
				fill.Size = UDim2.fromScale(a, 1)
				valLbl.Text = tostring(value) .. suffix
				if sOpts.Callback then
					sOpts.Callback(value)
				end
			end

			track.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					updateFromInput(input)
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = false
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					updateFromInput(input)
				end
			end)

			return {
				Set = function(_, v)
					value = math.clamp(v, minVal, maxVal)
					local a = (maxVal > minVal) and ((value - minVal) / (maxVal - minVal)) or 0
					fill.Size = UDim2.fromScale(a, 1)
					valLbl.Text = tostring(value) .. suffix
				end,
				Get = function() return value end,
			}
		end

		function tabObj:Dropdown(dOpts)
			dOpts = dOpts or {}
			local values = dOpts.Values or {}
			local current = dOpts.Default or values[1] or "None"
			local idx = 1
			for i, v in ipairs(values) do
				if v == current then idx = i break end
			end

			local btn = create("TextButton", {
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundColor3 = theme.Surface,
				Text = "",
				AutoButtonColor = false,
				Parent = page,
			})
			corner(btn, 7)
			stroke(btn, theme.Border, 1, 0.25)

			create("TextLabel", {
				Size = UDim2.new(0.5, -10, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				BackgroundTransparency = 1,
				Text = dOpts.Title or "Dropdown",
				TextColor3 = theme.Text,
				Font = Enum.Font.GothamSemibold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = btn,
			})

			local valLbl = create("TextLabel", {
				Size = UDim2.new(0.5, -12, 1, 0),
				Position = UDim2.new(0.5, 0, 0, 0),
				BackgroundTransparency = 1,
				Text = tostring(current) .. "  v",
				TextColor3 = theme.Accent,
				Font = Enum.Font.GothamBold,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = btn,
			})

			btn.MouseButton1Click:Connect(function()
				if #values == 0 then return end
				idx = (idx % #values) + 1
				current = values[idx]
				valLbl.Text = tostring(current) .. "  v"
				if dOpts.Callback then
					dOpts.Callback(current)
				end
			end)

			return {
				Get = function() return current end,
			}
		end

		function tabObj:Input(iOpts)
			iOpts = iOpts or {}
			local row = create("Frame", {
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = theme.Surface,
				BorderSizePixel = 0,
				Parent = page,
			})
			corner(row, 7)
			stroke(row, theme.Border, 1, 0.25)

			local box = create("TextBox", {
				Size = UDim2.new(1, -16, 1, -6),
				Position = UDim2.fromOffset(8, 3),
				BackgroundColor3 = theme.Background,
				Text = iOpts.Default or "",
				PlaceholderText = iOpts.Placeholder or "Type here...",
				TextColor3 = theme.Text,
				PlaceholderColor3 = theme.TextMuted,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				ClearTextOnFocus = false,
				Parent = row,
			})
			corner(box, 5)

			box.FocusLost:Connect(function(enterPressed)
				if iOpts.Callback then
					iOpts.Callback(box.Text, enterPressed)
				end
			end)
			return box
		end

		return tabObj
	end

	table.insert(self.ActiveWindows, windowObj)
	return windowObj
end

return MoltoUI
