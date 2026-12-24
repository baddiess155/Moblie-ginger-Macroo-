-- Chris Mobile Macro (combos + controller only)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local BRAND = "CHRIS MOBILE MACRO"
local SAVE_FILE = "ChrisMobileMacro.json"
local COMBO_COUNT, MAX_SLOTS = 4, 5
local FORCED_FOV = 120
local TOGGLE_KEY = Enum.KeyCode.RightShift

local C = {
	bg = Color3.fromRGB(13, 14, 21), side = Color3.fromRGB(18, 20, 30), card = Color3.fromRGB(25, 27, 40),
	divider = Color3.fromRGB(34, 37, 54), text = Color3.fromRGB(236, 238, 248), dim = Color3.fromRGB(148, 154, 178),
	accent = Color3.fromRGB(124, 131, 255), accent2 = Color3.fromRGB(96, 210, 255), off = Color3.fromRGB(58, 62, 86),
}

-- Single-instance guard and cleanup
local env = (getgenv and getgenv()) or _G
if type(env.ChrisMobileMacroCleanup) == "function" then
	pcall(env.ChrisMobileMacroCleanup)
end

local Janitor = { items = {} }
function Janitor.add(item)
	Janitor.items[#Janitor.items + 1] = item
	return item
end
function Janitor.clean()
	for i = #Janitor.items, 1, -1 do
		local item = Janitor.items[i]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			pcall(function() item:Disconnect() end)
		elseif kind == "Instance" then
			pcall(function() item:Destroy() end)
		elseif kind == "function" then
			pcall(item)
		end
	end
	table.clear(Janitor.items)
end

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do inst[k] = v end
	if parent then inst.Parent = parent end
	return inst
end

local function corner(inst, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, inst)
end

local function label(parent, text, props)
	props = props or {}
	return new("TextLabel", {
		BackgroundTransparency = 1, Text = text, Font = props.font or Enum.Font.GothamMedium,
		TextSize = props.size or 14, TextXAlignment = props.align or Enum.TextXAlignment.Left,
		TextWrapped = props.wrap or false, Size = props.sizeUdim or UDim2.new(1, 0, 0, 0),
		Position = props.position or UDim2.new(), AutomaticSize = props.auto,
		TextColor3 = props.color or C.text,
	}, parent)
end

-- Controller buttons
local BUTTONS = {
	{ label = "None", code = "None" },
	{ label = "D-Pad Left", code = "DPadLeft" },
	{ label = "D-Pad Up", code = "DPadUp" },
	{ label = "D-Pad Right", code = "DPadRight" },
	{ label = "D-Pad Down", code = "DPadDown" },
	{ label = "Button A", code = "ButtonA" },
	{ label = "Button B", code = "ButtonB" },
	{ label = "Button X", code = "ButtonX" },
	{ label = "Button Y", code = "ButtonY" },
	{ label = "L1", code = "ButtonL1" },
	{ label = "R1", code = "ButtonR1" },
	{ label = "L2", code = "ButtonL2" },
	{ label = "R2", code = "ButtonR2" },
	{ label = "L3", code = "ButtonL3" },
	{ label = "R3", code = "ButtonR3" },
}
local BUTTON_LABELS = {}
for _, b in ipairs(BUTTONS) do BUTTON_LABELS[#BUTTON_LABELS + 1] = b.label end

local function buttonLabel(code)
	for _, b in ipairs(BUTTONS) do
		if b.code == code then return b.label end
	end
	return nil
end
local function buttonCode(lbl)
	for _, b in ipairs(BUTTONS) do
		if b.label == lbl then return b.code end
	end
	return "None"
end

-- Store: combo settings only. Saved when writefile exists.
local DEFAULTS = {
	comboHotbarKey = "5", actionDelayMs = 10, reequipPrevious = false,
	combo1Enabled = true, combo2Enabled = true, combo3Enabled = true, combo4Enabled = true,
	winPosX = -1, winPosY = -1, btnPosX = -1, btnPosY = -1,
}

local Store = { values = {}, subs = {}, combos = {}, pending = false }
for k, v in pairs(DEFAULTS) do Store.values[k] = v end

do
	local buttons = { "DPadLeft", "DPadUp", "DPadRight", "None" }
	for i = 1, COMBO_COUNT do
		local count = (i == 1) and 5 or 3
		local slots, waits = {}, {}
		for j = 1, count do slots[j] = ""; waits[j] = 0 end
		Store.combos[i] = { button = buttons[i], endClick = true, slots = slots, waits = waits }
	end
end

function Store.get(key) return Store.values[key] end

function Store.sub(key, fn)
	local list = Store.subs[key]
	if not list then list = {}; Store.subs[key] = list end
	list[#list + 1] = fn
	return function()
		local i = table.find(list, fn)
		if i then table.remove(list, i) end
	end
end

function Store.set(key, value)
	if Store.values[key] == value then return end
	Store.values[key] = value
	local list = Store.subs[key]
	if list then
		for _, fn in ipairs(table.clone(list)) do pcall(fn, value) end
	end
	Store.queueSave()
end

function Store.queueSave()
	if Store.pending then return end
	Store.pending = true
	task.delay(1, function()
		Store.pending = false
		Store.save()
	end)
end

function Store.save()
	if not writefile then return false end
	return (pcall(function()
		writefile(SAVE_FILE, HttpService:JSONEncode({ values = Store.values, combos = Store.combos }))
	end))
end

function Store.readFile()
	if not (isfile and readfile) then return nil end
	local ok, data = pcall(function()
		if isfile(SAVE_FILE) then return HttpService:JSONDecode(readfile(SAVE_FILE)) end
	end)
	if ok and type(data) == "table" then return data end
	return nil
end

function Store.applyData(data, fire)
	if type(data.values) == "table" then
		for key, default in pairs(DEFAULTS) do
			local v = data.values[key]
			if type(v) == type(default) then
				local fine = true
				if type(v) == "number" then fine = (v == v and math.abs(v) < 1e9) end
				if fine then
					if fire then Store.set(key, v) else Store.values[key] = v end
				end
			end
		end
	end
	if type(data.combos) == "table" then
		for i = 1, COMBO_COUNT do
			local c, combo = data.combos[i], Store.combos[i]
			if type(c) == "table" then
				if type(c.button) == "string" and buttonLabel(c.button) then combo.button = c.button end
				if type(c.endClick) == "boolean" then combo.endClick = c.endClick end
				if type(c.slots) == "table" then
					local slots, waits = {}, {}
					for j = 1, math.min(#c.slots, MAX_SLOTS) do
						slots[j] = type(c.slots[j]) == "string" and c.slots[j] or ""
						local w = type(c.waits) == "table" and c.waits[j] or nil
						waits[j] = (type(w) == "number" and w == w and w >= 0 and w <= 2) and w or 0
					end
					if #slots >= 1 then combo.slots, combo.waits = slots, waits end
				end
			end
		end
	end
end

do
	local data = Store.readFile()
	if data then Store.applyData(data, false) end
end

-- Helpers
local Util = {}
function Util.finite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end
function Util.parts(player)
	local char = player.Character
	if not char then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return nil end
	return char, hum, root
end
function Util.delaySeconds()
	return math.max(Store.get("actionDelayMs"), 0) / 1000
end

-- Combo engine
local Macro = { busy = false }
local HOTBAR_KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
}

function Macro.findTool(name)
	local function search(container)
		if not container then return nil end
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Tool") and child.Name == name then return child end
		end
		return nil
	end
	return search(LocalPlayer:FindFirstChildOfClass("Backpack")) or search(LocalPlayer.Character)
end

function Macro.toolNames()
	local names, seen = {}, {}
	local function collect(container)
		if not container then return end
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Tool") and not seen[child.Name] then
				seen[child.Name] = true
				names[#names + 1] = child.Name
			end
		end
	end
	collect(LocalPlayer:FindFirstChildOfClass("Backpack"))
	collect(LocalPlayer.Character)
	table.sort(names)
	return names
end

function Macro.tap(key)
	VirtualInputManager:SendKeyEvent(true, key, false, game)
	task.wait(0.03)
	VirtualInputManager:SendKeyEvent(false, key, false, game)
end

function Macro.click()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local size = camera.ViewportSize
	VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, true, game, 1)
	task.wait(0.03)
	VirtualInputManager:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, false, game, 1)
end

function Macro.runOne(index)
	local combo = Store.combos[index]
	local _, startHum = Util.parts(LocalPlayer)
	local previousTool = startHum and startHum.Parent and startHum.Parent:FindFirstChildOfClass("Tool")
	for slotIndex, toolName in ipairs(combo.slots) do
		local _, hum = Util.parts(LocalPlayer)
		if not hum or hum.Health <= 0 then return end
		if toolName ~= "" then
			local tool = Macro.findTool(toolName)
			if tool then
				hum:EquipTool(tool)
				local slotWait = combo.waits[slotIndex]
				task.wait((slotWait and slotWait > 0) and slotWait or Util.delaySeconds())
				tool:Activate()
				task.wait(Util.delaySeconds())
			end
		end
	end
	if combo.endClick then
		local n = tonumber(Store.get("comboHotbarKey")) or 5
		Macro.tap(HOTBAR_KEYS[math.clamp(math.floor(n), 1, 9)])
		task.wait(Util.delaySeconds())
		Macro.click()
	end
	if Store.get("reequipPrevious") and previousTool and previousTool.Parent then
		local _, hum = Util.parts(LocalPlayer)
		if hum and hum.Health > 0 and previousTool.Parent ~= hum.Parent then
			hum:EquipTool(previousTool)
		end
	end
end

function Macro.run(index)
	if not Store.get("combo" .. index .. "Enabled") then return end
	if Macro.busy then return end
	Macro.busy = true
	task.spawn(function()
		pcall(Macro.runOne, index)
		Macro.busy = false
	end)
end

-- Forced FOV (applies automatically while the script is loaded)
local originalFov
do
	local camera = workspace.CurrentCamera
	if camera then originalFov = camera.FieldOfView end
end
RunService:BindToRenderStep("ChrisFov", Enum.RenderPriority.Camera.Value + 2, function()
	local camera = workspace.CurrentCamera
	if camera then camera.FieldOfView = FORCED_FOV end
end)
Janitor.add(function()
	pcall(function() RunService:UnbindFromRenderStep("ChrisFov") end)
	local camera = workspace.CurrentCamera
	if camera and originalFov then camera.FieldOfView = originalFov end
end)

-- UI
local UI = {}

function UI.makeDraggable(handle, target, onDone, onTap)
	local dragging, activeInput, dragStart, startPos, moved = false, nil, nil, nil, 0
	Janitor.add(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, activeInput, dragStart, startPos, moved = true, input, input.Position, target.Position, 0
		end
	end))
	Janitor.add(UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
		if isMove or input == activeInput then
			local d = input.Position - dragStart
			moved = math.max(moved, d.Magnitude)
			if moved >= 8 then
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end))
	Janitor.add(UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input == activeInput) then
			dragging = false
			if moved < 8 then
				if onTap then onTap() end
			else
				local camera = workspace.CurrentCamera
				local x, y = target.AbsolutePosition.X, target.AbsolutePosition.Y
				if camera then
					x = math.clamp(x, 0, math.max(0, camera.ViewportSize.X - target.AbsoluteSize.X))
					y = math.clamp(y, 0, math.max(0, camera.ViewportSize.Y - target.AbsoluteSize.Y))
				end
				target.Position = UDim2.fromOffset(x, y)
				if onDone then onDone(x, y) end
			end
		end
	end))
