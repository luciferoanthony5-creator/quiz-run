--!strict
-- Turns what the server writes on ReplicatedStorage.RoundState into the HUD, the sounds and
-- the camera.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)
local Audio = require(script.Audio)
local Hud = require(script.Hud)
local Runner = require(script.Runner)
local Sky = require(script.Sky)
local SoundBoard = require(script.SoundBoard)
local VolumePanel = require(script.VolumePanel)

local RACER_TAG = "Racer"
local TICKING_FROM = 5

local state = ReplicatedStorage:WaitForChild("RoundState")
local player = Players.LocalPlayer

local function read(name: string): any
	return state:GetAttribute(name)
end

local function racing(): boolean
	return player:GetAttribute("Standing") == true
end

local function rootOf(model: Instance?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Spectating: players who are out follow somebody who is still racing.

local watched: Model? = nil

local function watch(model: Model?)
	local camera = Workspace.CurrentCamera
	local subject = (model or player.Character)
		and (model or player.Character :: Model):FindFirstChildOfClass("Humanoid")
	watched = model
	if camera and subject then
		camera.CameraSubject = subject
	end
	Hud.setWatching(if model then model.Name else nil)
end

local function watchNext()
	local racers = CollectionService:GetTagged(RACER_TAG)
	if #racers > 0 then
		local index = if watched then table.find(racers, watched) or 0 else 0
		watch(racers[index % #racers + 1] :: Model)
	end
end
Hud.watchNext:Connect(watchNext)

local function updateSpectating()
	local phase = read("Phase")
	local live = phase ~= "Intermission" and not racing()
	if live then
		if not watched or not watched:HasTag(RACER_TAG) then
			watchNext()
		end
		-- Respawning points the camera back at the player's own character.
		local camera = Workspace.CurrentCamera
		local subject = watched and watched:FindFirstChildOfClass("Humanoid")
		if camera and subject and camera.CameraSubject ~= subject then
			camera.CameraSubject = subject
		end
	elseif watched then
		watch(nil)
	end
end

local function lookDownCourse()
	local root = rootOf(player.Character)
	local camera = Workspace.CurrentCamera
	if root and camera then
		local head = root.Position + Vector3.new(0, 2, 0)
		camera.CFrame = CFrame.lookAt(head + Vector3.new(0, 5, 13), head + Vector3.new(0, 0, -12))
	end
end

-- Drawing

local lastPhase = ""
local wasRacing = false -- as the current phase began
local racersBefore = 0

local function render()
	local phase = read("Phase")
	local answers = {}
	for bay = 1, 4 do
		answers[bay] = read("Answer" .. bay) or ""
	end
	Hud.show({
		phase = phase,
		number = read("Number") or 0,
		prompt = read("Prompt") or "",
		flag = read("Flag") or "",
		topic = Config.Topics[read("Topic") or 1].name,
		answers = answers,
		correct = read("Correct") or 0,
		racersLeft = read("Standing") or 0,
		racing = racing(),
		headline = read("Headline") or "",
		detail = read("Detail") or "",
	})
	if phase == lastPhase then
		return
	end
	lastPhase = phase
	Hud.enterPhase(phase)
	Audio.music(
		if phase == "Intermission"
			then "Lobby"
			elseif phase == "Sprint" then "Sprint"
			elseif phase == "Winner" then nil
			else "Race"
	)
	Hud.setVerdict("")
	if phase == "Ready" then
		-- Let the server's teleport arrive before turning the camera.
		task.delay(0.15, lookDownCourse)
	elseif phase == "Sprint" then
		Audio.play("Go")
	elseif phase == "Question" then
		if read("Number") == 1 then
			Audio.play("Go")
		end
	elseif phase == "Reveal" then
		if wasRacing and racing() then
			Hud.setVerdict("You're safe!", Config.RightColor)
			Audio.play("Right")
		elseif wasRacing then
			Hud.setVerdict("You're out!", Config.WrongColor)
			Audio.play("Wrong")
		end
		if (read("Standing") or 0) < racersBefore then
			Audio.play("Fling")
		end
	elseif phase == "Winner" then
		Audio.play("Win")
		if racing() then
			Hud.setVerdict("You are the last one standing!", Config.BayColors[4])
		elseif wasRacing then
			Hud.setVerdict("So close!", Config.WrongColor)
		end
	end
	wasRacing = racing()
	racersBefore = read("Standing") or 0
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

Runner.start()
VolumePanel.start()
SoundBoard.start()

local lastSecond = 0
local wasFalling = false
RunService.RenderStepped:Connect(function(elapsed)
	Sky.update(elapsed)
	Runner.update(elapsed)
	updateSpectating()

	local phase = read("Phase")
	local left = math.max(0, (read("EndsAt") or 0) - Workspace:GetServerTimeNow())
	local second = math.ceil(left)
	if phase == "Question" or phase == "Sprint" then
		Hud.setClock(left, read("PhaseSeconds") or left)
		if second ~= lastSecond and second > 0 and second <= TICKING_FROM then
			Audio.play("Tick")
		end
	elseif phase == "Intermission" and left > 0 then
		Hud.setHeadline(`Next race in {second}`)
	elseif phase == "Ready" and left > 0 then
		Hud.setHeadline(tostring(second))
	end
	lastSecond = second

	-- The server puts fallen racers back; the splash is heard on the way down.
	local own = rootOf(player.Character)
	local falling = racing() and own ~= nil and own.Position.Y < Config.CatchY + 6
	if falling and not wasFalling then
		Audio.play("Splash")
	end
	wasFalling = falling

	local mine: number? = nil
	local others = {}
	for _, model in CollectionService:GetTagged(RACER_TAG) do
		local root = rootOf(model)
		if root then
			if model == player.Character then
				mine = Track.distance(root.Position)
			else
				table.insert(others, Track.distance(root.Position))
			end
		end
	end
	Hud.setProgress(mine, others)
end)
