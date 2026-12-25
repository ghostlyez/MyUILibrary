-- VirexUI.lua (Universal Luau UI Library - No UIScale animations)
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local VirexUI = {}
VirexUI.__index = VirexUI

VirexUI.Themes = {
	Wind = {
		Background = Color3.fromRGB(16, 18, 24),
		Surface = Color3.fromRGB(23, 26, 35),
		Card = Color3.fromRGB(30, 34, 46),
		Accent = Color3.fromRGB(88, 166, 255),
		Text = Color3.fromRGB(240, 244, 252),
		Muted = Color3.fromRGB(145, 156, 178),
		Border = Color3.fromRGB(52, 60, 78),
	},
	Gen2 = {
		Background = Color3.fromRGB(14, 15, 18),
		Surface = Color3.fromRGB(20, 22, 27),
		Card = Color3.fromRGB(28, 31, 38),
		Accent = Color3.fromRGB(130, 225, 175),
		Text = Color3.fromRGB(236, 240, 245),
		Muted = Color3.fromRGB(138, 146, 162),
		Border = Color3.fromRGB(46, 52, 64),
	},
	Rayfield = {
		Background = Color3.fromRGB(20, 20, 24),
		Surface = Color3.fromRGB(28, 28, 34),
		Card = Color3.fromRGB(36, 36, 44),
		Accent = Color3.fromRGB(168, 120, 255),
		Text = Color3.fromRGB(245, 243, 255),
		Muted = Color3.fromRGB(155, 150, 175),
		Border = Color3.fromRGB(62, 58, 78),
	},
}

-- Multi-source Icon Registry (Lucide / Molto / Custom)
VirexUI.IconProviders = {
	lucide = {}, -- Map name -> { id = "rbxassetid://...", rectOffset = Vector2, rectSize = Vector2 }
	molto = {},
	custom = {},
}

function VirexUI.RegisterIcons(provider, dictionary)
	local bucket = VirexUI.IconProviders[provider]
	if not bucket then return end
	for k, v in pairs(dictionary) do
		bucket[string.lower(k)] = v
	end
end

function VirexUI.ResolveIcon(spec)
	if type(spec) == "table" then
		return spec
	end
	if type(spec) ~= "string" then return nil end
	local provider, name = spec:match("^([%w_%-]+):(.+)$")
	if provider and name then
		local bucket = VirexUI.IconProviders[string.lower(provider)]
		if bucket and bucket[string.lower(name)] then
			return bucket[string.lower(name)]
		end
	end
	local lower = string.lower(spec)
	for _, p in ipairs({ "lucide", "molto", "custom" }) do
		if VirexUI.IconProviders[p][lower] then
			return VirexUI.IconProviders[p][lower]
		end
	end
	if spec:match("^rbxassetid://") then
		return { id = spec }
	end
	return nil
end

local function safeCall(fn, ...)
	if type(fn) ~= "function" then return end
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[VirexUI Sandbox]: " .. tostring(err))
	end
end

local function getMountParent()
	local ok, res = pcall(function()
		return gethui and gethui() or CoreGui
	end)
	if ok and res then return res end
	local lp = Players.LocalPlayer
	return lp and lp:WaitForChild("PlayerGui")
end

local function makeDraggable(dragHandle, targetFrame)
	local dragging, dragStart, startPos = false, nil, nil
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = targetFrame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

