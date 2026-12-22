local CoreGui = game:GetService("CoreGui")

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MacroNotice"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = CoreGui

local Frame = Instance.new("Frame")
Frame.Size = UDim2.new(0, 350, 0, 180)
Frame.Position = UDim2.new(0.5, -175, 0.5, -90)
Frame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
Frame.BorderSizePixel = 0
Frame.Parent = ScreenGui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 14)
Corner.Parent = Frame

local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(0, 255, 170)
Stroke.Thickness = 2
Stroke.Parent = Frame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 50)
Title.BackgroundTransparency = 1
Title.Text = "MACRO SETUP"
Title.TextColor3 = Color3.fromRGB(0, 255, 170)
Title.TextSize = 24
Title.Font = Enum.Font.GothamBold
Title.Parent = Frame

local Message = Instance.new("TextLabel")
Message.Position = UDim2.new(0, 15, 0, 55)
Message.Size = UDim2.new(1, -30, 0, 105)
Message.BackgroundTransparency = 1
Message.Text = "After entering your Trading PIN, rejoin the game and execute again to use the macro!"
Message.TextColor3 = Color3.fromRGB(255, 255, 255)
Message.TextSize = 17
Message.TextWrapped = true
Message.Font = Enum.Font.Gotham
Message.Parent = Frame

-- Disappear after 7 seconds
task.delay(7, function()
    ScreenGui:Destroy()
end)
--[[ Chris Moblie Macro: tool-combo macro menu for Roblox executors (mobile-friendly).
     Layout modelled on the screen recording: Combo / Settings / Tools / Binds / Credits tabs, five tool slots per
     combo, two floating trigger buttons, active-users panel, minimise + reopen button.
     Own-character tool sequencing only. No game-specific remotes are used. ]]

local CONFIG = {
	-- Behavioural values: UNCALIBRATED, tune per game (source: my assumption, not from your video).
	EquipDelay = 0.01,   -- seconds between EquipTool and Activate (your requested value)
	StepDelay  = 0.01,   -- seconds between slots (your requested value)
	SlotCount  = 5,      -- video shows Slot 1-5 on a scrolling list; more may exist (unknown)
	ComboCount = 2,      -- video shows Combo 1 and Combo 2
	SaveFile   = "ChrisMoblieMacro_settings.json",
	Title      = "Chris Moblie Macro",
	-- Auto stomp. UNKNOWN game values: set these two functions (recipe in the reply) or the feature stays off.
	IsDowned     = nil,   -- function(otherPlayer) -> boolean: true when that player can be stomped
	StompFn      = nil,   -- function(otherPlayer): performs the stomp, e.g. a remote call captured with the logger
	StompRange   = 12,    -- studs, UNCALIBRATED
	StompCooldown = 0.5,  -- seconds, UNCALIBRATED

}

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local StarterGui       = game:GetService("StarterGui")
local HttpService      = game:GetService("HttpService")

local player = Players.LocalPlayer
if not player then return end

---------------------------------------------------------------- settings
local DEFAULTS = {
	combos      = {},      -- combos[i][slot] = tool name or ""
	triggerW    = 100,
	triggerH    = 42,
	transparency = 0.61,   -- shown as percent
	scale       = 1,
	animations  = true,
	watermark   = true,
	floating    = true,
	reposition  = false,
	theme       = "Midnight",
	windowPos   = nil,     -- {xs, xo, ys, yo}
	openPos     = nil,     -- position of the OPEN button, same format
	triggerPos  = {},      -- triggerPos[i] = {xs, xo, ys, yo}
	keepInventory = false,
	hitboxOn    = false,
	hitboxSize  = 5,
	silentAim   = false,
	aimFov      = 150,
	aimPart     = "Head",
	aimCamera   = true,      -- also redirect camera-ray / screen-position reads (touch and controller shots)
	aimMode     = "Nearest", -- "Nearest" = closest player to you in studs; "Crosshair" = closest to screen centre
	aimRange    = 150,       -- studs, Nearest mode only
	autoStomp   = false,
	loggerOn    = false,
	binds       = { combo1 = "", combo2 = "", menu = "" }, -- Enum.KeyCode names; "" = unbound
	blockBound  = true,    -- swallow bound controller buttons so the game does not also act on them
	fov         = 70,
	fovCustom   = false,   -- true once the slider has been moved; until then the game's own FOV is left alone
}

local cfg = {}
local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local r = {}
	for k, v in pairs(t) do r[k] = deepCopy(v) end
	return r
end
for k, v in pairs(DEFAULTS) do cfg[k] = deepCopy(v) end
for i = 1, CONFIG.ComboCount do
	cfg.combos[i] = {}
	for s = 1, CONFIG.SlotCount do cfg.combos[i][s] = "" end
end

local function canFile()
	return type(readfile) == "function" and type(writefile) == "function"
end

local function loadCfg()
	if not canFile() then return end
	local ok, raw = pcall(function()
		if type(isfile) == "function" and not isfile(CONFIG.SaveFile) then return nil end
		return readfile(CONFIG.SaveFile)
	end)
	if not ok or type(raw) ~= "string" then return end
	local ok2, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok2 or type(data) ~= "table" then return end
	for k, v in pairs(data) do
		if k ~= "combos" and (((k == "windowPos" or k == "openPos") and type(v) == "table") or (DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]))) then cfg[k] = v end
	end
	if type(data.combos) == "table" then
		for i = 1, CONFIG.ComboCount do
			local row = data.combos[i]
			if type(row) == "table" then
				for s = 1, CONFIG.SlotCount do
					if type(row[s]) == "string" then cfg.combos[i][s] = row[s] end
				end
			end
		end
	end
	cfg.scale = math.clamp(tonumber(cfg.scale) or 1, 0.6, 1.4)
	cfg.transparency = math.clamp(tonumber(cfg.transparency) or 0.61, 0, 0.9)
	cfg.triggerW = math.clamp(tonumber(cfg.triggerW) or 100, 60, 180)
	cfg.triggerH = math.clamp(tonumber(cfg.triggerH) or 42, 30, 80)
end

local saveQueued = false
local function saveCfg()
	if not canFile() or saveQueued then return end
	saveQueued = true
	task.delay(0.5, function()
		saveQueued = false
		pcall(function() writefile(CONFIG.SaveFile, HttpService:JSONEncode(cfg)) end)
	end)
end
loadCfg()

---------------------------------------------------------------- themes
local THEMES = {
	Midnight = { bg = Color3.fromRGB(22, 22, 26), panel = Color3.fromRGB(38, 38, 44), accent = Color3.fromRGB(70, 200, 120), text = Color3.fromRGB(240, 240, 245), sub = Color3.fromRGB(165, 165, 175) },
	Slate    = { bg = Color3.fromRGB(34, 38, 46), panel = Color3.fromRGB(52, 58, 68), accent = Color3.fromRGB(120, 170, 255), text = Color3.fromRGB(240, 242, 247), sub = Color3.fromRGB(170, 176, 188) },
	Ocean    = { bg = Color3.fromRGB(12, 30, 44), panel = Color3.fromRGB(22, 52, 72), accent = Color3.fromRGB(60, 200, 220), text = Color3.fromRGB(235, 246, 250), sub = Color3.fromRGB(150, 185, 200) },
}
local THEME_ORDER = { "Midnight", "Slate", "Ocean" }
if not THEMES[cfg.theme] then cfg.theme = "Midnight" end

