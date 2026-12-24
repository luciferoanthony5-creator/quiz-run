--!strict
-- Studio test runner. Runs at server start when ServerScriptService has the attribute
-- RunTests = true. Prints one line per case and returns true only if everything passed.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Track = require(game:GetService("ReplicatedStorage").Shared.Track)
local Questions = require(script.Parent.Questions)
local Rules = require(script.Parent.Rules)

local Tests = {}

-- Fails the case at the line that called it.
local function expect(condition: any, message: string?)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "wrong bays and no bay are out, the right bay survives",
		run = function()
			local verdict = Rules.judge({ 2, 1, 0, 2 }, 2)
			expect(verdict.outcome == "SomeOut")
			expect(not verdict.out[1] and verdict.out[2] and verdict.out[3] and not verdict.out[4])
		end,
	},
	{
		name = "nobody right means nobody out",
		run = function()
			local verdict = Rules.judge({ 1, 0 }, 2)
			expect(verdict.outcome == "AllWrong" and next(verdict.out) == nil)
		end,
	},
	{
		name = "everybody right means nobody out",
		run = function()
			local verdict = Rules.judge({ 3, 3 }, 3)
			expect(verdict.outcome == "AllRight" and next(verdict.out) == nil)
		end,
	},
	{
		name = "sprint: nobody wins before the line, then the first over it does",
		run = function()
			local line = Config.FinishDistance
			expect(Rules.sprintWinner({ line - 1, line - 50 }, false) == nil)
			expect(Rules.sprintWinner({ line - 1, line + 1 }, false) == 2)
			expect(Rules.sprintWinner({}, true) == nil)
		end,
	},
	{
		name = "sprint: the furthest racer wins when time is up",
		run = function()
			expect(Rules.sprintWinner({ 10, 30, 20 }, true) == 2)
		end,
	},
	{
		name = "1000 random races always leave somebody standing for the sprint",
		run = function()
			local random = Random.new(1)
			for _ = 1, 1000 do
				local racers = random:NextInteger(2, 30)
				for _ = 1, Config.Stages - 1 do
					local bays = {}
					for index = 1, racers do
						bays[index] = random:NextInteger(0, 4)
					end
					local verdict = Rules.judge(bays, 1)
					for _ in verdict.out do
						racers -= 1
					end
					expect(racers >= 1, "nobody left standing")
				end
			end
		end,
	},
	{
		name = "bays are found by position",
		run = function()
			local middle = (Config.BaysFrom + Config.BaysTo) / 2
			for stage = 1, Config.Stages - 1 do
				for bay = 1, 4 do
					local at = Track.at(stage, Config.bayX(bay), 3, middle)
					expect(Rules.bayAt(at, stage) == bay)
					expect(Rules.bayAt(at, stage + 1) == nil, "found in the wrong stage")
				end
				expect(Rules.bayAt(Track.at(stage, 0, 3, 10), stage) == nil)
				expect(Rules.bayAt(Track.at(stage, 5, -9, middle), stage) == nil, "under the floor")
			end
		end,
	},
	{
		name = "the course bends but stays over the water, and places on it are found again",
		run = function()
			for stage = 1, Config.Stages do
				for forward = 1, Config.StageLength - 1, 7 do
					local position = Track.at(stage, 9, 4, forward)
					local found, along, x = Track.locate(position)
					expect(found == stage, `stage {stage} at {forward}: found {found}`)
					expect(math.abs(along - forward) < 2 and math.abs(x - 9) < 1.5)
					expect(math.abs(position.X) < Config.ValleyWidth / 2 - 20, "in the bank")
				end
				local finish = Track.frame(stage, 0, 0, Config.StageLength)
				expect(finish.LookVector.Z < -0.999, `stage {stage} does not end straight`)
			end
		end,
	},
	{
		name = "topic pads are found by position, and only on the pad",
		run = function()
			for topic = 1, #Config.Topics do
				expect(Rules.topicAt(Config.topicPad(topic) + Vector3.new(0, 3, 0)) == topic)
			end
			expect(Rules.topicAt(Config.LobbyPosition + Vector3.new(0, 3, 9)) == nil)
		end,
	},
	{
		name = "the most voted topic wins, and ties are settled by the roll",
		run = function()
			expect(Rules.pickTopic({ 0, 3, 1 }, 0.9) == 2)
			expect(Rules.pickTopic({ 2, 0, 2 }, 0) == 1)
			expect(Rules.pickTopic({ 2, 0, 2 }, 0.99) == 3)
			expect(Rules.pickTopic({ 0, 0, 0 }, 0.5) == 2)
		end,
	},
	{
		name = "every topic's questions are well formed, with enough for a race",
		run = function()
			for index, topic in Config.Topics do
				local seen, counts = {}, { 0, 0, 0 }
				for _, row in Questions.ByTopic[index] do
					local key = row.prompt .. row.flag
					expect(not seen[key], `asked twice: {key}`)
					seen[key] = true
					counts[row.difficulty] += 1
					expect(#row.choices == 4, row.prompt)
					local choices = {}
					for _, choice in row.choices do
						expect(type(choice) == "string" and choice ~= "", row.prompt)
						expect(not choices[choice], `repeated answer: {row.prompt}`)
						choices[choice] = true
					end
				end
				-- A race asks three of each difficulty.
				expect(math.min(counts[1], counts[2], counts[3]) >= 3, `{topic.id} is too small`)
			end
		end,
	},
	{
		name = "a drawn question points at its right answer",
		run = function()
			for index in Config.Topics do
				local right = {}
				for _, row in Questions.ByTopic[index] do
					right[row.prompt .. row.flag] = row.choices[1]
				end
				for _ = 1, 40 do
					local question = Questions.draw(index, 2)
					local key = question.prompt .. question.flag
					expect(question.choices[question.answer] == right[key], key)
				end
			end
		end,
	},
}

function Tests.run(): boolean
	local failed = 0
	for _, case in CASES do
		local ok, problem = pcall(case.run)
		if ok then
			print(`[PASS] {case.name}`)
		else
			failed += 1
			print(`[FAIL] {case.name}: {problem}`)
		end
	end
	print(`[Tests] {#CASES - failed} passed, {failed} failed`)
	return failed == 0
end

return Tests
