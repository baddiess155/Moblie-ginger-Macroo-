--[[ ComboDeck: tool-combo macro menu for Roblox (mobile-friendly).
     Combo / Settings / Tools / Credits tabs, five tool slots per combo, three floating trigger buttons,
     active-users panel, minimise + reopen button. Own-character tool sequencing only. ]]

local CONFIG = {
	EquipDelay = 0.01,   -- seconds between EquipTool and Activate
	StepDelay  = 0.01,   -- seconds between slots
	SlotCount  = 5,
	ComboCount = 3,
	SaveFile   = "ComboDeck_settings.json",
	Title      = "Chris moblie macro",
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
	transparency = 0.61,
	scale       = 1,
	animations  = true,
	watermark   = true,
	floating    = true,
	reposition  = false,
	theme       = "Midnight",
	windowPos   = nil,     -- {xs, xo, ys, yo}
	openPos     = nil,
	triggerPos  = {},
	keepInventory = false,
	fov         = 70,
	fovCustom   = false,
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
	local old = guiParent():FindFirstChild("ComboDeckGui")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "ComboDeckGui"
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
	for _, c in pairs({ char = player.Character, pack = player:FindFirstChildOfClass("Backpack") }) do
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("Tool") and ch.Name:lower() == want then return ch end
		end
	end
	return nil
end

local function listTools()
	local seen, out = {}, {}
	local function scan(c)
		if not c then return end
		for _, ch in ipairs(c:GetChildren()) do
			if ch:IsA("Tool") and not seen[ch.Name] then
				seen[ch.Name] = true
				table.insert(out, ch.Name)
			end
		end
	end
	scan(player:FindFirstChildOfClass("Backpack"))
	scan(player.Character)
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

local header = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1 }, window)
local avatar = new("ImageLabel", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1 }, header)
corner(avatar, 14)
task.spawn(function()
	pcall(function()
		avatar.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
end)
label(header, "@" .. player.Name, 15, "text", { Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -110, 1, 0), Font = Enum.Font.GothamBold })
local minBtn = new("TextButton", { Text = "â", TextSize = 20, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(32, 26), Position = UDim2.new(1, -42, 0, 7), BorderSizePixel = 0 }, header)
corner(minBtn, 8)
skin(minBtn, "BackgroundColor3", "panel")
skin(minBtn, "TextColor3", "text")
makeDraggable(header, window, nil, function() cfg.windowPos = posTo(window.Position) saveCfg() end)

local sidebar = new("Frame", { Position = UDim2.fromOffset(8, 46), Size = UDim2.fromOffset(92, 176), BackgroundTransparency = 1 }, window)
new("UIListLayout", { Padding = UDim.new(0, 4) }, sidebar)

local content = new("Frame", { Position = UDim2.fromOffset(108, 46), Size = UDim2.fromOffset(218, 176), BackgroundTransparency = 1, ClipsDescendants = true }, window)
local usersPanel = new("Frame", { Position = UDim2.fromOffset(334, 46), Size = UDim2.fromOffset(98, 176), BorderSizePixel = 0 }, window)
corner(usersPanel, 10)
skin(usersPanel, "BackgroundColor3", "panel")
label(usersPanel, "ACTIVE USERS", 10, "sub", { Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 14), Font = Enum.Font.GothamBold })
label(usersPanel, player.Name, 11, "text", { Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 18) })

local panels, tabButtons = {}, {}
local currentTab = "Combo"
local function showTab(name)
	currentTab = name
	for n, p in pairs(panels) do p.Visible = (n == name) end
	for n, b in pairs(tabButtons) do
		b.TextColor3 = (n == name) and THEMES[cfg.theme].accent or THEMES[cfg.theme].sub
	end
end
local function addTab(name)
	local b = new("TextButton", { Text = name, TextSize = 14, Font = Enum.Font.GothamMedium, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }, sidebar)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6) }, b)
	local sf = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
	new("UIPadding", { PaddingRight = UDim.new(0, 6) }, sf)
	tabButtons[name], panels[name] = b, sf
	b.Activated:Connect(function() showTab(name) end)
	return sf