end

function UI.lockScroll(locked)
	if UI.page then UI.page.ScrollingEnabled = not locked end
end

function UI.rowBase(parent, title, desc, controlWidth)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, BackgroundColor3 = C.card,
	}, parent)
	new("UISizeConstraint", { MinSize = Vector2.new(0, 52) }, row)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14),
	}, row)
	local holder = new("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -((controlWidth or 0) + 12), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, row)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
	label(holder, title or "", { font = Enum.Font.GothamBold, size = 14, wrap = true, auto = Enum.AutomaticSize.Y })
	if desc and desc ~= "" then
		label(holder, desc, { size = 12, wrap = true, auto = Enum.AutomaticSize.Y, color = C.dim })
	end
	return row
end

function UI.access(spec)
	if spec.key then
		local key = spec.key
		return function() return Store.get(key) end,
			function(v) Store.set(key, v) end,
			function(fn) return Store.sub(key, fn) end
	end
	return spec.get, spec.set, function() return function() end end
end

function UI.addToggle(parent, spec)
	local row = UI.rowBase(parent, spec.title, spec.desc, 50)
	local get, set, sub = UI.access(spec)
	local track = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(46, 24),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
	}, row)
	corner(track, 12)
	local knob = new("Frame", {
		Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	}, track)
	corner(knob, 9)
	local function render(v)
		track.BackgroundColor3 = v and C.accent or C.off
		knob.Position = v and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)
	end
	render(get() == true)
	local off = sub(render)
	row.Destroying:Connect(off)
	track.Activated:Connect(function()
		set(not get())
		render(get() == true)
	end)
	return row
