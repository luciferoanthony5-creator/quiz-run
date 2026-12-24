--!strict
-- The sound button and its two sliders, for music and sound effects. A change is heard while
-- dragging and sent to the server to be remembered when the finger or mouse lets go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Audio = require(script.Parent.Audio)
local Kit = require(script.Parent.Kit)

local BUTTON = 48
local ROW = 48
local PADDING = 12
local WIDTH = 320
local STEP = 0.05
local SPEAKER = "rbxasset://textures/ui/VoiceChat/SpeakerLight/%s@3x.png"
local CLOSE = "rbxasset://textures/ui/TopBar/close@3x.png"

local VolumePanel = {}

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("SetVolume") :: RemoteEvent

local function icon(parent: Instance, image: string, size: number): ImageLabel
	local made = Instance.new("ImageLabel")
	made.BackgroundTransparency = 1
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromScale(0.5, 0.5)
	made.Size = UDim2.fromOffset(size, size)
	made.Image = image
	made.Parent = parent
	return made
end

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

-- One labelled slider. The whole row height takes the drag, so it is easy to hit on a phone.
local function slider(panel: Frame, y: number, label: string, mix: Audio.Mix)
	local name = Kit.text(panel, PADDING, y, 72, ROW, 20)
	name.Text = label
	name.TextXAlignment = Enum.TextXAlignment.Left
	local percent = Kit.text(panel, WIDTH - PADDING - 52, y, 52, ROW, 20)
	percent.TextXAlignment = Enum.TextXAlignment.Right

	local area = press(panel, mix .. "Slider", Vector2.new(WIDTH - 2 * PADDING - 72 - 52 - 24, ROW))
	area.Position = UDim2.fromOffset(PADDING + 72 + 12, y)
	local track = Kit.frame(area, 0, ROW / 2 - 5, area.Size.X.Offset, 10)
	track.BackgroundTransparency = 0
	track.BackgroundColor3 = Kit.Panel
	Kit.corner(track, 5)
	local fill = Kit.frame(track, 0, 0, 0, 10)
	fill.BackgroundTransparency = 0
	fill.BackgroundColor3 = Config.BayColors[4]
	Kit.corner(fill, 5)
	local knob = Kit.frame(track, 0, 0, 24, 24)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundTransparency = 0
	knob.BackgroundColor3 = Kit.White
	Kit.corner(knob, 12)

	local value = 1
	local dragging: InputObject? = nil
	local function show(volume: number)
		value = volume
		fill.Size = UDim2.fromScale(volume, 1)
		knob.Position = UDim2.fromScale(volume, 0.5)
		percent.Text = `{math.round(volume * 100)}%`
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
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Left edge: clear of the HUD above, and of the thumbstick below.
	local open = press(gui, "Open", Vector2.new(BUTTON, BUTTON))
	open.Position = UDim2.new(0, 12, 0.3, 0)
	open.BackgroundTransparency = 0
	open.BackgroundColor3 = Kit.Ink
	Kit.corner(open, 14)
	local speaker = icon(open, SPEAKER:format("Unmuted0"), 32)

	local height = 44 + 2 * ROW + 8
	local panel = Kit.frame(gui, 0, 0, WIDTH, height)
	panel.Name = "Panel"
	panel.Position = UDim2.new(0, 12, 0.3, 0)
	panel.BackgroundTransparency = 0
	panel.BackgroundColor3 = Kit.Ink
	panel.Active = true -- taps on the panel must not reach the game
	panel.Visible = false
	Kit.corner(panel, 14)
	local title = Kit.text(panel, PADDING, 4, 160, 40, 24)
	title.Text = "Sound"
	title.TextXAlignment = Enum.TextXAlignment.Left
	local close = press(panel, "Close", Vector2.new(44, 44))
	close.Position = UDim2.fromOffset(WIDTH - 46, 2)
	icon(close, CLOSE, 22)

	slider(panel, 44, "Music", "Music")
	slider(panel, 44 + ROW, "Effects", "Effects")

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
		speaker.Image = SPEAKER:format(if silent then "Muted" else "Unmuted0")
	end)
end

return VolumePanel
