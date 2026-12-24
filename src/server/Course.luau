--!strict
-- Builds the whole course in code and runs its moving parts: the start gate, the answer
-- bays, their gates, and the finish.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Flag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Flag") :: ModuleScript)
local Kit = require(script.Parent.Kit)
local Obstacles = require(script.Parent.Obstacles)
local Parts = require(script.Parent.Parts)
local Questions = require(script.Parent.Questions)
local Scenery = require(script.Parent.Scenery)

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local INK = Color3.fromRGB(30, 26, 60)
local WHITE = Color3.new(1, 1, 1)
local GATE_HEIGHT = 15
local DROP_SECONDS = 1 -- finished well before the next reset puts the floors back
local SEED = 20261223 -- the same scenery every time; the parkour changes every race

type Bay = { floor: BasePart, gate: BasePart, answers: { TextLabel } }
type Board = { prompt: TextLabel, flag: Frame }
type Stage = {
	bays: { Bay },
	walls: { BasePart }, -- close around the bays when time runs out
	board: Board?,
	parkour: Obstacles.Built?, -- built anew for every race
}

local Course = {}

local root = Instance.new("Folder")
local stages: { Stage } = {}
local startGate: BasePart
local confetti: ParticleEmitter
-- How each part of a wrong lane looked before it dropped or burned.
local undo: { () -> () } = {}
local voteLabels: { TextLabel } = {}

local function text(parent: Instance, size: UDim2, position: UDim2, color: Color3): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Size = size
	made.Position = position
	made.FontFace = FONT
	made.TextColor3 = color
	made.TextScaled = true
	made.Text = ""
	made.Parent = parent
	return made
end

local function face(part: BasePart, normal: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = normal
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = part
	return gui
end

-- `clear` glass is for gates that close between a racer and their camera.
local function setGate(gate: BasePart, closed: boolean, clear: boolean?)
	gate.CanCollide = closed
	gate.Transparency = if not closed then 1 elseif clear then 0.88 else 0.45
end

local function buildBays(parent: Instance, stage: number, theme: Config.Theme): Stage
	local made: Stage = { bays = {}, walls = {}, board = nil, parkour = nil }
	local length = Config.BaysTo - Config.BaysFrom
	local middle = (Config.BaysFrom + Config.BaysTo) / 2
	for bay = 1, 4 do
		local x, color = Config.bayX(bay), Config.BayColors[bay]
		local floor = Parts.island(parent, stage, x, Config.BaysFrom, Config.BaysTo, color, theme)
		floor.Name = "Bay" .. Config.Letters[bay]
		local letter = text(
			face(floor, Enum.NormalId.Top),
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0, 0),
			WHITE
		)
		letter.Text = Config.Letters[bay]
		letter.TextTransparency = 0.25

		local gate = Parts.block(
			parent,
			Vector3.new(Config.BayWidth, GATE_HEIGHT, 1),
			Config.at(stage, x, GATE_HEIGHT / 2, Config.BaysTo),
			color
		)
		gate.Name = "Gate"
		gate.Material = Enum.Material.Glass

		-- The answer hangs over the fork, where racers choose a lane, and again over the bay.
		local signs = {}
		for index, spot in { { 11, Config.LanesFrom + 1 }, { GATE_HEIGHT + 3, Config.BaysTo } } do
			local sign = Parts.block(
				parent,
				Vector3.new(Config.BayWidth - 0.6, 6, 1.4),
				Config.at(stage, x, spot[1], spot[2]),
				color
			)
			sign.Name = "Sign"
			sign.CanCollide = false
			local answer = text(
				face(sign, Enum.NormalId.Back),
				UDim2.fromScale(0.92, 0.84),
				UDim2.fromScale(0.04, 0.08),
				WHITE
			)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 5
			stroke.Color = INK
			stroke.Parent = answer
			signs[index] = answer
		end
		made.bays[bay] = { floor = floor, gate = gate, answers = signs }
	end
	for divider = 0, 4 do
		local wall = Parts.block(
			parent,
			Vector3.new(1, GATE_HEIGHT, length),
			Config.at(stage, (divider - 2) * Config.BayWidth, GATE_HEIGHT / 2, middle),
			WHITE
		)
		wall.Name = "Divider"
		wall.Material = Enum.Material.Glass
		table.insert(made.walls, wall)
	end
	local back = Parts.block(
		parent,
		Vector3.new(Config.CourseWidth + 2, GATE_HEIGHT, 1),
		Config.at(stage, 0, GATE_HEIGHT / 2, Config.BaysFrom),
		WHITE
	)
	back.Name = "BackGate"
	back.Material = Enum.Material.Glass
	table.insert(made.walls, back)

	local board = Parts.block(
		parent,
		Vector3.new(Config.CourseWidth + 6, 11, 2),
		Config.at(stage, 0, GATE_HEIGHT + 12.5, Config.BaysTo),
		INK
	)
	board.Name = "QuestionBoard"
	Parts.prop(
		parent,
		Vector3.new(Config.CourseWidth + 9, 14, 1),
		Config.at(stage, 0, GATE_HEIGHT + 12.5, Config.BaysTo + 0.8),
		theme.accent
	)
	for _, side in { -1, 1 } do
		Parts.prop(
			parent,
			Vector3.new(4, GATE_HEIGHT + 20, 4),
			Config.at(
				stage,
				side * (Config.CourseWidth / 2 + 3),
				(GATE_HEIGHT + 20) / 2,
				Config.BaysTo
			),
			theme.cliff
		)
	end
	local gui = face(board, Enum.NormalId.Back)
	local flag = Instance.new("Frame")
	flag.BackgroundTransparency = 1
	flag.Position = UDim2.fromScale(0.03, 0.1)
	flag.Size = UDim2.fromScale(0.22, 0.8)
	flag.Parent = gui
	made.board = {
		prompt = text(gui, UDim2.fromScale(0.94, 0.8), UDim2.fromScale(0.03, 0.1), WHITE),
		flag = flag,
	}
	return made