end

function UI.addSlider(parent, spec)
	local row = UI.rowBase(parent, spec.title, spec.desc, 200)
	local get, set, sub = UI.access(spec)
	local min, max, step = spec.min, spec.max, spec.step or 1
	local holder = new("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(190, 30),
	}, row)
	local valueLabel = label(holder, "", { size = 13, align = Enum.TextXAlignment.Right, sizeUdim = UDim2.new(0, 56, 1, 0), font = Enum.Font.GothamBold })
	local bar = new("Frame", { Position = UDim2.new(0, 64, 0.5, -3), Size = UDim2.new(1, -64, 0, 6), BorderSizePixel = 0, BackgroundColor3 = C.off }, holder)
	corner(bar, 3)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, BackgroundColor3 = C.accent }, bar)
	corner(fill, 3)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	}, bar)
	corner(knob, 8)
	local function render(v)
		v = math.clamp(tonumber(v) or min, min, max)
		local alpha = (v - min) / (max - min)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = tostring(v) .. (spec.suffix or "")
	end
	render(get())
	local off = sub(render)
	local function setFromX(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local v = min + a * (max - min)
		v = math.floor(v / step + 0.5) * step
		v = math.clamp(v, min, max)
		set(v)
		render(v)
	end
	local hit = new("TextButton", {
		BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 58, 0, 0), Size = UDim2.new(1, -58, 1, 0),
	}, holder)
	local dragging, active = false, nil
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, active = true, input
			UI.lockScroll(true)
			setFromX(input.Position.X)
		end
	end)
	local c1 = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == active) then
			setFromX(input.Position.X)
		end
	end)
	local c2 = UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input == active) then
			dragging = false
			UI.lockScroll(false)
		end
	end)
	row.Destroying:Connect(function() off(); c1:Disconnect(); c2:Disconnect(); UI.lockScroll(false) end)
	return row
end

function UI.addDropdown(parent, spec)
	local row = UI.rowBase(parent, spec.title, spec.desc, 160)
	local get, set, sub = UI.access(spec)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(152, 32),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.divider,
	}, row)
	corner(button, 8)
	local text = label(button, "", { size = 13, sizeUdim = UDim2.new(1, -30, 1, 0), position = UDim2.fromOffset(10, 0) })
	text.TextTruncate = Enum.TextTruncate.AtEnd
	label(button, "v", { size = 12, color = C.dim, align = Enum.TextXAlignment.Center,
		sizeUdim = UDim2.new(0, 20, 1, 0), position = UDim2.new(1, -22, 0, 0) })
	local function render(v) text.Text = (v == nil or v == "") and "--" or tostring(v) end
	render(get())
	local off = sub(render)
	row.Destroying:Connect(off)
	button.Activated:Connect(function()
		local options = type(spec.options) == "function" and spec.options() or spec.options
		UI.openDropdown(button, options, get(), function(value)
			set(value)
			render(get())
		end)
	end)
	return row
end

function UI.addButton(parent, spec)
	local row = UI.rowBase(parent, spec.title, spec.desc, 96)
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(88, 32),
		Text = spec.button or "RUN", Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = true,
		BorderSizePixel = 0, BackgroundColor3 = C.accent, TextColor3 = Color3.new(1, 1, 1),
	}, row)
	corner(button, 8)
	button.Activated:Connect(function() spec.run() end)
	return row
end

