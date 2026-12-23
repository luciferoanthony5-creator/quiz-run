--!strict
-- The question bank. It lives on the server so clients cannot read the answers. Each topic
-- is a child module named after its id in Config.Topics, holding rows of: difficulty (1 easy,
-- 2 medium, 3 hard), question, RIGHT answer, three wrong ones and, optionally, a flag code.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

export type Row = { difficulty: number, prompt: string, choices: { string }, flag: string }
export type Question = { prompt: string, choices: { string }, answer: number, flag: string }

local Questions = {}

-- Rows for each topic, in the order of Config.Topics; choices[1] is the right answer.
Questions.ByTopic = {} :: { { Row } }
for index, topic in Config.Topics do
	local rows: { Row } = {}
	for _, row in (require :: any)(script:FindFirstChild(topic.id)) do
		table.insert(rows, {
			difficulty = row[1],
			prompt = row[2],
			choices = { row[3], row[4], row[5], row[6] },
			flag = row[7] or "",
		})
	end
	Questions.ByTopic[index] = rows
end

local random = Random.new()
local decks: { [string]: { Row } } = {}

-- Draws a question with its answers shuffled into the four lanes. Nothing repeats until every
-- question of that topic and difficulty has been asked in this server.
function Questions.draw(topic: number, difficulty: number): Question
	local key = `{topic}/{difficulty}`
	local deck = decks[key]
	if deck == nil or #deck == 0 then
		deck = {}
		for _, row in Questions.ByTopic[topic] do
			if row.difficulty == difficulty then
				table.insert(deck, row)
			end
		end
		random:Shuffle(deck)
		decks[key] = deck
	end
	local row = table.remove(deck) :: Row
	local choices = table.clone(row.choices)
	random:Shuffle(choices)
	return {
		prompt = row.prompt,
		choices = choices,
		answer = table.find(choices, row.choices[1]) :: number,
		flag = row.flag,
	}
end

return Questions
