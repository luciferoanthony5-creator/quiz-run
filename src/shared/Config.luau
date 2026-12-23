--!strict
-- Every number worth tuning. Lengths are studs, times are seconds.
local Config = {}

-- Rounds
Config.IntermissionSeconds = 20
Config.ReadySeconds = 3
Config.LockSeconds = 1.5 -- suspense between the bays closing and the answer
Config.RevealSeconds = 3
Config.SprintSeconds = 40
Config.WinnerSeconds = 10
Config.EveryoneInSeconds = 3 -- the clock drops to this once everyone is in a bay

-- Time to run a stage and answer starts at the first number and shrinks per question.
Config.AnswerSecondsFirst = 28
Config.AnswerSecondsStep = 1
Config.AnswerSecondsLeast = 20

Config.MediumFromQuestion = 4
Config.HardFromQuestion = 7
-- From this stage on the parkour is narrower and the gaps are longer.
Config.HardParkourFromStage = 6

-- Bots fill a round up to this many racers. At 2, only a player on their own gets one. Set
-- to 0 to turn bots off; a round then needs two players.
Config.FillWithBotsTo = 2
-- Chance that a bot knows the answer, by question difficulty.
Config.BotAccuracy = { 0.88, 0.75, 0.6 }

-- Course. Racers start at the origin and run along -Z. Every stage is two
-- stretches of regular parkour, then the question section built into it: a fork into four
-- parkour lanes side by side, one for each answer, each ending in its bay. The last stage is
-- regular parkour all the way to the finish line.
Config.Stages = 10
Config.StageLength = 180
Config.FloorY = 50
Config.CatchY = 38 -- a racer below this fell and goes back to the start of the stage
Config.CourseWidth = 60
Config.ParkourFrom = 16
Config.SegmentLength = 30
Config.RestFrom = 46
Config.SecondFrom = 56
Config.ForkFrom = 86
Config.LanesFrom = 106
Config.BaysFrom = 136
Config.BaysTo = 172
Config.BayWidth = 15
Config.FinishAt = 155
Config.LobbyPosition = Vector3.new(0, 66, 58)

-- Quizzes the lobby votes on, by standing on a pad. Each id names a module in
-- src/server/Questions.
Config.Topics = {
	{ id = "Mix", name = "Mix It Up", color = Color3.fromRGB(255, 208, 48) },
	{ id = "Science", name = "Science & Space", color = Color3.fromRGB(56, 140, 255) },
	{ id = "World", name = "World Tour", color = Color3.fromRGB(66, 196, 120) },
	{ id = "Animals", name = "Animals", color = Color3.fromRGB(255, 142, 44) },
	{ id = "Numbers", name = "Quick Maths", color = Color3.fromRGB(240, 82, 92) },
	{ id = "Pride", name = "Pride Flags", color = Color3.fromRGB(196, 92, 240) },
}
Config.TopicPadSize = Vector2.new(10, 9)

function Config.topicPad(topic: number): Vector3
	local x = (topic - (#Config.Topics + 1) / 2) * (Config.TopicPadSize.X + 1)
	return Config.LobbyPosition + Vector3.new(x, 0, -11)
end

Config.Letters = { "A", "B", "C", "D" }
Config.BayColors = {
	Color3.fromRGB(56, 140, 255),
	Color3.fromRGB(255, 142, 44),
	Color3.fromRGB(196, 92, 240),
	Color3.fromRGB(255, 208, 48),
}
Config.RightColor = Color3.fromRGB(70, 222, 112)
Config.WrongColor = Color3.fromRGB(232, 62, 72)

export type Theme = {
	name: string,
	ground: Color3,
	edge: Color3, -- the raised banks beside the track
	stone: Color3,
	cliff: Color3,
	trunk: Color3,
	leaves: Color3,
	accent: Color3, -- flowers and trims
	haze: Color3,
	tint: Color3,
}

local rgb = Color3.fromRGB
-- One world for every two stages, in running order.
Config.Themes = {
	{
		name = "Meadow",
		ground = rgb(122, 200, 40),
		edge = rgb(150, 224, 60),
		stone = rgb(214, 200, 160),
		cliff = rgb(110, 150, 160),
		trunk = rgb(140, 88, 48),
		leaves = rgb(48, 150, 62),
		accent = rgb(255, 128, 160),
		haze = rgb(255, 226, 180),
		tint = rgb(255, 255, 250),
	},
	{
		name = "Desert",
		ground = rgb(238, 168, 48),
		edge = rgb(252, 194, 78),
		stone = rgb(236, 206, 140),
		cliff = rgb(206, 128, 66),
		trunk = rgb(150, 96, 52),
		leaves = rgb(124, 168, 60),
		accent = rgb(48, 176, 190),
		haze = rgb(255, 214, 150),
		tint = rgb(255, 250, 240),
	},
	{
		name = "Blossom",
		ground = rgb(84, 190, 110),
		edge = rgb(246, 150, 196),
		stone = rgb(246, 232, 232),
		cliff = rgb(140, 128, 190),
		trunk = rgb(112, 62, 62),
		leaves = rgb(255, 140, 184),
		accent = rgb(222, 52, 62),
		haze = rgb(255, 214, 224),
		tint = rgb(255, 248, 252),
	},
	{
		name = "Snow",
		ground = rgb(206, 218, 250),
		edge = rgb(250, 252, 255),
		stone = rgb(146, 164, 226),
		cliff = rgb(98, 130, 214),
		trunk = rgb(110, 78, 64),
		leaves = rgb(40, 128, 118),
		accent = rgb(220, 52, 58),
		haze = rgb(226, 234, 255),
		tint = rgb(246, 250, 255),
	},
	{
		name = "Twilight",
		ground = rgb(150, 84, 190),
		edge = rgb(255, 172, 48),
		stone = rgb(214, 172, 232),
		cliff = rgb(104, 70, 158),
		trunk = rgb(74, 48, 92),
		leaves = rgb(255, 98, 40),
		accent = rgb(255, 196, 60),
		haze = rgb(196, 120, 220),
		tint = rgb(236, 206, 255),
	},
} :: { Theme }

function Config.theme(stage: number): Theme
	return Config.Themes[math.clamp(math.ceil(stage / 2), 1, #Config.Themes)]
end

-- A point on the course: `x` to the right, `y` above the ground, `forward` into the stage.
function Config.at(stage: number, x: number, y: number, forward: number): Vector3
	return Vector3.new(x, Config.FloorY + y, -(stage - 1) * Config.StageLength - forward)
end

-- How far along the whole course a position is, in studs.
function Config.distance(position: Vector3): number
	return -position.Z
end

function Config.bayX(bay: number): number
	return (bay - 2.5) * Config.BayWidth
end

-- Distance of the finish line from the start.
Config.FinishDistance = (Config.Stages - 1) * Config.StageLength + Config.FinishAt

return Config