local ADDERS = {
	toggle = UI.addToggle, slider = UI.addSlider, dropdown = UI.addDropdown, button = UI.addButton,
	info = function(parent, spec) return UI.rowBase(parent, spec.title, spec.desc, 0) end,
}
function UI.add(card, spec)
	return ADDERS[spec.type](card, spec)
end

function UI.section(page, title)
	local wrap = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, page)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, wrap)
	local header = new("TextButton", { BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 1 }, wrap)
	label(header, title, { font = Enum.Font.GothamBold, size = 15, sizeUdim = UDim2.new(1, -30, 1, 0), position = UDim2.fromOffset(4, 0) })
	local arrow = label(header, "v", { size = 13, color = C.dim, align = Enum.TextXAlignment.Right, sizeUdim = UDim2.new(0, 24, 1, 0), position = UDim2.new(1, -24, 0, 0) })
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
		ClipsDescendants = true, LayoutOrder = 2, BackgroundColor3 = C.divider,
	}, wrap)
	corner(card, 12)
	new("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, card)
	header.Activated:Connect(function()
		card.Visible = not card.Visible
		arrow.Text = card.Visible and "v" or ">"
	end)
	return card
end

function UI.clearCard(card)
	for _, child in ipairs(card:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UICorner") then child:Destroy() end
	end
end

-- Dropdown popup
function UI.buildPopup()
	UI.blocker = new("TextButton", {
		BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 50, AutoButtonColor = false,
	}, UI.screen)
	UI.popup = new("ScrollingFrame", {
		Visible = false, ZIndex = 51, BorderSizePixel = 0, ScrollBarThickness = 3, BackgroundColor3 = C.side,
		ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, UI.screen)
	corner(UI.popup, 10)
	new("UIListLayout", { Padding = UDim.new(0, 2) }, UI.popup)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, UI.popup)
	UI.blocker.Activated:Connect(function() UI.closeDropdown() end)
end

function UI.closeDropdown()
	UI.blocker.Visible = false
	UI.popup.Visible = false
end

function UI.openDropdown(anchor, options, current, onPick)
	for _, child in ipairs(UI.popup:GetChildren()) do
		if child:IsA("TextButton") then child:Destroy() end
	end
	for _, option in ipairs(options or {}) do
		local isCurrent = option == current
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 32), Text = tostring(option), Font = Enum.Font.GothamMedium, TextSize = 13,
			AutoButtonColor = true, BorderSizePixel = 0, ZIndex = 52, BackgroundColor3 = C.accent,
			BackgroundTransparency = isCurrent and 0.7 or 1, TextColor3 = isCurrent and C.accent or C.text,
		}, UI.popup)
		corner(b, 6)
		b.Activated:Connect(function()
			UI.closeDropdown()
			onPick(option)
		end)
	end
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	local width = math.max(anchor.AbsoluteSize.X, 150)
	local height = math.min(#options * 34 + 8, 230)
	local x = math.clamp(anchor.AbsolutePosition.X + anchor.AbsoluteSize.X - width, 4, math.max(4, view.X - width - 4))
	local y = anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y + 4
	if y + height > view.Y - 4 then y = math.max(4, anchor.AbsolutePosition.Y - height - 4) end
	UI.popup.Position = UDim2.fromOffset(x, y)
	UI.popup.Size = UDim2.fromOffset(width, height)
	UI.blocker.Visible = true
	UI.popup.Visible = true
end

function UI.toggleVisible()
	UI.main.Visible = not UI.main.Visible
end

function UI.defaultWindowPosition()
	local view = workspace.CurrentCamera.ViewportSize
	return UDim2.fromOffset((view.X - UI.size.X) / 2, (view.Y - UI.size.Y) / 2)
end

function UI.build()
	local ok, parent = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
	UI.parent = ok and parent or LocalPlayer:WaitForChild("PlayerGui")
	UI.screen = Janitor.add(new("ScreenGui", {
		Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
	}, UI.parent))

	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	UI.size = Vector2.new(math.min(520, view.X - 24), math.min(360, view.Y - 24))

	local startPos = (Store.get("winPosX") >= 0 and Store.get("winPosY") >= 0)
		and UDim2.fromOffset(Store.get("winPosX"), Store.get("winPosY")) or UI.defaultWindowPosition()
	UI.main = new("Frame", {
		Size = UDim2.fromOffset(UI.size.X, UI.size.Y), Position = startPos,
		BorderSizePixel = 0, ClipsDescendants = true, BackgroundColor3 = C.bg,
	}, UI.screen)
	corner(UI.main, 18)
	new("UIStroke", { Color = C.accent, Thickness = 1.5, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, UI.main)

	-- Header
	local header = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52) }, UI.main)
	local logo = new("Frame", { Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(32, 32), BorderSizePixel = 0, BackgroundColor3 = C.accent }, header)
	corner(logo, 16)
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(C.accent, C.accent2) }, logo)
	label(logo, "C", { font = Enum.Font.GothamBold, size = 17, align = Enum.TextXAlignment.Center, sizeUdim = UDim2.fromScale(1, 1), color = Color3.new(1, 1, 1) })
	label(header, BRAND, { font = Enum.Font.GothamBold, size = 16, sizeUdim = UDim2.new(0.6, 0, 0, 20), position = UDim2.fromOffset(58, 8) })
	label(header, "Controller edition", { size = 12, color = C.dim, sizeUdim = UDim2.new(0.6, 0, 0, 16), position = UDim2.fromOffset(58, 28) })
	local closeBtn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(30, 30),
		Text = "X", Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = true, BorderSizePixel = 0,
		BackgroundColor3 = C.divider, TextColor3 = C.text,
	}, header)
	corner(closeBtn, 15)
	closeBtn.Activated:Connect(function() UI.main.Visible = false end)
	UI.makeDraggable(header, UI.main, function(x, y)
		Store.set("winPosX", x)
		Store.set("winPosY", y)
	end)

	-- Content
	UI.page = new("ScrollingFrame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -64),
		BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, UI.main)
	new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, UI.page)
	new("UIPadding", { PaddingBottom = UDim.new(0, 12), PaddingRight = UDim.new(0, 6) }, UI.page)

	UI.buildPopup()

	-- Chris button (menu toggle, draggable)
	local btnPos = (Store.get("btnPosX") >= 0 and Store.get("btnPosY") >= 0)
		and UDim2.fromOffset(Store.get("btnPosX"), Store.get("btnPosY")) or UDim2.fromOffset(16, 64)
	UI.chris = new("TextButton", {
		Size = UDim2.fromOffset(50, 50), Position = btnPos, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0, ZIndex = 20, BackgroundColor3 = C.accent,
	}, UI.screen)
	corner(UI.chris, 25)
	new("UIStroke", { Color = C.accent2, Thickness = 2, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, UI.chris)
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(C.accent, C.accent2) }, UI.chris)
	local chrisText = label(UI.chris, "C", { font = Enum.Font.GothamBold, size = 24, align = Enum.TextXAlignment.Center, sizeUdim = UDim2.fromScale(1, 1), color = Color3.new(1, 1, 1) })
	chrisText.ZIndex = 21
	UI.makeDraggable(UI.chris, UI.chris, function(x, y)
		Store.set("btnPosX", x)
		Store.set("btnPosY", y)
	end, UI.toggleVisible)
