--!strict
-- Small part-making helpers shared by the course builders.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)

local Parts = {}

function Parts.block(parent: Instance, size: Vector3, at: Vector3 | CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.Size = size
	made.CFrame = if typeof(at) == "CFrame" then at else CFrame.new(at :: Vector3)
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

-- Scenery: never collides, is never touched and is skipped by raycasts.
function Parts.prop(parent: Instance, size: Vector3, at: Vector3 | CFrame, color: Color3): Part
	local made = Parts.block(parent, size, at, color)
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	return made
end

-- A slab of walkable ground across the course, with a thick earth side. Around a bend it is
-- made of short pieces, each long enough to close the outside of the bend.
function Parts.ground(
	parent: Instance,
	stage: number,
	width: number,
	from: number,
	to: number,
	theme: Config.Theme
)
	local bend = math.abs(Track.bend(stage, (from + to) / 2))
	local count = if bend > 0 then math.ceil((to - from) / 4) else 1
	local piece = (to - from) / count
	local length = piece * (1 + bend * width / 2)
	for index = 1, count do
		local middle = from + (index - 0.5) * piece
		local top = Parts.block(
			parent,
			Vector3.new(width, 3, length),
			Track.frame(stage, 0, -1.5, middle),
			theme.ground
		)
		top.Name = "Ground"
		Parts.pillar(
			parent,
			width - 1,
			length - 1,
			Track.frame(stage, 0, -2.5, middle),
			theme.cliff
		)
	end
end

-- A solid block from `top` down into the water, upright whatever the slope of `top`.
function Parts.pillar(
	parent: Instance,
	width: number,
	length: number,
	top: CFrame,
	color: Color3
): Part
	local height = math.max(1, top.Y - Config.WaterY + 2)
	local look = top.LookVector
	local made = Parts.block(
		parent,
		Vector3.new(math.max(width, 0.6), height, math.max(length, 0.6)),
		CFrame.lookAlong(
			top.Position - Vector3.new(0, height / 2, 0),
			Vector3.new(look.X, 0, look.Z)
		),
		color
	)
	made.Name = "Pillar"
	return made
end

-- A platform one answer lane wide.
function Parts.island(
	parent: Instance,
	stage: number,
	x: number,
	from: number,
	to: number,
	color: Color3,
	theme: Config.Theme
): Part
	local middle, length = (from + to) / 2, to - from
	local top = Parts.block(
		parent,
		Vector3.new(Config.BayWidth - 1.5, 3, length),
		Track.frame(stage, x, -1.5, middle),
		color
	)
	top.Name = "Island"
	Parts.pillar(
		parent,
		Config.BayWidth - 3,
		length - 1,
		Track.frame(stage, x, -2.5, middle),
		theme.cliff
	)
	return top
end

return Parts
