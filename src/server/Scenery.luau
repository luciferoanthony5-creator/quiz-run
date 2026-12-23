--!strict
-- Decoration beside the course: river, banks, cliffs, trees, flowers and one landmark a
-- stage. All of it stands outside the running lanes and never collides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Parts = require(script.Parent.Parts)

local Scenery = {}

local WHITE = Color3.fromRGB(250, 250, 255)
local WATER = Color3.fromRGB(70, 176, 236)
local BANK = Config.CourseWidth / 2 + 4 -- where the banks begin, from the centre line

local prop = Parts.prop

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(if amount > 0 then WHITE else Color3.new(0, 0, 0), math.abs(amount))
end

local function turned(at: Vector3, degrees: number): CFrame
	return CFrame.new(at) * CFrame.Angles(0, math.rad(degrees), 0)
end

-- Trees, one shape a world

local function roundTree(
	parent: Instance,
	at: Vector3,
	theme: Config.Theme,
	size: number,
	random: Random
)
	local angle = random:NextInteger(0, 90)
	prop(
		parent,
		Vector3.new(2, 9, 2) * size,
		turned(at + Vector3.new(0, 4.5, 0) * size, angle),
		theme.trunk
	)
	for index, layer in
		{
			{ Vector3.new(12, 4, 12), Vector3.new(0, 9, 0) },
			{ Vector3.new(9, 4, 14), Vector3.new(1, 11, 0) },
			{ Vector3.new(8, 4, 8), Vector3.new(-1, 14, 1) },
		}
	do
		local color = shade(theme.leaves, (index - 2) * 0.12)
		prop(parent, layer[1] * size, turned(at + layer[2] * size, angle + index * 12), color)
	end
end

local function pineTree(
	parent: Instance,
	at: Vector3,
	theme: Config.Theme,
	size: number,
	random: Random
)
	local angle = random:NextInteger(0, 90)
	prop(
		parent,
		Vector3.new(1.6, 4, 1.6) * size,
		turned(at + Vector3.new(0, 2, 0) * size, angle),
		theme.trunk
	)
	for index = 0, 3 do
		local width = 9 - index * 2.2
		local y = 5 + index * 3
		local spin = angle + index * 22
		prop(
			parent,
			Vector3.new(width, 2.4, width) * size,
			turned(at + Vector3.new(0, y, 0) * size, spin),
			theme.leaves
		)
		prop(
			parent,
			Vector3.new(width - 0.8, 0.6, width - 0.8) * size,
			turned(at + Vector3.new(0, y + 1.5, 0) * size, spin),
			WHITE
		)
	end
end

local function palmOrCactus(
	parent: Instance,
	at: Vector3,
	theme: Config.Theme,
	size: number,
	random: Random
)
	local angle = random:NextInteger(0, 90)
	if random:NextNumber() < 0.5 then
		local green = Color3.fromRGB(70, 160, 84)
		local frame = turned(at, angle)
		prop(parent, Vector3.new(2, 9, 2) * size, frame * CFrame.new(0, 4.5 * size, 0), green)
		for _, side in { -1, 1 } do
			local y = if side == 1 then 5 else 3.5
			prop(
				parent,
				Vector3.new(2.4, 1.4, 1.4) * size,
				frame * CFrame.new(side * 2 * size, y * size, 0),
				green
			)
			prop(
				parent,
				Vector3.new(1.4, 3.6, 1.4) * size,
				frame * CFrame.new(side * 3 * size, (y + 1.6) * size, 0),
				green
			)
		end
		return
	end
	prop(
		parent,
		Vector3.new(1.6, 13, 1.6) * size,
		turned(at + Vector3.new(0, 6.5, 0) * size, angle),
		theme.trunk
	)
	for index = 0, 5 do
		local leaf = turned(at + Vector3.new(0, 13, 0) * size, angle + index * 60)
			* CFrame.Angles(math.rad(-18), 0, 0)
			* CFrame.new(0, 0, -3.6 * size)
		prop(parent, Vector3.new(2, 0.5, 7) * size, leaf, theme.leaves)
	end
end

-- Landmarks. Each is built around `frame`, which sits on the bank facing the track (-Z).

