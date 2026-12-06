--[[
    Nyz / Vespera Interface Framework  (Luau)  -- Stage 1-3 core
    Usage:  local Library = loadstring(readfile("Nyz.lua"))()   -- or require() as a ModuleScript
            local Win = Library:Window({ Title = "Demo" })
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer

------------------------------------------------------------------ 1. CORE
local Library = { Flags = {}, Options = {}, _bound = {}, _windows = {}, Version = "0.1.0" }

-- Cleanup registry: every connection / tween / instance is tracked here
local Cleanup = { _items = {} }
function Cleanup:Add(item) table.insert(self._items, item); return item end
function Cleanup:Run()
    for _, v in ipairs(self._items) do
        local t = typeof(v)
        if t == "RBXScriptConnection" then v:Disconnect()
        elseif t == "Instance" then pcall(function() v:Destroy() end)
        elseif t == "function" then pcall(v)
        elseif t == "table" and v.Cancel then pcall(function() v:Cancel() end) end
    end
    table.clear(self._items)
end
Library.Cleanup = Cleanup

local function Connect(signal, fn) return Cleanup:Add(signal:Connect(fn)) end

-- Device-aware font
local Font = Enum.Font.Gotham
do
    local ok = pcall(function()
        if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
            Font = Enum.Font.GothamMedium
        end
        if GuiService:IsTenFootInterface() then Font = Enum.Font.GothamMedium end
    end)
    if not ok then Font = Enum.Font.SourceSans end
end
local FontBold = Enum.Font.GothamBold

-- Container resolution
local function ResolveContainer()
    local gui = Instance.new("ScreenGui")
    gui.Name = "NyzUI_" .. HttpService:GenerateGUID(false):sub(1, 8)
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.IgnoreGuiInset = true
    local ok = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not ok or not gui.Parent then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    return gui
end

------------------------------------------------------------------ THEMES
Library.Themes = {
    ["Obsidian"]       = { Bg = "#0F0F12", Panel = "#16161B", Element = "#1D1D24", Stroke = "#2A2A33", Text = "#E8E8EE", Sub = "#8E8E9A", Accent = "#7C6CF0" },
    ["Vespera Dark"]   = { Bg = "#0C0D14", Panel = "#12141F", Element = "#191C2B", Stroke = "#272B40", Text = "#E6E9F5", Sub = "#8A91AD", Accent = "#5B8CFF" },
    ["Midnight Slate"] = { Bg = "#10151B", Panel = "#161D26", Element = "#1D2631", Stroke = "#2B3746", Text = "#E4EAF2", Sub = "#8695A8", Accent = "#3FB6A8" },
    ["Carbon"]         = { Bg = "#0B0B0B", Panel = "#131313", Element = "#1A1A1A", Stroke = "#2B2B2B", Text = "#EDEDED", Sub = "#8A8A8A", Accent = "#E5484D" },
    ["Nordic"]         = { Bg = "#222831", Panel = "#2A313C", Element = "#323A47", Stroke = "#434D5E", Text = "#E5E9F0", Sub = "#99A3B5", Accent = "#88C0D0" },
    ["Frost Light"]    = { Bg = "#F3F5F8", Panel = "#FFFFFF", Element = "#EDF0F4", Stroke = "#D5DAE2", Text = "#1B1F27", Sub = "#667085", Accent = "#3B6EF5" },
}
local Theme = {}
local function ApplyThemeTable(t)
    for k, v in pairs(t) do Theme[k] = Color3.fromHex(v) end
end
ApplyThemeTable(Library.Themes["Vespera Dark"])
Library.CurrentTheme = "Vespera Dark"

local function Bind(inst, prop, token)
    inst[prop] = Theme[token]
    table.insert(Library._bound, { inst, prop, token })
end

function Library:SetTheme(name)
    local t = self.Themes[name]
    if not t then return false end
    ApplyThemeTable(t)
    self.CurrentTheme = name
    local alive = {}
    for _, b in ipairs(self._bound) do
        local inst, prop, token = b[1], b[2], b[3]
        if inst.Parent then
            table.insert(alive, b)
            TweenService:Create(inst, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { [prop] = Theme[token] }):Play()
        end
    end
    self._bound = alive
    return true
end

------------------------------------------------------------------ ICON ATLAS
-- Grid spritesheet: icons are laid out row-major in this exact order.
-- Set Library.Icons.AssetId to your own sheet; reorder Names to match its layout.
local Icons = {
    AssetId = "rbxassetid://0", CellSize = 48, Columns = 16, Padding = 0,
    Names = {
        "home","layout-dashboard","sliders","sliders-horizontal","toggle-left","toggle-right","check","x","plus","minus",
        "search","settings","key","key-round","lock","unlock","shield","shield-check","eye","eye-off",
        "terminal","code","code-2","file-code","folder","folder-open","save","download","upload","copy",
        "clipboard","trash","trash-2","refresh-cw","rotate-ccw","bell","alert-triangle","alert-circle","info","check-circle",
        "x-circle","user","users","user-check","activity","cpu","gauge","zap","flame","layers",
        "box","package","compass","crosshair","target","filter","list","chevron-down","chevron-up","chevron-left",
        "chevron-right","chevrons-up-down","arrow-right","arrow-left","arrow-up","arrow-down","external-link","link","globe","wifi",
        "clock","timer","calendar","star","heart","bookmark","tag","hash","command","play",
        "pause","square","volume-2","volume-x","sun","moon","palette","droplet","maximize-2","minimize-2",
        "move","grip-vertical","more-horizontal","more-vertical","menu","book","bug","camera","cloud","database",
        "edit","file","file-text","flag","gift","hard-drive","headphones","image","inbox","layout",
        "list-checks","log-in","log-out","mail","map","map-pin","message-circle","message-square","mic","monitor",
        "mouse-pointer","music","navigation","paperclip","pen","percent","phone","pie-chart","power","printer",
        "radio","repeat","rocket","scissors","send","server","share","shuffle","sidebar","smartphone",
        "smile","speaker","sparkles","table","thumbs-up","thumbs-down","toggle","tool","trending-up","trending-down",
        "triangle","tv","umbrella","video","wallet","wand","watch","wrench","bar-chart","calculator",
        "cast","circle","columns","contrast","crop","diamond","dollar-sign","feather","fingerprint","gamepad-2",
        "git-branch","grid","help-circle","history","hourglass","keyboard","lamp","laptop","leaf","life-buoy",
        "lightbulb","loader","maximize","minimize","package-check","puzzle","qr-code","scan","slash","tablet",
    },
}
Icons._index = {}
for i, n in ipairs(Icons.Names) do Icons._index[n] = i end
Icons.Aliases = { cog = "settings", close = "x", ["trash-can"] = "trash", gear = "settings", dashboard = "layout-dashboard" }
Library.Icons = Icons

function Icons.Has(name) return Icons._index[Icons.Aliases[name] or name] ~= nil end
function Icons.Get(name)
    local idx = Icons._index[Icons.Aliases[name] or name]
    if not idx then return nil end
    local c = idx - 1
    local cell = Icons.CellSize
    return {
        Image = Icons.AssetId,
        ImageRectSize = Vector2.new(cell, cell),
        ImageRectOffset = Vector2.new((c % Icons.Columns) * (cell + Icons.Padding), math.floor(c / Icons.Columns) * (cell + Icons.Padding)),
    }
end
function Icons.Apply(img, name)
    local d = Icons.Get(name)
    if not d then img.Visible = false return false end
    img.Image, img.ImageRectSize, img.ImageRectOffset = d.Image, d.ImageRectSize, d.ImageRectOffset
    img.Visible = true
    return true
end

------------------------------------------------------------------ HELPERS
local function Create(class, props, children)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    for _, c in ipairs(children or {}) do c.Parent = o end
    return o
end

local function Tween(inst, props, t, style)
    local tw = TweenService:Create(inst, TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function Corner(parent, r) return Create("UICorner", { CornerRadius = UDim.new(0, r or 5), Parent = parent }) end
local function Stroke(parent, token)
    local s = Create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
    Bind(s, "Color", token or "Stroke")
    return s
end
local function Pad(parent, l, t, r, b)
    return Create("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l), PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l), Parent = parent })
end
local function List(parent, gap, dir)
    return Create("UIListLayout", { Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = dir or Enum.FillDirection.Vertical, Parent = parent })
end
local function Text(parent, txt, size, token, bold)
    local l = Create("TextLabel", { BackgroundTransparency = 1, Text = txt, TextSize = size or 13, Font = bold and FontBold or Font, TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
    Bind(l, "TextColor3", token or "Text")
    return l
end

local function MakeDraggable(handle, target)
    local dragging, startPos, startInput
    Connect(handle.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, startInput, startPos = true, i.Position, target.Position
            local c; c = i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false c:Disconnect() end
            end)
        end
    end)
    Connect(UserInputService.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - startInput
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

local function Hover(btn, token, hoverToken)
    Connect(btn.MouseEnter, function() Tween(btn, { BackgroundColor3 = Theme[hoverToken or "Stroke"] }, 0.15) end)
    Connect(btn.MouseLeave, function() Tween(btn, { BackgroundColor3 = Theme[token] }, 0.15) end)
end

local function Register(flag, obj, default)
    if not flag then return end
    obj.Value = default
    Library.Flags[flag] = default
    Library.Options[flag] = obj
end
local function Fire(flag, value, cb)
    if flag then Library.Flags[flag] = value end
    if cb then task.spawn(pcall, cb, value) end
end

------------------------------------------------------------------ 2. NOTIFICATIONS
local Gui, NotifyHolder, Overlay
local function EnsureGui()
    if Gui then return end
    Gui = ResolveContainer()
    Cleanup:Add(Gui)
    NotifyHolder = Create("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(280, 600), ZIndex = 50, Parent = Gui })
    Create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = NotifyHolder })
    Overlay = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 100, Parent = Gui })
end

function Library:Notify(o)
    EnsureGui()
    o = o or {}
    local dur = o.Duration or 4
    local accent = ({ Success = Color3.fromRGB(80, 200, 120), Warn = Color3.fromRGB(240, 180, 60), Error = Color3.fromRGB(235, 87, 87) })[o.Type] or Theme.Accent
    local card = Create("CanvasGroup", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 1, Parent = NotifyHolder })
    Bind(card, "BackgroundColor3", "Panel"); Corner(card, 6); Stroke(card)
    local inner = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
    Pad(inner, 12, 10, 12, 14); List(inner, 3)
    local t = Text(inner, o.Title or "Notice", 14, "Text", true)
    t.Size = UDim2.new(1, 0, 0, 18)
    local c = Text(inner, o.Content or "", 12, "Sub")
    c.Size = UDim2.new(1, 0, 0, 0); c.AutomaticSize = Enum.AutomaticSize.Y; c.TextWrapped = true; c.TextYAlignment = Enum.TextYAlignment.Top
    local bar = Create("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = card })
    Tween(card, { GroupTransparency = 0 }, 0.3)
    Tween(bar, { Size = UDim2.new(0, 0, 0, 2) }, dur, Enum.EasingStyle.Linear)
    task.delay(dur, function()
        if not card.Parent then return end
        local tw = Tween(card, { GroupTransparency = 1 }, 0.3)
        tw.Completed:Wait()
        card:Destroy()
    end)
end

------------------------------------------------------------------ 3. WINDOW
local Window = {}; Window.__index = Window
local Tab = {}; Tab.__index = Tab
local Section = {}; Section.__index = Section

function Library:Window(o)
    EnsureGui()
    o = o or {}
    local self = setmetatable({ Tabs = {}, ConfigFolder = o.ConfigFolder or "NyzConfigs", Visible = true }, Window)
    if o.Theme then Library:SetTheme(o.Theme) end
    local size = o.Size or UDim2.fromOffset(620, 420)
    local minS, maxS = o.MinSize or Vector2.new(460, 320), o.MaxSize or Vector2.new(980, 720)

    local main = Create("Frame", { Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, ClipsDescendants = true, Parent = Gui })
    Bind(main, "BackgroundColor3", "Bg"); Corner(main, 9); Stroke(main)
    self.Main = main

    local header = Create("Frame", { Size = UDim2.new(1, 0, 0, 40), BorderSizePixel = 0, Parent = main })
    Bind(header, "BackgroundColor3", "Panel")
    local title = Text(header, o.Title or "Nyz", 14, "Text", true)
    title.Position = UDim2.fromOffset(14, 0); title.Size = UDim2.new(1, -120, 1, 0)
    if o.Subtitle then title.Text = (o.Title or "Nyz") .. "  ·  " .. o.Subtitle end
    local function HeaderBtn(txt, xOff)
        local b = Create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, 0.5, 0), Size = UDim2.fromOffset(26, 26), Text = txt, TextSize = 14, Font = FontBold, AutoButtonColor = false, Parent = header })
        Bind(b, "BackgroundColor3", "Element"); Bind(b, "TextColor3", "Sub"); Corner(b, 5); Hover(b, "Element")
        return b
    end
    local closeB, minB = HeaderBtn("×", -8), HeaderBtn("–", -40)
    MakeDraggable(header, main)

    local sidebar = Create("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(0, 160, 1, -40), BorderSizePixel = 0, Parent = main })
    Bind(sidebar, "BackgroundColor3", "Panel")
    local search = Create("TextBox", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 28), PlaceholderText = "Search tabs…", Text = "", ClearTextOnFocus = false, TextSize = 12, Font = Font, TextXAlignment = Enum.TextXAlignment.Left, Parent = sidebar })
    Bind(search, "BackgroundColor3", "Element"); Bind(search, "TextColor3", "Text"); Bind(search, "PlaceholderColor3", "Sub"); Corner(search, 5); Pad(search, 8, 0)
    local tabList = Create("ScrollingFrame", { Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = sidebar })
    Pad(tabList, 8, 2); List(tabList, 4)

    local content = Create("Frame", { Position = UDim2.fromOffset(160, 40), Size = UDim2.new(1, -160, 1, -40), BackgroundTransparency = 1, Parent = main })
    self.Sidebar, self.TabList, self.Content, self.Search = sidebar, tabList, content, search

    -- adaptive sidebar: collapse to a rail when narrow
    local collapsed = false
    local function Layout()
        local want = main.AbsoluteSize.X < 520
        if want ~= collapsed then
            collapsed = want
            local w = collapsed and 52 or 160
            Tween(sidebar, { Size = UDim2.new(0, w, 1, -40) }, 0.25)
            Tween(content, { Position = UDim2.fromOffset(w, 40), Size = UDim2.new(1, -w, 1, -40) }, 0.25)
            search.Visible = not collapsed
            for _, t in ipairs(self.Tabs) do t.Label.Visible = not collapsed end
        end
    end
    Connect(main:GetPropertyChangedSignal("AbsoluteSize"), Layout)

    -- live tab search
    Connect(search:GetPropertyChangedSignal("Text"), function()
        local q = search.Text:lower()
        for _, t in ipairs(self.Tabs) do t.Button.Visible = q == "" or t.Name:lower():find(q, 1, true) ~= nil end
    end)

    -- resize grip
    if o.Resizable ~= false then
        local grip = Create("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, Text = "◢", TextSize = 10, AutoButtonColor = false, ZIndex = 5, Parent = main })
        Bind(grip, "TextColor3", "Sub")
        local rs, startSize, startIn
        Connect(grip.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                rs, startIn, startSize = true, i.Position, main.AbsoluteSize
                local c; c = i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then rs = false c:Disconnect() end end)
            end
        end)
        Connect(UserInputService.InputChanged, function(i)
            if rs and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - startIn
                main.Size = UDim2.fromOffset(math.clamp(startSize.X + d.X, minS.X, maxS.X), math.clamp(startSize.Y + d.Y, minS.Y, maxS.Y))
            end
        end)
    end

    -- open / close (no UIScale): fade via position + transparency
    local home = main.Position
    function self:SetVisible(v)
        self.Visible = v
        if v then
            main.Visible = true
            main.Position = home + UDim2.fromOffset(0, 16)
            Tween(main, { Position = home }, 0.3)
        else
            home = main.Position
            local tw = Tween(main, { Position = home + UDim2.fromOffset(0, 16) }, 0.2)
            tw.Completed:Once(function() if not self.Visible then main.Visible = false end end)
        end
    end
    function self:Toggle() self:SetVisible(not self.Visible) end
    Connect(closeB.MouseButton1Click, function() self:SetVisible(false) end)
    Connect(minB.MouseButton1Click, function() self:SetVisible(false) end)

    if o.ShowFloatingButton ~= false then
        local fb = Create("TextButton", { Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(40, 40), Text = "N", TextSize = 16, Font = FontBold, AutoButtonColor = false, ZIndex = 20, Parent = Gui })
        Bind(fb, "BackgroundColor3", "Accent"); fb.TextColor3 = Color3.new(1, 1, 1); Corner(fb, 10)
        MakeDraggable(fb, fb)
        local down
        Connect(fb.MouseButton1Down, function() down = fb.Position end)
        Connect(fb.MouseButton1Up, function() if down == fb.Position then self:Toggle() end end)
    end

    table.insert(Library._windows, self)
    if o.KeySystem then self:_KeyGate(o) end
    return self
