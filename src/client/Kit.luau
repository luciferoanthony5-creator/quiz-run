--!strict
-- The HUD's look: chunky rounded panels with a dark outline, a soft gradient and one font.
local TweenService = game:GetService("TweenService")

local Kit = {}

Kit.Font = Font.new("rbxasset://fonts/families/FredokaOne.json")
Kit.Ink = Color3.fromRGB(34, 26, 74)
Kit.Panel = Color3.fromRGB(74, 62, 150)
Kit.Soft = Color3.fromRGB(206, 198, 255)
Kit.White = Color3.new(1, 1, 1)

function Kit.corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Kit.outline(parent: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color or Kit.Ink
	stroke.ApplyStrokeMode = if parent:IsA("TextLabel")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- A frame with its top-left corner at x, y.
function Kit.frame(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local made = Instance.new("Frame")
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.Parent = parent
	return made
end

function Kit.panel(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	radius: number
): Frame
	local made = Kit.frame(parent, x, y, w, h)
	made.BackgroundTransparency = 0
	made.BackgroundColor3 = color
	Kit.corner(made, radius)
	Kit.outline(made, 4)
	-- Lighter at the top, like a lit plastic button.
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Kit.White, Color3.fromRGB(196, 196, 214))
	gradient.Parent = made
	return made
end

function Kit.text(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number
): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.FontFace = Kit.Font
	made.TextColor3 = Kit.White
	made.TextScaled = true
	made.TextWrapped = true
	made.Text = ""
	made.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = made
	return made
end

-- Pops something in with a small bounce.
function Kit.pop(target: GuiObject, from: number?)
	local scale = target:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		assert(scale, "UIScale")
		scale.Parent = target
	end
	(scale :: UIScale).Scale = from or 0.6
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale :: UIScale, info, { Scale = 1 }):Play()
end

return Kit
