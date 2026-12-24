--!strict
-- Bot contestants that fill up small servers. They play by the same rules as everyone else:
-- they run the parkour and are judged by the bay they stand in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Obstacles = require(script.Parent.Obstacles)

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

-- Players get this from their own game; see client/Runner.luau.
local function boostOnPads(model: Model, humanoid: Humanoid)
	local boosts = 0
	local function touched(other: BasePart)
		if not other:HasTag(Config.BoostTag) then
			return
		end
		boosts += 1
		local mine = boosts
		humanoid.WalkSpeed = Config.BoostSpeed
		task.delay(Config.BoostSeconds, function()
			if boosts == mine then
				humanoid.WalkSpeed = Config.RunSpeed
			end
		end)
	end
	for _, name in { "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg" } do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			limb.Touched:Connect(touched)
		end
	end
end

-- Makes a bot at `at`. Returns nil if Roblox could not build the character.
function Bots.create(index: number, at: CFrame): Model?
	local description = Instance.new("HumanoidDescription")
	local skin =
		Config.BayColors[(index - 1) % #Config.BayColors + 1]:Lerp(Color3.new(1, 1, 1), 0.35)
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
	humanoid.WalkSpeed = Config.RunSpeed
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)
	animate(humanoid)
	boostOnPads(model, humanoid)
	return model
end

-- The step nearest to a position.
local function nearestStep(steps: { Obstacles.Step }, position: Vector3): number
	local best, nearest = 1, math.huge
	for index, step in steps do
		local away = (step.to - position).Magnitude
		if away < nearest then
			best, nearest = index, away
		end
	end
	return best
end

-- Runs a bot down a stage: along `lane`, then on to `target`. After a fall it picks the lane up
-- again from where it was put, and it stops when `mayRun` turns false.
function Bots.run(model: Model, lane: { Obstacles.Step }, target: Vector3, mayRun: () -> boolean)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local steps = table.clone(lane)
	table.insert(steps, { to = target, jump = false })

	task.spawn(function()
		task.wait(0.2 + math.random() * 1.6)
		local index = 1
		while index <= #steps and mayRun() and humanoid.Health > 0 do
			local step = steps[index]
			while step.ready and not step.ready() and mayRun() and humanoid.Health > 0 do
				task.wait()
			end
			local began = os.clock()
			local arrived = false
			local jumped = false
			local before = root.Position
			while mayRun() and humanoid.Health > 0 do
				-- Sent back by a fall or a hot part.
				if (root.Position - before).Magnitude > 8 then
					break
				end
				before = root.Position
				humanoid:MoveTo(step.to)
				local offset = step.to - root.Position
				local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
				-- A jump asked for in the moment of landing is ignored, so ask until it happens.
				if step.jump and not jumped then
					humanoid.Jump = true
					jumped = not grounded
				end
				local landed = not step.jump or (jumped and grounded)
				-- After a jump, close is enough: stopping would cost the run-up for the next one.
				local near = if step.jump then 3 else 1.5
				if Vector3.new(offset.X, 0, offset.Z).Magnitude < near and landed then
					arrived = true
					break
				end
				-- Sent back after a fall, or stuck.
				if offset.Magnitude > 70 or os.clock() - began > 3 then
					break
				end
				task.wait()
			end
			if arrived then
				index += 1
			else
				task.wait(0.2)
				index = nearestStep(steps, root.Position)
			end
		end
	end)
end

-- Which bay a bot goes for.
function Bots.guess(answer: number, difficulty: number): number
	if math.random() > Config.BotAccuracy[difficulty] then
		return (answer - 1 + math.random(1, 3)) % 4 + 1
	end
	return answer
end

return Bots