local skinned = {}
local function skin(inst, prop, key)
	table.insert(skinned, { inst = inst, prop = prop, key = key })
	inst[prop] = THEMES[cfg.theme][key]
end
local function applyTheme()
	for i = #skinned, 1, -1 do
		local e = skinned[i]
		if e.inst.Parent == nil and not e.inst:IsDescendantOf(game) then
			table.remove(skinned, i)
		else
			e.inst[e.prop] = THEMES[cfg.theme][e.key]
		end
	end
end

---------------------------------------------------------------- gui helpers
local function guiParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and typeof(h) == "Instance" then return h end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then
		local t = Instance.new("Folder")
		if pcall(function() t.Parent = cg end) then t:Destroy() return cg end
	end
	return player:WaitForChild("PlayerGui")
end

pcall(function()
	local p = guiParent()
	for _, n in ipairs({ "ChrisMoblieMacroGui", "ComboDeckGui" }) do
		local old = p:FindFirstChild(n)
		if old then old:Destroy() end
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "ChrisMoblieMacroGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Parent = guiParent()

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	if parent then i.Parent = parent end
	return i
end
local function corner(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, inst) end

local function label(parent, text, size, key, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size or 14, Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	skin(l, "TextColor3", key or "text")
	return l
end

local function posFrom(t, fallback)
	if type(t) == "table" and #t == 4 then return UDim2.new(t[1], t[2], t[3], t[4]) end
	return fallback
end
local function posTo(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end

local function makeDraggable(handle, target, canDrag, onDone)
	local dragging, startInput, startPos, startMouse = false, nil, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if canDrag and not canDrag() then return end
		dragging, startInput, startPos, startMouse = true, input, target.Position, input.Position
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= startInput then return end
		local d = input.Position - startMouse
		target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == startInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
			if onDone then onDone() end
		end
	end)
end

---------------------------------------------------------------- combo engine
local running = false
local cancel = false

local function findTool(name)
	if name == "" then return nil end
	local want = name:lower()
	local containers = { player.Character, player:FindFirstChildOfClass("Backpack") }
	for _, c in ipairs(containers) do
		if c then
			for _, ch in ipairs(c:GetChildren()) do
				if ch:IsA("Tool") and ch.Name:lower() == want then return ch end
			end
		end
	end
	return nil
end

local function listTools()
	local seen, out = {}, {}
	for _, c in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if c then
			for _, ch in ipairs(c:GetChildren()) do
				if ch:IsA("Tool") and not seen[ch.Name] then
					seen[ch.Name] = true
					table.insert(out, ch.Name)
				end
			end
		end
	end
	table.sort(out)
	return out
end

local function aliveHumanoid()
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then return hum, ch end
	return nil
end

local function runCombo(index, onState)
	if running then cancel = true return end -- tapping again while running stops the combo
	running, cancel = true, false
	if onState then onState(true) end
	task.spawn(function()
		pcall(function()
			for s = 1, CONFIG.SlotCount do
				if cancel then break end
				local name = cfg.combos[index][s]
				if name ~= "" then
					local hum, ch = aliveHumanoid()
					if not hum then break end
					local tool = findTool(name)
					if tool then
						if tool.Parent ~= ch then hum:EquipTool(tool) task.wait(CONFIG.EquipDelay) end
						if tool.Parent == ch then tool:Activate() end
						task.wait(CONFIG.StepDelay)
					end
				end
			end
		end)
		running, cancel = false, false
		if onState then onState(false) end
	end)
end

---------------------------------------------------------------- window
local window = new("Frame", {
	Name = "Window", Size = UDim2.fromOffset(440, 230), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = posFrom(cfg.windowPos, UDim2.fromScale(0.5, 0.45)), BorderSizePixel = 0, Active = true,
}, gui)
corner(window, 14)
skin(window, "BackgroundColor3", "bg")
local uiScale = new("UIScale", { Scale = cfg.scale }, window)

local function applyTransparency() window.BackgroundTransparency = cfg.transparency end
applyTransparency()

-- header
local header = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1 }, window)
local avatar = new("ImageLabel", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1 }, header)
corner(avatar, 14)
task.spawn(function()
	pcall(function()
		avatar.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
end)
label(header, "@" .. player.Name, 15, "text", { Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -110, 1, 0), Font = Enum.Font.GothamBold })
local minBtn = new("TextButton", { Text = "-", TextSize = 20, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(32, 26), Position = UDim2.new(1, -42, 0, 7), AutoButtonColor = true, BorderSizePixel = 0 }, header)
corner(minBtn, 8)
skin(minBtn, "BackgroundColor3", "panel")
skin(minBtn, "TextColor3", "text")
makeDraggable(header, window, nil, function() cfg.windowPos = posTo(window.Position) saveCfg() end)

-- sidebar
local sidebar = new("Frame", { Position = UDim2.fromOffset(8, 46), Size = UDim2.fromOffset(92, 176), BackgroundTransparency = 1 }, window)
new("UIListLayout", { Padding = UDim.new(0, 4) }, sidebar)

-- panels
local content = new("Frame", { Position = UDim2.fromOffset(108, 46), Size = UDim2.fromOffset(218, 176), BackgroundTransparency = 1, ClipsDescendants = true }, window)
local usersPanel = new("Frame", { Position = UDim2.fromOffset(334, 46), Size = UDim2.fromOffset(98, 176), BorderSizePixel = 0 }, window)
corner(usersPanel, 10)
skin(usersPanel, "BackgroundColor3", "panel")
label(usersPanel, "ACTIVE USERS", 10, "sub", { Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 14), Font = Enum.Font.GothamBold })
-- Cross-server user list needs a backend that I do not have; this shows only the local user.
label(usersPanel, player.Name, 11, "text", { Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 18) })

local panels, tabButtons = {}, {}
local currentTab = "Combo"
local function scrollPanel()
	local sf = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	new("UIPadding", { PaddingRight = UDim.new(0, 6) }, sf)
	return sf
end

local function showTab(name)
	for n, p in pairs(panels) do p.Visible = (n == name) end
	for n, b in pairs(tabButtons) do
		b.TextColor3 = (n == name) and THEMES[cfg.theme].accent or THEMES[cfg.theme].sub
	end
	currentTab = name
end
local function addTab(name)
	local b = new("TextButton", { Text = name, TextSize = 14, Font = Enum.Font.GothamMedium, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }, sidebar)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6) }, b)
	tabButtons[name] = b
	panels[name] = scrollPanel()
	b.Activated:Connect(function() showTab(name) end)
	return panels[name]