end

local function buildFinish(parent: Instance, stage: number)
	for column = 0, 11 do
		for row = 0, 1 do
			local color = if (column + row) % 2 == 0 then WHITE else INK
			Parts.prop(
				parent,
				Vector3.new(5, 0.3, 4),
				Config.at(stage, (column - 5.5) * 5, 0.05, Config.FinishAt - 2 + row * 4),
				color
			)
		end
	end
	for index = 0, 11 do
		-- A rainbow arch over the line.
		local angle = math.rad(7.5 + index * 15)
		local at = Config.at(stage, math.cos(angle) * 31, math.sin(angle) * 31, Config.FinishAt)
		local arch = Parts.prop(
			parent,
			Vector3.new(4, 9, 4),
			CFrame.new(at) * CFrame.Angles(0, 0, angle),
			Color3.fromHSV(index / 12, 0.7, 1)
		)
		arch.Material = Enum.Material.Neon
	end
	local podium = Parts.block(
		parent,
		Vector3.new(12, 5, 12),
		Config.at(stage, 0, 2.5, Config.PodiumAt),
		Config.BayColors[4]
	)
	podium.Name = "Podium"
	Parts.block(parent, Vector3.new(18, 2, 18), Config.at(stage, 0, 1, Config.PodiumAt), WHITE)

	local source = Parts.prop(
		parent,
		Vector3.new(60, 1, 40),
		Config.at(stage, 0, 42, Config.PodiumAt - 6),
		WHITE
	)
	source.Transparency = 1
	confetti = Instance.new("ParticleEmitter")
	confetti.Enabled = false
	confetti.Rate = 220
	confetti.Lifetime = NumberRange.new(5, 7)
	confetti.Speed = NumberRange.new(8, 14)
	confetti.EmissionDirection = Enum.NormalId.Bottom
	confetti.SpreadAngle = Vector2.new(40, 40)
	confetti.Rotation = NumberRange.new(0, 360)
	confetti.RotSpeed = NumberRange.new(-200, 200)
	confetti.Size = NumberSequence.new(0.8)
	confetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Config.BayColors[1]),
		ColorSequenceKeypoint.new(0.35, Config.BayColors[4]),
		ColorSequenceKeypoint.new(0.7, Config.BayColors[3]),
		ColorSequenceKeypoint.new(1, Config.BayColors[2]),
	})
	confetti.Parent = source