end

---------------------------------------------------------------- controls
local function row(parent, h, order)
	local r = new("Frame", { Size = UDim2.new(1, 0, 0, h or 36), BorderSizePixel = 0, LayoutOrder = order or 0 }, parent)
	corner(r, 8)
	skin(r, "BackgroundColor3", "panel")
	return r
end

local function toggle(parent, order, text, key, onChange)
	local r = row(parent, 34, order)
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

local function slider(parent, order, text, min, max, get, set, fmt)
	local r = row(parent, 44, order)
	label(r, text, 13, "text", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(0.6, 0, 0, 20) })
	local val = label(r, "", 12, "sub", { Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.new(0.5, -10, 0, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local track = new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -20, 0, 6), BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(70, 70, 78) }, r)
	corner(track, 3)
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
	local b = new("TextButton", { Text = "Combo " .. i, TextSize = 12, Font = Enum.Font.GothamMedium, Size = UDim2.fromOffset(66, 28), BorderSizePixel = 0 }, comboTabs)
	corner(b, 7)
	skin(b, "TextColor3", "text")
	comboTabButtons[i] = b
	b.Activated:Connect(function() currentCombo = i refreshSlots() end)
end

for s = 1, CONFIG.SlotCount do
	local r = row(comboPanel, 40, 1 + s)
	label(r, "Slot " .. s, 12, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(44, 40) })
	local b = new("TextButton", { Text = "", TextSize = 12, Font = Enum.Font.Gotham, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -66, 0, 28), BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd, BackgroundColor3 = Color3.fromRGB(18, 18, 22) }, r)
	corner(b, 6)
	skin(b, "TextColor3", "text")
	slotButtons[s] = b
	b.Activated:Connect(function()
		local c = currentCombo
		openPicker(("Combo %d - Slot %d"):format(c, s), function(v) cfg.combos[c][s] = v end, refreshSlots)
	end)
end
label(comboPanel, "Tip: pick tools from the list. They are equipped from your backpack.", 11, "sub", { Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 50 })

---------------------------------------------------------------- triggers
local triggers = {}
local function defaultTriggerPos(i)
	return UDim2.new(0.5, (i - (CONFIG.ComboCount + 1) / 2) * 120, 1, -24)
end
local function layoutTriggers()
	for _, t in ipairs(triggers) do
		t.Size = UDim2.fromOffset(cfg.triggerW, cfg.triggerH)
		t.Visible = cfg.floating
	end
end

for i = 1, CONFIG.ComboCount do
	local t = new("TextButton", {
		Text = "COMBO " .. i, TextSize = 13, Font = Enum.Font.GothamBold, AnchorPoint = Vector2.new(0.5, 1),
		Position = posFrom(cfg.triggerPos[i], defaultTriggerPos(i)),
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
local renderers = {}
local function keep(r) table.insert(renderers, r) end
local watermark, openBtn

header2("INTERFACE & TRIGGER CONTROLS", 1)
keep(toggle(settings, 2, "Reposition Triggers", "reposition"))
keep(slider(settings, 3, "Trigger Size", 0, 1,
	function() return (cfg.triggerW - 60) / 120 end,
	function(a) cfg.triggerW = math.floor(60 + 120 * a + 0.5) cfg.triggerH = math.floor(30 + 50 * a + 0.5) layoutTriggers() end,
	function() return ("%dx%d"):format(cfg.triggerW, cfg.triggerH) end))
header2("APPEARANCE", 4)
keep(slider(settings, 5, "UI Transparency", 0, 0.9,
	function() return cfg.transparency end,
	function(v) cfg.transparency = v applyTransparency() end,
	function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end))
keep(slider(settings, 6, "UI Scale", 0.6, 1.4,
	function() return cfg.scale end,
	function(v) cfg.scale = v uiScale.Scale = v end,
	function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end))

local themeRow = row(settings, 34, 7)
label(themeRow, "Theme", 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.5, 0, 1, 0) })
local themeBtn = new("TextButton", { Text = cfg.theme, TextSize = 12, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(90, 24), Position = UDim2.new(1, -98, 0.5, -12), BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(18, 18, 22) }, themeRow)
corner(themeBtn, 6)
skin(themeBtn, "TextColor3", "accent")
local function refreshTheme()
	themeBtn.Text = cfg.theme
	applyTheme()
	showTab(currentTab)
	refreshSlots()
	for _, render in ipairs(renderers) do render() end