end

---------------------------------------------------------------- reusable controls
local function row(parent, h, order)
	local r = new("Frame", { Size = UDim2.new(1, 0, 0, h or 36), BorderSizePixel = 0, LayoutOrder = order or 0 }, parent)
	corner(r, 8)
	skin(r, "BackgroundColor3", "panel")
	return r
end

local function toggle(parent, text, key, onChange)
	local r = row(parent, 34)
	label(r, text, 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -70, 1, 0) })
	local sw = new("TextButton", { Text = "", Size = UDim2.fromOffset(44, 22), Position = UDim2.new(1, -54, 0.5, -11), BorderSizePixel = 0, AutoButtonColor = false }, r)
	corner(sw, 11)
	local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, sw)
	corner(knob, 9)
	local function render(animate)
		local on = cfg[key]
		local kp = on and UDim2.fromOffset(24, 2) or UDim2.fromOffset(2, 2)
		local col = on and THEMES[cfg.theme].accent or Color3.fromRGB(80, 80, 88)
		if animate and cfg.animations then
			TweenService:Create(knob, TweenInfo.new(0.15), { Position = kp }):Play()
			TweenService:Create(sw, TweenInfo.new(0.15), { BackgroundColor3 = col }):Play()
		else
			knob.Position, sw.BackgroundColor3 = kp, col
		end
	end
	render(false)
	sw.Activated:Connect(function()
		cfg[key] = not cfg[key]
		render(true)
		if onChange then onChange(cfg[key]) end
		saveCfg()
	end)
	return render
end

local function slider(parent, text, min, max, get, set, fmt)
	local r = row(parent, 44)
	label(r, text, 13, "text", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(0.6, 0, 0, 20) })
	local val = label(r, "", 12, "sub", { Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.new(0.5, -10, 0, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local track = new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -20, 0, 6), BorderSizePixel = 0 }, r)
	corner(track, 3)
	track.BackgroundColor3 = Color3.fromRGB(70, 70, 78)
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
	corner(fill, 3)
	skin(fill, "BackgroundColor3", "accent")
	local function render()
		local v = get()
		fill.Size = UDim2.fromScale(math.clamp((v - min) / (max - min), 0, 1), 1)
		val.Text = fmt(v)
	end
	local dragging, startInput = false, nil
	local function update(px)
		local w = track.AbsoluteSize.X
		if w <= 0 then return end
		local a = math.clamp((px - track.AbsolutePosition.X) / w, 0, 1)
		set(min + (max - min) * a)
		render()
	end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startInput = true, i
			update(i.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i == startInput) then update(i.Position.X) end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if dragging and (i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1) then dragging = false saveCfg() end
	end)
	render()
	return render
end

local function button(parent, text, onClick, btnText)
	local r = row(parent, 34)
	label(r, text, 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 1, 0) })
	local b = new("TextButton", { Text = btnText or "RESET", TextSize = 11, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(64, 24), Position = UDim2.new(1, -72, 0.5, -12), BorderSizePixel = 0 }, r)
	corner(b, 6)
	b.BackgroundColor3 = Color3.fromRGB(70, 70, 78)
	skin(b, "TextColor3", "text")
	b.Activated:Connect(onClick)
end

---------------------------------------------------------------- tool picker
local picker = new("Frame", { Visible = false, Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 20 }, window)
corner(picker, 14)
skin(picker, "BackgroundColor3", "bg")
local pickerTitle = label(picker, "Select tool", 14, "text", { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -90, 0, 24), ZIndex = 21, Font = Enum.Font.GothamBold })
local pickerClose = new("TextButton", { Text = "Close", TextSize = 12, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(56, 24), Position = UDim2.new(1, -66, 0, 8), BorderSizePixel = 0, ZIndex = 21 }, picker)
corner(pickerClose, 6)
skin(pickerClose, "BackgroundColor3", "panel")
skin(pickerClose, "TextColor3", "text")
local pickerList = new("ScrollingFrame", { Position = UDim2.fromOffset(10, 40), Size = UDim2.new(1, -20, 1, -50), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 21 }, picker)
new("UIListLayout", { Padding = UDim.new(0, 4) }, pickerList)
pickerClose.Activated:Connect(function() picker.Visible = false end)

local function openPicker(title, onChoose, onPicked)
	pickerTitle.Text = title
	for _, c in ipairs(pickerList:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
	local function entry(text, value)
		local b = new("TextButton", { Text = text, TextSize = 13, Font = Enum.Font.GothamMedium, Size = UDim2.new(1, -6, 0, 30), BorderSizePixel = 0, ZIndex = 22 }, pickerList)
		corner(b, 6)
		skin(b, "BackgroundColor3", "panel")
		skin(b, "TextColor3", "text")
		b.Activated:Connect(function()
			onChoose(value)
			picker.Visible = false
			onPicked()
			saveCfg()
		end)
	end
	entry("None (clear slot)", "")
	for _, n in ipairs(listTools()) do entry(n, n) end
	picker.Visible = true
end

---------------------------------------------------------------- combo tab
local comboPanel = addTab("Combo")
local currentCombo = 1
local comboTabs = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = 0 }, comboPanel)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, comboTabs)
local comboTitle = label(comboPanel, "Combo 1", 14, "text", { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, Font = Enum.Font.GothamBold })
local slotButtons = {}
local comboTabButtons = {}

local function refreshSlots()
	comboTitle.Text = "Combo " .. currentCombo
	for s = 1, CONFIG.SlotCount do
		local n = cfg.combos[currentCombo][s]
		slotButtons[s].Text = (n ~= "") and n or "Tap to select tool..."
	end
	for i, b in ipairs(comboTabButtons) do
		b.BackgroundColor3 = (i == currentCombo) and Color3.fromRGB(85, 85, 95) or THEMES[cfg.theme].panel
	end
end

for i = 1, CONFIG.ComboCount do
	local b = new("TextButton", { Text = "Combo " .. i, TextSize = 12, Font = Enum.Font.GothamMedium, Size = UDim2.fromOffset(70, 28), BorderSizePixel = 0 }, comboTabs)
	corner(b, 7)
	skin(b, "TextColor3", "text")
	comboTabButtons[i] = b
	b.Activated:Connect(function() currentCombo = i refreshSlots() end)
end

for s = 1, CONFIG.SlotCount do
	local r = row(comboPanel, 40, 1 + s)
	label(r, "Slot " .. s, 12, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(44, 40) })
	local b = new("TextButton", { Text = "", TextSize = 12, Font = Enum.Font.Gotham, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -66, 0, 28), BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd }, r)
	corner(b, 6)
	b.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	skin(b, "TextColor3", "text")
	slotButtons[s] = b
	b.Activated:Connect(function()
		local c = currentCombo
		openPicker(("Combo %d - Slot %d"):format(c, s), function(v) cfg.combos[c][s] = v end, refreshSlots)
	end)