end

-- The balcony behind the start line, where everyone waits between races.
local function buildLobby()
	local theme = Config.Themes[1]
	local at = Config.LobbyPosition
	local deck = Parts.block(root, Vector3.new(70, 4, 36), at - Vector3.new(0, 2, 0), theme.trunk)
	deck.Name = "Lobby"
	deck.Material = Enum.Material.WoodPlanks
	Parts.prop(root, Vector3.new(60, 40, 28), at - Vector3.new(0, 24, 0), theme.cliff)
	for _, side in
		{
			{ Vector3.new(70, 40, 1), Vector3.new(0, 20, -18.5) },
			{ Vector3.new(70, 40, 1), Vector3.new(0, 20, 18.5) },
			{ Vector3.new(1, 40, 36), Vector3.new(-35.5, 20, 0) },
			{ Vector3.new(1, 40, 36), Vector3.new(35.5, 20, 0) },
		}
	do
		local barrier = Parts.block(root, side[1], at + side[2], WHITE)
		barrier.Name = "Barrier"
		barrier.Transparency = 1
	end
	for post = 0, 10 do
		Parts.prop(
			root,
			Vector3.new(1, 4, 1),
			at + Vector3.new(-35 + post * 7, 2, -17.5),
			theme.stone
		)
	end
	Parts.prop(root, Vector3.new(71, 1, 1.4), at + Vector3.new(0, 4, -17.5), theme.stone)

	for topic, info in Config.Topics do
		local center = Config.topicPad(topic)
		local size = Vector3.new(Config.TopicPadSize.X, 0.6, Config.TopicPadSize.Y)
		local pad = Parts.block(root, size, center, info.color)
		pad.Name = "Vote" .. info.id
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromScale(9.5, 5)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 6, -3)
		billboard.LightInfluence = 0
		billboard.MaxDistance = 90
		billboard.Parent = pad
		local name = text(billboard, UDim2.fromScale(1, 0.6), UDim2.fromScale(0, 0), info.color)
		name.Text = info.name
		name.TextWrapped = true
		voteLabels[topic] =
			text(billboard, UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.62), WHITE)
		for _, one in { name, voteLabels[topic] } do
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = INK
			stroke.Parent = one
		end
	end

	-- Behind the pads, so nobody votes by accident.
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(50, 1, 12)
	spawn.CFrame = CFrame.new(at + Vector3.new(0, -0.45, 9))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
end

