--!strict
-- The race HUD: progress track, question card, answers, clock and announcements. It only
-- draws what it is given; init.client.luau decides when.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)
local Flag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Flag") :: ModuleScript)
local Kit = require(script.Parent.Kit)

local HURRY_SECONDS = 5
local WIDTH = 680
local RING = 56 -- the clock

local Hud = {}

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "RaceHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- Up beside Roblox's own buttons, so that the course below stays in view.
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

-- Laid out 680 px wide, then scaled to the screen.
local stage = Instance.new("Frame")
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0)
stage.Position = UDim2.new(0.5, 0, 0, 8)
stage.Size = UDim2.fromOffset(WIDTH, 400)
stage.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = stage

-- Progress track: one colored length for each world, and a dot for each racer.
local TRACK = WIDTH - 74
local progress = Kit.frame(stage, 6, 10, TRACK, 8)
for index, theme in Config.Themes do
	local width = TRACK / #Config.Themes
	local length = Kit.panel(progress, (index - 1) * width + 1, 0, width - 3, 8, theme.ground, 4)
	Kit.outline(length, 1.5)
end
local place = Kit.text(stage, WIDTH - 62, 0, 62, 28, 25)
place.TextColor3 = Config.BayColors[4]
Kit.outline(place, 2)

local me = Instance.new("ImageLabel")
me.AnchorPoint = Vector2.new(0.5, 0.5)
me.Size = UDim2.fromOffset(28, 28)
me.BackgroundColor3 = Kit.White
me.Image = `rbxthumb://type=AvatarHeadShot&id={math.max(1, player.UserId)}&w=48&h=48`
me.ZIndex = 5
me.Parent = progress
Kit.corner(me, 14)
Kit.outline(me, 3, Config.BayColors[4])

-- Question card, with the answers inside
local CARD, ASKING = 86, 134 -- its height without and with answers
local card = Kit.panel(stage, 0, 38, WIDTH, ASKING, Kit.Ink, 14)
card.BackgroundTransparency = 0.05
Kit.edge(card, Kit.Quiz)
local info = Kit.text(card, 14, 9, WIDTH - 110, 15, 13)
info.FontFace = Kit.Plain
info.TextColor3 = Kit.Soft
info.TextXAlignment = Enum.TextXAlignment.Left
local prompt = Kit.text(card, 14, 25, WIDTH - 110, 52, 25)
prompt.TextXAlignment = Enum.TextXAlignment.Left
local flag = Kit.frame(card, 14, 11, 96, 64)
Kit.outline(flag, 2, Kit.Empty)
local drawnFlag = ""