end
local note = label(comboPanel, "Tip: type the tool's exact in-game name as it appears in the picker. Tools do not need to be on your hotbar; they are equipped from your backpack.", 11, "sub", { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 50 })

---------------------------------------------------------------- triggers
local triggers = {}
local function layoutTriggers()
	for i, t in ipairs(triggers) do
		t.Size = UDim2.fromOffset(cfg.triggerW, cfg.triggerH)
		t.Visible = cfg.floating
	end
end

for i = 1, CONFIG.ComboCount do
	local t = new("TextButton", {
		Text = "COMBO " .. i, TextSize = 13, Font = Enum.Font.GothamBold, AnchorPoint = Vector2.new(0.5, 1),
		Position = posFrom(cfg.triggerPos[i], UDim2.new(0.5, (i - 1.5) * 120, 1, -24)),
		BackgroundTransparency = 0.35, BorderSizePixel = 0, AutoButtonColor = false, ZIndex = 5,
	}, gui)
	corner(t, 20)
	skin(t, "BackgroundColor3", "bg")
	skin(t, "TextColor3", "text")
	triggers[i] = t
	makeDraggable(t, t, function() return cfg.reposition end, function() cfg.triggerPos[i] = posTo(t.Position) saveCfg() end)
	t.Activated:Connect(function()
		if cfg.reposition then return end
		runCombo(i, function(active) t.BackgroundTransparency = active and 0.1 or 0.35 end)
	end)
end
layoutTriggers()

---------------------------------------------------------------- settings tab
local settings = addTab("Settings")
local function header2(text, order) label(settings, text, 12, "sub", { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = order, Font = Enum.Font.GothamBold }) end

header2("INTERFACE & TRIGGER CONTROLS", 1)
local renderers = {}
local function placed(order, builder)
	local r = builder()
	if r then table.insert(renderers, r) end
	for _, c in ipairs(settings:GetChildren()) do
		if c:IsA("GuiObject") and c.LayoutOrder == 0 then c.LayoutOrder = order end
	end
end

placed(2, function() return toggle(settings, "Reposition Triggers", "reposition") end)
placed(3, function()
	return slider(settings, "Trigger Size", 0, 1,
		function() return (cfg.triggerW - 60) / 120 end,
		function(a) cfg.triggerW = math.floor(60 + 120 * a + 0.5) cfg.triggerH = math.floor(30 + 50 * a + 0.5) layoutTriggers() end,
		function() return ("%dx%d"):format(cfg.triggerW, cfg.triggerH) end)
end)
header2("APPEARANCE", 4)
placed(5, function()
	return slider(settings, "UI Transparency", 0, 0.9,
		function() return cfg.transparency end,
		function(v) cfg.transparency = v applyTransparency() end,
		function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end)
end)
placed(6, function()
	return slider(settings, "UI Scale", 0.6, 1.4,
		function() return cfg.scale end,
		function(v) cfg.scale = v uiScale.Scale = v end,
		function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end)
end)

local themeRow = row(settings, 34, 7)
label(themeRow, "Theme", 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, 0, 1, 0) })
local themeBtn = new("TextButton", { Text = cfg.theme, TextSize = 12, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(90, 24), Position = UDim2.new(1, -98, 0.5, -12), BorderSizePixel = 0 }, themeRow)
corner(themeBtn, 6)
themeBtn.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
skin(themeBtn, "TextColor3", "accent")
themeBtn.Activated:Connect(function()
	local idx = table.find(THEME_ORDER, cfg.theme) or 1
	cfg.theme = THEME_ORDER[idx % #THEME_ORDER + 1]
	themeBtn.Text = cfg.theme
	applyTheme()
	showTab(currentTab)
	refreshSlots()
	saveCfg()
end)

local watermark
local openBtn
placed(8, function() return toggle(settings, "UI Animations", "animations") end)
placed(9, function() return toggle(settings, "Watermark", "watermark", function(on) if watermark then watermark.Visible = on end end) end)
placed(10, function() return toggle(settings, "Floating Triggers", "floating", layoutTriggers) end)
header2("CAMERA", 11)
do
	local cam = workspace.CurrentCamera
	if not cfg.fovCustom and cam then cfg.fov = math.clamp(math.floor(cam.FieldOfView + 0.5), 70, 120) end
	cfg.fov = math.clamp(tonumber(cfg.fov) or 70, 70, 120)
end
placed(12, function()
	return slider(settings, "Field of View", 70, 120,
		function() return cfg.fov end,
		function(v) cfg.fov = math.floor(v + 0.5) cfg.fovCustom = true end,
		function(v) return ("%d deg"):format(math.floor(v + 0.5)) end)
end)
header2("LAYOUT", 13)
placed(14, function()
	button(settings, "Reset UI Position", function()
		cfg.windowPos, cfg.openPos = nil, nil
		openBtn.Position = UDim2.new(0.5, 0, 0, 56)
		window.Position = UDim2.fromScale(0.5, 0.45)
		cfg.triggerPos = {}
		for i, t in ipairs(triggers) do t.Position = UDim2.new(0.5, (i - 1.5) * 120, 1, -24) end
		saveCfg()
	end)
end)
placed(15, function()
	button(settings, "Reset UI Settings", function()
		cfg.triggerW, cfg.triggerH, cfg.transparency, cfg.scale = DEFAULTS.triggerW, DEFAULTS.triggerH, DEFAULTS.transparency, DEFAULTS.scale
		cfg.animations, cfg.watermark, cfg.floating, cfg.reposition, cfg.theme = true, true, true, false, "Midnight"
		cfg.fovCustom = false
		uiScale.Scale = cfg.scale
		applyTransparency()
		applyTheme()
		layoutTriggers()
		if watermark then watermark.Visible = true end
		themeBtn.Text = cfg.theme
		saveCfg()
		for _, render in ipairs(renderers) do render() end
		showTab("Settings")
	end)
end)

---------------------------------------------------------------- tools tab (anti inventory disappear, auto stomp, remote logger)
local toolsPanel = addTab("Tools")
cfg.loggerOn = false -- the hook is never restored from a save
local toolsStatus
local function setToolsStatus(t) if toolsStatus then toolsStatus.Text = t end end
local function placeIn(panel, order, builder)
	local r = builder()
	for _, c in ipairs(panel:GetChildren()) do
		if c:IsA("GuiObject") and c.LayoutOrder == 0 then c.LayoutOrder = order end
	end
	return r
end

-- Anti inventory disappear: client side only. Keeps the Roblox backpack UI enabled. It cannot bring back tools
-- that the server has removed from your Backpack.
placeIn(toolsPanel, 1, function()
	return toggle(toolsPanel, "Anti Inventory Disappear", "keepInventory")
end)
task.spawn(function()
	while gui.Parent do
		if cfg.keepInventory then
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true) end)
		end
		task.wait(0.25)
	end
end)

