--!strict
-- The line the course follows: it bends left and right over the water, climbs and dives. Every
-- stage starts and ends level and facing -Z, so its bays and question board stand straight.
-- A place on the course is `stage`, `x` to the right, `y` up, and `forward` along the line.
local Config = require(script.Parent:WaitForChild("Config") :: ModuleScript)

local Track = {}

type Node = { x: number, y: number, z: number, heading: number, pitch: number }
type Line = { nodes: { Node }, bends: { number } } -- a node for every stud; radians per zone

local lines: { [number]: Line } = {}

-- Shapes of a stage: how much of its sharpest bend each parkour zone turns by, to the right.
-- Each adds up to nothing.
local SHAPES = {
	{ 1, -1, -1, 1 }, -- out to one side, back across the valley
	{ 0.5, -1, 1, -0.5 }, -- a quick snake
	{ 1, -0.5, -1.2, 0.7 }, -- a long sweep
}
-- Height at the end of each zone. Climbs are gentle enough to jump up; dives may be steep.
local HILLS = {
	{ 6, 12, 6, 0 },
	{ 6, 0, 7, 0 },
	{ 0, 7, 13, 0 },
	{ 7, 13, 12, 0 },
}

-- Lays the line of a stage from `start`: `turns` in degrees and `heights` for each zone.
function Track.lay(stage: number, start: Vector3, turns: { number }, heights: { number })
	local nodes: { Node } = {}
	local bends = {}
	for zone, turn in turns do
		bends[zone] = math.rad(turn) / Config.ZoneLength
	end
	local x, z, heading = start.X, start.Z, 0
	for forward = 0, Config.StageLength do
		local along = (forward - Config.ZonesFrom) / Config.ZoneLength
		local zone = math.floor(along) + 1
		local y, slope = 0, 0
		if zone >= 1 and zone <= #heights then
			local share = along % 1
			local low = if zone == 1 then 0 else heights[zone - 1]
			local rise = heights[zone] - low
			y = low + rise * share * share * (3 - 2 * share)
			slope = rise * 6 * share * (1 - share) / Config.ZoneLength
		end
		nodes[forward + 1] =
			{ x = x, y = start.Y + y, z = z, heading = heading, pitch = math.atan(slope) }
		local bend = bends[zone] or 0
		x += math.sin(heading + bend / 2)
		z -= math.cos(heading + bend / 2)
		heading += bend
	end
	lines[stage] = { nodes = nodes, bends = bends }
end

do
	local start = Vector3.new(0, Config.FloorY, 0)
	for stage = 1, Config.Stages do
		local shape = SHAPES[(stage - 1) % #SHAPES + 1]
		-- Always lean back towards the middle of the valley.
		local side = if start.X > 1 then -1 elseif start.X < -1 or stage % 2 == 1 then 1 else -1
		local sharpest = Config.BendFirst
			+ (Config.BendLast - Config.BendFirst) * (stage - 1) / (Config.Stages - 1)
		local turns = {}
		for zone, share in shape do
			turns[zone] = share * side * sharpest
		end
		Track.lay(stage, start, turns, HILLS[(stage - 1) % #HILLS + 1])
		local last = lines[stage].nodes[Config.StageLength + 1]
		start = Vector3.new(last.x, Config.FloorY, last.z)
	end
end

-- A frame on the course: its look direction runs along the line and tilts with the slope.
function Track.frame(stage: number, x: number, y: number, forward: number): CFrame
	local nodes = lines[stage].nodes
	local held = math.clamp(forward, 0, Config.StageLength)
	local index = math.min(math.floor(held), Config.StageLength - 1)
	local from, to, share = nodes[index + 1], nodes[index + 2], held - index
	local function blend(a: number, b: number): number
		return a + (b - a) * share
	end
	return CFrame.new(blend(from.x, to.x), blend(from.y, to.y), blend(from.z, to.z))
		* CFrame.Angles(0, -blend(from.heading, to.heading), 0)
		* CFrame.Angles(blend(from.pitch, to.pitch), 0, 0)
		* CFrame.new(x, y, held - forward) -- before the start and past the end: straight on
end

function Track.at(stage: number, x: number, y: number, forward: number): Vector3
	return Track.frame(stage, x, y, forward).Position
end

-- How sharply the line bends at `forward`, in radians a stud; to the right is positive.
function Track.bend(stage: number, forward: number): number
	local zone = math.floor((forward - Config.ZonesFrom) / Config.ZoneLength) + 1
	return lines[stage].bends[zone] or 0
end

-- Where a position is on the course: its stage, how far into it, how far right of the line,
-- and how high above it.
function Track.locate(position: Vector3): (number, number, number, number)
	local stage = 1
	while stage < Config.Stages and position.Z <= lines[stage + 1].nodes[1].z do
		stage += 1
	end
	local nodes = lines[stage].nodes
	local best, nearest = 1, math.huge
	local function look(from: number, to: number, step: number)
		for index = math.max(from, 1), math.min(to, #nodes), step do
			local node = nodes[index]
			local away = (node.x - position.X) ^ 2 + (node.z - position.Z) ^ 2
			if away < nearest then
				best, nearest = index, away
			end
		end
	end
	look(1, #nodes, 6)
	look(best - 5, best + 5, 1)
	local node = nodes[best]
	local offset = position - Vector3.new(node.x, node.y, node.z)
	local ahead = Vector3.new(math.sin(node.heading), 0, -math.cos(node.heading))
	local right = Vector3.new(math.cos(node.heading), 0, math.sin(node.heading))
	return stage, best - 1 + offset:Dot(ahead), offset:Dot(right), offset.Y
end

-- How far along the whole course a position is, in studs.
function Track.distance(position: Vector3): number
	local stage, forward = Track.locate(position)
	return (stage - 1) * Config.StageLength + forward
end

-- How near the line of any stage from `first` to `last` comes to a position, seen from above.
function Track.clearance(position: Vector3, first: number, last: number): number
	local nearest = math.huge
	for stage = math.max(first, 1), math.min(last, Config.Stages) do
		for index = 1, #lines[stage].nodes, 5 do
			local node = lines[stage].nodes[index]
			local away = (node.x - position.X) ^ 2 + (node.z - position.Z) ^ 2
			nearest = math.min(nearest, away)
		end
	end
	return math.sqrt(nearest)
end

return Track
