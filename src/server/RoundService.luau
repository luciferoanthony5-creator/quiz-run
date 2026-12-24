--!strict
-- Runs the show: intermission, a race through the quiz stages, the final sprint, the winner.
-- Clients read everything they show from attributes on ReplicatedStorage.RoundState; the
-- right answer is only written there once the bays are locked and judged.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Track =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Track") :: ModuleScript)
local Bots = require(script.Parent.Bots)
local Course = require(script.Parent.Course)
local Obstacles = require(script.Parent.Obstacles)
local Questions = require(script.Parent.Questions)
local Rules = require(script.Parent.Rules)

local TICK = 0.1
local RACER_TAG = "Racer" -- on the model of everyone still standing; clients follow these

type Racer = {
	name: string,
	player: Player?, -- nil for a bot
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	stage: number, -- of the checkpoint
	checkpoint: number, -- index into Config.Checkpoints
}

local RoundService = {}

local state = Instance.new("Configuration")
local standing: { Racer } = {}
local botModels: { Model } = {}
local stageNow = 1
local topicNow = 1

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

local function present(one: Racer): boolean
	if one.player and one.player.Parent ~= Players then
		return false
	end
	return one.model.Parent ~= nil and one.root.Parent ~= nil and one.humanoid.Health > 0
end

local function leave(one: Racer)
	one.model:RemoveTag(RACER_TAG)
	if one.player then
		one.player:SetAttribute("Standing", false)
	end
end

local function keep(test: (Racer) -> boolean)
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

local function put(one: Racer, at: CFrame)
	one.model:PivotTo(at)
	one.root.AssemblyLinearVelocity = Vector3.zero
end

-- Remembers the last solid ground a racer reached in this stage.
local function noteCheckpoint(one: Racer)
	if one.stage ~= stageNow then
		one.stage, one.checkpoint = stageNow, 1
	end
	local position = one.root.Position
	local stage, forward, _, height = Track.locate(position)
	local following = Config.Checkpoints[one.checkpoint + 1]
	if stage == stageNow and following and forward > following + 0.5 and height > 1 then
		one.checkpoint += 1
	end
end

local function backToCheckpoint(one: Racer)
	noteCheckpoint(one)
	put(one, Course.checkpointSpot(stageNow, one.checkpoint, one.root.Position))
end

-- Waits while keeping the standing list honest: whoever left or died is out, and whoever
-- fell goes back to their last checkpoint. Ends early when `eachTick` returns true.
local function waitFor(seconds: number, eachTick: (() -> boolean)?)
	local ends = os.clock() + seconds
	while os.clock() < ends do
		keep(present)
		for _, one in standing do
			if one.root.Position.Y < Config.CatchY then
				backToCheckpoint(one)
			else
				noteCheckpoint(one)
			end
		end
		if eachTick and eachTick() then
			break
		end
		task.wait(TICK)
	end
	keep(present)
end