-- Auto stomp: needs two game-specific pieces that are NOT known, so it stays disabled until they are set in CONFIG.
local function stompReady() return type(CONFIG.IsDowned) == "function" and type(CONFIG.StompFn) == "function" end
if not stompReady() then cfg.autoStomp = false end
local stompRender
stompRender = placeIn(toolsPanel, 2, function()
	return toggle(toolsPanel, "Auto Stomp", "autoStomp", function(on)
		if on and not stompReady() then
			cfg.autoStomp = false
			stompRender(true)
			setToolsStatus("Auto Stomp needs CONFIG.IsDowned and CONFIG.StompFn. Use the Remote Logger below, then send me the log.")
		end
	end)
end)
task.spawn(function()
	local last = 0
	while gui.Parent do
		task.wait(cfg.autoStomp and 0.1 or 0.5)
		if cfg.autoStomp and stompReady() and os.clock() - last >= CONFIG.StompCooldown then
			local hum, ch = aliveHumanoid()
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			if hum and root then
				for _, other in ipairs(Players:GetPlayers()) do
					local oc = other ~= player and other.Character
					local oroot = oc and oc:FindFirstChild("HumanoidRootPart")
					if oroot then
						local d = (oroot.Position - root.Position).Magnitude
						if d == d and d <= CONFIG.StompRange then
							local ok, downed = pcall(CONFIG.IsDowned, other)
							if ok and downed then
								last = os.clock()
								pcall(CONFIG.StompFn, other)
								break
							end
						end
					end
				end
			end
		end
	end
end)

-- Remote logger: records FireServer / InvokeServer calls so the stomp call can be identified.
local logLines, loggerOn, loggerHook = {}, false, nil
local function fmtArg(v)
	local t = typeof(v)
	local str = (t == "Instance") and v:GetFullName() or tostring(v)
	if #str > 60 then str = str:sub(1, 57) .. "..." end
	return t .. ":" .. str