-- The clock: a ring that empties. Each half is a full ring seen through a window, with a
-- gradient that hides the part already gone.
local clock = Kit.frame(card, WIDTH - RING - 14, 14, RING, RING)
local rim = Kit.panel(clock, 0, 0, RING, RING, Kit.Empty, RING / 2)
local halves: { { ring: Frame, mask: UIGradient } } = {}
for side = 0, 1 do
	local window = Kit.frame(rim, side * RING / 2, 0, RING / 2, RING)
	window.ClipsDescendants = true
	local ring = Kit.panel(window, -side * RING / 2, 0, RING, RING, Config.BayColors[4], RING / 2)
	local mask = Instance.new("UIGradient")
	mask.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.499, 0),
		NumberSequenceKeypoint.new(0.501, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	mask.Parent = ring
	halves[side + 1] = { ring = ring, mask = mask }
end
local face = Kit.panel(clock, 5, 5, RING - 10, RING - 10, Kit.Ink, RING / 2)
local seconds = Kit.text(face, 5, 8, RING - 20, RING - 26, 26)
local shownSecond = 0

-- Answers, each with its letter on the colour of its lane.
local answers = Kit.frame(card, 12, 84, WIDTH - 24, 38)
type Chip = { frame: Frame, tile: Frame, label: TextLabel, letter: TextLabel }
local chips: { Chip } = {}
for bay = 1, 4 do
	local width = (WIDTH - 24 - 3 * 8) / 4
	local frame = Kit.panel(answers, (bay - 1) * (width + 8), 0, width, 38, Kit.Row, 9)
	local tile = Kit.panel(frame, 0, 0, 38, 38, Config.BayColors[bay], 9)
	local letter = Kit.text(tile, 4, 6, 30, 26, 24)
	letter.TextColor3 = Kit.Ink
	letter.Text = Config.Letters[bay]
	local label = Kit.text(frame, 45, 3, width - 50, 32, 18)
	label.TextXAlignment = Enum.TextXAlignment.Left
	chips[bay] = { frame = frame, tile = tile, label = label, letter = letter }
end
local shownCorrect = 0

-- Announcements
local shout = Kit.frame(stage, 0, 178, WIDTH, 80)
local banner = Kit.text(shout, 0, 0, WIDTH, 32, 29)
Kit.outline(banner, 3)
local detail = Kit.text(shout, 40, 32, WIDTH - 80, 18, 16)
Kit.outline(detail, 2)
local verdict = Kit.text(shout, 40, 51, WIDTH - 80, 28, 25)
Kit.outline(verdict, 3)

-- Spectating
local watch = Instance.new("TextButton")
watch.AnchorPoint = Vector2.new(0.5, 1)
watch.Position = UDim2.new(0.5, 0, 1, -16)
watch.Size = UDim2.fromOffset(280, 46)
watch.BackgroundColor3 = Kit.Ink
watch.AutoButtonColor = false
watch.Text = ""
watch.Visible = false
watch.Parent = gui
Kit.corner(watch, 12)
Kit.edge(watch, Kit.Quiz)
Kit.squish(watch)
local watching = Kit.text(watch, 14, 10, 212, 26, 19)
Kit.icon(watch, "next", 252, 23, 24)
Hud.watchNext = watch.Activated

-- On a phone the card is small but its words are not: it never shrinks below 0.74 unless the
-- screen is held upright.
local function fit()
	local size = gui.AbsoluteSize
	scale.Scale = math.min(math.clamp(size.Y / 720, 0.74, 1.3), size.X / (WIDTH + 20))
	-- A UIScale leaves the size limit of scaled text alone.
	for _, limit in stage:GetDescendants() do
		if limit:IsA("UITextSizeConstraint") then
			local base = limit:GetAttribute("Base") or limit.MaxTextSize
			limit:SetAttribute("Base", base)
			limit.MaxTextSize = math.round((base :: number) * math.max(scale.Scale, 1))
		end
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

export type View = {
	phase: string,
	number: number,
	prompt: string,
	flag: string, -- a flag code, or "" for none
	topic: string,
	answers: { string },
	correct: number, -- 0 while hidden
	racersLeft: number,
	racing: boolean, -- whether this player is still in
	headline: string,
	detail: string,
}

function Hud.show(view: View)
	local asking = view.phase == "Question" or view.phase == "Locked" or view.phase == "Reveal"
	local running = asking or view.phase == "Sprint"
	card.Visible = running
	answers.Visible = asking
	progress.Visible = running or view.phase == "Ready"
	place.Visible = running and view.racing
	me.Visible = view.racing

	card.Size = UDim2.fromOffset(WIDTH, if asking then ASKING else CARD)
	prompt.Text = if asking then view.prompt else "First over the line wins!"
	local flagged = asking and view.flag ~= ""
	flag.Visible = flagged
	if flagged and view.flag ~= drawnFlag then
		drawnFlag = view.flag
		Flag.draw(flag, view.flag)
	end
	for _, label in { prompt, info } do
		local indent = if flagged then 124 else 14
		label.Position = UDim2.fromOffset(indent, label.Position.Y.Offset)
		label.Size = UDim2.fromOffset(WIDTH - 96 - indent, label.Size.Y.Offset)
	end
	info.Text = `{if asking then `Question {view.number}` else "Final sprint"}  ·  {view.topic}`
		.. `  ·  {view.racersLeft} left`
		.. (if view.racing then "" else "  ·  Spectating")
	for bay, chip in chips do
		local right = view.correct == bay
		local faded = view.correct ~= 0 and not right
		local text = view.answers[bay] or ""
		chip.label.Text = text
		chip.frame.BackgroundColor3 = if right then Color3.fromRGB(31, 160, 84) else Kit.Row
		chip.tile.BackgroundColor3 = Config.BayColors[bay]:Lerp(Kit.Ink, if faded then 0.6 else 0)
		chip.label.TextTransparency = if faded then 0.55 else 0
		if right and shownCorrect ~= bay then
			Kit.pop(chip.frame, 1.35)
		end
	end
	shownCorrect = view.correct
	banner.Text = view.headline
	detail.Text = view.detail
	-- Announcements move up when there is no card above them.
	shout.Position = UDim2.fromOffset(0, if running then (if asking then 178 else 130) else 40)
end

-- Bounces in whatever the new phase brought.
function Hud.enterPhase(phase: string)
	if phase == "Question" or phase == "Sprint" then
		Kit.pop(card, 0.8)
	end
	Kit.pop(shout)
end

function Hud.setVerdict(text: string, color: Color3?)
	verdict.Text = text
	verdict.TextColor3 = color or Kit.White
end

function Hud.setHeadline(text: string)
	banner.Text = text
end

-- `total` is how long the clock ran for when it started.
function Hud.setClock(left: number, total: number)
	local second = math.ceil(left)
	local hurry = left <= HURRY_SECONDS
	local share = math.clamp(left / math.max(total, 0.1), 0, 1)
	-- It empties clockwise from the top: first the right half, then the left.
	halves[2].mask.Rotation = math.clamp(1 - share, 0, 0.5) * 360 + 180
	halves[1].mask.Rotation = math.clamp(0.5 - share, 0, 0.5) * 360
	for _, half in halves do
		half.ring.BackgroundColor3 = if hurry then Config.WrongColor else Config.BayColors[4]
	end
	seconds.Text = tostring(second)
	seconds.TextColor3 = if hurry then Config.WrongColor:Lerp(Kit.White, 0.35) else Kit.White
	if second ~= shownSecond and hurry and second > 0 then
		Kit.pop(clock, 1.2)
	end
	shownSecond = second
end

local dots: { Frame } = {}

-- Moves the markers. `others` are the other racers' distances down the course.
function Hud.setProgress(mine: number?, others: { number })
	local function along(distance: number): UDim2
		return UDim2.fromOffset(math.clamp(distance / Config.FinishDistance, 0, 1) * TRACK, 4)
	end
	while #dots < #others do
		local dot = Kit.frame(progress, 0, 0, 11, 11)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundTransparency = 0
		dot.BackgroundColor3 = Kit.White
		dot.ZIndex = 3
		Kit.corner(dot, 6)
		Kit.outline(dot, 2)
		table.insert(dots, dot)
	end
	local ahead = 0
	for index, dot in dots do
		local distance = others[index]
		dot.Visible = distance ~= nil
		if distance then
			dot.Position = along(distance)
			if mine and distance > mine then
				ahead += 1
			end
		end
	end
	if mine then
		me.Position = along(mine)
		local rank = ahead + 1
		local tens, ones = rank % 100, rank % 10
		local ending = "th"
		if tens < 11 or tens > 13 then
			ending = if ones == 1
				then "st"
				elseif ones == 2 then "nd"
				elseif ones == 3 then "rd"
				else "th"
		end
		place.Text = rank .. ending
	end
end

function Hud.setWatching(name: string?)
	watch.Visible = name ~= nil
	watching.Text = `Watching {name or ""}`
end

return Hud