local function windmill(parent: Instance, frame: CFrame, theme: Config.Theme)
	for level = 0, 3 do
		prop(
			parent,
			Vector3.new(14 - level * 2.4, 9, 14 - level * 2.4),
			frame * CFrame.new(0, 4.5 + level * 9, 0),
			shade(theme.trunk, level * 0.08)
		)
	end
	prop(parent, Vector3.new(11, 4, 11), frame * CFrame.new(0, 38, 0), Color3.fromRGB(226, 72, 62))
	for blade = 0, 3 do
		local arm = frame * CFrame.new(0, 32, -7) * CFrame.Angles(0, 0, math.rad(45 + blade * 90))
		prop(parent, Vector3.new(1.2, 20, 0.8), arm * CFrame.new(0, 10, 0), theme.trunk)
		prop(parent, Vector3.new(4.5, 14, 0.5), arm * CFrame.new(2.4, 12, 0), WHITE)
	end
	prop(parent, Vector3.new(4, 4, 3), frame * CFrame.new(0, 32, -7), Color3.fromRGB(255, 208, 60))
end

local function temple(parent: Instance, frame: CFrame, theme: Config.Theme)
	prop(parent, Vector3.new(44, 4, 20), frame * CFrame.new(0, 2, 0), shade(theme.cliff, 0.25))
	for column = -2, 2 do
		prop(
			parent,
			Vector3.new(5, 26, 5),
			frame * CFrame.new(column * 9, 17, -5),
			shade(theme.cliff, 0.12)
		)
		prop(
			parent,
			Vector3.new(6.5, 2.5, 6.5),
			frame * CFrame.new(column * 9, 29, -5),
			theme.stone
		)
	end
	prop(parent, Vector3.new(44, 26, 6), frame * CFrame.new(0, 17, 6), theme.cliff)
	for level = 0, 2 do
		prop(
			parent,
			Vector3.new(48 - level * 12, 4, 20 - level * 3),
			frame * CFrame.new(0, 32 + level * 4, 0),
			shade(theme.stone, -level * 0.06)
		)
	end
	prop(parent, Vector3.new(8, 8, 1), frame * CFrame.new(0, 40, -9), theme.accent)
end

local function pagoda(parent: Instance, frame: CFrame, theme: Config.Theme)
	local roof = Color3.fromRGB(32, 128, 136)
	prop(parent, Vector3.new(26, 4, 26), frame * CFrame.new(0, 2, 0), theme.cliff)
	for level = 0, 4 do
		local width = 18 - level * 2.4
		local y = 4 + level * 9
		prop(parent, Vector3.new(width, 7, width), frame * CFrame.new(0, y + 3.5, 0), theme.accent)
		local window = prop(
			parent,
			Vector3.new(width - 5, 3.4, 0.6),
			frame * CFrame.new(0, y + 3.6, -width / 2),
			Color3.fromRGB(255, 220, 130)
		)
		window.Material = Enum.Material.Neon
		prop(parent, Vector3.new(width + 9, 1, width + 9), frame * CFrame.new(0, y + 7.5, 0), roof)
		prop(
			parent,
			Vector3.new(width + 4, 1.4, width + 4),
			frame * CFrame.new(0, y + 8.6, 0),
			shade(roof, 0.12)
		)
	end
	prop(
		parent,
		Vector3.new(1.2, 8, 1.2),
		frame * CFrame.new(0, 53, 0),
		Color3.fromRGB(255, 204, 70)
	)
end

local function station(parent: Instance, frame: CFrame, theme: Config.Theme)
	prop(parent, Vector3.new(46, 5, 18), frame * CFrame.new(0, 2.5, 0), theme.stone)
	prop(parent, Vector3.new(38, 12, 12), frame * CFrame.new(0, 11, 2), theme.accent)
	for window = -2, 2 do
		local glass = prop(
			parent,
			Vector3.new(4, 5, 0.6),
			frame * CFrame.new(window * 7, 11, -4.2),
			Color3.fromRGB(255, 226, 140)
		)
		glass.Material = Enum.Material.Neon
	end
	prop(parent, Vector3.new(44, 2, 18), frame * CFrame.new(0, 18, 0), Color3.fromRGB(28, 104, 92))
	prop(parent, Vector3.new(43, 1.4, 17), frame * CFrame.new(0, 19.7, 0), WHITE)
	prop(parent, Vector3.new(9, 18, 9), frame * CFrame.new(0, 28, 0), theme.accent)
	prop(parent, Vector3.new(6, 6, 0.6), frame * CFrame.new(0, 31, -4.7), WHITE)
	prop(parent, Vector3.new(12, 2.4, 12), frame * CFrame.new(0, 38, 0), WHITE)