end
local function startLogger()
	if loggerHook then return true end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then return false end
	local wrap = type(newcclosure) == "function" and newcclosure or function(f) return f end
	local ok, old = pcall(function()
		local original
		original = hookmetamethod(game, "__namecall", wrap(function(self, ...)
			if loggerOn then
				local m = getnamecallmethod()
				if (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" then
					local args = table.pack(...)
					task.defer(function()
						local parts = {}
						for i = 1, math.min(args.n, 6) do parts[i] = fmtArg(args[i]) end
						local line = ("%s:%s(%s)"):format(self:GetFullName(), m, table.concat(parts, ", "))
						if logLines[#logLines] ~= line then
							table.insert(logLines, line)
							if #logLines > 80 then table.remove(logLines, 1) end
						end
					end)
				end
			end
			return original(self, ...)
		end))
		return original
	end)
	if ok and old then loggerHook = old return true end
	return false
end

local loggerRender
loggerRender = placeIn(toolsPanel, 3, function()
	return toggle(toolsPanel, "Remote Logger", "loggerOn", function(on)
		if on and not startLogger() then
			cfg.loggerOn = false
			loggerRender(true)
			setToolsStatus("Remote Logger needs hookmetamethod, which this executor does not provide.")
			return
		end
		loggerOn = on
		setToolsStatus(on and "Logging. Do the action once (for example a stomp), then press COPY." or "Logger off.")
	end)
end)
placeIn(toolsPanel, 4, function()
	button(toolsPanel, "Copy Log", function()
		if #logLines == 0 then setToolsStatus("Log is empty.") return end
		if type(setclipboard) == "function" then
			setclipboard(table.concat(logLines, "\n"))
			setToolsStatus(("Copied %d lines."):format(#logLines))
		else
			setToolsStatus("setclipboard is missing on this executor.")
		end
	end, "COPY")
end)
placeIn(toolsPanel, 5, function()
	button(toolsPanel, "Clear Log", function() logLines = {} setToolsStatus("Log cleared.") end, "CLEAR")
end)
toolsStatus = label(toolsPanel, "", 11, "sub", { Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 20 })

-- Hitbox extender: client side. Resizes other players' HumanoidRootPart to a cube of the chosen size (studs) and
-- restores the original size, transparency and collision when switched off. Whether the game's hit checks read this
-- part is UNVERIFIED for Baddies.
-- Low-end design: no polling loop. Each player's root part is tracked through CharacterAdded; work happens only when
-- the toggle or slider changes (coalesced to at most 10 updates per second) or when the game resets a part's size.
local hitboxOriginals = setmetatable({}, { __mode = "k" })
local hitboxTracked = {} -- [Player] = { hrp = BasePart, conn = RBXScriptConnection }
cfg.hitboxSize = math.clamp(math.floor(tonumber(cfg.hitboxSize) or 5), 1, 25)

local function hitboxTarget() local n = cfg.hitboxSize return Vector3.new(n, n, n) end

local function applyHitbox(hrp)
	if not hitboxOriginals[hrp] then
		hitboxOriginals[hrp] = { size = hrp.Size, transparency = hrp.Transparency, canCollide = hrp.CanCollide }
	end
	local target = hitboxTarget()
	if hrp.Size ~= target then
		pcall(function() hrp.Size, hrp.Transparency, hrp.CanCollide = target, 0.7, false end)
	end
end

local function applyAllHitboxes()
	for _, t in pairs(hitboxTracked) do
		if t.hrp.Parent then applyHitbox(t.hrp) end
	end
end

local function restoreHitboxes()
	for part, o in pairs(hitboxOriginals) do
		if part.Parent then
			pcall(function() part.Size, part.Transparency, part.CanCollide = o.size, o.transparency, o.canCollide end)
		end
		hitboxOriginals[part] = nil
	end
end

local function untrackPlayer(p)
	local t = hitboxTracked[p]
	if t then t.conn:Disconnect() hitboxTracked[p] = nil end
end

local function trackPlayer(p)
	if p == player then return end
	local function onChar(char)
		untrackPlayer(p)
		task.spawn(function()
			local hrp = char:WaitForChild("HumanoidRootPart", 5)
			if not hrp or not hrp:IsA("BasePart") or p.Character ~= char then return end
			untrackPlayer(p)
			local conn = hrp:GetPropertyChangedSignal("Size"):Connect(function()
				if cfg.hitboxOn and hrp.Size ~= hitboxTarget() then applyHitbox(hrp) end
			end)
			hitboxTracked[p] = { hrp = hrp, conn = conn }
			if cfg.hitboxOn then applyHitbox(hrp) end
		end)
	end
	p.CharacterAdded:Connect(onChar)
	if p.Character then onChar(p.Character) end
end

local hitboxQueued = false
local function queueHitboxApply()
	if hitboxQueued then return end
	hitboxQueued = true
	task.delay(0.1, function()
		hitboxQueued = false
		if cfg.hitboxOn then applyAllHitboxes() end
	end)
end

placeIn(toolsPanel, 7, function()
	return toggle(toolsPanel, "Hitbox Extender", "hitboxOn", function(on)
		if on then applyAllHitboxes() else restoreHitboxes() end
	end)
end)
placeIn(toolsPanel, 8, function()
	return slider(toolsPanel, "Hitbox Size", 1, 25,
		function() return cfg.hitboxSize end,
		function(v) cfg.hitboxSize = math.clamp(math.floor(v + 0.5), 1, 25) queueHitboxApply() end,
		function(v) return ("%d studs"):format(math.floor(v + 0.5)) end)
end)

for _, p in ipairs(Players:GetPlayers()) do trackPlayer(p) end
local addedConn = Players.PlayerAdded:Connect(trackPlayer)
local removingConn = Players.PlayerRemoving:Connect(untrackPlayer)
gui.Destroying:Connect(function()
	addedConn:Disconnect()
	removingConn:Disconnect()
	for p in pairs(hitboxTracked) do untrackPlayer(p) end
	restoreHitboxes()
end)

-- Silent aim (client side). While on, reads of Mouse.Hit / Mouse.Target made by the GAME'S scripts return the chosen
-- player's aim part. It only helps if Baddies aims from the mouse; shots that use the camera ray or a touch position
-- are unaffected. UNVERIFIED for Baddies: use the Remote Logger to see what a shot actually sends.
-- Low-end design: target choice runs 10x per second only while on; the hook returns immediately when off.
local aimTarget, aimHooked, aimCamHooked = nil, false, false
local aimMouse = player:GetMouse()
local function aimScreenPos()
	local cam = workspace.CurrentCamera
	if not cam or not aimTarget then return nil end
	local sp, onScreen = cam:WorldToViewportPoint(aimTarget.Position)
	if onScreen and sp.X == sp.X and sp.Y == sp.Y then return Vector2.new(sp.X, sp.Y) end
	return nil
end
cfg.silentAim = false -- the hook is never restored from a save
cfg.aimFov = math.clamp(math.floor(tonumber(cfg.aimFov) or 150), 50, 500)
if cfg.aimPart ~= "Head" and cfg.aimPart ~= "HumanoidRootPart" then cfg.aimPart = "Head" end
if cfg.aimMode ~= "Nearest" and cfg.aimMode ~= "Crosshair" then cfg.aimMode = "Nearest" end
cfg.aimRange = math.clamp(math.floor(tonumber(cfg.aimRange) or 150), 20, 500)

local function installAimHook()
	if aimHooked then return true end
	if type(hookmetamethod) ~= "function" then return false end
	local wrap = type(newcclosure) == "function" and newcclosure or function(f) return f end
	local ok = pcall(function()
		local orig
		orig = hookmetamethod(game, "__index", wrap(function(self, key)
			if cfg.silentAim and aimTarget and self == aimMouse
				and (key == "Hit" or key == "Target" or key == "X" or key == "Y" or key == "UnitRay")
				and not (checkcaller and checkcaller()) then
				if key == "Hit" then return CFrame.new(aimTarget.Position) end
				if key == "Target" then return aimTarget end
				if cfg.aimCamera then
					if key == "UnitRay" then
						local cam = workspace.CurrentCamera
						local o = cam.CFrame.Position
						local d = aimTarget.Position - o
						if d.Magnitude > 0 then return Ray.new(o, d.Unit) end
					else
						local sp = aimScreenPos()
						if sp then return (key == "X") and sp.X or sp.Y end
					end
				end
			end
			return orig(self, key)
		end))
	end)
	if ok then aimHooked = true end
	-- Mobile / controller: touch and gamepad shots rarely use Mouse.Hit. They usually aim from the screen centre, the
	-- camera ray or the input position, so these reads are redirected too. Only reads made by the game's scripts.
	if ok and not aimCamHooked and type(getnamecallmethod) == "function" then
		aimCamHooked = pcall(function()
			local orig
			orig = hookmetamethod(game, "__namecall", wrap(function(self, ...)
				if cfg.silentAim and cfg.aimCamera and aimTarget and not (checkcaller and checkcaller()) then
					local m = getnamecallmethod()
					if m == "ViewportPointToRay" or m == "ScreenPointToRay" then
						local cam = workspace.CurrentCamera
						if self == cam then
							local o = cam.CFrame.Position
							local d = aimTarget.Position - o
							if d.Magnitude > 0 then return Ray.new(o, d.Unit) end
						end
					elseif m == "GetMouseLocation" and self == UserInputService then
						local sp = aimScreenPos()
						if sp then return sp end
					end
				end
				return orig(self, ...)
			end))
		end)
	end
	return ok
end

local function pickAimTarget()
	local cam = workspace.CurrentCamera
	local hum, myChar = aliveHumanoid()
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not cam or not hum then aimTarget = nil return end
	local nearest = cfg.aimMode == "Nearest"
	local vp = cam.ViewportSize
	local center = Vector2.new(vp.X / 2, vp.Y / 2)
	local best, bestD = nil, nearest and cfg.aimRange or cfg.aimFov
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local oc = other.Character
			local oh = oc and oc:FindFirstChildOfClass("Humanoid")
			local part = oc and (oc:FindFirstChild(cfg.aimPart) or oc:FindFirstChild("HumanoidRootPart"))
			if oh and oh.Health > 0 and part and part:IsA("BasePart") then
				if nearest then
					-- studs from you; works with the target off screen or behind you, as in the video
					if myRoot then
						local d = (part.Position - myRoot.Position).Magnitude
						if d == d and d < bestD then best, bestD = part, d end
					end
				else
					local sp, onScreen = cam:WorldToViewportPoint(part.Position)
					if onScreen and sp.X == sp.X and sp.Y == sp.Y then
						local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
						if d < bestD then best, bestD = part, d end
					end
				end
			end
		end
	end
	aimTarget = best
end

task.spawn(function()
	while gui.Parent do
		task.wait(cfg.silentAim and 0.1 or 0.5)
		if cfg.silentAim then pcall(pickAimTarget) else aimTarget = nil end
	end
end)

local aimRender
aimRender = placeIn(toolsPanel, 10, function()
	return toggle(toolsPanel, "Silent Aim", "silentAim", function(on)
		if on and not installAimHook() then
			cfg.silentAim = false
			aimRender(true)
			setToolsStatus("Silent Aim needs hookmetamethod, which this executor does not provide.")
		end
	end)
end)
placeIn(toolsPanel, 11, function()
	return slider(toolsPanel, "Crosshair Radius", 50, 500,
		function() return cfg.aimFov end,
		function(v) cfg.aimFov = math.clamp(math.floor(v + 0.5), 50, 500) end,
		function(v) return ("%d px"):format(math.floor(v + 0.5)) end)
end)
do
	local r = row(toolsPanel, 34, 12)
	label(r, "Aim Part", 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, 0, 1, 0) })
	local b = new("TextButton", { Text = cfg.aimPart == "Head" and "Head" or "Body", TextSize = 12, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(90, 24), Position = UDim2.new(1, -98, 0.5, -12), BorderSizePixel = 0 }, r)
	corner(b, 6)
	b.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	skin(b, "TextColor3", "accent")
	b.Activated:Connect(function()
		cfg.aimPart = (cfg.aimPart == "Head") and "HumanoidRootPart" or "Head"
		b.Text = cfg.aimPart == "Head" and "Head" or "Body"
		saveCfg()
	end)
end
do
	local r = row(toolsPanel, 34, 13)
	label(r, "Target Mode", 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, 0, 1, 0) })
	local b = new("TextButton", { Text = cfg.aimMode, TextSize = 12, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(90, 24), Position = UDim2.new(1, -98, 0.5, -12), BorderSizePixel = 0 }, r)
	corner(b, 6)
	b.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	skin(b, "TextColor3", "accent")
	b.Activated:Connect(function()
		cfg.aimMode = (cfg.aimMode == "Nearest") and "Crosshair" or "Nearest"
		b.Text = cfg.aimMode
		saveCfg()
	end)
