--!strict
-- Small part-making helpers shared by the course builders.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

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

-- A slab of walkable ground across the course, with a thick earth side.
function Parts.ground(
	parent: Instance,
	stage: number,
	width: number,
	from: number,
	to: number,
	theme: Config.Theme
)
	local middle, length = (from + to) / 2, to - from
	local top = Parts.block(
		parent,
		Vector3.new(width, 3, length),
		Config.at(stage, 0, -1.5, middle),
		theme.ground
	)
	top.Name = "Ground"
	local earth = Parts.block(
		parent,
		Vector3.new(width - 1, 12, length - 1),
		Config.at(stage, 0, -9, middle),
		theme.cliff
	)
	earth.Name = "Earth"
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
		Config.at(stage, x, -1.5, middle),
		color
	)
	top.Name = "Island"
	Parts.block(
		parent,
		Vector3.new(Config.BayWidth - 3, 12, length - 1),
		Config.at(stage, x, -9, middle),
		theme.cliff
	).Name =
		"Earth"
	return top
end

return Parts
