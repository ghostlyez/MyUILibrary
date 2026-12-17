-- @module
-- NocturneLoader.lua
-- ModuleScript: put in ReplicatedStorage (e.g. ReplicatedStorage.NocturneLoader).
-- Builds a purple/black/cyan loader screen with three selectable visual styles
-- ("Ring", "Orbit", "PulseBar"), driven by real weighted stages rather than a
-- fake timer. A client script calls :CompleteStage() as each real loading step
-- (icon preload, key check, data fetch...) actually finishes.

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Config = {
	Purple = Color3.fromRGB(143, 126, 240),
	PurpleDim = Color3.fromRGB(53, 44, 85),
	Cyan = Color3.fromRGB(85, 221, 238),
	Danger = Color3.fromRGB(226, 75, 74),
	Background = Color3.fromRGB(11, 10, 18),
	Border = Color3.fromRGB(42, 36, 64),
	TextPrimary = Color3.fromRGB(230, 226, 245),
	TextSecondary = Color3.fromRGB(185, 174, 240),
	TextMuted = Color3.fromRGB(74, 69, 96),
}

export type StageDef = {
	Id: string,
	Label: string,
	Weight: number?,
}

export type LoaderOptions = {
	Style: string?, -- "Ring" | "Orbit" | "PulseBar", defaults to "Ring"
	Title: string?,
	TickSoundId: string?,
	Parent: Instance?,
}

local Loader = {}
Loader.__index = Loader

local function makeBindable()
	local bindable = Instance.new("BindableEvent")
	return bindable
end

local function roundCorner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
	return corner
end

local function buildRoot(options: LoaderOptions)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "NocturneLoader"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 1000
	screenGui.Parent = options.Parent or Players.LocalPlayer:WaitForChild("PlayerGui")

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Config.Background
	backdrop.BorderSizePixel = 0
	backdrop.Parent = screenGui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(400, 280)
	card.BackgroundColor3 = Config.Background
	card.BorderSizePixel = 0
	card.Parent = backdrop
	roundCorner(card, UDim.new(0, 16))

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Thickness = 1
	cardStroke.Color = Config.Border
	cardStroke.Parent = card

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 24)
	titleLabel.Position = UDim2.fromOffset(0, 26)
	titleLabel.Font = Enum.Font.GothamMedium
	titleLabel.TextSize = 16
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.Text = options.Title or "NOCTURNE"
	titleLabel.Parent = card

	local visualHolder = Instance.new("Frame")
	visualHolder.Name = "VisualHolder"
	visualHolder.BackgroundTransparency = 1
	visualHolder.Size = UDim2.new(1, 0, 0, 110)
	visualHolder.Position = UDim2.fromOffset(0, 60)
	visualHolder.Parent = card

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.BackgroundTransparency = 1
	statusLabel.Size = UDim2.new(1, -40, 0, 18)
	statusLabel.Position = UDim2.new(0, 20, 0, 182)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 13
	statusLabel.TextColor3 = Config.TextSecondary
	statusLabel.Text = "initializing..."
	statusLabel.Parent = card

	local detailLabel = Instance.new("TextLabel")
	detailLabel.Name = "Detail"
	detailLabel.BackgroundTransparency = 1
	detailLabel.Size = UDim2.new(1, -40, 0, 14)
	detailLabel.Position = UDim2.new(0, 20, 0, 202)
	detailLabel.Font = Enum.Font.Gotham
	detailLabel.TextSize = 11
	detailLabel.TextColor3 = Config.Cyan
	detailLabel.Text = ""
	detailLabel.Parent = card

	local barTrack = Instance.new("Frame")
	barTrack.Name = "BarTrack"
	barTrack.BackgroundColor3 = Config.Border
	barTrack.BorderSizePixel = 0
	barTrack.Size = UDim2.new(1, -40, 0, 4)
	barTrack.Position = UDim2.new(0, 20, 0, 228)
	barTrack.Parent = card
	roundCorner(barTrack, UDim.new(1, 0))

	local barFill = Instance.new("Frame")
	barFill.Name = "BarFill"
	barFill.BackgroundColor3 = Config.Purple
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.Parent = barTrack
	roundCorner(barFill, UDim.new(1, 0))

	local versionLabel = Instance.new("TextLabel")
	versionLabel.Name = "Version"
	versionLabel.BackgroundTransparency = 1
	versionLabel.Size = UDim2.new(1, 0, 0, 14)
	versionLabel.Position = UDim2.new(0, 0, 1, -24)
	versionLabel.Font = Enum.Font.Gotham
	versionLabel.TextSize = 10
	versionLabel.TextColor3 = Config.TextMuted
	versionLabel.Text = "nocturne v0.3"
	versionLabel.Parent = card

	local retryButton = Instance.new("TextButton")
	retryButton.Name = "RetryButton"
	retryButton.AnchorPoint = Vector2.new(0.5, 0)
	retryButton.Position = UDim2.new(0.5, 0, 0, 236)
	retryButton.Size = UDim2.fromOffset(100, 28)
	retryButton.BackgroundColor3 = Config.PurpleDim
	retryButton.BorderSizePixel = 0
	retryButton.Font = Enum.Font.GothamMedium
	retryButton.TextSize = 12
	retryButton.TextColor3 = Color3.new(1, 1, 1)
	retryButton.Text = "retry"
	retryButton.Visible = false
	retryButton.Parent = card
	roundCorner(retryButton, UDim.new(0, 8))

	return {
		ScreenGui = screenGui,
		Card = card,
		VisualHolder = visualHolder,
		StatusLabel = statusLabel,
		DetailLabel = detailLabel,
		BarFill = barFill,
		RetryButton = retryButton,
	}
