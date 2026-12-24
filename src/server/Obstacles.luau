--!strict
-- Parkour, in the spirit of the "Run" games: chunky blocks rising from the water, tunnels with
-- holes, crumbling floors and boosts. Each kind of segment spans a gap, along whatever bend and
-- slope the course has there, and returns the steps a bot takes over it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)
local Parts = require(script.Parent.Parts)

-- Go to `to`, jumping on the way if `jump`, once `ready` (if there is one) says so.
export type Step = { to: Vector3, jump: boolean, ready: (() -> boolean)? }
export type Lane = { Step }

local Obstacles = {}

Obstacles.LaneX = { -12, 12 }
Obstacles.HotTag = "Hot" -- touching a part with this tag sends the racer back

local HOT = Color3.fromRGB(255, 64, 56)
local CRACKED = Color3.fromRGB(196, 198, 208)
local PULSE_TAG = "Pulse"
local PULSE_SECONDS = 2.4 -- one laser cycle: off, a short warning, on
local PULSE_WARNING = 0.45
local PULSE_ON = 1

type Segment = {
	parent: Instance,
	stage: number,
	from: number,
	length: number,
	laneX: number,
	hard: number, -- from 0 to 1
	color: Color3, -- of what the racers stand on
	theme: Config.Theme,
	random: Random,
}
-- `from` is the first stage it appears in. A `hot` kind can burn whoever stands in it.
type Kind = { name: string, from: number, hot: boolean?, build: (Segment) -> Lane }

-- `shared` lists the regular segments in order, each with the lanes across it. `answers` has
-- one lane for each answer, `floors` the folder with everything standing in it, and `fate` is
-- what a wrong lane does when the answer shows: it drops, or burns whoever touches it.
export type Fate = "Drop" | "Burn"
export type Built = { shared: { { Lane } }, answers: { Lane }, floors: { Folder }, fate: Fate }

local function between(easy: number, hard: number, amount: number): number
	return easy + (hard - easy) * amount
end

-- How much longer a stud of the course's line is at `x`, beside the middle of the lane, than in
-- the middle: outside a bend there is more way to go.
local function stretch(segment: Segment, x: number): number
	local bend = Track.bend(segment.stage, segment.from + 1)
	return (1 - (segment.laneX + x) * bend) / (1 - segment.laneX * bend)
end

-- A frame in a segment: `x` from the middle of its lane, `forward` from its start, in studs as
-- the lane runs.
local function at(segment: Segment, x: number, y: number, forward: number): CFrame
	local perStud = 1 - segment.laneX * Track.bend(segment.stage, segment.from + 1)
	return Track.frame(segment.stage, segment.laneX + x, y, segment.from + forward / perStud)
end

-- A step of a bot's way through a segment.
local function go(
	segment: Segment,
	lane: Lane,
	x: number,
	forward: number,
	jump: boolean?,
	ready: (() -> boolean)?
)
	table.insert(
		lane,
		{ to = at(segment, x, 0, forward).Position, jump = jump == true, ready = ready }
	)
end

-- A block whose top is at height `top`, from `from` to `to` along the segment, standing on a
-- pillar in the water. `turn` twists it, in degrees: around, then sideways.
local function tile(
	segment: Segment,
	x: number,
	top: number,
	from: number,
	to: number,
	width: number,
	color: Color3?,
	turn: Vector2?
): Part
	-- Around a bend, a long tile is made of short pieces.
	local bends = Track.bend(segment.stage, segment.from + 1) ~= 0
	local count = if bends and not turn then math.max(1, math.floor((to - from) / 8)) else 1
	local piece = (to - from) / count
	local overlap = if count > 1 then 0.9 else 0
	local made: Part
	for index = 1, count do
		local middle = from + (index - 0.5) * piece
		local length = piece * stretch(segment, x) + overlap
		local frame = at(segment, x, top, middle)
		if turn then
			frame *= CFrame.Angles(0, math.rad(turn.X), 0) * CFrame.Angles(0, 0, math.rad(turn.Y))
		end
		made = Parts.block(
			segment.parent,
			Vector3.new(width, 2, length),
			frame * CFrame.new(0, -1, 0),
			color or segment.color
		)
		made.Name = "Tile"
		-- A tilted tile needs its pillar out of the way of its lower edge.
		local sunk = 1.6 + (if turn then math.sin(math.rad(math.abs(turn.Y))) * width / 2 else 0)
		Parts.pillar(
			made,
			width - 1,
			length - 1,
			frame * CFrame.new(0, -sunk, 0),
			segment.theme.cliff
		)
	end
	return made
