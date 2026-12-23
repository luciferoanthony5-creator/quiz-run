--!strict
-- Shifts the haze, light and color tint as the camera travels from one world to the next.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript)

local Sky = {}

local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.3
atmosphere.Offset = 0.1
atmosphere.Glare = 0.2
atmosphere.Haze = 1.6
atmosphere.Parent = Lighting
local correction = Instance.new("ColorCorrectionEffect")
correction.Saturation = 0.06
correction.Contrast = 0.06
correction.Parent = Lighting

local haze, tint = Config.Themes[1].haze, Config.Themes[1].tint

function Sky.update(elapsed: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local stage = math.floor(Config.distance(camera.CFrame.Position) / Config.StageLength) + 1
	local theme = Config.theme(stage)
	local blend = 1 - math.exp(-elapsed * 1.5)
	haze = haze:Lerp(theme.haze, blend)
	tint = tint:Lerp(theme.tint, blend)
	atmosphere.Color = haze
	atmosphere.Decay = haze:Lerp(Color3.new(0.3, 0.3, 0.5), 0.3)
	correction.TintColor = tint
end

return Sky