end

function Window:Destroy() Cleanup:Run(); Gui = nil end

-- Key gate: static value, list, or validator function
function Window:_KeyGate(o)
    local ks = type(o.KeySystem) == "table" and o.KeySystem or {}
    local validate = ks.Validate or function(k)
        if ks.Key then return k == ks.Key end
        for _, v in ipairs(ks.Keys or {}) do if v == k then return true end end
        return false
    end
    local file = (self.ConfigFolder) .. "/access.txt"
    local saved
    pcall(function() if isfile and isfile(file) then saved = readfile(file) end end)
    if saved and validate(saved) then return end
    self.Main.Visible = false
    local back = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 60, Parent = Gui })
    local box = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 170), ZIndex = 61, Parent = back })
    Bind(box, "BackgroundColor3", "Panel"); Corner(box, 9); Stroke(box); Pad(box, 16); List(box, 8)
    local h = Text(box, "Enter access key", 15, "Text", true); h.Size = UDim2.new(1, 0, 0, 20)
    local input = Create("TextBox", { Size = UDim2.new(1, 0, 0, 32), PlaceholderText = "key", Text = "", TextSize = 13, Font = Font, ClearTextOnFocus = false, Parent = box })
    Bind(input, "BackgroundColor3", "Element"); Bind(input, "TextColor3", "Text"); Bind(input, "PlaceholderColor3", "Sub"); Corner(input, 5); Pad(input, 8, 0)
    local row = Create("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = box })
    List(row, 8, Enum.FillDirection.Horizontal)
    local function B(txt, token)
        local b = Create("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), Text = txt, TextSize = 13, Font = FontBold, AutoButtonColor = false, Parent = row })
        Bind(b, "BackgroundColor3", token); Bind(b, "TextColor3", "Text"); Corner(b, 5); return b
    end
    local copyB, goB = B("Copy link", "Element"), B("Submit", "Accent")
    local last, tries = 0, 0
    Connect(copyB.MouseButton1Click, function()
        pcall(function() (toclipboard or setclipboard)(ks.Link or "") end)
        Library:Notify({ Title = "Copied", Content = "Key link copied if clipboard is available." })
    end)
    Connect(goB.MouseButton1Click, function()
        if os.clock() - last < 2 + tries then return end -- cooldown grows with attempts
        last = os.clock()
        if validate(input.Text) then
            pcall(function() if writefile then
                if makefolder and not isfolder(self.ConfigFolder) then makefolder(self.ConfigFolder) end
                writefile(file, input.Text) end end)
            back:Destroy(); self.Main.Visible = true
        else
            tries += 1
            Library:Notify({ Title = "Invalid key", Content = "Try again shortly.", Type = "Error" })
        end
    end)
end

function Window:Dialog(o)
    local back = Create("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 70, Parent = Gui })
    Tween(back, { BackgroundTransparency = 0.5 }, 0.2)
    local box = Create("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 71, Parent = back })
    Bind(box, "BackgroundColor3", "Panel"); Corner(box, 9); Stroke(box); Pad(box, 16); List(box, 10)
    local t = Text(box, o.Title or "Dialog", 15, "Text", true); t.Size = UDim2.new(1, 0, 0, 20)
    local c = Text(box, o.Content or "", 12, "Sub"); c.Size = UDim2.new(1, 0, 0, 0); c.AutomaticSize = Enum.AutomaticSize.Y; c.TextWrapped = true
    local row = Create("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = box }); List(row, 8, Enum.FillDirection.Horizontal)
    for _, b in ipairs(o.Buttons or { { Name = "OK" } }) do
        local btn = Create("TextButton", { Size = UDim2.fromOffset(90, 32), Text = b.Name, TextSize = 13, Font = FontBold, AutoButtonColor = false, Parent = row })
        Bind(btn, "BackgroundColor3", b.Primary and "Accent" or "Element"); Bind(btn, "TextColor3", "Text"); Corner(btn, 5)
        Connect(btn.MouseButton1Click, function() back:Destroy(); if b.Callback then task.spawn(pcall, b.Callback) end end)
    end
end

------------------------------------------------------------------ TABS & SECTIONS
function Window:Tab(o)
    o = o or {}
    local t = setmetatable({ Name = o.Name or "Tab", Window = self }, Tab)
    local btn = Create("TextButton", { Size = UDim2.new(1, 0, 0, 32), Text = "", AutoButtonColor = false, Parent = self.TabList })
    Bind(btn, "BackgroundColor3", "Panel"); Corner(btn, 5)
    local ind = Create("Frame", { Size = UDim2.fromOffset(3, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BorderSizePixel = 0, Parent = btn }); Bind(ind, "BackgroundColor3", "Accent"); Corner(ind, 2)
    local icon = Create("ImageLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(16, 16), Visible = false, Parent = btn })
    Bind(icon, "ImageColor3", "Sub")
    local hasIcon = o.Icon and Icons.Apply(icon, o.Icon)
    local lbl = Text(btn, t.Name, 13, "Sub"); lbl.Position = UDim2.fromOffset(hasIcon and 34 or 12, 0); lbl.Size = UDim2.new(1, -40, 1, 0)
    if o.Badge then
        local b = Text(btn, tostring(o.Badge), 11, "Accent", true); b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -8, 0.5, 0); b.Size = UDim2.fromOffset(24, 16); b.TextXAlignment = Enum.TextXAlignment.Right
        t.BadgeLabel = b
    end
    local page = Create("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, Parent = self.Content })
    Pad(page, 12, 12, 14, 12); List(page, 10)
    t.Button, t.Label, t.Page, t.Indicator = btn, lbl, page, ind

    function t:SetBadge(v) if self.BadgeLabel then self.BadgeLabel.Text = tostring(v) end end
    function t:Select()
        for _, o2 in ipairs(self.Window.Tabs) do
            local on = o2 == self
            o2.Page.Visible = on
            Tween(o2.Indicator, { Size = UDim2.fromOffset(3, on and 18 or 0) }, 0.2)
            Tween(o2.Label, { TextColor3 = on and Theme.Text or Theme.Sub }, 0.2)
            Tween(o2.Button, { BackgroundColor3 = on and Theme.Element or Theme.Panel }, 0.2)
        end
    end
    Connect(btn.MouseButton1Click, function() t:Select() end)
    table.insert(self.Tabs, t)
    if #self.Tabs == 1 then t:Select() end
    return t
end

function Tab:Section(o)
    o = o or {}
    local s = setmetatable({ Tab = self }, Section)
    local card = Create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true, Parent = self.Page })
    Bind(card, "BackgroundColor3", "Panel"); Corner(card, 6); Stroke(card)
    local head = Create("TextButton", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = card })
    local name = Text(head, o.Name or "Section", 13, "Text", true); name.Position = UDim2.fromOffset(12, 0); name.Size = UDim2.new(1, -40, 1, 0)
    local arrow = Text(head, "▾", 12, "Sub"); arrow.AnchorPoint = Vector2.new(1, 0.5); arrow.Position = UDim2.new(1, -12, 0.5, 0); arrow.Size = UDim2.fromOffset(14, 14); arrow.TextXAlignment = Enum.TextXAlignment.Center
    local body = Create("Frame", { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = card })
    Pad(body, 10, 0, 10, 10); List(body, 6)
    card.Size = UDim2.new(1, 0, 0, 0)
    local layout = Create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = card })
    head.LayoutOrder, body.LayoutOrder = 1, 2
    s.Body = body
    local collapsed = o.Collapsed == true
    body.Visible = not collapsed
    arrow.Text = collapsed and "▸" or "▾"
    if o.Collapsible ~= false then
        Connect(head.MouseButton1Click, function()
            collapsed = not collapsed
            arrow.Text = collapsed and "▸" or "▾"
            body.Visible = not collapsed
        end)
    end
    return s
end

local function Row(sec, name, desc, h)
    local r = Create("Frame", { Size = UDim2.new(1, 0, 0, h or 34), AutomaticSize = h and Enum.AutomaticSize.None or Enum.AutomaticSize.None, Parent = sec.Body })
    Bind(r, "BackgroundColor3", "Element"); Corner(r, 5)
    local n = Text(r, name or "", 13, "Text"); n.Position = UDim2.fromOffset(10, desc and 4 or 0); n.Size = UDim2.new(0.6, 0, 0, desc and 16 or (h or 34))
    if desc then
        local d = Text(r, desc, 11, "Sub"); d.Position = UDim2.fromOffset(10, 20); d.Size = UDim2.new(0.6, 0, 0, 12)
    end
    if desc and not h then r.Size = UDim2.new(1, 0, 0, 40) end
    return r
end

function Section:Label(text)
    local l = Text(self.Body, text, 12, "Sub"); l.Size = UDim2.new(1, 0, 0, 18); l.TextWrapped = true
    return { Set = function(_, t) l.Text = t end }
end

function Section:Divider()
    local d = Create("Frame", { Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, Parent = self.Body }); Bind(d, "BackgroundColor3", "Stroke")
end

------------------------------------------------------------------ 4. CONTROLS
function Section:Button(o)
    o = o or {}
    local r = Row(self, o.Name or "Button", o.Desc)
    local b = Create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(72, 24), Text = "Run", TextSize = 12, Font = FontBold, AutoButtonColor = false, Parent = r })
    Bind(b, "BackgroundColor3", "Accent"); b.TextColor3 = Color3.new(1, 1, 1); Corner(b, 5)
    local armed = false
    Connect(b.MouseButton1Click, function()
        if o.ConfirmText and not armed then
            armed = true; b.Text = o.ConfirmText
            task.delay(2.5, function() armed = false; if b.Parent then b.Text = "Run" end end)
            return
        end
        armed = false; b.Text = "Run"
        Tween(b, { BackgroundTransparency = 0.35 }, 0.08).Completed:Once(function() Tween(b, { BackgroundTransparency = 0 }, 0.2) end)
        if o.Callback then task.spawn(pcall, o.Callback) end
    end)
    return {}