end

-- Makes a tile fall soon after a racer steps on it. Each player's own game does that, so one
-- racer never takes the floor away from another. It floats: there is no pillar to hold it.
local function crumble(made: Part)
	local pillar = made:FindFirstChild("Pillar")
	if pillar then
		pillar:Destroy()
	end
	made.Color = CRACKED
	made.Material = Enum.Material.Slate
	made:AddTag(Config.CrumbleTag)
end

local function hot(segment: Segment, size: Vector3, center: CFrame): Part
	local made = Parts.block(segment.parent, size, center, HOT)
	made.Name = "Hot"
	made.Material = Enum.Material.Neon
	made:AddTag(Obstacles.HotTag)
	return made
end

-- Stones at the given heights with equal gaps, swaying left and right.
local function stones(
	segment: Segment,
	rises: { number },
	depth: number,
	width: number,
	sway: number
): Lane
	local lane: Lane = {}
	local gap = (segment.length - #rises * depth) / (#rises + 1)
	local x, edge = 0, 0
	for index, rise in rises do
		local nextX = if index % 2 == 0 then sway else -sway
		local from = edge + gap
		tile(segment, nextX, rise, from, from + depth, width)
		go(segment, lane, x, edge - 2)
		go(segment, lane, nextX, from + depth / 2, true)
		x, edge = nextX, from + depth
	end
	go(segment, lane, x, edge - 2)
	go(segment, lane, 0, segment.length + 3, true)
	return lane
end

-- Lane kinds: at most 13 wide, so they also fit in an answer lane.
local KINDS: { Kind } = {
	{
		name = "Hops",
		from = 1,
		build = function(segment)
			local gap, depth = between(8, 12, segment.hard), between(8, 5, segment.hard)
			local count = math.max(1, math.floor((segment.length - gap) / (depth + gap)))
			depth = (segment.length - (count + 1) * gap) / count
			local width = between(8, 5, segment.hard)
			return stones(segment, table.create(count, 0), depth, width, 2.5)
		end,
	},
	{
		name = "Steps",
		from = 1,
		build = function(segment)
			local rise = between(3, 3.9, segment.hard)
			local depth = math.min(between(7, 6, segment.hard), segment.length / 6)
			local width = between(8, 5, segment.hard)
			if segment.length > 50 then
				return stones(segment, { rise, rise * 2, rise * 3, rise * 1.5 }, depth, width, 0)
			end
			return stones(segment, { rise, rise * 2, rise }, depth, width, 0)
		end,
	},
	{
		-- Thin planks joined by small pads
		name = "Planks",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local count = math.round(segment.length / 15)
			local length = segment.length / count
			local width = between(3, 1.8, segment.hard)
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			for index = 0, count - 1 do
				local x = (if index % 2 == 0 then -3 else 3) * flip
				tile(segment, x, 0, index * length, (index + 1) * length, width)
				if index > 0 then
					tile(segment, 0, 0.1, index * length - 2, index * length + 2, 9)
				end
				go(segment, lane, x, index * length + (if index == 0 then -2 else 0))
				go(segment, lane, x, (index + 1) * length)
			end
			go(segment, lane, 0, segment.length + 3)
			return lane
		end,
	},
	{
		name = "Hurdles",
		from = 1,
		hot = true,
		build = function(segment)
			local lane: Lane = {}
			tile(segment, 0, 0, 0, segment.length, 11)
			local height = between(2.2, 3.4, segment.hard)
			local count = math.floor(segment.length / 15)
			for index = 1, count do
				local forward = (index - 0.5) * segment.length / count + 2
				hot(segment, Vector3.new(11, height, 1), at(segment, 0, height / 2, forward))
				go(segment, lane, 0, forward - 5)
				go(segment, lane, 0, forward + 5, true)
			end
			return lane
		end,
	},
	{
		-- Long narrow strips, left and right in turn
		name = "Zigzag",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local gap, width = between(2.5, 5, segment.hard), between(5, 3.8, segment.hard)
			local count = math.round(segment.length / 15)
			local length = (segment.length - (count + 1) * gap) / count
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			for index = 1, count do
				local from = index * gap + (index - 1) * length
				local x = (if index % 2 == 0 then 3.2 else -3.2) * flip
				tile(segment, x, 0, from, from + length, width)
				go(segment, lane, if index == 1 then x else -x, from - gap - 2)
				go(segment, lane, x, from + math.min(3, length / 2), true)
				if index == count then
					go(segment, lane, x, from + length - 2)
				end
			end
			go(segment, lane, 0, segment.length + 3, true)
			return lane
		end,
	},
	{
		-- Up a slope, then a long leap down
		name = "Ramp",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local gap, width = between(11, 16, segment.hard), between(9, 6, segment.hard)
			local run, rise = 13, 6
			local slope = math.atan2(rise, run)
			local length = math.sqrt(run * run + rise * rise)
			local ramp = Parts.block(
				segment.parent,
				Vector3.new(width, 1.5, length),
				at(segment, 0, rise / 2, run / 2)
					* CFrame.Angles(slope, 0, 0)
					* CFrame.new(0, -0.75, 0),
				segment.theme.accent
			)
			ramp.Name = "Ramp"
			go(segment, lane, 0, -2)
			go(segment, lane, 0, run - 2)
			if segment.length > run + gap then
				tile(segment, 0, 0, run + gap, segment.length, width)
			end
			go(segment, lane, 0, run + gap + 3, true)
			return lane
		end,
	},
	{
		-- Walls with a doorway, left and right in turn
		name = "Slalom",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local wide, door = 13, between(5, 3.6, segment.hard)
			tile(segment, 0, 0, 0, segment.length, wide)
			local count = math.floor(segment.length / between(12, 9, segment.hard))
			local side = if segment.random:NextNumber() < 0.5 then 1 else -1
			for index = 1, count do
				local forward = (index - 0.5) * segment.length / count
				local wall = Parts.block(
					segment.parent,
					Vector3.new(wide - door, 8, 1.4),
					at(segment, -side * door / 2, 4, forward),
					segment.theme.accent
				)
				wall.Name = "Wall"
				local x = side * (wide - door) / 2
				go(segment, lane, x, forward - 2.6)
				go(segment, lane, x, forward + 2.6)
				side = -side
			end
			go(segment, lane, 0, segment.length + 2)
			return lane
		end,
	},
	{
		-- Chunky blocks, each turned another way, a little higher or lower than the last
		name = "Blocks",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local gap, long = between(6, 9, segment.hard), between(11, 9, segment.hard)
			local count = math.max(1, math.floor((segment.length - gap) / (long + gap)))
			long = (segment.length - (count + 1) * gap) / count
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			local x, edge = 0, 0
			for index = 1, count do
				local from = edge + gap
				local nextX = flip * (if index % 2 == 0 then 1.8 else -1.8)
				local twist = flip
					* (if index % 2 == 0 then 1 else -1)
					* between(12, 24, segment.hard)
				local top = segment.random:NextNumber(0, 1) + (if index % 2 == 0 then 0 else 2.2)
				tile(segment, nextX, top, from, from + long, 7.5, nil, Vector2.new(twist, 0))
				go(segment, lane, x, edge - 2)
				go(segment, lane, nextX, from + long / 2, true)
				x, edge = nextX, from + long
			end
			go(segment, lane, x, edge - 2)
			go(segment, lane, 0, segment.length + 3, true)
			return lane
		end,
	},
	{
		-- Slabs that lean left and right in turn
		name = "Banks",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local gap = between(4, 7.5, segment.hard)
			local count = math.max(2, math.round(segment.length / 20))
			local long = (segment.length - (count + 1) * gap) / count
			local lean = between(14, 24, segment.hard)
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			go(segment, lane, 0, -2)
			for index = 1, count do
				local from = index * gap + (index - 1) * long
				local side = if index % 2 == 0 then -flip else flip
				tile(segment, 0, 0.6, from, from + long, 10, nil, Vector2.new(0, side * lean))
				go(segment, lane, 0, from + math.min(3, long / 2), true)
				go(segment, lane, 0, from + long - 2)
			end
			go(segment, lane, 0, segment.length + 3, true)
			return lane
		end,
	},
	{
		-- Up a stair of tall towers, then a long leap down
		name = "Towers",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local leap, wide = between(12, 16, segment.hard), between(8, 5.5, segment.hard)
			local rise = between(2.6, 3.6, segment.hard)
			local count = math.max(2, math.floor((segment.length - leap - 4) / 12))
			local gap = (segment.length - leap - 4 - count * wide) / count
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			local x, edge = 0, 0
			for index = 1, count do
				local nextX = if index == count
					then 0
					else flip * (if index % 2 == 0 then 2 else -2)
				local from = edge + gap
				tile(segment, nextX, math.min(index, 4) * rise, from, from + wide, wide)
				go(segment, lane, x, edge - 1.5)
				go(segment, lane, nextX, from + wide / 2, true)
				x, edge = nextX, from + wide
			end
			tile(segment, 0, 0, segment.length - 4, segment.length, 9)
			go(segment, lane, 0, edge - 1.5)
			go(segment, lane, 0, segment.length, true)
			return lane
		end,
	},
	{
		-- Cracked tiles that fall behind you: keep running
		name = "Crumble",
		from = 2,
		build = function(segment)
			local lane: Lane = {}
			local width = between(8, 6, segment.hard)
			local count = math.floor(segment.length / 5)
			local size = segment.length / count
			local hole = segment.random:NextInteger(3, count - 2)
			for index = 0, count - 1 do
				if index ~= hole then
					local from = index * size
					crumble(tile(segment, 0, 0, from, from + size - 0.2, width))
				end
			end
			go(segment, lane, 0, hole * size - 2)
			go(segment, lane, 0, (hole + 1) * size + 2.5, true)
			go(segment, lane, 0, segment.length + 2)
			return lane
		end,
	},
	{
		-- A speed pad, then a gap too long to clear without it
		name = "Boost",
		from = 2,
		build = function(segment)
			local lane: Lane = {}
			local gap, runway = between(18.5, 21, segment.hard), 14
			if segment.length < 40 then
				gap -= 2
				runway = segment.length - gap
			end
			tile(segment, 0, 0, 0, runway, 11)
			local pad = Parts.block(
				segment.parent,
				Vector3.new(11, 0.3, runway - 2.5),
				at(segment, 0, 0.1, runway / 2 - 0.75),
				Color3.fromRGB(70, 235, 255)
			)
			pad.Name = "Boost"
			pad.Material = Enum.Material.Neon
			pad.CanCollide = false
			pad:AddTag(Config.BoostTag)
			for index = 0, 2 do
				for _, side in { -1, 1 } do
					local center = at(segment, side * 1.5, 0.35, 4 + index * (runway - 9) / 2)
					local turn = CFrame.Angles(0, math.rad(side * 45), 0)
					local bar = Vector3.new(4.6, 0.2, 0.9)
					Parts.prop(segment.parent, bar, center * turn:Inverse(), Color3.new(1, 1, 1)).Name =
						"Arrow"
				end
			end
			if segment.length - runway - gap > 3 then
				tile(segment, 0, 0, runway + gap, segment.length, between(12, 10, segment.hard))
			end
			go(segment, lane, 0, -1)
			go(segment, lane, 0, runway - 4.5)
			go(segment, lane, 0, runway + gap + 3, true)
			return lane
		end,
	},
	{
		-- Laser gates that switch on and off
		name = "Lasers",
		from = 3,
		hot = true,
		build = function(segment)
			local lane: Lane = {}
			tile(segment, 0, 0, 0, segment.length, 11)
			local count = math.round(segment.length / 14)
			for index = 1, count do
				local forward = (index - 0.5) * segment.length / count
				local beam = hot(segment, Vector3.new(10, 9, 0.6), at(segment, 0, 4.5, forward))
				beam:SetAttribute("Offset", index * between(0.35, 0.5, segment.hard))
				beam:AddTag(PULSE_TAG)
				for _, side in { -1, 1 } do
					Parts.block(
						segment.parent,
						Vector3.new(1.2, 10, 1.6),
						at(segment, side * 5.4, 5, forward),
						segment.theme.cliff
					).Name =
						"Post"
				end
				go(segment, lane, 0, forward - 4)
				go(segment, lane, 0, forward + 3, false, function()
					local on, left = Obstacles.pulse(beam)
					return not on and left > 0.5
				end)
			end
			return lane
		end,
	},
}

-- Whether a laser is on, and for how long it stays that way.
function Obstacles.pulse(beam: Instance): (boolean, number)
	local offset = beam:GetAttribute("Offset") :: number
	local now = (os.clock() / PULSE_SECONDS + offset) % 1 * PULSE_SECONDS
	local off = PULSE_SECONDS - PULSE_ON
	return now >= off, if now >= off then PULSE_SECONDS - now else off - now
end

-- Switches the lasers. Call it often; it only touches the ones that change.
function Obstacles.stepPulses()
	for _, item in CollectionService:GetTagged(PULSE_TAG) do
		local beam = item :: BasePart
		if beam:GetAttribute("Offset") == nil then
			continue
		end
		local on, left = Obstacles.pulse(beam)
		local shown = if on then 0.1 elseif left < PULSE_WARNING then 0.65 else 0.95
		if beam.CanTouch ~= on or math.abs(beam.Transparency - shown) > 0.01 then
			beam.Transparency = shown
			beam.CanTouch = on
			beam.CanCollide = false
		end
	end
end

-- Picks the way through a grid of `rows` by `columns` tiles: the column of each row. A row
-- where the way jumps over a hole has 0. The way starts and ends on solid rows. With `middle`
-- it only jumps in that column.
local function pickWay(
	segment: Segment,
	rows: number,
	columns: number,
	start: number,
	middle: number?
): { number }
	local way = { start }
	local column = start
	for row = 2, rows do
		local jumped = way[row - 1] == 0
		local canJump = row < rows and not jumped and (middle == nil or column == middle)
		if canJump and segment.random:NextNumber() < 0.45 then
			way[row] = 0
		else
			if not jumped then
				column += segment.random:NextInteger(-1, 1)
				column = math.clamp(column, 1, columns)
			end
			way[row] = column
		end
	end
	return way
end

-- Which tiles of the grid stand: the way itself, the tiles for stepping sideways along it,
-- and `chance` of the rest.
local function fillGrid(
	segment: Segment,
	way: { number },
	columns: number,
	chance: number
): { { boolean } }
	local grid = {}
	for row, column in way do
		grid[row] = {}
		for other = 1, columns do
			grid[row][other] = other == column or segment.random:NextNumber() < chance
		end
		if column == 0 then
			grid[row][way[row - 1]] = false
		elseif row > 1 and way[row - 1] ~= 0 then
			grid[row - 1][column] = true
		end
	end
	return grid
end

-- Walks the way: sideways within a row, then on to the next, jumping over holes.
local function walkGrid(
	segment: Segment,
	way: { number },
	depth: number,
	place: (column: number) -> number
): Lane
	local lane: Lane = {}
	go(segment, lane, place(way[1]), -2)
	for row, column in way do
		local from = (row - 1) * depth
		if column == 0 then
			go(segment, lane, place(way[row - 1]), from - 1.8)
			go(segment, lane, place(way[row - 1]), from + depth + 2.5, true)
			continue
		end
		local after = way[row + 1]
		go(segment, lane, place(column), from + depth * 0.5)
		if after and after ~= 0 and after ~= column then
			go(segment, lane, place(after), from + depth * 0.6)
		end
	end
	go(segment, lane, place(way[#way]), segment.length + 2)
	return lane
end

-- Wide kinds: one route across the whole course, for the regular segments only.
local WIDE: { Kind } = {
	{
		-- A floor of tiles with holes in it
		name = "Checker",
		from = 1,
		build = function(segment)
			local size, columns = 8, 5
			local rows = math.round(segment.length / size)
			local way = pickWay(segment, rows, columns, segment.random:NextInteger(2, 4))
			local grid = fillGrid(segment, way, columns, between(0.6, 0.3, segment.hard))
			local function place(column: number): number
				return (column - (columns + 1) / 2) * size
			end
			for row, filled in grid do
				for column = 1, columns do
					if filled[column] then
						local shade = if (row + column) % 2 == 0 then 0 else 0.22
						local color = segment.color:Lerp(segment.theme.accent, shade)
						local from = (row - 1) * size
						local x = place(column)
						local made = tile(segment, x, 0, from, from + size, size, color)
						if segment.random:NextNumber() < segment.hard * 0.4 then
							crumble(made)
						end
					end
				end
			end
			return walkGrid(segment, way, size, place)
		end,
	},
	{
		-- Big islands of the world's own ground, left and right of the line in turn
		name = "Islands",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local gap, wide = between(5, 7, segment.hard), between(17, 13, segment.hard)
			local count = 3
			local long = (segment.length - (count + 1) * gap) / count
			local out = between(5, 6, segment.hard)
			local flip = if segment.random:NextNumber() < 0.5 then 1 else -1
			local x, edge = 0, 0
			for index = 1, count do
				local side = flip * (if index % 2 == 0 then 1 else -1)
				local nextX, from = side * out, edge + gap
				local top = if index == 2 then segment.random:NextNumber(2, 4) else 0.5
				local twist = Vector2.new(-side * between(10, 18, segment.hard), 0)
				tile(segment, nextX, top, from, from + long, wide, segment.theme.ground, twist)
				local toward = if index == 1 then nextX * 0.6 else x + side * 4
				go(segment, lane, toward, edge - 2)
				go(segment, lane, nextX, from + long / 2, true)
				x, edge = nextX, from + long
			end
			go(segment, lane, x * 0.7, edge - 2)
			go(segment, lane, 0, segment.length + 3, true)
			return lane
		end,
	},
	{
		-- An eight-sided tunnel. The floor and both slanted walls can be run on.
		name = "Tunnel",
		from = 1,
		build = function(segment)
			local depth, width = 8, 10
			local rows = math.round(segment.length / depth)
			local radius = width / 2 * (1 + math.sqrt(2)) -- from the axis to each side
			local way = pickWay(segment, rows, 3, 2, 2)
			local grid = fillGrid(segment, way, 3, between(0.55, 0.25, segment.hard))
			grid[1] = { true, true, true }
			for row = 1, rows do
				local shade = (row - 1) / rows * 0.7
				local color = segment.theme.accent:Lerp(segment.theme.edge, shade)
				local middle = (row - 0.5) * depth
				local axis = at(segment, 0, radius, middle)
				for side = 0, 7 do
					local column = if side == 7 then 1 elseif side <= 1 then side + 2 else nil
					local walk = column ~= nil and grid[row][column]
					if not walk and (column or segment.random:NextNumber() > 0.62) then
						continue
					end
					local frame = axis
						* CFrame.Angles(0, 0, math.rad(side * 45))
						* CFrame.new(0, -radius - 0.75, 0)
					local long = depth * stretch(segment, radius * math.sin(math.rad(side * 45)))
					local size = Vector3.new(width, 1.5, long - 0.15)
					local make = if walk then Parts.block else Parts.prop
					local panel = make(segment.parent, size, frame, color)
					panel.Name = "Panel"
					if walk and row > 1 and segment.random:NextNumber() < segment.hard * 0.4 then
						crumble(panel)
					end
				end
			end
			return walkGrid(segment, way, depth, function(column)
				return (column - 2) * radius * math.sin(math.pi / 4)
			end)
		end,
	},
}

local function kindNamed(name: string): Kind
	for _, list in { KINDS, WIDE } do
		for _, kind in list do
			if kind.name == name then
				return kind
			end
		end
	end
	error(`no such kind: {name}`)
end

-- Builds one segment on its own, by name. For testing.
function Obstacles.buildKind(name: string, segment: Segment): Lane
	return kindNamed(name).build(segment)
end

function Obstacles.kindNames(): { string }
	local names = {}
	for _, list in { KINDS, WIDE } do
		for _, kind in list do
			table.insert(names, kind.name)
		end
	end
	return names
end

-- Builds a stage's parkour, different every time. The four answer lanes always hold the same
-- obstacle, so no answer is easier to reach than another.
function Obstacles.build(
	parent: Instance,
	stage: number,
	theme: Config.Theme,
	random: Random
): Built
	local bag: { Kind } = {}
	for _, kind in KINDS do
		if stage >= kind.from then
			table.insert(bag, kind)
		end
	end
	random:Shuffle(bag)
	local used: { string } = {}
	local function draw(): Kind
		local kind = table.remove(bag) :: Kind
		table.insert(used, kind.name)
		return kind
	end

	local function lane(
		kind: Kind,
		home: Instance,
		x: number,
		color: Color3,
		from: number,
		length: number
	): Lane
		local segment: Segment = {
			parent = home,
			stage = stage,
			from = from,
			-- The inner lane of a bend is shorter, the outer one longer.
			length = length * (1 - x * Track.bend(stage, from + 1)),
			laneX = x,
			hard = Config.hardness(stage),
			color = color,
			theme = theme,
			random = random,
		}
		length = segment.length
		local steps = kind.build(segment)
		if not table.find(WIDE, kind) then
			-- Straight in and straight out, whichever lane comes before and after.
			table.insert(steps, 1, { to = at(segment, 0, 0, -2).Position, jump = false })
			go(segment, steps, 0, length + 3)
		end
		return steps
	end
	-- Two lanes with different obstacles side by side: racers pick a route.
	local function pair(from: number, length: number): { Lane }
		local lanes = {}
		for index, x in Obstacles.LaneX do
			lanes[index] = lane(draw(), parent, x, theme.stone, from, length)
		end
		return lanes
	end

	local answerKind = draw()
	local built: Built = {
		shared = {},
		answers = {},
		floors = {},
		fate = if answerKind.hot then "Burn" else "Drop",
	}
	-- Islands in every stage, and a tunnel or a checkered floor, two segments apart.
	local wideAt = random:NextInteger(1, 2)
	local wides = { "Islands", if stage % 2 == 1 then "Tunnel" else "Checker" }
	random:Shuffle(wides)
	for index, from in Config.SegmentStarts do
		if index == wideAt or index == wideAt + 2 then
			local kind = kindNamed(if index == wideAt then wides[1] else wides[2])
			table.insert(used, kind.name)
			built.shared[index] = { lane(kind, parent, 0, theme.stone, from, Config.SegmentLength) }
		else
			built.shared[index] = pair(from, Config.SegmentLength)
		end
	end
	if stage == Config.Stages then
		table.insert(built.shared, pair(Config.LanesFrom, Config.LaneLength))
		parent:SetAttribute("Kinds", table.concat(used, " "))
		return built
	end

	for bay, color in Config.BayColors do
		local floor = Instance.new("Folder")
		floor.Name = "Lane" .. Config.Letters[bay]
		floor.Parent = parent
		built.floors[bay] = floor
		built.answers[bay] =
			lane(answerKind, floor, Config.bayX(bay), color, Config.LanesFrom, Config.LaneLength)
	end
	parent:SetAttribute("Kinds", table.concat(used, " ")) -- answers first; shown in Studio
	return built
end

return Obstacles
