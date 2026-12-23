--!strict
-- Builds the arena in code and runs its moving parts: answer signs, glass walls, dropping
-- floors and the winner's podium.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local FLOOR_THICKNESS = 3
local WALL_HEIGHT = 18
local WALL_SEGMENTS = 20
local PODIUM_HEIGHT = 6
local START_COLOR = Color3.fromRGB(74, 66, 128)
local BRIDGE_COLOR = Color3.fromRGB(110, 100, 170)
local STAND_COLOR = Color3.fromRGB(48, 42, 88)
-- Discs are cylinders, whose axis is X; this stands them upright.
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

type Floor = { part: BasePart, pad: number?, color: Color3, home: CFrame }

local Arena = {}

local root = Instance.new("Folder")
local floors: { Floor } = {}
local walls: { BasePart } = {}
local padLabels: { TextLabel } = {}
local boardLabels: { TextLabel } = {}
local boardPrompt: TextLabel
local podium: BasePart
local confetti: ParticleEmitter
local running: { Tween } = {}

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.Size = size
	made.CFrame = cframe
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = root
	return made
end

local function disc(name: string, radius: number, top: Vector3, thickness: number, color: Color3)
	local cframe = CFrame.new(top - Vector3.new(0, thickness / 2, 0)) * UPRIGHT
	local made = part(name, Vector3.new(thickness, radius * 2, radius * 2), cframe, color)
	made.Shape = Enum.PartType.Cylinder
	return made
end

local function addFloor(made: BasePart, pad: number?)
	table.insert(floors, { part = made, pad = pad, color = made.Color, home = made.CFrame })
end

local function label(parent: Instance, size: UDim2, position: UDim2, color: Color3): TextLabel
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

local function buildPad(pad: number)
	local color = Config.PadColors[pad]
	local center = Config.padCenter(pad)
	local direction = Config.padDirection(pad)

	addFloor(
		disc("Pad" .. Config.Letters[pad], Config.PadRadius, center, FLOOR_THICKNESS, color),
		pad
	)

	-- The bridge tucks under both discs a little, so no gap opens at the round edges.
	local near = Config.StartRadius - 1
	local far = Config.PadDistance - Config.PadRadius + 1
	local middle = direction * ((near + far) / 2)
		+ Vector3.new(0, Config.FloorY - FLOOR_THICKNESS / 2 - 0.05, 0)
	local size = Vector3.new(Config.BridgeWidth, FLOOR_THICKNESS, far - near)
	addFloor(part("Bridge", size, CFrame.lookAlong(middle, direction), BRIDGE_COLOR))

	local wallRadius = Config.PadRadius + 0.5
	local width = 2 * wallRadius * math.tan(math.pi / WALL_SEGMENTS) + 0.2
	for segment = 1, WALL_SEGMENTS do
		local wall = part(
			"Wall",
			Vector3.new(width, WALL_HEIGHT, 1),
			CFrame.new(center + Vector3.new(0, WALL_HEIGHT / 2, 0))
				* CFrame.Angles(0, segment * 2 * math.pi / WALL_SEGMENTS, 0)
				* CFrame.new(0, 0, wallRadius),
			color
		)
		wall.Material = Enum.Material.Glass
		wall.Transparency = 1
		wall.CanCollide = false
		wall.CastShadow = false
		table.insert(walls, wall)
	end

	-- The sign hangs from its own anchor, so it stays up when the floor drops.
	local anchor = part("Sign", Vector3.one, CFrame.new(center + Vector3.new(0, 14, 0)), color)
	anchor.Transparency = 1
	anchor.CanCollide = false
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(22, 9)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 400
	billboard.Parent = anchor
	local letter = label(billboard, UDim2.fromScale(1, 0.55), UDim2.fromScale(0, 0), color)
	letter.Text = Config.Letters[pad]
	local answer =
		label(billboard, UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0.56), Color3.new(1, 1, 1))
	for _, text in { letter, answer } do
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromRGB(22, 18, 48)
		stroke.Parent = text
	end
	padLabels[pad] = answer
