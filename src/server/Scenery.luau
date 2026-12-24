--!strict
-- Decoration beside the course: river, banks, and the Blender models of each world (cliffs,
-- trees, flowers, props and one landmark a stage). All of it stands outside the running lanes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parts)

local Scenery = {}

local WATER = Color3.fromRGB(70, 176, 236)
local BANK = Config.CourseWidth / 2 + 4 -- where the banks begin, from the centre line
local LANDMARK_AT = 125 -- forward into the stage
local CLIFF_WIDTH = 34 -- of the model

local prop = Parts.prop

function Scenery.build(parent: Instance, stage: number, theme: Config.Theme, random: Random)
	local world = math.ceil(stage / 2)
	local length = Config.StageLength
	local river =
		prop(parent, Vector3.new(90, 1, length), Config.at(stage, 0, -15, length / 2), WATER)
	river.Name = "River"
	river.Material = Enum.Material.Glass

	for _, side in { -1, 1 } do
		local toTrack = Vector3.new(-side, 0, 0)
		local function place(
			name: string,
			out: number,
			forward: number,
			scale: number,
			turn: number
		)
			local at = Config.at(stage, side * (BANK + out), 1, forward)
			local frame = CFrame.lookAlong(at, toTrack) * CFrame.Angles(0, math.rad(turn), 0)
			Kit.place(name .. world, parent, frame, scale)
		end

		-- The bank: a lawn with a stepped front edge.
		prop(
			parent,
			Vector3.new(110, 18, length),
			Config.at(stage, side * (BANK + 55), -8, length / 2),
			theme.ground
		)
		local steps = 12
		for index = 0, steps - 1 do
			local deep = random:NextInteger(4, 14)
			prop(
				parent,
				Vector3.new(deep, 1.6, length / steps),
				Config.at(stage, side * (BANK + deep / 2), 1.6, (index + 0.5) * length / steps),
				theme.edge
			)
		end

		-- Two rows of cliffs, the back one larger. Each row spans the stage exactly.
		for row, count in { 7, 5 } do
			local scale = length / count / CLIFF_WIDTH * 1.03
			for index = 0, count - 1 do
				local out = if row == 1 then 58 else 88
				place(
					"Cliff",
					out + random:NextInteger(-3, 3),
					(index + 0.5) * length / count,
					scale,
					0
				)
			end
		end

		-- Trees and props keep clear of the landmark, which stands on alternating sides.
		local landmarkHere = side == (if stage % 2 == 0 then 1 else -1)
		local function free(forward: number): boolean
			return not landmarkHere or math.abs(forward - LANDMARK_AT) > 34
		end
		for index = 0, 9 do
			local forward = (index + random:NextNumber(0.1, 0.9)) * length / 10
			if free(forward) then
				local turn = random:NextInteger(0, 359)
				place("Tree", random:NextNumber(18, 36), forward, random:NextNumber(0.9, 1.5), turn)
			end
		end
		for index = 0, 3 do
			local forward = (index + random:NextNumber(0.2, 0.8)) * length / 4
			if free(forward) then
				place("Prop", random:NextNumber(9, 14), forward, 1.2, random:NextInteger(-30, 30))
			end
		end
		for _ = 1, 14 do
			local forward = random:NextNumber(4, length - 4)
			place(
				"Clump",
				random:NextNumber(3, 15),
				forward,
				random:NextNumber(0.9, 1.4),
				random:NextInteger(0, 359)
			)
		end
		if landmarkHere then
			place("Landmark", 30, LANDMARK_AT, 1, 12 * side)
		end
	end
end

return Scenery