function VirexUI.New(opts)
	opts = opts or {}
	local theme = VirexUI.Themes[opts.Theme or "Wind"] or VirexUI.Themes.Wind

	local self = setmetatable({
		Theme = theme,
		Tabs = {},
		ActiveTab = nil,
		Minimized = false,
		Closed = false,
		ThemeHooks = {},
	}, VirexUI)

	local screen = Instance.new("ScreenGui")
	screen.Name = opts.Name or "VirexUI_Window"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = getMountParent()
	self.ScreenGui = screen

	local main = Instance.new("Frame")
	main.Size = opts.Size or UDim2.fromOffset(560, 340)
	main.Position = UDim2.fromScale(0.5, 0.5)
	main.AnchorPoint = Vector2.new(0.5, 0.5)
	main.BackgroundColor3 = theme.Background
	main.BorderSizePixel = 0
	main.ClipsDescendants = true
	main.Parent = screen
	self.Main = main

	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = theme.Border
	stroke.Thickness = 1
	stroke.Parent = main

	local topbar = Instance.new("Frame")
	topbar.Size = UDim2.new(1, 0, 0, 38)
	topbar.BackgroundColor3 = theme.Surface
	topbar.BorderSizePixel = 0
	topbar.Parent = main

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -110, 1, 0)
	title.Position = UDim2.fromOffset(14, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = opts.Title or "VirexUI"
	title.TextColor3 = theme.Text
	title.Parent = topbar

	local minBtn = Instance.new("TextButton")
	minBtn.Size = UDim2.fromOffset(30, 24)
	minBtn.Position = UDim2.new(1, -72, 0.5, -12)
	minBtn.BackgroundColor3 = theme.Card
	minBtn.TextColor3 = theme.Text
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 13
	minBtn.Text = "-"
	minBtn.Parent = topbar
	Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(30, 24)
	closeBtn.Position = UDim2.new(1, -36, 0.5, -12)
	closeBtn.BackgroundColor3 = theme.Card
	closeBtn.TextColor3 = theme.Text
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 12
	closeBtn.Text = "X"
	closeBtn.Parent = topbar
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

	local sidebar = Instance.new("ScrollingFrame")
	sidebar.Size = UDim2.new(0, 150, 1, -38)
	sidebar.Position = UDim2.fromOffset(0, 38)
	sidebar.BackgroundColor3 = theme.Surface
	sidebar.BorderSizePixel = 0
	sidebar.ScrollBarThickness = 2
	sidebar.Parent = main
	self.Sidebar = sidebar

	local sideLayout = Instance.new("UIListLayout")
	sideLayout.Padding = UDim.new(0, 6)
	sideLayout.Parent = sidebar

	local sidePad = Instance.new("UIPadding")
	sidePad.PaddingTop = UDim.new(0, 8)
	sidePad.PaddingLeft = UDim.new(0, 8)
	sidePad.PaddingRight = UDim.new(0, 8)
	sidePad.Parent = sidebar

	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, -158, 1, -46)
	holder.Position = UDim2.fromOffset(154, 42)
	holder.BackgroundTransparency = 1
	holder.Parent = main
	self.Holder = holder

	makeDraggable(topbar, main)

	local fullSize = main.Size
	minBtn.MouseButton1Click:Connect(function()
		self.Minimized = not self.Minimized
		local targetSize = self.Minimized and UDim2.fromOffset(fullSize.X.Offset, 38) or fullSize
		TweenService:Create(main, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = targetSize }):Play()
	end)

	closeBtn.MouseButton1Click:Connect(function()
		self.Closed = true
		local tween = TweenService:Create(main, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
			Position = UDim2.new(main.Position.X.Scale, main.Position.X.Offset, 1.2, 0),
		})
		tween:Play()
		tween.Completed:Once(function()
			screen:Destroy()
		end)
	end)

	return self
end

function VirexUI:SetTheme(themeName)
	local theme = VirexUI.Themes[themeName]
	if not theme then return end
	self.Theme = theme
	TweenService:Create(self.Main, TweenInfo.new(0.2), { BackgroundColor3 = theme.Background }):Play()
	for _, fn in ipairs(self.ThemeHooks) do
		safeCall(fn, theme)
	end
end

function VirexUI:CreateTab(cfg)
	cfg = type(cfg) == "string" and { Title = cfg } or (cfg or {})
	local theme = self.Theme

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.BackgroundColor3 = theme.Card
	btn.TextColor3 = theme.Text
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 12
	btn.Text = cfg.Title or "Tab"
	btn.Parent = self.Sidebar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

	local iconSpec = VirexUI.ResolveIcon(cfg.Icon)
	if iconSpec and iconSpec.id then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(16, 16)
		img.Position = UDim2.fromOffset(8, 9)
		img.BackgroundTransparency = 1
		img.Image = iconSpec.id
		if iconSpec.rectOffset and iconSpec.rectSize then
			img.ImageRectOffset = iconSpec.rectOffset
			img.ImageRectSize = iconSpec.rectSize
		end
		img.Parent = btn
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Text = "      " .. (cfg.Title or "Tab")
	end

	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.ScrollBarThickness = 3
	page.Visible = false
	page.Parent = self.Holder

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = page

	local tab = { Button = btn, Page = page, UI = self }

	local function activate()
		for _, t in ipairs(self.Tabs) do
			t.Page.Visible = false
			t.Button.BackgroundColor3 = self.Theme.Card
		end
		page.Visible = true
		btn.BackgroundColor3 = self.Theme.Accent
		self.ActiveTab = tab
	end

	btn.MouseButton1Click:Connect(activate)
	table.insert(self.Tabs, tab)
	if #self.Tabs == 1 then activate() end

	function tab:AddButton(bCfg)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 36)
		b.BackgroundColor3 = self.UI.Theme.Card
		b.TextColor3 = self.UI.Theme.Text
		b.Font = Enum.Font.GothamSemibold
		b.TextSize = 12
		b.Text = bCfg.Title or "Button"
		b.Parent = page
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
		b.MouseButton1Click:Connect(function()
			safeCall(bCfg.Callback)
		end)
		return b
	end

	function tab:AddToggle(tCfg)
		local state = tCfg.Default == true
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 36)
		b.BackgroundColor3 = self.UI.Theme.Card
		b.TextColor3 = self.UI.Theme.Text
		b.Font = Enum.Font.GothamSemibold
		b.TextSize = 12
		b.Text = string.format("%s: %s", tCfg.Title or "Toggle", state and "ON" or "OFF")
		b.Parent = page
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
		b.MouseButton1Click:Connect(function()
			state = not state
			b.Text = string.format("%s: %s", tCfg.Title or "Toggle", state and "ON" or "OFF")
			safeCall(tCfg.Callback, state)
		end)
		return b
	end

	return tab
end

return VirexUI
