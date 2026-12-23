--!strict
-- Every number worth tuning. Lengths are studs, times are seconds.
local Config = {}

-- Rounds
Config.IntermissionSeconds = 15
Config.LockSeconds = 1.5 -- suspense between the walls closing and the answer
Config.RevealSeconds = 1.5 -- the answer shows before the wrong floors drop
Config.DropSeconds = 3
Config.WinnerSeconds = 9
Config.BotsOnlyAnswerSeconds = 6 -- hurry along once no real player is left

-- Time to answer starts at the first number and shrinks by a step per question.
Config.AnswerSecondsFirst = 14
Config.AnswerSecondsStep = 0.5
Config.AnswerSecondsLeast = 8

Config.MediumFromQuestion = 4
Config.HardFromQuestion = 8
-- From here on every question removes somebody, so a round always ends.
Config.SuddenDeathFromQuestion = 10

-- Bots fill a round up to this many contestants. Set to 0 to turn bots off; a round then
-- needs two real players.
Config.FillWithBotsTo = 6
-- Chance that a bot knows the answer, by question difficulty.
Config.BotAccuracy = { 0.88, 0.72, 0.55 }

-- Arena. Players start at the origin and look along -Z.
Config.FloorY = 50
Config.StartRadius = 22
Config.PadRadius = 16
Config.PadDistance = 62
Config.PadAngles = { -60, -20, 20, 60 } -- degrees from -Z, left to right
Config.BridgeWidth = 10
Config.CatchY = 25 -- a contestant below this has fallen off
Config.LoungePosition = Vector3.new(0, 70, 62)

Config.Letters = { "A", "B", "C", "D" }
Config.PadColors = {
	Color3.fromRGB(52, 134, 255),
	Color3.fromRGB(255, 140, 40),
	Color3.fromRGB(190, 82, 235),
	Color3.fromRGB(255, 208, 48),
}
Config.RightColor = Color3.fromRGB(60, 220, 110)
Config.WrongColor = Color3.fromRGB(225, 55, 65)

-- Direction from the start platform to an answer pad.
function Config.padDirection(pad: number): Vector3
	local angle = math.rad(Config.PadAngles[pad])
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

-- Centre of a pad's walking surface.
function Config.padCenter(pad: number): Vector3
	return Config.padDirection(pad) * Config.PadDistance + Vector3.new(0, Config.FloorY, 0)
end

return Config