end
placeIn(toolsPanel, 15, function()
	return toggle(toolsPanel, "Mobile / Controller Aim", "aimCamera")
end)
placeIn(toolsPanel, 14, function()
	return slider(toolsPanel, "Nearest Range", 20, 500,
		function() return cfg.aimRange end,
		function(v) cfg.aimRange = math.clamp(math.floor(v + 0.5), 20, 500) end,
		function(v) return ("%d studs"):format(math.floor(v + 0.5)) end)
end)

---------------------------------------------------------------- macros + binds tab (controller / keyboard)
local ContextActionService = game:GetService("ContextActionService")
local VirtualInputManager
pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)
local K = Enum.KeyCode

-- Hotbar-key macros, copied from the script you pasted. They press hotbar slot keys and tap the screen centre, so they
-- depend on YOUR hotbar layout. Step formats: { key = KeyCode, tap = true/false }, { tap = true }, { wait = seconds }.
local MACROS = {
	{ key = "snow", text = "Snow", default = "ButtonY", cooldown = 0.15, steps = {
		{ key = K.Three, tap = true }, { wait = 0.05 }, { key = K.Four, tap = true }, { wait = 0.05 }, { key = K.Two, tap = true } } },
	{ key = "combo", text = "Combo", default = "ButtonL3", cooldown = 0.2, steps = {
		{ key = K.Five, tap = true }, { wait = 0.05 }, { key = K.Six, tap = true }, { wait = 0.05 },
		{ key = K.Seven, tap = true }, { wait = 0.05 }, { key = K.Eight, tap = true }, { wait = 0.05 }, { key = K.Two, tap = true } } },
	{ key = "rpg", text = "RPG", default = "ButtonL1", cooldown = 0.25, steps = {
		{ key = K.One, tap = true }, { wait = 0.05 }, { key = K.Two, tap = true } } },
	{ key = "grenade", text = "Grenade", default = "DPadLeft", cooldown = 0.25, steps = {
		{ key = K.Nine, tap = true }, { wait = 0.05 }, { tap = true }, { key = K.Two, tap = true } } },
	{ key = "taser", text = "Taser", default = "DPadRight", cooldown = 0.25, steps = {
		{ key = K.Zero, tap = true }, { wait = 0.05 }, { tap = true }, { key = K.Two, tap = true } } },
	{ key = "rpgmacro", text = "RPG Macro", default = "DPadDown", cooldown = 0.3, steps = {
		{ key = K.Zero, tap = true }, { wait = 0.1 }, { key = K.R }, { wait = 0.1 }, { key = K.Two, tap = true } } },
}

local BIND_ACTIONS = {
	{ key = "combo1", text = "Combo 1" },
	{ key = "combo2", text = "Combo 2" },
	{ key = "menu",   text = "Toggle Menu" },
}
for _, m in ipairs(MACROS) do table.insert(BIND_ACTIONS, { key = m.key, text = m.text }) end

if type(cfg.binds) ~= "table" then cfg.binds = {} end
for _, m in ipairs(MACROS) do
	if cfg.binds[m.key] == nil then cfg.binds[m.key] = m.default end -- nil = never set; "" = you cleared it
end
for _, a in ipairs(BIND_ACTIONS) do
	if type(cfg.binds[a.key]) ~= "string" then cfg.binds[a.key] = "" end
end

local bindsPanel = addTab("Binds")
local bindButtons = {}
local capturing, captureToken = nil, 0
local padStatus

local function tapCenter()
	local cam = workspace.CurrentCamera
	if not cam or not VirtualInputManager then return end
	local size = cam.ViewportSize
	VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, true, game, 0)
	VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, false, game, 0)
end

local macroBusy = {}
local function runMacro(m)
	if macroBusy[m.key] then return end
	if not VirtualInputManager then
		if padStatus then padStatus.Text = "Macros need VirtualInputManager, which this executor does not provide." end
		return
	end
	macroBusy[m.key] = true
	task.spawn(function()
		pcall(function()
			for _, st in ipairs(m.steps) do
				if st.wait then
					task.wait(st.wait)
				else
					if st.key then
						VirtualInputManager:SendKeyEvent(true, st.key, false, game)
						VirtualInputManager:SendKeyEvent(false, st.key, false, game)
					end
					if st.tap then tapCenter() end
				end
			end
		end)
		task.delay(m.cooldown, function() macroBusy[m.key] = nil end)
	end)
end

-- Controller buttons that are bound here are swallowed so the game does not also act on them (for example A = jump).
-- Our own InputBegan listener still sees them.
local sinkNames = {}
local function isPadKey(name) return name:find("^Button") ~= nil or name:find("^DPad") ~= nil or name:find("^Thumbstick") ~= nil end
local function rebuildSinks()
	for _, n in ipairs(sinkNames) do pcall(function() ContextActionService:UnbindAction(n) end) end
	sinkNames = {}
	if not cfg.blockBound then return end
	for _, a in ipairs(BIND_ACTIONS) do
		local name = cfg.binds[a.key]
		if name ~= "" and isPadKey(name) then
			local ok, kc = pcall(function() return Enum.KeyCode[name] end)
			if ok and kc then
				local actionName = "CMM_sink_" .. a.key
				pcall(function()
					ContextActionService:BindActionAtPriority(actionName, function() return Enum.ContextActionResult.Sink end, false, 3000, kc)
				end)
				table.insert(sinkNames, actionName)
			end
		end
	end
end

local function bindText(key) return cfg.binds[key] ~= "" and cfg.binds[key] or "Unbound" end
local function refreshBinds()
	for _, a in ipairs(BIND_ACTIONS) do
		bindButtons[a.key].Text = (capturing == a.key) and "Press a button..." or bindText(a.key)
	end
end
local function cancelCapture() capturing = nil captureToken = captureToken + 1 refreshBinds() end

