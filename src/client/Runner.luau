--!strict
-- What the course does to this player: boost pads speed them up, cracked tiles fall behind
-- them, and the view widens with speed. It runs here, not on the server, so that it answers at
-- once and one player's falling tile stays solid for everybody else.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Audio = require(script.Parent.Audio)

local VIEW = 70
local VIEW_WIDER = 16 -- added at boost speed
local FALL = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local Runner = {}

local player = Players.LocalPlayer
local boosts = 0
local falling: { [BasePart]: boolean } = {}

local function mine(hit: BasePart): Humanoid?
	local character = player.Character
	if character and hit:IsDescendantOf(character) then
		return character:FindFirstChildOfClass("Humanoid")
	end
	return nil
end

local function boost(humanoid: Humanoid)
	if humanoid.WalkSpeed < Config.BoostSpeed then
		Audio.play("Boost")
	end
	boosts += 1
	local this = boosts
	humanoid.WalkSpeed = Config.BoostSpeed
	task.delay(Config.BoostSeconds, function()
		if boosts == this then
			humanoid.WalkSpeed = Config.RunSpeed
		end
	end)
end

local function crumble(tile: BasePart)
	falling[tile] = true
	local color, frame = tile.Color, tile.CFrame
	tile.Color = color:Lerp(Config.WrongColor, 0.45)
	task.wait(Config.CrumbleSeconds)
	Audio.play("Crumble")
	tile.CanCollide = false
	TweenService:Create(tile, FALL, { CFrame = frame - Vector3.new(0, 22, 0), Transparency = 1 })
		:Play()
	local under = tile:FindFirstChild("Under")
	if under and under:IsA("BasePart") then
		under.Transparency = 1
	end
	task.wait(Config.CrumbleBackSeconds)
	-- The tag is gone if the server has dropped this lane for good.
	if tile.Parent and tile:HasTag(Config.CrumbleTag) then
		tile.CFrame, tile.Color = frame, color
		tile.Transparency, tile.CanCollide = 0, true
		if under and under:IsA("BasePart") then
			under.Transparency = 0
		end
	end
	falling[tile] = nil
end

local function each(tag: string, use: (BasePart) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(item)
		use(item :: BasePart)
	end)
	for _, item in CollectionService:GetTagged(tag) do
		use(item :: BasePart)
	end
end

function Runner.start()
	each(Config.BoostTag, function(pad)
		pad.Touched:Connect(function(hit)
			local humanoid = mine(hit)
			if humanoid then
				boost(humanoid)
			end
		end)
	end)
	each(Config.CrumbleTag, function(tile)
		tile.Touched:Connect(function(hit)
			if not falling[tile] and mine(hit) then
				crumble(tile)
			end
		end)
	end)
end

-- Widens the view with the speed of whoever the camera follows.
function Runner.update(elapsed: number)
	local camera = Workspace.CurrentCamera
	local subject = camera and camera.CameraSubject
	if not camera or not subject or not subject:IsA("Humanoid") or not subject.RootPart then
		return
	end
	local velocity = subject.RootPart.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local wider = math.clamp(speed / Config.BoostSpeed, 0, 1) ^ 2 * VIEW_WIDER
	camera.FieldOfView += (VIEW + wider - camera.FieldOfView) * (1 - math.exp(-elapsed * 6))
end

return Runner
