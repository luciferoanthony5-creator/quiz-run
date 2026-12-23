--!strict
-- Runs the show: intermission, questions until one contestant is left, then the winner.
-- Clients read everything they show from attributes on ReplicatedStorage.RoundState; the
-- right answer is only written there once the pads are locked and judged.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Arena = require(script.Parent.Arena)
local Bots = require(script.Parent.Bots)
local Questions = require(script.Parent.Questions)
local Rules = require(script.Parent.Rules)

local TICK = 0.1

type Contestant = {
	name: string,
	player: Player?, -- nil for a bot
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	correct: number,
	pad: number?,
	padSince: number,
}

local RoundService = {}

local state = Instance.new("Configuration")
local standing: { Contestant } = {}
local botModels: { Model } = {}
-- Where a contestant who fell off by accident is put back.
local rescueAt: CFrame? = nil

local function show(values: { [string]: any })
	for name, value in values do
		state:SetAttribute(name, value)
	end
end

local function startClock(seconds: number)
	show({ EndsAt = Workspace:GetServerTimeNow() + seconds, PhaseSeconds = seconds })
end

local function say(headline: string, detail: string)
	show({ Headline = headline, Detail = detail })
end

local function present(one: Contestant): boolean
	if one.player and one.player.Parent ~= Players then
		return false
	end
	return one.model.Parent ~= nil and one.root.Parent ~= nil and one.humanoid.Health > 0
end

local function leave(one: Contestant)
	if one.player then
		one.player:SetAttribute("Standing", false)
	end
end