local function assignBind(key, keyCode)
	for _, a in ipairs(BIND_ACTIONS) do
		if cfg.binds[a.key] == keyCode.Name then cfg.binds[a.key] = "" end -- one button, one action
	end
	cfg.binds[key] = keyCode.Name
	capturing = nil
	captureToken = captureToken + 1
	refreshBinds()
	rebuildSinks()
	saveCfg()
end

toggle(bindsPanel, "Block bound buttons in game", "blockBound", rebuildSinks)

for idx, a in ipairs(BIND_ACTIONS) do
	local r = row(bindsPanel, 36, idx)
	label(r, a.text, 12, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.34, 0, 1, 0) })
	local b = new("TextButton", { Text = "", TextSize = 11, Font = Enum.Font.GothamBold, Position = UDim2.new(1, -140, 0.5, -12), Size = UDim2.fromOffset(104, 24), BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd }, r)
	corner(b, 6)
	b.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	skin(b, "TextColor3", "accent")
	bindButtons[a.key] = b
	local x = new("TextButton", { Text = "X", TextSize = 11, Font = Enum.Font.GothamBold, Position = UDim2.new(1, -30, 0.5, -12), Size = UDim2.fromOffset(24, 24), BorderSizePixel = 0 }, r)
	corner(x, 6)
	x.BackgroundColor3 = Color3.fromRGB(70, 70, 78)
	skin(x, "TextColor3", "text")
	b.Activated:Connect(function()
		capturing = a.key
		captureToken = captureToken + 1
		local token = captureToken
		refreshBinds()
		task.delay(8, function() if captureToken == token and capturing == a.key then cancelCapture() end end)
	end)
	x.Activated:Connect(function()
		cfg.binds[a.key] = ""
		if capturing == a.key then capturing = nil captureToken = captureToken + 1 end
		refreshBinds()
		rebuildSinks()
		saveCfg()
	end)
end

padStatus = label(bindsPanel, "", 11, "sub", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 20 })
label(bindsPanel, "Tap a row, then press a controller button or keyboard key. Esc cancels. X clears a bind. Macros press hotbar slot keys and tap the screen centre, so they follow YOUR hotbar layout. Phone controllers: pair over Bluetooth first.", 11, "sub", { Size = UDim2.new(1, 0, 0, 84), LayoutOrder = 21 })

local function refreshPadStatus()
	local ok, pads = pcall(function() return UserInputService:GetConnectedGamepads() end)
	if ok and type(pads) == "table" and #pads > 0 then
		padStatus.Text = ("Controller connected (%d)."):format(#pads)
	else
		padStatus.Text = "No controller detected. Pair it with your phone first."
	end
end
local padConn1 = UserInputService.GamepadConnected:Connect(refreshPadStatus)
local padConn2 = UserInputService.GamepadDisconnected:Connect(refreshPadStatus)
refreshPadStatus()
refreshBinds()
rebuildSinks()
gui.Destroying:Connect(function()
	padConn1:Disconnect()
	padConn2:Disconnect()
	for _, n in ipairs(sinkNames) do pcall(function() ContextActionService:UnbindAction(n) end) end
end)

---------------------------------------------------------------- fov apply
local fovConn = RunService.RenderStepped:Connect(function()
	if not cfg.fovCustom then return end
	local cam = workspace.CurrentCamera
	if cam and cam.FieldOfView ~= cfg.fov then cam.FieldOfView = cfg.fov end
end)
gui.Destroying:Connect(function() fovConn:Disconnect() end)

---------------------------------------------------------------- credits tab
local credits = addTab("Credits")
label(credits, CONFIG.Title .. "\nTool-combo macro menu.\n\nCredits: gsym_22/appealingdoll", 13, "text", { Size = UDim2.new(1, 0, 0, 70) })

---------------------------------------------------------------- watermark, open/minimise
watermark = label(gui, CONFIG.Title, 11, "sub", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -4), Size = UDim2.fromOffset(170, 14), TextXAlignment = Enum.TextXAlignment.Right, Visible = cfg.watermark })

openBtn = new("TextButton", { Text = "OPEN " .. CONFIG.Title:upper(), TextSize = 12, Font = Enum.Font.GothamBold, AnchorPoint = Vector2.new(0.5, 0), Position = posFrom(cfg.openPos, UDim2.new(0.5, 0, 0, 56)), Size = UDim2.fromOffset(210, 30), BorderSizePixel = 0, Visible = false }, gui)
corner(openBtn, 15)
skin(openBtn, "BackgroundColor3", "bg")
skin(openBtn, "TextColor3", "text")

local function setOpen(open)
	if open then
		openBtn.Visible = false
		window.Visible = true
		if cfg.animations then
			uiScale.Scale = cfg.scale * 0.9
			TweenService:Create(uiScale, TweenInfo.new(0.15), { Scale = cfg.scale }):Play()
		else
			uiScale.Scale = cfg.scale
		end
	else
		picker.Visible = false
		window.Visible = false
		openBtn.Visible = true
	end
end
minBtn.Activated:Connect(function() setOpen(false) end)
-- drag the OPEN button anywhere; a tap (no movement) still opens the menu
local pressPos
openBtn.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then pressPos = openBtn.Position end
end)
makeDraggable(openBtn, openBtn, nil, function() cfg.openPos = posTo(openBtn.Position) saveCfg() end)
openBtn.Activated:Connect(function()
	if pressPos then
		local dx = math.abs(openBtn.Position.X.Offset - pressPos.X.Offset)
		local dy = math.abs(openBtn.Position.Y.Offset - pressPos.Y.Offset)
		if dx > 6 or dy > 6 then return end
	end
	setOpen(true)
end)

---------------------------------------------------------------- bind input
local function fireCombo(i)
	local t = triggers[i]
	runCombo(i, function(active) if t then t.BackgroundTransparency = active and 0.1 or 0.35 end end)
end
local bindConn = UserInputService.InputBegan:Connect(function(input)
	if UserInputService:GetFocusedTextBox() then return end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Unknown then return end
	local isPad = input.UserInputType.Name:find("^Gamepad") ~= nil
	local isKey = input.UserInputType == Enum.UserInputType.Keyboard
	if not (isPad or isKey) then return end
	if capturing then
		if kc == Enum.KeyCode.Escape then cancelCapture() else assignBind(capturing, kc) end
		return
	end
	local n = kc.Name
	if cfg.binds.combo1 == n then fireCombo(1)
	elseif cfg.binds.combo2 == n then fireCombo(2)
	elseif cfg.binds.menu == n then setOpen(not window.Visible)
	else
		for _, m in ipairs(MACROS) do
			if cfg.binds[m.key] == n then runMacro(m) break end
		end
	end
end)
gui.Destroying:Connect(function() bindConn:Disconnect() end)

---------------------------------------------------------------- start
refreshSlots()
showTab("Combo")
-- the video opens with the menu minimised and only the open button visible
setOpen(false)

https://raw.githubusercontent.com/baddiess155/Moblie-ginger-Macroo-/refs/heads/main/README.md
