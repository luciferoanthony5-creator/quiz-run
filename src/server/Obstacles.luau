--!strict
-- Parkour segments. Each one spans a gap in one lane and returns the steps a bot takes
-- through it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Parts = require(script.Parent.Parts)

export type Step = { to: Vector3, jump: boolean }
type Lane = { Step }

local Obstacles = {}

Obstacles.LaneX = { -12, 12 }
Obstacles.HotTag = "Hot" -- touching a part with this tag sends the racer back

local HOT = Color3.fromRGB(255, 64, 56)

type Segment = {
	parent: Instance,
	stage: number,
	from: number,
	length: number,
	laneX: number,
	hard: boolean,
	color: Color3, -- of what the racers stand on
	theme: Config.Theme,
}
type Kind = (Segment) -> Lane
-- `shared` holds one lane for each entry of LaneX, `answers` one for each answer.
-- `floors` holds the folder with everything standing in each answer lane, and `fate` is what
-- a wrong lane does when the answer shows: its floor drops, or it burns whoever touches it.
export type Fate = "Drop" | "Burn"
export type Built = { shared: { Lane }, answers: { Lane }, floors: { Folder }, fate: Fate }

local function platform(
	segment: Segment,
	x: number,
	top: number,
	forward: number,
	size: Vector2
): Part
	local center = Config.at(segment.stage, x, top - 1.5, forward)
	local base = Parts.block(segment.parent, Vector3.new(size.X, 3, size.Y), center, segment.color)
	base.Name = "Platform"
	-- A darker foot under each stone gives it an outline, as in low-poly art.
	local foot = Parts.block(
		segment.parent,
		Vector3.new(size.X - 1, 9, size.Y - 1),
		center - Vector3.new(0, 6, 0),
		segment.theme.cliff
	)
	foot.Name = "Foot"
	return base
end

-- Stones laid out with equal gaps. `rises` lists their heights.
local function stones(
	segment: Segment,
	rises: { number },
	depth: number,
	width: number,
	sway: number
): Lane
	local lane: Lane = {}
	local gap = (segment.length - #rises * depth) / (#rises + 1)
	local x, edge = segment.laneX, segment.from
	for index, rise in rises do
		local nextX = segment.laneX + (if index % 2 == 0 then sway else -sway)
		local center = edge + gap + depth / 2
		platform(segment, nextX, rise, center, Vector2.new(width, depth))
		-- Run to the edge being left, then jump.
		local before = if index == 1 then 0 else rises[index - 1]
		table.insert(lane, { to = Config.at(segment.stage, x, before, edge - 2), jump = false })
		table.insert(
			lane,
			{ to = Config.at(segment.stage, nextX, rise, center - 0.5), jump = true }
		)
		x, edge = nextX, center + depth / 2
	end
	table.insert(lane, { to = Config.at(segment.stage, x, rises[#rises], edge - 2), jump = false })
	table.insert(lane, {
		to = Config.at(segment.stage, segment.laneX, 0, segment.from + segment.length + 3),
		jump = true,
	})
	return lane
end

local HURDLES = 4 -- index into KINDS
local KINDS: { Kind } = {
	-- Hops: flat stones, zigzag
	function(segment)
		if segment.hard then
			return stones(segment, { 0, 0 }, 5, 5, 2.5)
		end
		return stones(segment, { 0, 0 }, 7.5, 9, 3)
	end,
	-- Steps: up and over
	function(segment)
		local rise = if segment.hard then 4 else 3
		return stones(segment, { rise, rise * 2, rise }, 6, if segment.hard then 6 else 9, 0)
	end,
	-- Beam: a long thin plank
	function(segment)
		local middle = segment.from + segment.length / 2
		local width = if segment.hard then 2 else 3
		platform(segment, segment.laneX, 0, middle, Vector2.new(width, segment.length))
		return {
			{ to = Config.at(segment.stage, segment.laneX, 0, segment.from - 3), jump = false },
			{ to = Config.at(segment.stage, segment.laneX, 0, middle), jump = false },
			{
				to = Config.at(segment.stage, segment.laneX, 0, segment.from + segment.length + 2),
				jump = false,
			},
		}
	end,
	-- Hurdles: jump the hot bars
	function(segment)
		local lane: Lane = {}
		local middle = segment.from + segment.length / 2
		platform(segment, segment.laneX, 0, middle, Vector2.new(11, segment.length))
		local height = if segment.hard then 3 else 2.2
		for _, forward in { 9, segment.length - 6 } do
			local at = segment.from + forward
			local bar = Parts.block(
				segment.parent,
				Vector3.new(11, height, 1),
				Config.at(segment.stage, segment.laneX, height / 2, at),
				HOT
			)
			bar.Name = "HotBar"
			bar.Material = Enum.Material.Neon
			bar:AddTag(Obstacles.HotTag)
			table.insert(
				lane,
				{ to = Config.at(segment.stage, segment.laneX, 0, at - 5), jump = false }
			)
			table.insert(
				lane,
				{ to = Config.at(segment.stage, segment.laneX, 0, at + 5), jump = true }
			)
		end
		return lane
	end,
}

-- Builds a stage's parkour. Lanes of the same stage always hold the same obstacles, so no
-- answer is easier to reach than another.
function Obstacles.build(
	parent: Instance,
	stage: number,
	theme: Config.Theme,
	random: Random
): Built
	local order = { 1, 2, 3, 4 }
	random:Shuffle(order)
	local length = Config.SegmentLength

	-- One lane made of a segment at each start, using the kinds in order.
	local function lane(
		home: Instance,
		laneX: number,
		color: Color3,
		starts: { number },
		firstKind: number
	): Lane
		local steps: Lane = {}
		for index, from in starts do
			local added = KINDS[order[firstKind + index - 1]]({
				parent = home,
				stage = stage,
				from = from,
				length = length,
				laneX = laneX,
				hard = stage >= Config.HardParkourFromStage,
				color = color,
				theme = theme,
			})
			table.move(added, 1, #added, #steps + 1, steps)
		end
		return steps
	end

	local built: Built = {
		shared = {},
		answers = {},
		floors = {},
		-- Lanes with hot bars burn; the rest fall away.
		fate = if order[3] == HURDLES then "Burn" else "Drop",
	}
	Parts.ground(parent, stage, 42, Config.RestFrom, Config.SecondFrom, theme)
	Parts.ground(parent, stage, Config.CourseWidth, Config.ForkFrom, Config.LanesFrom, theme)
	local regular = { Config.ParkourFrom, Config.SecondFrom }
	local last = stage == Config.Stages
	if last then
		table.insert(regular, Config.LanesFrom)
	end
	for index, laneX in Obstacles.LaneX do
		built.shared[index] = lane(parent, laneX, theme.stone, regular, 1)
	end
	if last then
		return built
	end

	for bay, color in Config.BayColors do
		local floor = Instance.new("Folder")
		floor.Name = "Lane" .. Config.Letters[bay]
		floor.Parent = parent
		built.floors[bay] = floor
		built.answers[bay] = lane(floor, Config.bayX(bay), color, { Config.LanesFrom }, 3)
	end
	return built
end

return Obstacles
