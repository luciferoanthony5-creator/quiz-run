--!strict
-- Pure round rules. No Instances: the caller passes what it observed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

local Rules = {}

export type Entry = {
	pad: number?, -- the pad stood on when time ran out
	padSince: number, -- when they stepped onto it
	correct: number, -- right answers so far this round
}
export type Verdict = {
	out: { [number]: boolean }, -- indexes into the entries
	outcome: "WrongOut" | "AllRight" | "AllWrong" | "SlowestOut" | "WeakestOut",
}

-- The pad under a position, or nil for the start platform, a bridge or mid-air off a pad.
function Rules.padAt(position: Vector3): number?
	if position.Y < Config.FloorY - 2 then
		return nil
	end
	for pad = 1, #Config.PadAngles do
		local offset = position - Config.padCenter(pad)
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.PadRadius then
			return pad
		end
	end
	return nil
end

function Rules.difficulty(question: number): number
	if question >= Config.HardFromQuestion then
		return 3
	end
	return if question >= Config.MediumFromQuestion then 2 else 1
end

function Rules.answerSeconds(question: number): number
	local seconds = Config.AnswerSecondsFirst - (question - 1) * Config.AnswerSecondsStep
	return math.max(Config.AnswerSecondsLeast, seconds)
end

function Rules.isSuddenDeath(question: number): boolean
	return question >= Config.SuddenDeathFromQuestion
end

-- Decides who is out. At least one contestant always survives, and in sudden death at least
-- one of two or more always goes, so repeated questions end with exactly one standing.
function Rules.judge(entries: { Entry }, answer: number, suddenDeath: boolean): Verdict
	local right, wrong = {}, {}
	for index, entry in entries do
		table.insert(if entry.pad == answer then right else wrong, index)
	end

	if #right > 0 and #wrong > 0 then
		local out = {}
		for _, index in wrong do
			out[index] = true
		end
		return { out = out, outcome = "WrongOut" }
	end
	if not suddenDeath or #entries < 2 then
		return { out = {}, outcome = if #wrong > 0 then "AllWrong" else "AllRight" }
	end
	if #right > 0 then
		local slowest = right[1]
		for _, index in right do
			if entries[index].padSince > entries[slowest].padSince then
				slowest = index
			end
		end
		return { out = { [slowest] = true }, outcome = "SlowestOut" }
	end
	-- Nobody was right: the fewest right answers this round goes.
	local weakest = wrong[1]
	for _, index in wrong do
		if entries[index].correct < entries[weakest].correct then
			weakest = index
		end
	end
	return { out = { [weakest] = true }, outcome = "WeakestOut" }
end

return Rules
