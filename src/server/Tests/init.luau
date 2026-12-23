--!strict
-- Studio test runner. Runs at server start when ServerScriptService has the attribute
-- RunTests = true. Prints one line per case and returns true only if everything passed.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Questions = require(script.Parent.Questions)
local Rules = require(script.Parent.Rules)

local Tests = {}

-- Fails the case at the line that called it.
local function expect(condition: any, message: string?)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local function entry(pad: number?, padSince: number?, correct: number?): Rules.Entry
	return { pad = pad, padSince = padSince or 0, correct = correct or 0 }
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "wrong pads and no pad are out, right pad survives",
		run = function()
			local verdict = Rules.judge({ entry(2), entry(1), entry(nil), entry(2) }, 2, false)
			expect(verdict.outcome == "WrongOut")
			expect(not verdict.out[1] and verdict.out[2] and verdict.out[3] and not verdict.out[4])
		end,
	},
	{
		name = "nobody right means nobody out",
		run = function()
			local verdict = Rules.judge({ entry(1), entry(nil) }, 2, false)
			expect(verdict.outcome == "AllWrong" and next(verdict.out) == nil)
		end,
	},
	{
		name = "sudden death: slowest right answer is out",
		run = function()
			local verdict = Rules.judge({ entry(2, 5), entry(2, 9), entry(2, 7) }, 2, true)
			expect(verdict.outcome == "SlowestOut")
			expect(verdict.out[2] and not verdict.out[1] and not verdict.out[3])
		end,
	},
	{
		name = "sudden death: fewest right answers goes when nobody is right",
		run = function()
			local verdict = Rules.judge({ entry(1, 0, 4), entry(nil, 0, 2) }, 2, true)
			expect(verdict.outcome == "WeakestOut" and verdict.out[2] and not verdict.out[1])
		end,
	},
	{
		name = "1000 random rounds all end with exactly one standing",
		run = function()
			local random = Random.new(1)
			for _ = 1, 1000 do
				local size = random:NextInteger(2, 30)
				local standing: { Rules.Entry } = {}
				for _ = 1, size do
					table.insert(standing, entry(nil))
				end
				local question = 0
				while #standing > 1 do
					question += 1
					expect(question <= Config.SuddenDeathFromQuestion + size, "round never ended")
					for _, one in standing do
						local pad = random:NextInteger(0, 4)
						one.pad = if pad == 0 then nil else pad
						one.padSince = random:NextNumber()
					end
					local verdict = Rules.judge(standing, 1, Rules.isSuddenDeath(question))
					local left = {}
					for index, one in standing do
						if not verdict.out[index] then
							table.insert(left, one)
						end
					end
					standing = left
				end
				expect(#standing == 1, "nobody left standing")
			end
		end,
	},
	{
		name = "pads are found by position and do not overlap",
		run = function()
			for pad = 1, 4 do
				local center = Config.padCenter(pad)
				expect(Rules.padAt(center + Vector3.new(0, 3, 0)) == pad)
				expect(Rules.padAt(center - Vector3.new(0, 20, 0)) == nil)
				if pad > 1 then
					local gap = (center - Config.padCenter(pad - 1)).Magnitude
					expect(gap > 2 * Config.PadRadius, "pads overlap")
				end
			end
			expect(Rules.padAt(Vector3.new(0, Config.FloorY + 3, 0)) == nil)
		end,
	},
	{
		name = "every question is well formed, and every difficulty has some",
		run = function()
			local seen, counts = {}, { 0, 0, 0 }
			for _, row in Questions.All do
				expect(not seen[row.prompt], `asked twice: {row.prompt}`)
				seen[row.prompt] = true
				counts[row.difficulty] += 1
				expect(#row.choices == 4, row.prompt)
				local choices = {}
				for _, choice in row.choices do
					expect(type(choice) == "string" and choice ~= "", row.prompt)
					expect(not choices[choice], `repeated answer: {row.prompt}`)
					choices[choice] = true
				end
			end
			expect(math.min(counts[1], counts[2], counts[3]) >= 10)
		end,
	},
	{
		name = "a drawn question points at its right answer",
		run = function()
			local right = {}
			for _, row in Questions.All do
				right[row.prompt] = row.choices[1]
			end
			for _ = 1, 100 do
				local question = Questions.draw(2)
				expect(question.choices[question.answer] == right[question.prompt])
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
