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
local WIDTH = 760

local Hud = {}

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "RaceHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- Laid out 760 px wide, then scaled to the screen.
local stage = Instance.new("Frame")
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0)
stage.Position = UDim2.fromScale(0.5, 0)
stage.Size = UDim2.fromOffset(WIDTH, 480)
stage.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = stage

-- Progress track: one colored length for each world, and a dot for each racer.
local TRACK = WIDTH - 130
local progress = Kit.frame(stage, 24, 8, TRACK, 18)
local bed = Kit.panel(progress, 0, 0, TRACK, 18, Kit.Ink, 9)
for index, theme in Config.Themes do
	local width = TRACK / #Config.Themes
	local length = Kit.frame(bed, (index - 1) * width + 4, 4, width - 8, 10)
	length.BackgroundTransparency = 0
	length.BackgroundColor3 = theme.ground
	Kit.corner(length, 5)
end
local place = Kit.text(stage, WIDTH - 92, 0, 84, 34, 32)
place.TextColor3 = Config.BayColors[4]
Kit.outline(place, 3)

local me = Instance.new("ImageLabel")
me.AnchorPoint = Vector2.new(0.5, 0.5)
me.Size = UDim2.fromOffset(32, 32)
me.BackgroundColor3 = Kit.White
me.Image = `rbxthumb://type=AvatarHeadShot&id={math.max(1, player.UserId)}&w=48&h=48`
me.ZIndex = 5
me.Parent = progress
Kit.corner(me, 16)
Kit.outline(me, 3, Config.BayColors[4])

-- Question card
local card = Kit.panel(stage, 20, 44, WIDTH - 40, 104, Kit.Panel, 20)
local badge = Kit.panel(card, -10, -8, 66, 44, Config.BayColors[4], 14)
local number = Kit.text(badge, 4, 4, 58, 36, 28)
number.TextColor3 = Kit.Ink
local prompt = Kit.text(card, 68, 10, WIDTH - 220, 62, 30)
local info = Kit.text(card, 68, 74, WIDTH - 220, 20, 18)
info.TextColor3 = Kit.Soft
local flag = Kit.frame(card, 70, 14, 114, 76)
Kit.outline(flag, 3)
local drawnFlag = ""
local clock = Kit.panel(card, WIDTH - 136, 12, 80, 80, Kit.White, 40)
local seconds = Kit.text(clock, 8, 14, 64, 52, 46)
seconds.TextColor3 = Kit.Ink

-- Answers
local answers = Kit.frame(stage, 20, 160, WIDTH - 40, 50)
local chips: { { frame: Frame, label: TextLabel, letter: TextLabel } } = {}
for bay = 1, 4 do
	local width = (WIDTH - 40 - 3 * 12) / 4
	local frame =
		Kit.panel(answers, (bay - 1) * (width + 12), 0, width, 50, Config.BayColors[bay], 14)
	local disc = Kit.frame(frame, 7, 8, 34, 34)
	disc.BackgroundTransparency = 0
	disc.BackgroundColor3 = Kit.Ink
	Kit.corner(disc, 17)
	local letter = Kit.text(disc, 4, 4, 26, 26, 24)
	letter.Text = Config.Letters[bay]
	local label = Kit.text(frame, 46, 4, width - 54, 42, 21)
	label.TextColor3 = Kit.Ink
	chips[bay] = { frame = frame, label = label, letter = letter }
end

-- Announcements
local shout = Kit.frame(stage, 0, 222, WIDTH, 130)
local banner = Kit.text(shout, 0, 0, WIDTH, 56, 52)
Kit.outline(banner, 4)
local detail = Kit.text(shout, 40, 56, WIDTH - 80, 28, 24)
Kit.outline(detail, 3)
local verdict = Kit.text(shout, 40, 88, WIDTH - 80, 38, 34)
Kit.outline(verdict, 3)

-- Spectating
local watch = Instance.new("TextButton")
watch.AnchorPoint = Vector2.new(0.5, 1)
watch.Position = UDim2.new(0.5, 0, 1, -24)
watch.Size = UDim2.fromOffset(300, 48)
watch.BackgroundColor3 = Kit.Panel
watch.FontFace = Kit.Font
watch.TextColor3 = Kit.White
watch.TextSize = 20
watch.Visible = false
watch.Parent = gui
Kit.corner(watch, 16)
Kit.outline(watch, 4)
Hud.watchNext = watch.Activated

local function fit()
	local size = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(size.X / (WIDTH + 40), size.Y / 620), 0.42, 1.25)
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

	number.Text = if asking then `Q{view.number}` else "GO!"
	prompt.Text = if asking then view.prompt else "Final sprint! First over the line wins"
	local flagged = asking and view.flag ~= ""
	flag.Visible = flagged
	if flagged and view.flag ~= drawnFlag then
		drawnFlag = view.flag
		Flag.draw(flag, view.flag)
	end
	for _, label in { prompt, info } do
		local indent = if flagged then 196 else 68
		label.Position = UDim2.fromOffset(indent, label.Position.Y.Offset)
		label.Size = UDim2.fromOffset(WIDTH - 152 - indent, label.Size.Y.Offset)
	end
	info.Text = `{view.topic}  •  {view.racersLeft} racers left`
		.. (if view.racing then "" else "  •  Spectating")
	for bay, chip in chips do
		local faded = view.correct ~= 0 and view.correct ~= bay
		chip.label.Text = view.answers[bay] or ""
		chip.frame.BackgroundColor3 = if view.correct == bay
			then Config.RightColor
			else Config.BayColors[bay]:Lerp(Kit.Ink, if faded then 0.65 else 0)
		chip.label.TextTransparency = if faded then 0.4 else 0
	end
	banner.Text = view.headline
	detail.Text = view.detail
	-- Announcements move up when there is no card above them.
	shout.Position = UDim2.fromOffset(0, if running then (if asking then 222 else 164) else 6)
end

-- Bounces in whatever the new phase brought.
function Hud.enterPhase(phase: string)
	if phase == "Question" or phase == "Sprint" then
		Kit.pop(card, 0.8)
		Kit.pop(answers, 0.8)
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

function Hud.setClock(left: number)
	seconds.Text = tostring(math.ceil(left))
	local hurry = left <= HURRY_SECONDS
	clock.BackgroundColor3 = if hurry then Config.WrongColor else Kit.White
	seconds.TextColor3 = if hurry then Kit.White else Kit.Ink
end

local dots: { Frame } = {}

-- Moves the markers. `others` are the other racers' distances down the course.
function Hud.setProgress(mine: number?, others: { number })
	local function along(distance: number): UDim2
		return UDim2.fromOffset(math.clamp(distance / Config.FinishDistance, 0, 1) * TRACK, 9)
	end
	while #dots < #others do
		local dot = Kit.frame(progress, 0, 0, 14, 14)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundTransparency = 0
		dot.BackgroundColor3 = Kit.White
		dot.ZIndex = 3
		Kit.corner(dot, 7)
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
	watch.Text = `Watching {name or ""}  •  Next`
end

return Hud
