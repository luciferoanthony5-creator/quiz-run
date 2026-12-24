--!strict
-- Parkour, in the spirit of the "Run" games: floating tiles, tunnels with holes, crumbling
-- floors and boosts. Each kind of segment spans a gap and returns the steps a bot takes over it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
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

-- A point of a segment: `x` from the middle of its lane, `forward` from its start.
local function at(segment: Segment, x: number, y: number, forward: number): Vector3
	return Config.at(segment.stage, segment.laneX + x, y, segment.from + forward)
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
	table.insert(lane, { to = at(segment, x, 0, forward), jump = jump == true, ready = ready })
end

-- A floating tile whose top is at height `top`, from `from` to `to` along the segment.
local function tile(
	segment: Segment,
	x: number,
	top: number,
	from: number,
	to: number,
	width: number,
	color: Color3?
): Part
	local size = Vector3.new(width, 2, to - from)
	local center = at(segment, x, top - 1, (from + to) / 2)
	local made = Parts.block(segment.parent, size, center, color or segment.color)
	made.Name = "Tile"
	-- A darker underside gives it an outline, as in low-poly art.
	local under = Parts.prop(
		made,
		Vector3.new(math.max(width - 1, 1), 1.4, math.max(to - from - 1, 1)),
		center - Vector3.new(0, 1.7, 0),
		segment.theme.cliff
	)
	under.Name = "Under"
	return made
end

-- Makes a tile fall soon after a racer steps on it. Each player's own game does that, so one
-- racer never takes the floor away from another.
local function crumble(made: Part)
	made.Color = CRACKED
	made.Material = Enum.Material.Slate
	made:AddTag(Config.CrumbleTag)
end

local function hot(segment: Segment, size: Vector3, center: Vector3): Part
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
			local gap, depth = between(7, 10.5, segment.hard), between(7, 4.5, segment.hard)
			local count = math.max(1, math.round((segment.length - gap) / (depth + gap)))
			depth = (segment.length - (count + 1) * gap) / count
			local width = between(8, 5, segment.hard)
			return stones(segment, table.create(count, 0), depth, width, 2.5)
		end,
	},
	{
		name = "Steps",
		from = 1,
		build = function(segment)
			local rise = between(3, 4.2, segment.hard)
			local depth = math.min(between(6.5, 5, segment.hard), segment.length / 6)
			local width = between(8, 5, segment.hard)
			return stones(segment, { rise, rise * 2, rise }, depth, width, 0)
		end,
	},
	{
		-- Thin planks joined by small pads
		name = "Planks",
		from = 1,
		build = function(segment)
			local lane: Lane = {}
			local count = if segment.length > 35 then 3 else 2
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
			local count = math.floor(segment.length / 13)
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
			local count = if segment.length > 35 then 3 else 2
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
			local gap, width = between(10, 14, segment.hard), between(9, 6, segment.hard)
			local run, rise = 13, 6
			local slope = math.atan2(rise, run)
			local length = math.sqrt(run * run + rise * rise)
			local ramp = Parts.block(
				segment.parent,
				Vector3.new(width, 1.5, length),
				CFrame.new(at(segment, 0, rise / 2, run / 2))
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
		-- Cracked tiles that fall behind you: keep running
		name = "Crumble",
		from = 2,
		build = function(segment)
			local lane: Lane = {}
			local width, size = between(8, 4.5, segment.hard), 5
			local count = segment.length / size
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
			local gap, runway = between(16.5, 19, segment.hard), 14
			if segment.length < 35 then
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
					Parts.prop(
						segment.parent,
						bar,
						CFrame.new(center) * turn:Inverse(),
						Color3.new(1, 1, 1)
					).Name =
						"Arrow"
				end
			end
			if segment.length - runway - gap > 3 then
				tile(segment, 0, 0, runway + gap, segment.length, between(11, 8, segment.hard))
			end
			go(segment, lane, 0, -1)
			go(segment, lane, 0, runway - 3)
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
			local count = if segment.length > 35 then 3 else 2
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
			local rows = segment.length / size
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
		-- An eight-sided tunnel. The floor and both slanted walls can be run on.
		name = "Tunnel",
		from = 1,
		build = function(segment)
			local depth, width = 8, 10
			local rows = segment.length / depth
			local radius = width / 2 * (1 + math.sqrt(2)) -- from the axis to each side
			local way = pickWay(segment, rows, 3, 2, 2)
			local grid = fillGrid(segment, way, 3, between(0.55, 0.25, segment.hard))
			grid[1] = { true, true, true }
			for row = 1, rows do
				local shade = (row - 1) / rows * 0.7
				local color = segment.theme.accent:Lerp(segment.theme.edge, shade)
				local middle = (row - 0.5) * depth
				local axis = CFrame.new(at(segment, 0, radius, middle))
				for side = 0, 7 do
					local column = if side == 7 then 1 elseif side <= 1 then side + 2 else nil
					local walk = column ~= nil and grid[row][column]
					if not walk and (column or segment.random:NextNumber() > 0.62) then
						continue
					end
					local frame = axis
						* CFrame.Angles(0, 0, math.rad(side * 45))
						* CFrame.new(0, -radius - 0.75, 0)
					local size = Vector3.new(width, 1.5, depth - 0.15)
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

-- Builds one segment on its own, by name. For testing.
function Obstacles.buildKind(name: string, segment: Segment): Lane
	for _, list in { KINDS, WIDE } do
		for _, kind in list do
			if kind.name == name then
				return kind.build(segment)
			end
		end
	end
	error(`no such kind: {name}`)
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
			length = length,
			laneX = x,
			hard = Config.hardness(stage),
			color = color,
			theme = theme,
			random = random,
		}
		local steps = kind.build(segment)
		if not table.find(WIDE, kind) then
			-- Straight in and straight out, whichever lane comes before and after.
			table.insert(steps, 1, { to = at(segment, 0, 0, -2), jump = false })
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
	local wideAt = random:NextInteger(1, #Config.SegmentStarts)
	for index, from in Config.SegmentStarts do
		if index == wideAt then
			local kind = WIDE[stage % #WIDE + 1] -- a tunnel first, then in turn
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