end

function UI.resetPositions()
	Store.set("winPosX", -1); Store.set("winPosY", -1)
	Store.set("btnPosX", -1); Store.set("btnPosY", -1)
	UI.main.Position = UI.defaultWindowPosition()
	UI.chris.Position = UDim2.fromOffset(16, 64)
end

-- Combo pages
local Pages = { comboCards = {} }

function UI.addSlotRow(card, comboIndex, slotIndex)
	local combo = Store.combos[comboIndex]
	local row = UI.rowBase(card, "Slot " .. slotIndex, "Tap to select tool...", 244)
	local dd = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(152, 32),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.divider,
	}, row)
	corner(dd, 8)
	local ddText = label(dd, "", { size = 13, sizeUdim = UDim2.new(1, -30, 1, 0), position = UDim2.fromOffset(10, 0) })
	ddText.TextTruncate = Enum.TextTruncate.AtEnd
	label(dd, "v", { size = 12, color = C.dim, align = Enum.TextXAlignment.Center, sizeUdim = UDim2.new(0, 20, 1, 0), position = UDim2.new(1, -22, 0, 0) })
	local function renderTool()
		local name = combo.slots[slotIndex]
		ddText.Text = (name == nil or name == "") and "--" or name
	end
	renderTool()
	dd.Activated:Connect(function()
		local options = { "--" }
		for _, name in ipairs(Macro.toolNames()) do options[#options + 1] = name end
		UI.openDropdown(dd, options, combo.slots[slotIndex], function(value)
			combo.slots[slotIndex] = (value == "--") and "" or value
			Store.queueSave()
			renderTool()
		end)
	end)
	local waitBox = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -160, 0.5, 0), Size = UDim2.fromOffset(76, 32),
		Text = (combo.waits[slotIndex] or 0) > 0 and tostring(combo.waits[slotIndex]) or "",
		PlaceholderText = "wait (s)", ClearTextOnFocus = false, Font = Enum.Font.GothamMedium, TextSize = 12,
		BorderSizePixel = 0, BackgroundColor3 = C.divider, TextColor3 = C.text, PlaceholderColor3 = C.dim,
	}, row)
	corner(waitBox, 8)
	waitBox.FocusLost:Connect(function()
		local n = tonumber(waitBox.Text)
		if waitBox.Text == "" then
			combo.waits[slotIndex] = 0
		elseif n and Util.finite(n) and n >= 0 then
			combo.waits[slotIndex] = math.min(n, 2)
		end
		waitBox.Text = (combo.waits[slotIndex] or 0) > 0 and tostring(combo.waits[slotIndex]) or ""
		Store.queueSave()
	end)
	return row
end