end

local function buildBoard()
	local size = Vector3.new(110, 40, 2)
	local at = CFrame.new(0, Config.FloorY + 42, -112)
	local board = part("Board", size, at, Color3.fromRGB(24, 20, 52))
	local frame = part(
		"BoardFrame",
		size + Vector3.new(4, 4, -1),
		at * CFrame.new(0, 0, -1),
		Config.PadColors[4]
	)
	frame.Material = Enum.Material.Neon

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- +Z, toward the players
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 14
	gui.LightInfluence = 0
	gui.Parent = board
	boardPrompt =
		label(gui, UDim2.fromScale(0.94, 0.42), UDim2.fromScale(0.03, 0.05), Color3.new(1, 1, 1))
	for pad = 1, 4 do
		local column, row = (pad - 1) % 2, math.floor((pad - 1) / 2)
		boardLabels[pad] = label(
			gui,
			UDim2.fromScale(0.45, 0.18),
			UDim2.fromScale(0.03 + column * 0.49, 0.54 + row * 0.21),
			Config.PadColors[pad]
		)
	end
end

-- The stand where everyone waits, and where the players who are out watch from.
local function buildLounge()
	local at = Config.LoungePosition
	local width, depth = 96, 30
	part("Stand", Vector3.new(width, 2, depth), CFrame.new(at - Vector3.new(0, 1, 0)), STAND_COLOR)
	local trim = part(
		"StandTrim",
		Vector3.new(width, 1, 1),
		CFrame.new(at + Vector3.new(0, 0.5, -depth / 2)),
		Config.PadColors[1]
	)
	trim.Material = Enum.Material.Neon

	for _, side in
		{
			{ Vector3.new(width, 40, 1), Vector3.new(0, 20, -depth / 2 - 0.5) },
			{ Vector3.new(width, 40, 1), Vector3.new(0, 20, depth / 2 + 0.5) },
			{ Vector3.new(1, 40, depth), Vector3.new(-width / 2 - 0.5, 20, 0) },
			{ Vector3.new(1, 40, depth), Vector3.new(width / 2 + 0.5, 20, 0) },
		}
	do
		local barrier = part("Barrier", side[1], CFrame.new(at + side[2]), STAND_COLOR)
		barrier.Transparency = 1
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(60, 1, 14)
	spawn.CFrame = CFrame.new(at - Vector3.new(0, 0.45, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
end

local function buildPodium()
	podium = disc(
		"Podium",
		6,
		Vector3.new(0, Config.FloorY - FLOOR_THICKNESS - 1, 0),
		PODIUM_HEIGHT,
		Config.PadColors[4]
	)
	podium.Material = Enum.Material.Neon
	local source =
		part("Confetti", Vector3.new(50, 1, 50), CFrame.new(0, Config.FloorY + 45, 0), START_COLOR)
	source.Transparency = 1
	source.CanCollide = false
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
		ColorSequenceKeypoint.new(0, Config.PadColors[1]),
		ColorSequenceKeypoint.new(0.35, Config.PadColors[4]),
		ColorSequenceKeypoint.new(0.7, Config.PadColors[3]),
		ColorSequenceKeypoint.new(1, Config.PadColors[2]),
	})
	confetti.Parent = source
end

function Arena.build()
	root.Name = "Arena"
	root.Parent = Workspace

	addFloor(
		disc(
			"Start",
			Config.StartRadius,
			Vector3.new(0, Config.FloorY, 0),
			FLOOR_THICKNESS,
			START_COLOR
		)
	)
	for pad = 1, #Config.PadAngles do
		buildPad(pad)
	end
	buildBoard()
	buildLounge()
	buildPodium()

	local pit =
		part("Pit", Vector3.new(600, 1, 600), CFrame.new(0, -20, -20), Color3.fromRGB(255, 70, 110))
	pit.Material = Enum.Material.Neon
	pit.CanCollide = false
