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
https://raw.githubusercontent.com/baddiess155/Moblie-ginger-Macroo-/refs/heads/main/README.md