end

-- Each style builder returns a table with :Play() (start looping animation)
-- and :SetFailed(isFailed: boolean) to recolor on failure.

local function buildRing(holder: Frame)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.new(0.5, 0, 0.35, 0)
	ring.Size = UDim2.fromOffset(64, 64)
	ring.BackgroundTransparency = 1
	ring.Parent = holder
	roundCorner(ring, UDim.new(1, 0))

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Config.Purple
	stroke.Parent = ring

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	gradient.Parent = stroke

	local tween: Tween? = nil

	local self = {}
	function self:Play()
		tween = TweenService:Create(
			gradient,
			TweenInfo.new(1.1, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
			{ Rotation = 360 }
		)
		tween:Play()
	end
	function self:SetFailed(isFailed: boolean)
		stroke.Color = isFailed and Config.Danger or Config.Purple
	end
	function self:Destroy()
		if tween then
			tween:Cancel()
		end
	end
	return self
end

local function buildOrbit(holder: Frame)
	local anchor = UDim2.new(0.5, 0, 0.35, 0)

	local orbit = Instance.new("Frame")
	orbit.AnchorPoint = Vector2.new(0.5, 0.5)
	orbit.Position = anchor
	orbit.Size = UDim2.fromOffset(70, 70)
	orbit.BackgroundTransparency = 1
	orbit.Parent = holder

	local function makeDot(pos: UDim2, size: number, color: Color3, transparency: number)
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = pos
		dot.Size = UDim2.fromOffset(size, size)
		dot.BackgroundColor3 = color
		dot.BackgroundTransparency = transparency
		dot.BorderSizePixel = 0
		dot.Parent = orbit
		roundCorner(dot, UDim.new(1, 0))
		return dot
	end

	local dot1 = makeDot(UDim2.new(0.5, 0, 0, 0), 8, Config.Purple, 0)
	local _dot2 = makeDot(UDim2.new(1, 0, 1, 0), 6, Config.Cyan, 0)
	local _dot3 = makeDot(UDim2.new(0, 0, 1, 0), 5, Config.Cyan, 0.4)

	local centerIcon = Instance.new("Frame")
	centerIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	centerIcon.Position = anchor
	centerIcon.Size = UDim2.fromOffset(28, 28)
	centerIcon.BackgroundColor3 = Config.PurpleDim
	centerIcon.BorderSizePixel = 0
	centerIcon.Parent = holder
	roundCorner(centerIcon, UDim.new(0, 8))

	local centerStroke = Instance.new("UIStroke")
	centerStroke.Thickness = 1
	centerStroke.Color = Config.Purple
	centerStroke.Parent = centerIcon

	local tween: Tween? = nil

	local self = {}
	function self:Play()
		tween = TweenService:Create(
			orbit,
			TweenInfo.new(2.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
			{ Rotation = 360 }
		)
		tween:Play()
	end
	function self:SetFailed(isFailed: boolean)
		local color = isFailed and Config.Danger or Config.Purple
		dot1.BackgroundColor3 = color
		centerStroke.Color = color
	end
	function self:Destroy()
		if tween then
			tween:Cancel()
		end
	end
	return self
end

local function buildPulseBar(holder: Frame)
	local segmentCount = 6
	local segments: { Frame } = {}

	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.new(0.5, 0, 0.4, 0)
	row.Size = UDim2.fromOffset(segmentCount * 18 - 4, 22)
	row.BackgroundTransparency = 1
	row.Parent = holder

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.Parent = row

	for i = 1, segmentCount do
		local segment = Instance.new("Frame")
		segment.Size = UDim2.fromOffset(14, 22)
		segment.BackgroundColor3 = Config.Border
		segment.BorderSizePixel = 0
		segment.LayoutOrder = i
		segment.Parent = row
		roundCorner(segment, UDim.new(0, 3))
		segments[i] = segment
	end

	local currentTween: Tween? = nil

	local self = {}
	function self:Play() end -- segment lighting is driven externally by SetProgress
	function self:SetProgress(fraction: number)
		local litCount = math.clamp(math.floor(fraction * segmentCount + 0.5), 0, segmentCount)
		for i, segment in ipairs(segments) do
			if i <= litCount then
				segment.BackgroundColor3 = (i == segmentCount and fraction >= 1) and Config.Cyan
					or (i % 2 == 0 and Config.Purple or Config.Cyan)
			else
				segment.BackgroundColor3 = Config.Border
			end
		end
		if litCount < segmentCount and segments[litCount + 1] then
			if currentTween then
				currentTween:Cancel()
			end
			local nextSeg = segments[litCount + 1]
			currentTween = TweenService:Create(
				nextSeg,
				TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ BackgroundTransparency = 0.7 }
			)
			currentTween:Play()
		end
	end
	function self:SetFailed(isFailed: boolean)
		if isFailed then
			for _, segment in ipairs(segments) do
				segment.BackgroundColor3 = Config.Danger
			end
		end
	end
	function self:Destroy()
		if currentTween then
			currentTween:Cancel()
		end
	end
	return self
end

local STYLE_BUILDERS = {
	Ring = buildRing,
	Orbit = buildOrbit,
	PulseBar = buildPulseBar,
}

function Loader.new(options: LoaderOptions?)
	options = options or {}
	local style = (options :: LoaderOptions).Style or "Ring"
	local builder = STYLE_BUILDERS[style]
	if not builder then
		warn(("NocturneLoader: unknown style '%s', falling back to Ring"):format(tostring(style)))
		builder = buildRing
		style = "Ring"
	end

	local ui = buildRoot(options :: LoaderOptions)
	local visual = builder(ui.VisualHolder)
	visual:Play()

	local self = setmetatable({
		_ui = ui,
		_visual = visual,
		_style = style,
		_stages = {} :: { StageDef },
		_completedIds = {} :: { [string]: boolean },
		_totalWeight = 0,
		_completedWeight = 0,
		_tickSoundId = (options :: LoaderOptions).TickSoundId,
		_failed = false,
		_destroyed = false,
		Completed = makeBindable(),
		Failed = makeBindable(),
		RetryRequested = makeBindable(),
	}, Loader)

	ui.RetryButton.MouseButton1Click:Connect(function()
		if self._destroyed then
			return
		end
		self:_clearFailure()
		self.RetryRequested:Fire()
	end)

	return self
end

function Loader:_playTick()
	if not self._tickSoundId then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = self._tickSoundId
	sound.Volume = 0.4
	sound.Parent = self._ui.Card
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(2, function()
		if sound and sound.Parent then
			sound:Destroy()
		end
	end)
end

function Loader:_updateBar()
	local fraction = self._totalWeight > 0 and (self._completedWeight / self._totalWeight) or 0
	fraction = math.clamp(fraction, 0, 1)
	TweenService:Create(
		self._ui.BarFill,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(fraction, 1) }
	):Play()
	if self._visual.SetProgress then
		self._visual:SetProgress(fraction)
	end
	return fraction