end

local function tween(
	target: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle
)
	local made =
		TweenService:Create(target, TweenInfo.new(seconds, style, Enum.EasingDirection.In), goal)
	table.insert(running, made)
	made:Play()
end

-- Puts every floor back and clears the signs.
function Arena.reset()
	for _, one in running do
		one:Cancel()
	end
	table.clear(running)
	for _, floor in floors do
		floor.part.CFrame = floor.home
		floor.part.Color = floor.color
		floor.part.Material = Enum.Material.SmoothPlastic
		floor.part.Transparency = 0
		floor.part.CanCollide = true
	end
	podium.Position = Vector3.new(0, Config.FloorY - FLOOR_THICKNESS - 1 - PODIUM_HEIGHT / 2, 0)
	confetti.Enabled = false
	Arena.setWalls(false)
	Arena.showQuestion("", { "", "", "", "" })
end

function Arena.showQuestion(prompt: string, choices: { string })
	boardPrompt.Text = prompt
	for pad, choice in choices do
		padLabels[pad].Text = choice
		boardLabels[pad].Text = if choice == "" then "" else `{Config.Letters[pad]}: {choice}`
	end
end

-- Glass walls close every pad off, so nobody changes their answer after time is up.
function Arena.setWalls(up: boolean)
	for _, wall in walls do
		wall.CanCollide = up
		wall.Transparency = if up then 0.7 else 1
	end
end

function Arena.reveal(answer: number)
	for _, floor in floors do
		if floor.pad then
			floor.part.Color = if floor.pad == answer then Config.RightColor else Config.WrongColor
			floor.part.Material = Enum.Material.Neon
		end
	end
end

-- Drops everything except the right pad.
function Arena.drop(answer: number)
	for _, floor in floors do
		if floor.pad ~= answer then
			floor.part.CanCollide = false
			tween(
				floor.part,
				1,
				{ CFrame = floor.home - Vector3.new(0, 45, 0), Transparency = 1 },
				Enum.EasingStyle.Quad
			)
		end
	end
end

-- Raises the podium and starts the confetti. Returns where the winner stands.
function Arena.celebrate(): CFrame
	podium.Position = Vector3.new(0, Config.FloorY + PODIUM_HEIGHT / 2, 0)
	confetti.Enabled = true
	-- Facing the stand, where the others watch from.
	return CFrame.new(0, Config.FloorY + PODIUM_HEIGHT + 4, 0) * CFrame.Angles(0, math.pi, 0)
end

-- Starting places in rings on the start platform, facing the pads.
function Arena.startSpot(index: number): CFrame
	local ring = math.floor((index - 1) / 10)
	local radius = math.min(9 + ring * 4.5, Config.StartRadius - 3)
	local angle = (index - 1) * 2 * math.pi / 10 + ring * 0.3
	return CFrame.new(math.sin(angle) * radius, Config.FloorY + 4, math.cos(angle) * radius)
end

function Arena.loungeSpot(): CFrame
	local offset = Vector3.new(math.random(-28, 28), 4, math.random(-6, 6))
	return CFrame.new(Config.LoungePosition + offset)
end

-- Players and bots pass through each other, so nobody can block a bridge.
function Arena.ghost(model: Model)
	local function set(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = "Contestants"
		end
	end
	for _, item in model:GetDescendants() do
		set(item)
	end
	model.DescendantAdded:Connect(set)
end

function Arena.watchCharacters()
	local PhysicsService = game:GetService("PhysicsService")
	PhysicsService:RegisterCollisionGroup("Contestants")
	PhysicsService:CollisionGroupSetCollidable("Contestants", "Contestants", false)
	local function added(player: Player)
		player.CharacterAdded:Connect(Arena.ghost)
		if player.Character then
			Arena.ghost(player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
end

return Arena