function Course.build()
	root.Name = "Course"
	root.Parent = Workspace
	local last = Config.Stages
	for stage = 1, last do
		local folder = Instance.new("Folder")
		folder.Name = "Stage" .. stage
		folder.Parent = root
		local theme = Config.theme(stage)
		Parts.ground(folder, stage, Config.CourseWidth, 0, Config.SegmentStarts[1], theme)
		for index = 2, #Config.SegmentStarts do
			Parts.ground(
				folder,
				stage,
				44,
				Config.Checkpoints[index],
				Config.SegmentStarts[index],
				theme
			)
		end
		Parts.ground(folder, stage, Config.CourseWidth, Config.ForkFrom, Config.LanesFrom, theme)
		local landing = if stage < last then Config.BaysTo - 0.5 else Config.BaysFrom
		Parts.ground(folder, stage, Config.CourseWidth, landing, Config.StageLength, theme)
		if stage < last then
			stages[stage] = buildBays(folder, stage, theme)
		else
			stages[stage] = { bays = {}, walls = {}, board = nil, parkour = nil }
			buildFinish(folder, stage)
		end
	end

	-- Ground behind the start line, and invisible walls along the course.
	Parts.ground(root, 1, Config.CourseWidth, -16, 0, Config.Themes[1])
	startGate = Parts.block(
		root,
		Vector3.new(Config.CourseWidth, 14, 1),
		Config.at(1, 0, 7, 8),
		Config.BayColors[4]
	)
	startGate.Name = "StartGate"
	startGate.Material = Enum.Material.Glass
	-- One wall a stage: a part cannot be longer than 2048 studs.
	for stage = 1, last do
		for _, side in { -1, 1 } do
			local wall = Parts.block(
				root,
				Vector3.new(1, 90, Config.StageLength + 40),
				Config.at(stage, side * (Config.CourseWidth / 2 + 0.5), 30, Config.StageLength / 2),
				WHITE
			)
			wall.Name = "SideWall"
			wall.Transparency = 1
		end
	end
	for _, forward in { -16.5, (last - 1) * Config.StageLength + Config.StageLength + 0.5 } do
		local wall = Parts.block(
			root,
			Vector3.new(Config.CourseWidth, 90, 1),
			Config.at(1, 0, 30, forward),
			WHITE
		)
		wall.Name = "EndWall"
		wall.Transparency = 1
	end
	buildLobby()

	PhysicsService:RegisterCollisionGroup("Racers")
	PhysicsService:CollisionGroupSetCollidable("Racers", "Racers", false)
	local function added(player: Player)
		player.CharacterAdded:Connect(Course.ghost)
		if player.Character then
			Course.ghost(player.Character)
		end
	end
	-- The models take a few seconds to arrive; the lobby does not wait for them.
	task.spawn(function()
		Kit.load()
		local random = Random.new(SEED)
		for stage = 1, last do
			local folder = root:FindFirstChild("Stage" .. stage) :: Folder
			Scenery.build(folder, stage, Config.theme(stage), random)
		end
	end)
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Course.reset()
end

