--!strict
-- The HUD: question, answers, timer, who is left, and what just happened. It only draws what
-- the server writes on ReplicatedStorage.RoundState.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local state = ReplicatedStorage:WaitForChild("RoundState")
local player = Players.LocalPlayer

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local INK = Color3.fromRGB(26, 21, 56)
local WHITE = Color3.new(1, 1, 1)
local HURRY_SECONDS = 3

local gui = Instance.new("ScreenGui")
gui.Name = "QuizHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Everything is laid out at 900 px wide and scaled to the screen.
local stage = Instance.new("Frame")
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0)
stage.Position = UDim2.fromScale(0.5, 0)
stage.Size = UDim2.fromOffset(900, 600)
stage.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = stage

local function fit()
	local size = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(size.X / 960, size.Y / 760), 0.4, 1.3)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local function box(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3
): Frame
	local made = Instance.new("Frame")
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	made.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = made
	return made
end

local function text(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number
): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.FontFace = FONT
	made.TextColor3 = WHITE
	made.TextScaled = true
	made.TextWrapped = true
	made.Text = ""
	made.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = made
	return made
end

local card = box(stage, 100, 8, 700, 176, INK)
card.BackgroundTransparency = 0.08
local info = text(card, 18, 8, 664, 22, 20)
info.TextColor3 = Color3.fromRGB(190, 182, 235)
local prompt = text(card, 18, 32, 664, 62, 30)
local track = box(card, 18, 100, 664, 8, Color3.fromRGB(62, 54, 110))
local bar = box(track, 0, 0, 664, 8, WHITE)

local chips: { { frame: Frame, label: TextLabel } } = {}
for pad = 1, 4 do
	local frame = box(card, 18 + (pad - 1) * 168, 118, 160, 48, Config.PadColors[pad])
	local chip = text(frame, 6, 3, 148, 42, 20)
	chip.TextColor3 = INK
	chips[pad] = { frame = frame, label = chip }
end

local banner = text(stage, 50, 196, 800, 62, 54)
local detail = text(stage, 100, 258, 700, 32, 26)
local verdict = text(stage, 100, 296, 700, 40, 34)
for _, label in { banner, detail, verdict } do
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = INK
	stroke.Parent = label
end

local function sound(file: string, volume: number, speed: number)
	local made = Instance.new("Sound")
	made.SoundId = "rbxasset://sounds/" .. file
	made.Volume = volume
	made.PlaybackSpeed = speed
	made.PlayOnRemove = true
	made.Parent = SoundService
	made:Destroy()
end

local function read(name: string): any
	return state:GetAttribute(name)
end

local lastPhase = ""
local wasStanding = false -- as this phase began

local function lookAtPads()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if root and root:IsA("BasePart") and camera then
		local head = Vector3.new(0, Config.FloorY + 5, 0)
		camera.CFrame = CFrame.lookAt(head + Vector3.new(0, 9, 24), head + Vector3.new(0, 0, -40))
	end
end

local function render()
	local phase = read("Phase")
	local playing = phase == "Question" or phase == "Locked" or phase == "Reveal"
	local standing = player:GetAttribute("Standing") == true
	local correct = read("Correct") or 0

	card.Visible = playing
	info.Text = `Question {read("Number") or 0}   •   {read("Standing") or 0} standing`
		.. (if standing or phase == "Reveal" then "" else "   •   Spectating")
	prompt.Text = read("Prompt") or ""
	for pad, chip in chips do
		chip.label.Text = `{Config.Letters[pad]}: {read("Answer" .. pad) or ""}`
		chip.frame.BackgroundTransparency = if correct ~= 0 and correct ~= pad then 0.75 else 0
		chip.label.TextTransparency = if correct ~= 0 and correct ~= pad then 0.5 else 0
		chip.frame.BackgroundColor3 = if correct == pad
			then Config.RightColor
			else Config.PadColors[pad]
	end
	banner.Text = read("Headline") or ""
	detail.Text = read("Detail") or ""

	if phase == lastPhase then
		return
	end
	lastPhase = phase
	verdict.Text = ""
	if phase == "Question" then
		sound("action_jump_land.mp3", 0.6, 1.4)
		if standing then
			-- Let the server's teleport arrive before turning the camera.
			task.delay(0.1, lookAtPads)
		end
	elseif phase == "Reveal" then
		if wasStanding then
			verdict.Text = if standing then "You're safe!" else "You're out!"
			verdict.TextColor3 = if standing then Config.RightColor else Config.WrongColor
		end
		sound("impact_explosion_03.mp3", 0.35, 1.2)
	elseif phase == "Winner" and standing then
		verdict.Text = "You are the last one standing!"
		verdict.TextColor3 = Config.PadColors[4]
	end
	wasStanding = standing
	banner.TextTransparency = 1
	TweenService:Create(banner, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
end

-- The server writes several attributes at once; draw once after the last of them.
local queued = false
local function queue()
	if not queued then
		queued = true
		task.defer(function()
			queued = false
			render()
		end)
	end
end
state.AttributeChanged:Connect(queue)
player:GetAttributeChangedSignal("Standing"):Connect(queue)
render()

local lastSecond = 0
RunService.RenderStepped:Connect(function()
	local left = math.max(0, (read("EndsAt") or 0) - Workspace:GetServerTimeNow())
	local phase = read("Phase")
	local second = math.ceil(left)
	if phase == "Question" then
		bar.Size = UDim2.fromScale(math.clamp(left / (read("PhaseSeconds") or 1), 0, 1), 1)
		bar.BackgroundColor3 = if second <= HURRY_SECONDS then Config.WrongColor else WHITE
		if second ~= lastSecond and second > 0 and second <= HURRY_SECONDS then
			sound("volume_slider.ogg", 0.8, 1)
		end
	elseif phase == "Intermission" and left > 0 then
		banner.Text = `Next round in {second}`
	end
	lastSecond = second
end)