local function keep(test: (Contestant) -> boolean)
	local left = {}
	for _, one in standing do
		if test(one) then
			table.insert(left, one)
		else
			leave(one)
		end
	end
	standing = left
	show({ Standing = #standing })
end

local function anyPlayersLeft(): boolean
	for _, one in standing do
		if one.player then
			return true
		end
	end
	return false
end

local function put(one: Contestant, at: CFrame)
	one.model:PivotTo(at)
	one.root.AssemblyLinearVelocity = Vector3.zero
end

-- Waits while keeping the standing list honest: whoever left or died is out, and whoever
-- fell off without losing is put back.
local function waitFor(seconds: number, eachTick: (() -> ())?)
	local ends = os.clock() + seconds
	while os.clock() < ends do
		keep(present)
		for _, one in standing do
			if rescueAt and one.root.Position.Y < Config.CatchY then
				put(one, rescueAt)
			end
		end
		if eachTick then
			eachTick()
		end
		task.wait(TICK)
	end
	keep(present)
end

local function trackPads()
	for _, one in standing do
		local pad = Rules.padAt(one.root.Position)
		if pad ~= one.pad then
			one.pad = pad
			one.padSince = os.clock()
		end
	end
end

local function enter(model: Model, player: Player?, name: string)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	table.insert(standing, {
		name = name,
		player = player,
		model = model,
		humanoid = humanoid,
		root = root,
		correct = 0,
		pad = nil,
		padSince = 0,
	})
	if player then
		player:SetAttribute("Standing", true)
	end
end

local function gather()
	standing = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			enter(player.Character, player, player.DisplayName)
		end
	end
	for index = 1, Config.FillWithBotsTo - #standing do
		local model = Bots.create(index, Arena.startSpot(#standing + 1))
		if model then
			Arena.ghost(model)
			table.insert(botModels, model)
			enter(model, nil, model.Name)
		end
	end
	show({ Standing = #standing })
end

local function names(list: { Contestant }): string
	local shown = {}
	for index = 1, math.min(3, #list) do
		table.insert(shown, list[index].name)
	end
	local more = #list - #shown
	return table.concat(shown, ", ") .. (if more > 0 then ` and {more} more` else "")
end

local function describe(outcome: string, out: { Contestant }): (string, string)
	if outcome == "WrongOut" then
		return `{#out} eliminated!`, names(out)
	elseif outcome == "AllRight" then
		return "Everybody got it!", "Nobody is out"
	elseif outcome == "AllWrong" then
		return "Nobody got it!", "Everybody survives"
	elseif outcome == "SlowestOut" then
		return "All correct, but too slow!", `{names(out)} got there last`
	end
	return "Nobody got it!", `{names(out)} had the fewest right answers`
end

local function askQuestion(number: number)
	local difficulty = Rules.difficulty(number)
	local suddenDeath = Rules.isSuddenDeath(number)
	local question = Questions.draw(difficulty)
	local seconds = Rules.answerSeconds(number)
	if not anyPlayersLeft() then
		seconds = math.min(seconds, Config.BotsOnlyAnswerSeconds)
	end

	Arena.reset()
	rescueAt = Arena.startSpot(1)
	for index, one in standing do
		put(one, Arena.startSpot(index))
		one.pad = nil
		one.padSince = os.clock()
	end
	Arena.showQuestion(question.prompt, question.choices)
	local values: { [string]: any } = {
		Number = number,
		Prompt = question.prompt,
		SuddenDeath = suddenDeath,
		Correct = 0,
	}
	for pad, choice in question.choices do
		values["Answer" .. pad] = choice
	end
	show(values)
	say("", if suddenDeath then "SUDDEN DEATH: the slowest right answer is out too" else "")
	startClock(seconds)
	show({ Phase = "Question" })

	local open = true
	for _, one in standing do
		if not one.player then
			Bots.answer(one.model, question.answer, difficulty, function()
				return open
			end)
		end
	end
	waitFor(seconds, trackPads)
	open = false

	-- Time is up: where they stand now is their answer.
	trackPads()
	Arena.setWalls(true)
	local judged = table.clone(standing)
	local verdict = Rules.judge(judged, question.answer, suddenDeath)
	for _, one in judged do
		if one.pad == question.answer then
			one.correct += 1
		end
		if not one.player then
			one.humanoid:MoveTo(one.root.Position)
		end
	end
	say("Locked in!", "")
	show({ Phase = "Locked" })
	rescueAt = CFrame.new(Config.padCenter(question.answer) + Vector3.new(0, 4, 0))
	task.wait(Config.LockSeconds)

	local out = {}
	for index, one in judged do
		if verdict.out[index] then
			table.insert(out, one)
		end
	end
	Arena.reveal(question.answer)
	local headline, detail = describe(verdict.outcome, out)
	say(headline, detail)
	show({ Correct = question.answer, Phase = "Reveal" })
	keep(function(one)
		return table.find(out, one) == nil
	end)
	waitFor(Config.RevealSeconds)

	if verdict.outcome == "WrongOut" then
		Arena.drop(question.answer)
	end
	waitFor(Config.DropSeconds)
	-- The pit takes nearly all of them; this gets whoever is left, and the sudden death ones.
	for _, one in out do
		if one.humanoid.Parent and one.humanoid.Health > 0 then
			one.humanoid.Health = 0
		end
		if not one.player then
			one.model:Destroy()
		end
	end
end

local function celebrate()
	Arena.reset()
	local winner = standing[1]
	if winner then
		local at = Arena.celebrate()
		rescueAt = at
		put(winner, at)
		say(`{winner.name} wins!`, "The last one standing")
		if winner.player then
			local stats = winner.player:FindFirstChild("leaderstats")
			local wins = stats and stats:FindFirstChild("Wins")
			if wins and wins:IsA("IntValue") then
				wins.Value += 1
			end
		end
	else
		say("No winner", "Everybody left the arena")
	end
	print(`[Round] Winner: {if winner then winner.name else "nobody"}`)
	startClock(Config.WinnerSeconds)
	show({ Phase = "Winner" })
	waitFor(Config.WinnerSeconds)
end

local function cleanUp()
	rescueAt = nil
	for _, one in standing do
		if one.player and present(one) then
			put(one, Arena.loungeSpot())
		end
		leave(one)
	end
	standing = {}
	for _, model in botModels do
		model:Destroy()
	end
	table.clear(botModels)
	Arena.reset()
end

local function intermission()
	local needed = if Config.FillWithBotsTo >= 2 then 1 else 2
	show({ Phase = "Intermission", Standing = 0, Correct = 0, SuddenDeath = false, Number = 0 })
	while #Players:GetPlayers() < needed do
		say("Waiting for players", "")
		show({ EndsAt = 0 })
		task.wait(0.5)
	end
	say("Next round soon", "Stand on the right answer. Wrong floors drop!")
	startClock(Config.IntermissionSeconds)
	task.wait(Config.IntermissionSeconds)
end

local function playRound()
	gather()
	local number = 0
	while #standing > 1 do
		number += 1
		askQuestion(number)
		print(`[Round] Question {number}: {#standing} left standing`)
	end
	-- Fewer than two entered: nothing was played, so nobody has won.
	if number > 0 then
		celebrate()
	end
end

local function welcome(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = stats
	stats.Parent = player
end

function RoundService.start()
	state.Name = "RoundState"
	show({ Phase = "Intermission", Headline = "", Detail = "", EndsAt = 0, PhaseSeconds = 1 })
	state.Parent = ReplicatedStorage
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end

	while true do
		intermission()
		local ok, problem = xpcall(playRound, debug.traceback)
		if not ok then
			warn(`[Round] Round abandoned: {problem}`)
		end
		cleanUp()
	end
end

return RoundService