function Pages.fillCombo(card, i)
	UI.clearCard(card)
	local combo = Store.combos[i]
	UI.add(card, {
		type = "toggle", key = "combo" .. i .. "Enabled", title = "Enable Combo " .. i,
		desc = "Off: Combo " .. i .. " won't run from its controller button.",
	})
	UI.add(card, {
		type = "dropdown", title = "Controller Button", desc = "Controller button that runs Combo " .. i .. ".",
		options = BUTTON_LABELS,
		get = function() return buttonLabel(combo.button) or "None" end,
		set = function(v) combo.button = buttonCode(v); Store.queueSave() end,
	})
	UI.add(card, {
		type = "toggle", title = "Hotbar Number + Left Click at End",
		desc = "On: Combo " .. i .. " finishes with the hotbar number + a left click. Off: it only uses the tools.",
		get = function() return combo.endClick end,
		set = function(v) combo.endClick = v; Store.queueSave() end,
	})
	UI.add(card, { type = "info", title = string.format("Slots in use: %d / %d  (empty slots are skipped)", #combo.slots, MAX_SLOTS) })
	for j = 1, #combo.slots do UI.addSlotRow(card, i, j) end
	UI.add(card, {
		type = "button", title = "+ Add Slot", desc = "Adds another tool slot (max " .. MAX_SLOTS .. ").", button = "ADD",
		run = function()
			if #combo.slots < MAX_SLOTS then
				combo.slots[#combo.slots + 1] = ""
				combo.waits[#combo.slots] = 0
				Store.queueSave()
				Pages.fillCombo(card, i)
			end
		end,
	})
	UI.add(card, {
		type = "button", title = "- Remove Slot", desc = "Removes the last tool slot (keeps at least 1).", button = "REMOVE",
		run = function()
			if #combo.slots > 1 then
				combo.waits[#combo.slots] = nil
				combo.slots[#combo.slots] = nil
				Store.queueSave()
				Pages.fillCombo(card, i)
			end
		end,
	})
	UI.add(card, {
		type = "button", title = "Refresh Tool List", desc = "Reloads the tool lists if a tool is missing.", button = "REFRESH",
		run = function() Pages.fillCombo(card, i) end,
	})
	UI.add(card, {
		type = "button", title = "Clear Combo " .. i, desc = "Clears every tool in this combo.", button = "CLEAR",
		run = function()
			for j = 1, #combo.slots do combo.slots[j] = ""; combo.waits[j] = 0 end
			Store.queueSave()
			Pages.fillCombo(card, i)
		end,
	})
end

function Pages.build()
	UI.add(UI.section(UI.page, "Note"), {
		type = "info", title = "Note: for brass, use '1 punches' (not 'brass knuckles').",
		desc = "Items do not need to be in your bottom hotbar. Combos run from your controller buttons. FOV is automatically set to " .. FORCED_FOV .. ".",
	})
	for i = 1, COMBO_COUNT do
		local card = UI.section(UI.page, "Combo " .. i)
		Pages.comboCards[i] = card
		Pages.fillCombo(card, i)
	end
	local hotbarOptions = {}
	for n = 1, 9 do hotbarOptions[n] = tostring(n) end
	local settings = UI.section(UI.page, "Combo Settings")
	UI.add(settings, {
		type = "dropdown", key = "comboHotbarKey", options = hotbarOptions, title = "Combo Hotbar Key",
		desc = "The number key pressed (then a left click) at the end of combos that have it turned on.",
	})
	UI.add(settings, {
		type = "slider", key = "actionDelayMs", min = 0, max = 500, step = 1, suffix = " ms", title = "Action Delay (ms)",
		desc = "Pause between combo actions. Raise it if combos skip tools. 0 is fastest.",
	})
	UI.add(settings, {
		type = "toggle", key = "reequipPrevious", title = "Re-equip Previous Tool",
		desc = "After a combo, switch back to the tool you were holding before it started.",
	})
	UI.add(settings, {
		type = "button", title = "Reset Positions", desc = "Puts the menu and the C button back in their default spots.", button = "RESET",
		run = function() UI.resetPositions() end,
	})
end

-- Start-up
local function unload()
	Store.save()
	Janitor.clean()
	env.ChrisMobileMacroCleanup = nil
end
env.ChrisMobileMacroCleanup = unload

UI.build()
Pages.build()

-- Input: menu key and controller combo buttons
Janitor.add(UserInputService.InputBegan:Connect(function(input)
	if UserInputService:GetFocusedTextBox() then return end
	local code = input.KeyCode
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if code == TOGGLE_KEY then UI.toggleVisible() end
		return
	end
	if string.find(input.UserInputType.Name, "Gamepad", 1, true) and code ~= Enum.KeyCode.Unknown then
		for i, combo in ipairs(Store.combos) do
			if combo.button ~= "None" and combo.button == code.Name then
				Macro.run(i)
				return
			end
		end
	end
end))
-- Exotica Hotbar Guard (standalone). Run it by itself, or together with Exotica_Hotbar_Diagnostic.lua.
-- Stops the game's anti-spam from switching your hotbar off and force-unequipping your tools.
local Players = game:GetService("Players")
local p = Players.LocalPlayer

-- ==========================================
-- HOTBAR GUARD (Baddies)
-- Cause found in the game's BackpackController: six Tool additions to your character with under 0.7s
-- between them trips an anti-spam that turns the Satchel hotbar off, force-unequips your tools and
-- waits 3 seconds. Fast macros trip it.
-- Fix 1: that anti-spam trigger is neutralised at the source (_disableSpam).
-- Fix 2: Satchel:SetBackpackEnabled(false) is blocked unless the game has a real reason (driving, duel,
--        arrested, frozen, dress room...), and a watchdog turns the hotbar back on if it is still off.
-- Logger: while DEBUG is true, everything that hides the hotbar is printed and saved to
--        Exotica_Hotbar_Debug.txt (with who called it), so it can be sent for diagnosis.
-- ==========================================
task.spawn(function()
    local GUARD_ENABLED = true
    local DEBUG = true

    -- only the newest copy of this guard stays active (running it twice used to make two keepers fight)
    local env = (getgenv and getgenv()) or _G
    env.__ExoticaGuardGen = (env.__ExoticaGuardGen or 0) + 1
    local myGen = env.__ExoticaGuardGen

    local RS = game:GetService("ReplicatedStorage")
    local t0 = os.clock()
    local logLines, flushQueued = {}, false
    local function dlog(...)
        if not DEBUG then return end
        local parts = { string.format("[%7.2f]", os.clock() - t0) }
        for _, v in ipairs({ ... }) do parts[#parts + 1] = tostring(v) end
        local line = table.concat(parts, " ")
        print("[Exotica HotbarGuard]", line)
        logLines[#logLines + 1] = line
        if #logLines > 400 then table.remove(logLines, 1) end
        if writefile and not flushQueued then
            flushQueued = true
            task.delay(1.5, function()
                flushQueued = false
                pcall(writefile, "Exotica_Hotbar_Debug.txt", table.concat(logLines, "\n"))
            end)
        end
    end

    local LEGIT_BLOCKS = {
        "Freezed", "BeingDogLeashed", "BeingTombstoneTrapped", "BeingArrested", "USER_DRIVING",
        "USER_VEHICLE_SITTING", "IN_DRESS_ROOM", "CARRYING_EGG", "UNDERGROUND_FIGHTING", "IsOnDuel",
        "BeingSchoolLockerTrapped", "IsJuggernautOfRunEvent", "GravityGunEffect", "ChampionRingQueue",
    }
    local function activeBlocks()
        local on = {}
        for _, a in ipairs(LEGIT_BLOCKS) do
            if p:GetAttribute(a) then on[#on + 1] = a end
        end
        return on
    end

    -- sets t[k] = v even if the table is read-only (frozen), when the executor allows it; logs if it can't
    local function patch(t, k, v)
        if pcall(function() t[k] = v end) then return true end
        pcall(function() if setreadonly then setreadonly(t, false) end end)
        local ok2, err = pcall(function() t[k] = v end)
        if ok2 then return true end
        dlog("could not patch", k, "|", tostring(err))
        return false
    end

    local Satchel, Ctrl
    pcall(function()
        local mods = RS:WaitForChild("Modules", 15)
        Satchel = require(mods:WaitForChild("Satchel", 15))
    end)
    pcall(function()
        local scripts = p:WaitForChild("PlayerScripts", 15)
        local controllers = scripts:WaitForChild("Controllers", 30)
        Ctrl = require(controllers:WaitForChild("BackpackController", 30))
    end)
    dlog("Satchel:", Satchel and "found" or "MISSING", "| BackpackController:", type(Ctrl) == "table" and "found" or "MISSING")

    -- Fix 1: the anti-spam shutdown never runs (no hotbar off, no forced unequip)
    if type(Ctrl) == "table" then
        local origSpam = Ctrl._disableSpam
        patch(Ctrl, "_disableSpam", function(self, ...)
            if not GUARD_ENABLED then return origSpam(self, ...) end
            dlog("BLOCKED the game's anti-spam hotbar shutdown")
        end)
    end

    -- Fix 2: Satchel can't be switched off without a real reason; every attempt is logged with its caller
    if Satchel then
        local origSet = Satchel.SetBackpackEnabled
        patch(Satchel, "SetBackpackEnabled", function(self, value, ...)
            if value == false then
                local why = activeBlocks()
                dlog("SetBackpackEnabled(false) | game reasons:", #why > 0 and table.concat(why, ",") or "NONE")
                dlog((debug.traceback("caller", 2):gsub("\n", " <- ")))
                if GUARD_ENABLED and #why == 0 then
                    dlog("-> ignored")
                    return
                end
            end
            return origSet(self, value, ...)
        end)
    end

    -- logger: tool add / remove timing on your character (shows the burst that trips the game)
    local function watchChar(char)
        if not char then return end
        char.ChildAdded:Connect(function(c) if c:IsA("Tool") then dlog("equipped", c.Name) end end)
        char.ChildRemoved:Connect(function(c) if c:IsA("Tool") then dlog("unequipped", c.Name) end end)
    end
    watchChar(p.Character)
    p.CharacterAdded:Connect(watchChar)

    -- ==== TOOL KEEPER ====
    -- If a tool is pulled out of your hands right after you equipped it, and nothing on your side asked for that
    -- (not the hotbar, not your macros) and the game has no real reason (stunned, ragdolled, arrested, in a duel...),
    -- the tool is put back in your hand. Works whether the client or the server did it.
    local KEEP_TOOLS = false -- off by default: pacing (below) prevents the pull-outs, and re-equipping can add noise. Set true to bring it back.
    -- Why it waits: the game punishes a burst of equips. If the tool goes straight back into your hand, that
    -- is one more equip in the burst, and it gets pulled out again (the loop in the log). Waiting until the
    -- burst window (0.7s) has passed lets the counters reset, so the tool stays. Set to 0 for instant.
    local KEEPER_WAIT = 0.75
    local lastToolAdd = -10

    -- ==== EQUIP PACING ====
    -- The log shows that once the game decides you are spamming, EVERY tool you equip is pulled out again about
    -- 60-80ms later, even after waiting 1.4s. So the best fix is not to trip it at all: the game trips on the
    -- 6th equip in a row with under 0.7s between them. This holds the 6th equip back until a 0.7s quiet gap has
    -- reset its counter, then equips it. (Costs ~0.7s on that one equip, instead of losing the weapon.)
    local PACE_EQUIPS = true -- ON: with it off, about 4% of equips (the 6th in a burst, usually Loveboard) still got pulled out. Set false to remove the ~0.7s pause on that 6th equip.
    local PACE_MAX = 5      -- quick equips allowed in a row. If it still trips, try 4 or 3.
    local PACE_GAP = 0.72   -- the game resets its counter after a 0.7s gap
    local burst = 0
    local paceBypass = false
    local paceToken = 0
    local lastEquipped = nil
    local lastUnequipAsk = -10 -- last time anything on your client called Humanoid:UnequipTools
    pcall(function()
        if hookmetamethod and getnamecallmethod then
            local oldNC
            oldNC = hookmetamethod(game, "__namecall", (newcclosure or function(f) return f end)(function(self, ...)
                local m = getnamecallmethod()
                if m == "UnequipTools" then
                    lastUnequipAsk = os.clock()
                elseif m == "EquipTool" and PACE_EQUIPS and GUARD_ENABLED and not paceBypass then
                    local tool = ...
                    local now = os.clock()
                    local okOwn = pcall(function() return self.Parent == p.Character end)
                    if okOwn and self.Parent == p.Character and burst >= PACE_MAX and now - lastToolAdd < 0.7 then
                        -- this would be the 6th quick equip: hold it back until the counter has reset
                        paceToken = paceToken + 1
                        local myToken = paceToken
                        local hum = self
                        local delay = (lastToolAdd + PACE_GAP) - now
                        task.delay(delay, function()
                            if myToken ~= paceToken then return end -- a newer equip replaced this one
                            paceBypass = true
                            pcall(function() hum:EquipTool(tool) end)
                            paceBypass = false
                        end)
                        dlog("PACED an equip of", tostring(tool), "by", math.floor(delay * 1000), "ms (it would have been equip #" .. (burst + 1) .. " in a row)")
                        return
                    end
                end
                return oldNC(self, ...)
            end))
        else
            dlog("no hookmetamethod: the keeper can't tell your own unequips apart, it only reacts within 0.6s of an equip")
        end
    end)

    local equippedAt = setmetatable({}, { __mode = "k" })
    local restoreLog = setmetatable({}, { __mode = "k" })
    local keepState = setmetatable({}, { __mode = "k" }) -- per tool: how many quick put-backs got pulled out again

    local function safeToRestore(char)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return false, nil end
        for _, n in ipairs({ "RagdollTrigger", "Dead", "BeingCarried", "stunned" }) do
            if char:FindFirstChild(n) then return false, nil end
        end
        if hum:GetAttribute("Ragdoll") or p:GetAttribute("InDanceBombEffect") or p:GetAttribute("InPotionBubble") then
            return false, nil
        end
        if #activeBlocks() > 0 then return false, nil end
        return true, hum
    end

    local function handHasTool(char)
        for _, c in ipairs(char:GetChildren()) do
            if c:IsA("Tool") then return true end
        end
        return false
    end

    local function watchKeeper(char)
        if not char then return end
        char.ChildAdded:Connect(function(c)
            if c:IsA("Tool") then
                local nowA = os.clock()
                if nowA - lastToolAdd >= 0.7 then burst = 0 end -- same rule the game uses
                burst = burst + 1
                equippedAt[c] = nowA
                lastToolAdd = nowA
                lastEquipped = c
            end
        end)
        char.ChildRemoved:Connect(function(c)
            if not (KEEP_TOOLS and GUARD_ENABLED) or not c:IsA("Tool") then return end
            local t = equippedAt[c]
            if not t then return end
            local now = os.clock()
            if now - t > 0.6 then return end                -- only a tool that was JUST equipped
            if lastUnequipAsk > t + 0.002 then return end   -- unequipped on purpose by you / the hotbar / your macro
            -- first try is quick. If the tool gets pulled out AGAIN right after a put-back, the quick way is not
            -- working, so each further try waits longer (0.06s, then KEEPER_WAIT, then twice that).
            local st = keepState[c] or { n = 0, at = -10 }
            keepState[c] = st
            if now - st.at < 0.4 then st.n = st.n + 1 else st.n = 0 end
            local ladder = { 0.06, KEEPER_WAIT, KEEPER_WAIT * 2 }
            local want = ladder[math.min(st.n + 1, #ladder)]
            local waitFor = math.max(0.06, (lastToolAdd + want) - now)
            task.delay(waitFor, function()
                local ok, hum = safeToRestore(char)
                if not ok then return end
                if handHasTool(char) then return end        -- you already picked something else
                if lastEquipped ~= c then return end        -- you equipped a different tool since; do not bring this one back
                local bp = p:FindFirstChildOfClass("Backpack")
                if not bp or c.Parent ~= bp then return end
                -- no fighting: at most 3 puts-back per tool every 2 seconds
                local log2 = restoreLog[c] or {}
                for i = #log2, 1, -1 do
                    if os.clock() - log2[i] > 2 then table.remove(log2, i) end
                end
                if #log2 >= 3 then return end
                log2[#log2 + 1] = os.clock()
                restoreLog[c] = log2
                paceBypass = true
                pcall(function() hum:EquipTool(c) end)
                paceBypass = false
                st.at = os.clock()
                dlog("KEEPER put", c.Name, "back in your hand after waiting", math.floor(waitFor * 1000), "ms (it was pulled out", math.floor((now - t) * 1000), "ms after you equipped it)")
            end)
        end)
    end
    watchKeeper(p.Character)
    p.CharacterAdded:Connect(watchKeeper)

    -- watchdog: if the hotbar is off with no game reason, turn it back on
    local lastState
    while true do
        task.wait(0.1)
        if env.__ExoticaGuardGen ~= myGen then
            GUARD_ENABLED = false -- a newer copy took over; this one goes inert
            return
        end
        if Satchel then
            local ok, enabled = pcall(function() return Satchel:GetBackpackEnabled() end)
            if ok and enabled ~= lastState then
                lastState = enabled
                dlog("hotbar enabled =", tostring(enabled))
            end
            if GUARD_ENABLED and ok and enabled == false and #activeBlocks() == 0 then
                local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    pcall(function()
                        Satchel:SetBackpackEnabled(true)
                    end)
                    if type(Ctrl) == "table" then Ctrl._enabled = true Ctrl._spamDelay = false end
                    dlog("watchdog turned the hotbar back on")
                end
            end
        end
    end
end)
