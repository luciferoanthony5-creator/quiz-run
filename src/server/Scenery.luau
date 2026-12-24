--!strict
-- Decoration around the course: a wide valley of water, islands beside the track, and on the
-- banks the Blender models of each world (cliffs, trees, flowers, props and one landmark a
-- stage). The valley runs straight; the course winds through it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parts)

local Scenery = {}

local WATER = Color3.fromRGB(70, 176, 236)
local BANK = Config.ValleyWidth / 2 -- where the banks begin, from the middle of the valley
local CLIFF_WIDTH = 34 -- of the model
local ISLANDS = 9 -- tries a side; those too near the track are left out
local SHORE = 34 -- of open water before the banks
local CLEAR = 34 -- from the track's line to the edge of an island

local BEYOND = 130

local prop = Parts.prop

-- Islands in the water beside the track. They look like the ones racers run on, so they are
-- solid too, but too far from the banks to jump there.
local function islands(
	parent: Instance,
	stage: number,
	world: number,
	theme: Config.Theme,
	random: Random
)
	for side = -1, 1, 2 do
		for index = 1, ISLANDS do
			local size = random:NextNumber(12, 26)
			local forward = (index - random:NextNumber()) * Config.StageLength / ISLANDS
			local out = side * (CLEAR + size / 2 + random:NextNumber(4, 34))
			local top = Track.at(stage, out, random:NextNumber(-7, 5), forward)
			local tooNear = Track.clearance(top, stage - 1, stage + 1) < CLEAR + size / 2
			if tooNear or math.abs(top.X) > BANK - SHORE - size / 2 or top.Z > -10 then
				continue
			end
			local frame = CFrame.new(top) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0)
			local long = size * random:NextNumber(0.8, 1.3)
			Parts.block(
				parent,
				Vector3.new(size, 3, long),
				frame * CFrame.new(0, -1.5, 0),
				theme.ground
			).Name =
				"SideIsland"
			Parts.pillar(
				parent,
				size - 1.5,
				long - 1.5,
				frame * CFrame.new(0, -2.5, 0),
				theme.cliff
			)
			local what = ({ "Tree", "Tree", "Prop", "Clump" })[random:NextInteger(1, 4)]
			Kit.place(what .. world, parent, frame, random:NextNumber(0.9, 1.4))
			for _ = 1, 2 do
				local reach = size / 2 - 3
				local spot = CFrame.new(
					random:NextNumber(-reach, reach),
					0,
					random:NextNumber(-reach, reach)
				)
				Kit.place("Clump" .. world, parent, frame * spot, random:NextNumber(0.8, 1.2))
			end
		end
	end
end

function Scenery.build(parent: Instance, stage: number, theme: Config.Theme, random: Random)
	local world = math.ceil(stage / 2)
	local start = Track.at(stage, 0, 0, 0).Z
	local length = start - Track.at(stage, 0, 0, Config.StageLength).Z
	-- The valley goes on behind the lobby and past the finish.
	if stage == 1 then
		start += BEYOND
		length += BEYOND
	elseif stage == Config.Stages then
		length += BEYOND
	end
	-- A point of the valley: `x` from its middle, `y` above the lowest ground.
	local function spot(x: number, y: number, forward: number): Vector3
		return Vector3.new(x, Config.FloorY + y, start - forward)
	end
	local river = prop(
		parent,
		Vector3.new(Config.ValleyWidth + 20, 1, length),
		Vector3.new(0, Config.WaterY - 0.5, start - length / 2),
		WATER
	)
	river.Name = "River"
	river.Material = Enum.Material.Glass
	islands(parent, stage, world, theme, random)

	for _, side in { -1, 1 } do
		local toTrack = Vector3.new(-side, 0, 0)
		local function place(
			name: string,
			out: number,
			forward: number,
			scale: number,
			turn: number
		)
			local at = spot(side * (BANK + out), 1, forward)
			local frame = CFrame.lookAlong(at, toTrack) * CFrame.Angles(0, math.rad(turn), 0)
			Kit.place(name .. world, parent, frame, scale)
		end

		-- The bank: a lawn with a stepped front edge.
		prop(
			parent,
			Vector3.new(150, 18, length),
			spot(side * (BANK + 75), -8, length / 2),
			theme.ground
		)
		local steps = 12
		for index = 0, steps - 1 do
			local deep = random:NextInteger(6, 22)
			prop(
				parent,
				Vector3.new(deep, 1.6, length / steps),
				spot(side * (BANK + deep / 2), 1.6, (index + 0.5) * length / steps),
				theme.edge
			)
		end

		-- Two rows of cliffs, the back one larger. Each row spans the stage exactly.
		for row, count in { 5, 4 } do
			local scale = length / count / CLIFF_WIDTH * 1.03
			for index = 0, count - 1 do
				place(
					"Cliff",
					(if row == 1 then 72 else 116) + random:NextInteger(-4, 4),
					(index + 0.5) * length / count,
					scale,
					0
				)
			end
		end

		-- Trees and props keep clear of the landmark, which stands on alternating sides.
		local landmarkHere = side == (if stage % 2 == 0 then 1 else -1)
		local landmarkAt = length / 2
		local function free(forward: number): boolean
			return not landmarkHere or math.abs(forward - landmarkAt) > 48
		end
		for index = 0, 9 do
			local forward = (index + random:NextNumber(0.1, 0.9)) * length / 10
			if free(forward) then
				local turn = random:NextInteger(0, 359)
				place("Tree", random:NextNumber(14, 42), forward, random:NextNumber(1.3, 2.2), turn)
			end
		end
		for index = 0, 3 do
			local forward = (index + random:NextNumber(0.2, 0.8)) * length / 4
			if free(forward) then
				place("Prop", random:NextNumber(8, 13), forward, 1.7, random:NextInteger(-30, 30))
			end
		end
		if landmarkHere then
			place("Landmark", 34, landmarkAt, 1.7, 12 * side)
		end
	end
end

return Scenery