end

function Section:Toggle(o)
    o = o or {}
    local obj = {}
    local r = Row(self, o.Name or "Toggle", o.Desc)
    local track = Create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(36, 18), Text = "", AutoButtonColor = false, Parent = r })
    Corner(track, 9)
    local thumb = Create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), Parent = track }); Corner(thumb, 7)
    local state = o.Default == true
    local function Render(anim)
        local pos = UDim2.new(0, state and 20 or 2, 0.5, 0)
        local col = state and Theme.Accent or Theme.Stroke
        if anim then Tween(thumb, { Position = pos }, 0.2); Tween(track, { BackgroundColor3 = col }, 0.2)
        else thumb.Position = pos; track.BackgroundColor3 = col end
    end
    function obj:Set(v, silent)
        state = v and true or false; obj.Value = state; Render(true)
        if not silent then Fire(o.Flag, state, o.Callback) else if o.Flag then Library.Flags[o.Flag] = state end end
    end
    Register(o.Flag, obj, state); Render(false)
    Connect(track.MouseButton1Click, function() obj:Set(not state) end)
    if state then Fire(o.Flag, state, o.Callback) end
    return obj
end

function Section:Slider(o)
    o = o or {}
    local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
    local obj = {}
    local r = Row(self, o.Name or "Slider", o.Desc, 50)
    local val = Text(r, "", 12, "Sub"); val.AnchorPoint = Vector2.new(1, 0); val.Position = UDim2.new(1, -10, 0, 6); val.Size = UDim2.fromOffset(90, 16); val.TextXAlignment = Enum.TextXAlignment.Right
    local rail = Create("Frame", { Position = UDim2.new(0, 10, 1, -14), Size = UDim2.new(1, -20, 0, 6), Parent = r }); Bind(rail, "BackgroundColor3", "Stroke"); Corner(rail, 3)
    local fill = Create("Frame", { Size = UDim2.fromScale(0, 1), Parent = rail }); Bind(fill, "BackgroundColor3", "Accent"); Corner(fill, 3)
    local hit = Create("TextButton", { Position = UDim2.fromOffset(0, -8), Size = UDim2.new(1, 0, 1, 16), BackgroundTransparency = 1, Text = "", Parent = rail })
    local cur = o.Default or min
    local function Render(anim)
        local a = (cur - min) / (max - min)
        if anim then Tween(fill, { Size = UDim2.fromScale(a, 1) }, 0.08) else fill.Size = UDim2.fromScale(a, 1) end
        val.Text = tostring(cur) .. (o.Suffix or "")
    end
    function obj:Set(v, silent)
        v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
        cur = math.floor(v * 1e4 + 0.5) / 1e4; obj.Value = cur; Render(true)
        if not silent then Fire(o.Flag, cur, o.Callback) elseif o.Flag then Library.Flags[o.Flag] = cur end
    end
    Register(o.Flag, obj, cur); Render(false)
    local dragging = false
    local function FromX(x) obj:Set(min + math.clamp((x - rail.AbsolutePosition.X) / rail.AbsoluteSize.X, 0, 1) * (max - min)) end
    Connect(hit.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; FromX(i.Position.X)
            local c; c = i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false c:Disconnect() end end)
        end
    end)
    Connect(UserInputService.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then FromX(i.Position.X) end
    end)
    return obj