-- Racers pass through each other, so nobody can block a beam or a bay.
function Course.ghost(model: Model)
	local function set(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = "Racers"
		end
	end
	for _, item in model:GetDescendants() do
		set(item)
	end
	model.DescendantAdded:Connect(set)
end

-- Lays new parkour, closes every gate and clears every sign, ready for a new race. The same
-- `seed` gives the same parkour.
function Course.reset(seed: number?)
	local random = if seed then Random.new(seed) else Random.new()
	confetti.Enabled = false
	setGate(startGate, true, true)
	for _, restore in undo do
		restore()
	end
	table.clear(undo)
	for number, stage in stages do
		local home = root:FindFirstChild("Stage" .. number) :: Folder
		local old = home:FindFirstChild("Parkour")
		if old then
			old:Destroy()
		end
		local folder = Instance.new("Folder")
		folder.Name = "Parkour"
		stage.parkour = Obstacles.build(folder, number, Config.theme(number), random)
		folder.Parent = home
		for index, bay in stage.bays do
			for _, answer in bay.answers do
				answer.Text = Config.Letters[index]
			end
			setGate(bay.gate, true)
		end
		for _, wall in stage.walls do
			setGate(wall, false)
		end
		if stage.board then
			Flag.draw(stage.board.flag, "")
			stage.board.prompt.Text = "?"
		end
	end
end

function Course.openStart()
	setGate(startGate, false)
end

function Course.showQuestion(stage: number, question: Questions.Question)
	local one = stages[stage]
	if one.board then
		local flagged = question.flag ~= ""
		Flag.draw(one.board.flag, question.flag)
		one.board.prompt.Text = question.prompt
		one.board.prompt.Position = UDim2.fromScale(if flagged then 0.28 else 0.03, 0.1)
		one.board.prompt.Size = UDim2.fromScale(if flagged then 0.69 else 0.94, 0.8)
	end
	for index, bay in one.bays do
		for _, answer in bay.answers do
			answer.Text = `{Config.Letters[index]}: {question.choices[index]}`
		end
	end
end

-- Shuts racers into the bays they chose.
function Course.lockBays(stage: number)
	for _, wall in stages[stage].walls do
		setGate(wall, true, true)
	end
end

-- Changes a floor part, remembering how to put it back.
local function change(part: BasePart, color: Color3, neon: boolean)
	local cframe, oldColor, material = part.CFrame, part.Color, part.Material
	local transparency, collides = part.Transparency, part.CanCollide
	table.insert(undo, function()
		part.CFrame, part.Color, part.Material = cframe, oldColor, material
		part.Transparency, part.CanCollide = transparency, collides
	end)
	part.Color = color
	if neon then
		part.Material = Enum.Material.Neon
	end
end

-- Shows the answer: the right bay turns green and opens the way on, and the wrong lanes drop
-- or burn. When `mercy` is set nobody was right, so the lanes stay as they are. Returns what
-- the wrong lanes did.
function Course.reveal(stage: number, answer: number, mercy: boolean): Obstacles.Fate
	local one = stages[stage]
	change(one.bays[answer].floor, Config.RightColor, true)
	setGate(one.bays[answer].gate, false)
	local parkour = one.parkour :: Obstacles.Built
	local fate = parkour.fate
	for bay, floor in parkour.floors do
		if bay == answer or mercy then
			continue
		end
		local parts = floor:GetDescendants()
		table.insert(parts, one.bays[bay].floor)
		for _, part in parts do
			if not part:IsA("BasePart") then
				continue
			end
			part:RemoveTag(Config.CrumbleTag)
			change(part, Config.WrongColor, fate == "Burn")
			if fate == "Drop" then
				part.CanCollide = false
				TweenService:Create(
					part,
					TweenInfo.new(DROP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = part.CFrame - Vector3.new(0, 45, 0), Transparency = 1 }
				):Play()
			end
		end
	end
	return fate
end

-- A bot's way through a stage: one lane of every regular segment, picked at random, then the
-- lane of `bay` if it has one.
function Course.route(stage: number, bay: number): { Obstacles.Step }
	local parkour = stages[stage].parkour :: Obstacles.Built
	local steps: { Obstacles.Step } = {}
	for _, lanes in parkour.shared do
		local lane = lanes[math.random(1, #lanes)]
		table.move(lane, 1, #lane, #steps + 1, steps)
	end
	local lane = parkour.answers[bay]
	if lane then
		table.move(lane, 1, #lane, #steps + 1, steps)
	end
	return steps
end

-- Shows how many players stand on each topic pad.
function Course.showVotes(votes: { number })
	for topic, count in votes do
		voteLabels[topic].Text = if count == 1 then "1 vote" else `{count} votes`
	end
end

-- Starting places in rows on the ground at the start of a stage, facing down the course.
function Course.startSpot(stage: number, index: number): CFrame
	local column = (index - 1) % 10
	local row = math.floor((index - 1) / 10) % 3
	return CFrame.new(Config.at(stage, (column - 4.5) * 5, 4, 5 - row * 3))
end

-- Where a racer who fell comes back: on the ground of the checkpoint, near where they were.
function Course.checkpointSpot(stage: number, checkpoint: number, x: number): CFrame
	if checkpoint == 1 then
		return Course.startSpot(stage, math.random(1, 10))
	end
	local forward = Config.Checkpoints[checkpoint] + 3
	return CFrame.new(Config.at(stage, math.clamp(x, -18, 18), 4, forward))
end

-- Starts the confetti. Returns where the winner stands, facing back down the course.
function Course.celebrate(): CFrame
	confetti.Enabled = true
	return CFrame.new(Config.at(Config.Stages, 0, 9, Config.PodiumAt))
		* CFrame.Angles(0, math.pi, 0)
end

function Course.lobbySpot(): CFrame
	return CFrame.new(
		Config.LobbyPosition + Vector3.new(math.random(-24, 24), 4, math.random(4, 14))
	)
end

return Course