end

local function wheel(parent: Instance, frame: CFrame, theme: Config.Theme)
	prop(parent, Vector3.new(30, 10, 16), frame * CFrame.new(0, 5, 0), theme.cliff)
	for _, side in { -1, 1 } do
		prop(
			parent,
			Vector3.new(5, 30, 6),
			frame * CFrame.new(side * 15, 20, 0),
			shade(theme.cliff, 0.15)
		)
	end
	local center = frame * CFrame.new(0, 28, -4)
	for spoke = 0, 11 do
		local arm = center * CFrame.Angles(0, 0, math.rad(spoke * 30))
		prop(parent, Vector3.new(1, 16, 1), arm * CFrame.new(0, 8, 0), theme.edge)
		local rim = prop(parent, Vector3.new(9, 2, 2.4), arm * CFrame.new(0, 16, 0), theme.leaves)
		rim.Material = Enum.Material.Neon
	end
end

type Tree = (Instance, Vector3, Config.Theme, number, Random) -> ()
type Landmark = (Instance, CFrame, Config.Theme) -> ()
-- In the order of Config.Themes.
local TREES: { Tree } = { roundTree, palmOrCactus, roundTree, pineTree, roundTree }
local LANDMARKS: { Landmark } = { windmill, temple, pagoda, station, wheel }

function Scenery.build(parent: Instance, stage: number, theme: Config.Theme, random: Random)
	local world = math.ceil(stage / 2)
	local length = Config.StageLength
	local river =
		prop(parent, Vector3.new(90, 1, length), Config.at(stage, 0, -15, length / 2), WATER)
	river.Name = "River"
	river.Material = Enum.Material.Glass

	for _, side in { -1, 1 } do
		-- The bank: a lawn with a stepped front edge.
		prop(
			parent,
			Vector3.new(80, 18, length),
			Config.at(stage, side * (BANK + 40), -8, length / 2),
			theme.ground
		)
		local steps = 9
		for index = 0, steps - 1 do
			local deep = random:NextInteger(4, 14)
			prop(
				parent,
				Vector3.new(deep, 1.6, length / steps),
				Config.at(stage, side * (BANK + deep / 2), 1.6, (index + 0.5) * length / steps),
				theme.edge
			)
		end
		-- Cliffs in two rows, higher at the back, topped with a strip of the ground.
		for row = 0, 1 do
			for index = 0, 5 do
				local height = random:NextInteger(22, 40) + row * 26
				local x = side * (BANK + 52 + row * 20 + random:NextInteger(-4, 4))
				local forward = (index + 0.5) * length / 6
				local color = shade(theme.cliff, random:NextNumber(-0.1, 0.12))
				prop(
					parent,
					Vector3.new(24, height, length / 6 + 2),
					Config.at(stage, x, height / 2, forward),
					color
				)
				prop(
					parent,
					Vector3.new(26, 3, length / 6 + 3),
					Config.at(stage, x, height, forward),
					theme.edge
				)
			end
		end
		-- Trees keep clear of the landmark, which stands on alternating sides.
		local landmarkHere = side == (if stage % 2 == 0 then 1 else -1)
		for _ = 1, 7 do
			local forward = random:NextNumber(6, length - 6)
			if not landmarkHere or math.abs(forward - 85) > 34 then
				local at = Config.at(stage, side * (BANK + random:NextNumber(17, 38)), 1, forward)
				TREES[world](parent, at, theme, random:NextNumber(0.9, 1.7), random)
			end
		end
		for _ = 1, 10 do
			local at = Config.at(
				stage,
				side * (BANK + random:NextNumber(2, 16)),
				2.4,
				random:NextNumber(4, length - 4)
			)
			prop(parent, Vector3.new(0.5, 2, 0.5), at, theme.leaves)
			prop(
				parent,
				Vector3.new(1.7, 1, 1.7),
				turned(at + Vector3.new(0, 1.4, 0), random:NextInteger(0, 90)),
				theme.accent
			)
		end
		if landmarkHere then
			local at = Config.at(stage, side * (BANK + 26), 1, 85)
			LANDMARKS[world](parent, CFrame.lookAlong(at, Vector3.new(-side, 0, 0.35)), theme)
		end
	end
end

return Scenery
