--!strict
-- A panel for choosing sounds by ear. Studio only: players never see it. Clicking an option
-- plays it and uses it for the rest of the session; the picks are printed to Output and kept
-- in the player attribute SoundPicks, to be copied into shared/Sounds.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)
local Kit = require(script.Parent.Kit)
local Sounds =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds") :: ModuleScript)

local ROW = 40

local SoundBoard = {}

local function button(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	label: string
): TextButton
	local made = Instance.new("TextButton")
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.BackgroundColor3 = Kit.Row
	made.FontFace = Kit.Font
	made.TextColor3 = Kit.White
	made.TextSize = 16
	made.TextTruncate = Enum.TextTruncate.AtEnd
	made.Text = label
	made.Parent = parent
	Kit.corner(made, 10)
	return made
end

local function savePicks(player: Player)
	local picks = {}
	for _, slot in Sounds do
		table.insert(picks, `{slot.name}={slot.pick}`)
	end
	local all = table.concat(picks, ";")
	player:SetAttribute("SoundPicks", all)
	print(`Sound picks: {all}`)
end

function SoundBoard.start()
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoundBoard"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 4 -- behind the volume panel
	gui.Parent = player:WaitForChild("PlayerGui")

	local toggle = button(gui, 12, 70, 110, 38, "Sounds")
	toggle.Position = UDim2.fromOffset(12, 120) -- under the volume button
	Kit.outline(toggle, 3)
	local panel = Kit.frame(gui, 12, 166, 700, #Sounds * ROW + 14)
	panel.BackgroundTransparency = 0.05
	panel.BackgroundColor3 = Kit.Ink
	panel.Visible = false
	Kit.corner(panel, 14)
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	for index, slot in Sounds do
		local y = 8 + (index - 1) * ROW
		local label = Kit.text(panel, 10, y, 150, ROW - 6, 17)
		label.Text = slot.label
		local buttons: { TextButton } = {}
		local function paint()
			for pick, one in buttons do
				one.BackgroundColor3 = if pick == slot.pick
					then Color3.fromRGB(50, 170, 90)
					else Kit.Row
			end
		end
		for pick, option in slot.options do
			local one = button(panel, 168 + (pick - 1) * 131, y, 125, ROW - 6, option.title)
			buttons[pick] = one
			one.Activated:Connect(function()
				Audio.choose(slot, pick)
				paint()
				savePicks(player)
			end)
		end
		paint()
	end
end

return SoundBoard