end
themeBtn.Activated:Connect(function()
	local idx = table.find(THEME_ORDER, cfg.theme) or 1
	cfg.theme = THEME_ORDER[idx % #THEME_ORDER + 1]
	refreshTheme()
	saveCfg()
end)

keep(toggle(settings, 8, "UI Animations", "animations"))
keep(toggle(settings, 9, "Watermark", "watermark", function(on) if watermark then watermark.Visible = on end end))
keep(toggle(settings, 10, "Floating Triggers", "floating", layoutTriggers))

header2("CAMERA", 11)
do
	local cam = workspace.CurrentCamera
	if not cfg.fovCustom and cam then cfg.fov = math.floor(cam.FieldOfView + 0.5) end
	cfg.fov = math.clamp(tonumber(cfg.fov) or 70, 70, 120)
end
keep(slider(settings, 12, "Field of View", 70, 120,
	function() return cfg.fov end,
	function(v) cfg.fov = math.floor(v + 0.5) cfg.fovCustom = true end,
	function(v) return ("%dÂ°"):format(math.floor(v + 0.5)) end))

header2("LAYOUT", 13)
local function button(order, text, onClick)
	local r = row(settings, 34, order)
	label(r, text, 13, "text", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 1, 0) })
	local b = new("TextButton", { Text = "RESET", TextSize = 11, Font = Enum.Font.GothamBold, Size = UDim2.fromOffset(64, 24), Position = UDim2.new(1, -72, 0.5, -12), BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(70, 70, 78) }, r)
	corner(b, 6)
	skin(b, "TextColor3", "text")
	b.Activated:Connect(onClick)
end
button(14, "Reset UI Position", function()
	cfg.windowPos, cfg.openPos, cfg.triggerPos = nil, nil, {}
	openBtn.Position = UDim2.new(0.5, 0, 0, 56)
	window.Position = UDim2.fromScale(0.5, 0.45)
	for i, t in ipairs(triggers) do t.Position = defaultTriggerPos(i) end
	saveCfg()
end)
button(15, "Reset UI Settings", function()
	cfg.triggerW, cfg.triggerH, cfg.transparency, cfg.scale = DEFAULTS.triggerW, DEFAULTS.triggerH, DEFAULTS.transparency, DEFAULTS.scale
	cfg.animations, cfg.watermark, cfg.floating, cfg.reposition, cfg.theme = true, true, true, false, "Midnight"
	cfg.fovCustom = false
	uiScale.Scale = cfg.scale
	applyTransparency()
	layoutTriggers()
	if watermark then watermark.Visible = true end
	refreshTheme()
	saveCfg()
end)

---------------------------------------------------------------- tools tab
local toolsPanel = addTab("Tools")
-- Keeps the Roblox backpack UI enabled. It cannot bring back tools the server has removed.
keep(toggle(toolsPanel, 1, "Anti Inventory Disappear", "keepInventory"))
task.spawn(function()
	while gui.Parent do
		if cfg.keepInventory then
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true) end)
		end
		task.wait(0.25)
	end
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
watermark = label(gui, CONFIG.Title, 11, "sub", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -4), Size = UDim2.fromOffset(120, 14), TextXAlignment = Enum.TextXAlignment.Right, Visible = cfg.watermark })

openBtn = new("TextButton", { Text = "OPEN " .. CONFIG.Title:upper(), TextSize = 12, Font = Enum.Font.GothamBold, AnchorPoint = Vector2.new(0.5, 0), Position = posFrom(cfg.openPos, UDim2.new(0.5, 0, 0, 56)), Size = UDim2.fromOffset(150, 30), BorderSizePixel = 0, Visible = false }, gui)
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

---------------------------------------------------------------- start
refreshSlots()
showTab("Combo")
setOpen(false)