local function enter(model: Model, player: Player?, name: string)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	local one: Racer = {
		name = name,
		player = player,
		model = model,
		humanoid = humanoid,
		root = root,
		stage = 1,
		checkpoint = 1,
	}
	table.insert(standing, one)
	put(one, Course.startSpot(1, #standing))
	model:AddTag(RACER_TAG)
	if player then
		player:SetAttribute("Standing", true)
	end
end

-- Players who can see the game. Somebody who just joined may still be loading, or watching the
-- ad Roblox shows meanwhile; they wait in the lobby for the next race.
local function readyPlayers(): { Player }
	local ready = {}
	for _, player in Players:GetPlayers() do
		if player.Presence == Enum.PlayerPresence.Connected then
			table.insert(ready, player)
		end
	end
	return ready
end

local function gather()
	standing = {}
	for _, player in readyPlayers() do
		if player.Character then
			enter(player.Character, player, player.DisplayName)
		end
	end
	-- No player made it in: leave the course empty instead of letting bots race each other.
	local bots = if #standing > 0 then Config.FillWithBotsTo - #standing else 0
	for index = 1, bots do
		local model = Bots.create(index, Course.startSpot(1, #standing + 1))
		if model then
			Course.ghost(model)
			table.insert(botModels, model)
			enter(model, nil, model.Name)
		end
	end
	show({ Standing = #standing })
end

-- Takes racers out. Whoever stands on a wrong answer (`caught`) falls with it or burns on
-- it; everybody else, too slow to have an answer, is flung off the course.
local function eliminate(out: { Racer }, fate: Obstacles.Fate, caught: (Racer) -> boolean)
	keep(function(one)
		return table.find(out, one) == nil
	end)
	for _, one in out do
		if not one.root.Parent or one.humanoid.Health <= 0 then
			continue
		end
		if caught(one) then
			if fate == "Burn" then
				one.humanoid.Health = 0
			end
			continue
		end
		local attachment = Instance.new("Attachment")
		attachment.Parent = one.root
		local fling = Instance.new("LinearVelocity")
		fling.Attachment0 = attachment
		fling.MaxForce = math.huge
		fling.VectorVelocity = Vector3.new(math.random(-50, 50), 130, math.random(20, 60))
		fling.Parent = one.root
		one.humanoid.PlatformStand = true
	end
	task.delay(1.4, function()
		for _, one in out do
			if one.humanoid.Parent then
				one.humanoid.Health = 0
			end
			if not one.player then
				one.model:Destroy()
			end
		end
	end)
end

local function names(list: { Racer }): string
	local shown = {}
	for index = 1, math.min(3, #list) do
		table.insert(shown, list[index].name)
	end
	local more = #list - #shown
	return table.concat(shown, ", ") .. (if more > 0 then ` and {more} more` else "")
end

-- Sends every bot down the stage. `choose` gives each one its bay (0 for none) and where to
-- stop.
local function sendBots(choose: () -> (number, Vector3), mayRun: () -> boolean)
	for _, one in standing do
		if not one.player then
			local bay, target = choose()
			Bots.run(one.model, Course.route(stageNow, bay), target, mayRun)
		end
	end
end

local function playStage(stage: number)
	stageNow = stage
	local difficulty = Rules.difficulty(stage)
	local question = Questions.draw(topicNow, difficulty)
	local seconds = Rules.answerSeconds(stage)

	Course.showQuestion(stage, question)
	local values: { [string]: any } = {
		Number = stage,
		Prompt = question.prompt,
		Flag = question.flag,
		Correct = 0,
	}
	for bay, choice in question.choices do
		values["Answer" .. bay] = choice
	end
	show(values)
	say("", "")
	startClock(seconds)
	show({ Phase = "Question" })

	local open = true
	sendBots(function()
		local bay = Bots.guess(question.answer, difficulty)
		local x = Config.bayX(bay) + math.random(-4, 4)
		return bay, Track.at(stage, x, 0, Config.BaysFrom + math.random(9, 24))
	end, function()
		return open
	end)

	local function bayOf(one: Racer): number
		return Rules.bayAt(one.root.Position, stage) or 0
	end
	local ends = os.clock() + seconds
	local hurried = false
	waitFor(seconds, function()
		local everyoneIn = true
		for _, one in standing do
			everyoneIn = everyoneIn and bayOf(one) > 0
		end
		if everyoneIn and not hurried and ends - os.clock() > Config.EveryoneInSeconds then
			hurried = true
			ends = os.clock() + Config.EveryoneInSeconds
			startClock(Config.EveryoneInSeconds)
		end
		return #standing == 0 or os.clock() >= ends
	end)
	open = false

	-- Time is up: the bay they stand in now is their answer.
	Course.lockBays(stage)
	local judged = table.clone(standing)
	local bays = {}
	for index, one in judged do
		bays[index] = bayOf(one)
		if not one.player then
			one.humanoid:MoveTo(one.root.Position)
		end
	end
	local verdict = Rules.judge(bays, question.answer)
	say("Locked in!", "")
	show({ Phase = "Locked" })
	task.wait(Config.LockSeconds)

	local out = {}
	for index, one in judged do
		if verdict.out[index] then
			table.insert(out, one)
		end
	end
	local fate = Course.reveal(stage, question.answer, verdict.outcome == "AllWrong")
	if verdict.outcome == "SomeOut" then
		say(`{#out} eliminated!`, names(out))
	elseif verdict.outcome == "AllRight" then
		say("Everybody got it!", "Nobody is out")
	else
		say("Nobody got it!", "Everybody moves on")
	end
	show({ Correct = question.answer, Phase = "Reveal" })
	eliminate(out, fate, function(one)
		return bayOf(one) > 0
	end)

	-- From here a fall, or a wrong bay that everyone survived, leads to the next stage.
	stageNow = stage + 1
	if verdict.outcome == "AllWrong" then
		for index, one in standing do
			put(one, Course.startSpot(stageNow, index))
		end
	end
	waitFor(Config.RevealSeconds)
end

-- No question: the first racer over the line wins and everybody else is out.
local function playSprint()
	local stage = Config.Stages
	stageNow = stage
	say("FINAL SPRINT!", "First over the line wins")
	startClock(Config.SprintSeconds)
	show({ Phase = "Sprint", Number = stage, Correct = 0 })
	local open = true
	sendBots(function()
		return 0, Track.at(stage, math.random(-10, 10), 0, Config.FinishAt + 4)
	end, function()
		return open
	end)

	local winner: Racer? = nil
	local function check(timeUp: boolean): boolean
		local distances = {}
		for index, one in standing do
			distances[index] = Track.distance(one.root.Position)
		end
		local index = Rules.sprintWinner(distances, timeUp)
		winner = if index then standing[index] else nil
		return winner ~= nil or #standing == 0
	end
	waitFor(Config.SprintSeconds, function()
		return check(false)
	end)
	if not winner or not table.find(standing, winner) then
		check(true)
	end
	open = false
	local out = {}
	for _, one in standing do
		if one ~= winner then
			table.insert(out, one)
		end
	end
	eliminate(out, "Drop", function()
		return false
	end)
end

local function celebrate()
	stageNow = Config.Stages
	local winner = standing[1]
	if winner then
		put(winner, Course.celebrate())
		winner.humanoid:MoveTo(winner.root.Position)
		say(`{winner.name} wins!`, "The last one standing")
		if winner.player then
			local stats = winner.player:FindFirstChild("leaderstats")
			local wins = stats and stats:FindFirstChild("Wins")
			if wins and wins:IsA("IntValue") then
				wins.Value += 1
			end
		end
	else
		say("No winner", "Everybody left the race")
	end
	print(`[Round] Winner: {if winner then winner.name else "nobody"}`)
	startClock(Config.WinnerSeconds)
	show({ Phase = "Winner" })
	waitFor(Config.WinnerSeconds)
end

local function cleanUp()
	for _, one in standing do
		if one.player and present(one) then
			put(one, Course.lobbySpot())
		end
		leave(one)
	end
	standing = {}
	for _, model in botModels do
		model:Destroy()
	end
	table.clear(botModels)
	Course.reset()
end

-- A vote is a player standing on a topic's pad.
local function countVotes(): { number }
	local votes = table.create(#Config.Topics, 0)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local topic = if root and root:IsA("BasePart") then Rules.topicAt(root.Position) else nil
		if topic then
			votes[topic] += 1
		end
	end
	return votes
end

local function intermission()
	local needed = if Config.FillWithBotsTo >= 2 then 1 else 2
	show({ Phase = "Intermission", Standing = 0, Correct = 0, Number = 0 })
	while #readyPlayers() < needed do
		say("Waiting for players", "")
		show({ EndsAt = 0 })
		task.wait(0.5)
	end
	say("Next race soon", "Stand on a pad to vote for the next quiz")
	startClock(Config.IntermissionSeconds)
	local votes = {}
	local ends = os.clock() + Config.IntermissionSeconds
	while os.clock() < ends do
		votes = countVotes()
		Course.showVotes(votes)
		task.wait(0.25)
	end
	topicNow = Rules.pickTopic(votes, math.random())
	show({ Topic = topicNow })
end

local function playRound()
	stageNow = 1
	gather()
	-- Fewer than two entered: there is nobody to race, so nobody wins.
	if #standing < 2 then
		return
	end
	say("Get ready!", `This race: {Config.Topics[topicNow].name}`)
	startClock(Config.ReadySeconds)
	show({ Phase = "Ready" })
	waitFor(Config.ReadySeconds)
	Course.openStart()

	for stage = 1, Config.Stages - 1 do
		if #standing <= 1 then
			break
		end
		playStage(stage)
		print(`[Round] Question {stage}: {#standing} left standing`)
	end
	if #standing > 1 then
		playSprint()
	end
	celebrate()
end

local function welcome(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = stats
	stats.Parent = player
end

-- Hot parts send a racer back to their checkpoint. They come and go with each race's parkour.
local function watchHotParts()
	local function watchOne(part: Instance)
		(part :: BasePart).Touched:Connect(function(hit)
			for _, one in standing do
				if hit:IsDescendantOf(one.model) then
					backToCheckpoint(one)
					return
				end
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(Obstacles.HotTag):Connect(watchOne)
	for _, part in CollectionService:GetTagged(Obstacles.HotTag) do
		watchOne(part)
	end
	task.spawn(function()
		while true do
			Obstacles.stepPulses()
			task.wait(TICK)
		end
	end)
end

function RoundService.start()
	state.Name = "RoundState"
	show({ Phase = "Intermission", Headline = "", Detail = "", EndsAt = 0, PhaseSeconds = 1 })
	state.Parent = ReplicatedStorage
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end
	watchHotParts()

	while true do
		intermission()
		local ok, problem = xpcall(playRound, debug.traceback)
		if not ok then
			warn(`[Round] Race abandoned: {problem}`)
		end
		cleanUp()
	end
end

return RoundService
