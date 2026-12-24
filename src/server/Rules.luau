--!strict
-- Pure round rules. No Instances: the caller passes what it observed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)

local Rules = {}

export type Verdict = {
	out: { [number]: boolean }, -- indexes into the answers
	outcome: "SomeOut" | "AllRight" | "AllWrong",
}

-- The answer bay under a position in a stage, or nil outside the bays.
function Rules.bayAt(position: Vector3, stage: number): number?
	local at, forward, x, height = Track.locate(position)
	if
		at ~= stage
		or height < -1
		or forward < Config.BaysFrom
		or forward > Config.BaysTo
		or math.abs(x) >= 2 * Config.BayWidth
	then
		return nil
	end
	return math.floor(x / Config.BayWidth) + 3
end

-- The topic pad under a position in the lobby, or nil.
function Rules.topicAt(position: Vector3): number?
	for topic = 1, #Config.Topics do
		local offset = position - Config.topicPad(topic)
		if
			math.abs(offset.X) <= Config.TopicPadSize.X / 2
			and math.abs(offset.Z) <= Config.TopicPadSize.Y / 2
			and offset.Y > -1
			and offset.Y < 15
		then
			return topic
		end
	end
	return nil
end

-- The topic with the most votes. `roll`, from 0 up to 1, settles ties; with no votes at all
-- every topic ties.
function Rules.pickTopic(votes: { number }, roll: number): number
	local most = 0
	for _, count in votes do
		most = math.max(most, count)
	end
	local tied = {}
	for topic, count in votes do
		if count == most then
			table.insert(tied, topic)
		end
	end
	return tied[math.floor(roll * #tied) + 1]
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

-- Decides who is out. `bays` holds each racer's bay, or 0 for a racer who did not reach
-- one. If nobody is right, nobody is out, so a round never loses its last racer here.
function Rules.judge(bays: { number }, answer: number): Verdict
	local out, wrong = {}, 0
	for index, bay in bays do
		if bay ~= answer then
			out[index] = true
			wrong += 1
		end
	end
	if wrong == #bays then
		return { out = {}, outcome = "AllWrong" }
	end
	return { out = out, outcome = if wrong > 0 then "SomeOut" else "AllRight" }
end

-- The sprint winner's index: the furthest racer over the line, or, once time is up, the
-- furthest racer anywhere. Nil while nobody has won yet.
function Rules.sprintWinner(distances: { number }, timeUp: boolean): number?
	local best: number? = nil
	for index, distance in distances do
		if best == nil or distance > distances[best] then
			best = index
		end
	end
	if best and (timeUp or distances[best] >= Config.FinishDistance) then
		return best
	end
	return nil
end

return Rules
