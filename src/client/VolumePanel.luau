--!strict
-- The sound button and its two sliders, for music and sound effects. A change is heard while
-- dragging and sent to the server to be remembered when the finger or mouse lets go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Audio = require(script.Parent.Audio)
local Kit = require(script.Parent.Kit)

local BUTTON = 48
local ROW = 64
local WIDTH = 340
local INSET = 12
local STEP = 0.05
local TOP = 64 -- under Roblox's own buttons, above the thumbstick
local CREDIT = "Icons: game-icons.net by Delapouite and Lorc, CC BY 3.0"

local VolumePanel = {}

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("SetVolume") :: RemoteEvent

local function press(parent: Instance, name: string, size: Vector2): TextButton
	local made = Instance.new("TextButton")
	made.Name = name
	made.Text = ""
	made.AutoButtonColor = false
	made.BackgroundTransparency = 1
	made.Size = UDim2.fromOffset(size.X, size.Y)
	made.Parent = parent
	return made
end

-- One labelled slider. The whole row takes the drag, so it is easy to hit on a phone.
local function slider(panel: Frame, y: number, symbol: string, mix: Audio.Mix)
	local width = WIDTH - 2 * INSET
	local row = Kit.panel(panel, INSET, y, width, ROW, Kit.Row, 10)
	Kit.gradient(Kit.panel(row, 0, 8, 4, ROW - 16, Kit.White, 2), Kit.Sound, 90)
	local tile = Kit.panel(row, 14, 10, 44, 44, Kit.White, 10)
	Kit.gradient(tile, Kit.Sound, 90)
	Kit.icon(tile, symbol, 22, 22, 30)
	local name = Kit.text(row, 72, 8, 130, 22, 19)
	name.Text = mix
	name.TextXAlignment = Enum.TextXAlignment.Left
	local percent = Kit.text(row, width - 74, 8, 60, 22, 19)
	percent.TextXAlignment = Enum.TextXAlignment.Right

	local area = press(row, mix .. "Slider", Vector2.new(width - 60, ROW))
	area.Position = UDim2.fromOffset(60, 0)
	local track = Kit.panel(area, 12, 40, width - 60 - 28, 10, Kit.Empty, 5)
	local fill = Kit.panel(track, 0, 0, 0, 10, Kit.White, 5)
	Kit.gradient(fill, Kit.Sound, 0)
	local knob = Kit.panel(track, 0, 0, 24, 24, Kit.White, 12)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)

	local value = 1
	local dragging: InputObject? = nil
	local function show(volume: number)
		value = volume
		fill.Size = UDim2.fromScale(volume, 1)
		knob.Position = UDim2.fromScale(volume, 0.5)
		percent.Text = tostring(math.round(volume * 100))
		Audio.setVolume(mix, volume)
	end
	local function choose(x: number)
		local share = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
		show(math.clamp(math.round(share / STEP) * STEP, 0, 1))
	end
	area.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			choose(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		local mouse = dragging ~= nil
			and dragging.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if mouse or (dragging ~= nil and input == dragging) then
			choose(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			dragging
			and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1)
			and input.UserInputType == dragging.UserInputType
		then
			dragging = nil
			remote:FireServer(mix, value)
			if mix == "Effects" then
				Audio.play("Tick") -- so the new loudness can be heard
			end
		end
	end)

	-- The remembered volume arrives from the server a moment after joining.
	local function remembered()
		local saved = player:GetAttribute(mix .. "Volume")
		if type(saved) == "number" and not dragging then
			show(saved)
		end
	end
	player:GetAttributeChangedSignal(mix .. "Volume"):Connect(remembered)
	show(1)
	remembered()
end

function VolumePanel.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Volume"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

	local open = press(gui, "Open", Vector2.new(BUTTON, BUTTON))
	open.Position = UDim2.fromOffset(12, TOP)
	open.BackgroundTransparency = 0.05
	open.BackgroundColor3 = Kit.Ink
	Kit.corner(open, 12)
	Kit.edge(open, Kit.Sound)
	Kit.squish(open)
	local speaker = Kit.icon(open, "speaker", BUTTON / 2, BUTTON / 2, 30)

	local height = 28 + 2 * (ROW + 8) + 20
	local panel = Kit.panel(gui, 24, TOP + 18, WIDTH, height, Kit.Ink, 14)
	panel.Name = "Panel"
	panel.Active = true -- taps on the panel must not reach the game
	panel.Visible = false
	Kit.edge(panel, Kit.Sound)
	Kit.tab(panel, "speaker", "Sound", 122, Kit.Sound)
	local close = press(panel, "Close", Vector2.new(44, 44))
	close.Position = UDim2.fromOffset(WIDTH - 28, -20)
	close.ZIndex = 3
	local cross = Kit.panel(close, 4, 4, 36, 36, Kit.Danger, 18)
	Kit.outline(cross, 3, Kit.White)
	Kit.icon(cross, "close", 18, 18, 20)
	Kit.squish(close)

	slider(panel, 28, "music", "Music")
	slider(panel, 28 + ROW + 8, "speaker", "Effects")
	local credit = Kit.text(panel, INSET, height - 20, WIDTH - 2 * INSET, 13, 11)
	credit.FontFace = Kit.Plain
	credit.TextColor3 = Kit.Soft
	credit.Text = CREDIT

	local function set(shown: boolean)
		panel.Visible = shown
		open.Visible = not shown
		Kit.pop(if shown then panel else open, 0.85)
	end
	open.Activated:Connect(function()
		set(true)
	end)
	close.Activated:Connect(function()
		set(false)
	end)
	Audio.changed:Connect(function()
		local silent = Audio.volume("Music") == 0 and Audio.volume("Effects") == 0
		speaker.ImageTransparency = if silent then 0.65 else 0
	end)
end

return VolumePanel