end

function Section:Input(o)
    o = o or {}
    local obj = {}
    local r = Row(self, o.Name or "Input", o.Desc)
    local tb = Create("TextBox", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(130, 24), Text = tostring(o.Default or ""), PlaceholderText = o.Placeholder or "", ClearTextOnFocus = o.ClearOnFocus == true, TextSize = 12, Font = Font, Parent = r })
    Bind(tb, "BackgroundColor3", "Bg"); Bind(tb, "TextColor3", "Text"); Bind(tb, "PlaceholderColor3", "Sub"); Corner(tb, 5); Pad(tb, 6, 0)
    if o.Numeric then Connect(tb:GetPropertyChangedSignal("Text"), function() local f = tb.Text:gsub("[^%d%.%-]", ""); if f ~= tb.Text then tb.Text = f end end) end
    function obj:Set(v, silent) tb.Text = tostring(v); obj.Value = tb.Text; if not silent then Fire(o.Flag, tb.Text, o.Callback) end end
    Register(o.Flag, obj, tb.Text)
    Connect(tb.FocusLost, function() obj.Value = tb.Text; Fire(o.Flag, tb.Text, o.Callback) end)
    return obj
end

function Section:Dropdown(o)
    o = o or {}
    local obj = { Options = o.Options or {} }
    local multi = o.Multi == true
    local sel = multi and {} or nil
    local single = o.Default
    if multi and type(o.Default) == "table" then for _, v in ipairs(o.Default) do sel[v] = true end end
    local r = Row(self, o.Name or "Dropdown", o.Desc)
    local btn = Create("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(140, 24), TextSize = 12, Font = Font, AutoButtonColor = false, Text = "", Parent = r })
    Bind(btn, "BackgroundColor3", "Bg"); Corner(btn, 5); Stroke(btn)
    local cap = Text(btn, "", 12, "Text"); cap.Position = UDim2.fromOffset(8, 0); cap.Size = UDim2.new(1, -24, 1, 0); cap.TextTruncate = Enum.TextTruncate.AtEnd
    local ch = Text(btn, "▾", 11, "Sub"); ch.AnchorPoint = Vector2.new(1, 0.5); ch.Position = UDim2.new(1, -6, 0.5, 0); ch.Size = UDim2.fromOffset(12, 12); ch.TextXAlignment = Enum.TextXAlignment.Center
    local function Caption()
        if multi then
            local t = {}; for _, v in ipairs(obj.Options) do if sel[v] then table.insert(t, v) end end
            cap.Text = #t == 0 and "None" or table.concat(t, ", ")
        else cap.Text = single ~= nil and tostring(single) or "Select…" end
    end
    local function Value()
        if not multi then return single end
        local t = {}; for _, v in ipairs(obj.Options) do if sel[v] then table.insert(t, v) end end
        return t
    end
    local popup
    local function Close() if popup then popup:Destroy(); popup = nil end end
    local function Open()
        Close()
        local hh = math.min(#obj.Options * 26 + 8 + (o.Search and 30 or 0), 200)
        popup = Create("Frame", { Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + btn.AbsoluteSize.Y + 4), Size = UDim2.fromOffset(btn.AbsoluteSize.X, hh), ZIndex = 90, Parent = Overlay })
        Bind(popup, "BackgroundColor3", "Panel"); Corner(popup, 5); Stroke(popup)
        local sb
        if o.Search then
            sb = Create("TextBox", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 24), PlaceholderText = "Search…", Text = "", TextSize = 12, Font = Font, ZIndex = 91, Parent = popup })
            Bind(sb, "BackgroundColor3", "Element"); Bind(sb, "TextColor3", "Text"); Bind(sb, "PlaceholderColor3", "Sub"); Corner(sb, 4); Pad(sb, 6, 0)
        end
        local lst = Create("ScrollingFrame", { Position = UDim2.fromOffset(0, o.Search and 32 or 0), Size = UDim2.new(1, 0, 1, o.Search and -32 or 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 91, Parent = popup })
        Pad(lst, 4); List(lst, 2)
        local items = {}
        for _, opt in ipairs(obj.Options) do
            local it = Create("TextButton", { Size = UDim2.new(1, 0, 0, 24), Text = "", AutoButtonColor = false, ZIndex = 92, Parent = lst })
            Bind(it, "BackgroundColor3", "Panel"); Corner(it, 4)
            local t = Text(it, tostring(opt), 12, "Text"); t.Position = UDim2.fromOffset(8, 0); t.Size = UDim2.new(1, -16, 1, 0); t.ZIndex = 93
            local function Mark() local on = multi and sel[opt] or (not multi and single == opt); t.TextColor3 = on and Theme.Accent or Theme.Text end
            Mark(); Hover(it, "Panel", "Element")
            Connect(it.MouseButton1Click, function()
                if multi then sel[opt] = not sel[opt] or nil; Mark(); Caption(); obj.Value = Value(); Fire(o.Flag, obj.Value, o.Callback)
                else single = opt; Caption(); obj.Value = single; Fire(o.Flag, single, o.Callback); Close() end
            end)
            items[opt] = it
        end
        if sb then Connect(sb:GetPropertyChangedSignal("Text"), function()
            local q = sb.Text:lower()
            for opt, it in pairs(items) do it.Visible = q == "" or tostring(opt):lower():find(q, 1, true) ~= nil end
        end) end
    end
    Connect(btn.MouseButton1Click, function() if popup then Close() else Open() end end)
    Connect(UserInputService.InputBegan, function(i)
        if popup and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            task.defer(function()
                if not popup then return end
                local p, s, m = popup.AbsolutePosition, popup.AbsoluteSize, i.Position
                local inside = m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
                local b, bs = btn.AbsolutePosition, btn.AbsoluteSize
                local onBtn = m.X >= b.X and m.X <= b.X + bs.X and m.Y >= b.Y and m.Y <= b.Y + bs.Y
                if not inside and not onBtn then Close() end
            end)
        end
    end)
    function obj:Set(v, silent)
        if multi then sel = {}; for _, x in ipairs(v or {}) do sel[x] = true end else single = v end
        Caption(); obj.Value = Value()
        if not silent then Fire(o.Flag, obj.Value, o.Callback) end
    end
    function obj:Refresh(list) obj.Options = list; Caption() end
    function obj:Add(x) table.insert(obj.Options, x) end
    function obj:Remove(x) local i = table.find(obj.Options, x); if i then table.remove(obj.Options, i) end; if single == x then single = nil end; sel = sel and (function() sel[x] = nil; return sel end)(); Caption() end
    Caption(); Register(o.Flag, obj, Value())
    return obj
end

------------------------------------------------------------------ CONFIG MANAGER
function Library:SaveConfig(folder, name)
    local ok, err = pcall(function()
        if not writefile then error("file API unavailable") end
        if makefolder and not isfolder(folder) then makefolder(folder) end
        writefile(folder .. "/" .. name .. ".json", HttpService:JSONEncode(self.Flags))
    end)
    return ok, err
end
function Library:LoadConfig(folder, name)
    local ok, err = pcall(function()
        local data = HttpService:JSONDecode(readfile(folder .. "/" .. name .. ".json"))
        for flag, v in pairs(data) do local opt = self.Options[flag]; if opt and opt.Set then opt:Set(v) end end
    end)
    return ok, err
end

function Window:BuildConfigTab(tab)
    local sec = tab:Section({ Name = "Configuration" })
    local nameIn = sec:Input({ Name = "Profile name", Placeholder = "default" })
    sec:Button({ Name = "Save profile", Callback = function()
        local ok, e = Library:SaveConfig(self.ConfigFolder, nameIn.Value ~= "" and nameIn.Value or "default")
        Library:Notify({ Title = ok and "Saved" or "Save failed", Content = ok and "Profile written." or tostring(e), Type = ok and "Success" or "Error" })
    end })
    sec:Button({ Name = "Load profile", Callback = function()
        local ok, e = Library:LoadConfig(self.ConfigFolder, nameIn.Value ~= "" and nameIn.Value or "default")
        Library:Notify({ Title = ok and "Loaded" or "Load failed", Content = ok and "Profile applied." or tostring(e), Type = ok and "Success" or "Error" })
    end })
    local th = {}; for n in pairs(Library.Themes) do table.insert(th, n) end; table.sort(th)
    sec:Dropdown({ Name = "Theme", Options = th, Default = Library.CurrentTheme, Callback = function(v) Library:SetTheme(v) end })
    return sec
end

return Library