end

-- Define the ordered list of real stages this load consists of.
-- Each stage's Weight defaults to 1; heavier steps (icon preload) can get more.
function Loader:SetStages(stages: { StageDef })
	self._stages = stages
	self._completedIds = {}
	self._completedWeight = 0
	local total = 0
	for _, stage in ipairs(stages) do
		total += stage.Weight or 1
	end
	self._totalWeight = total
	if stages[1] then
		self._ui.StatusLabel.Text = stages[1].Label
	end
	self:_updateBar()
end

function Loader:SetDetail(text: string)
	self._ui.DetailLabel.Text = text or ""
end

function Loader:SetStatus(text: string)
	self._ui.StatusLabel.Text = text or ""
end

-- Call once a real step finishes (asset preload batch done, key verified, etc.)
function Loader:CompleteStage(id: string)
	if self._destroyed or self._failed then
		return
	end
	if self._completedIds[id] then
		return -- idempotent: a stage can only complete once
	end
	local stageIndex: number? = nil
	for i, stage in ipairs(self._stages) do
		if stage.Id == id then
			stageIndex = i
			break
		end
	end
	if not stageIndex then
		warn(("NocturneLoader: CompleteStage called with unknown id '%s'"):format(tostring(id)))
		return
	end

	self._completedIds[id] = true
	self._completedWeight += self._stages[stageIndex].Weight or 1
	self:_playTick()

	local nextStage = self._stages[stageIndex + 1]
	if nextStage then
		self._ui.StatusLabel.Text = nextStage.Label
	end

	local fraction = self:_updateBar()
	if fraction >= 1 then
		task.delay(0.4, function()
			if not self._destroyed then
				self:Finish()
			end
		end)
	end
end

function Loader:Fail(message: string)
	if self._destroyed then
		return
	end
	self._failed = true
	self._ui.StatusLabel.Text = message or "load failed"
	self._ui.StatusLabel.TextColor3 = Config.Danger
	self._visual:SetFailed(true)
	self._ui.RetryButton.Visible = true
	self.Failed:Fire(message)
end

function Loader:_clearFailure()
	self._failed = false
	self._ui.StatusLabel.TextColor3 = Config.TextSecondary
	self._visual:SetFailed(false)
	self._ui.RetryButton.Visible = false
end

function Loader:Finish()
	if self._destroyed then
		return
	end
	self.Completed:Fire()
	local fadeTween = TweenService:Create(
		self._ui.Backdrop or self._ui.Card.Parent,
		TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ BackgroundTransparency = 1 }
	)
	local cardTween = TweenService:Create(
		self._ui.Card,
		TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = self._ui.Card.Position + UDim2.fromOffset(0, -16), BackgroundTransparency = 1 }
	)
	fadeTween:Play()
	cardTween:Play()
	cardTween.Completed:Connect(function()
		self:Destroy()
	end)
end

function Loader:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self._visual:Destroy()
	self._ui.ScreenGui:Destroy()
end

return Loader
