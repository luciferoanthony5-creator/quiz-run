--!strict
-- Bot contestants that fill up small servers. They play by the same rules as everyone else:
-- they walk to a pad and are judged by where they stand.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

local NAMES = { "Ada", "Bolt", "Clover", "Dash", "Echo", "Fig", "Gizmo", "Hex", "Iris", "Jolt" }
local RUN_ANIMATION = "rbxassetid://507767714"
local IDLE_ANIMATION = "rbxassetid://507766388"

local Bots = {}

local function animate(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function track(id: string): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local made = (animator :: Animator):LoadAnimation(animation)
		made.Looped = true
		return made
	end
	local run, idle = track(RUN_ANIMATION), track(IDLE_ANIMATION)
	idle:Play()
	humanoid.Running:Connect(function(speed)
		if speed > 1 and not run.IsPlaying then
			run:Play(0.15)
		elseif speed <= 1 and run.IsPlaying then
			run:Stop(0.15)
		end
	end)
end

-- Makes a bot at `at`. Returns nil if Roblox could not build the character.
function Bots.create(index: number, at: CFrame): Model?
	local description = Instance.new("HumanoidDescription")
	local skin =
		Config.PadColors[(index - 1) % #Config.PadColors + 1]:Lerp(Color3.new(1, 1, 1), 0.35)
	for _, limb in { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		(description :: any)[limb .. "Color"] = skin
	end
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn(`[Bots] Could not make a bot: {result}`)
		return nil
	end
	local model = result :: Model
	local name = NAMES[(index - 1) % #NAMES + 1]
	model.Name = if index > #NAMES then `Bot {name} {index}` else `Bot {name}`
	model:PivotTo(at)
	model.Parent = Workspace
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = model.Name
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)
	animate(humanoid)
	return model
end

-- Sends a bot to answer: it thinks, picks a pad and walks there by its bridge. `mayWalk` is
-- asked before every step, so the bot stops when time is up.
function Bots.answer(model: Model, answer: number, difficulty: number, mayWalk: () -> boolean)
	local pad = answer
	if math.random() > Config.BotAccuracy[difficulty] then
		pad = (answer - 1 + math.random(1, 3)) % 4 + 1
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local direction, center = Config.padDirection(pad), Config.padCenter(pad)
	local reach = Config.PadRadius * 0.6
	local steps = {
		direction * (Config.StartRadius - 2) + Vector3.new(0, Config.FloorY, 0),
		direction * (Config.PadDistance - Config.PadRadius + 3) + Vector3.new(0, Config.FloorY, 0),
		center + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1) * reach,
	}
	task.spawn(function()
		task.wait(0.4 + math.random() * 2.2)
		for _, step in steps do
			if not mayWalk() then
				return
			end
			humanoid:MoveTo(step)
			humanoid.MoveToFinished:Wait()
		end
	end)
end

return Bots
