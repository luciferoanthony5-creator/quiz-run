--!strict
-- The game's look on screen: solid dark violet panels, white icons, one chunky font, and a
-- two-colour edge for each panel that matters. Colour is kept for what it tells apart.
local TweenService = game:GetService("TweenService")

local Kit = {}

Kit.Font = Font.new("rbxasset://fonts/families/FredokaOne.json")
Kit.Plain = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
Kit.Ink = Color3.fromRGB(23, 19, 43) -- panels, dark text, outlines of text over the world
Kit.Row = Color3.fromRGB(40, 33, 74) -- rows and answers inside a panel
Kit.Empty = Color3.fromRGB(58, 50, 96) -- the unfilled part of a slider or the clock
Kit.Soft = Color3.fromRGB(185, 178, 218)
Kit.White = Color3.new(1, 1, 1)
Kit.Danger = Color3.fromRGB(232, 50, 63)

export type Pair = { from: Color3, to: Color3 }
Kit.Quiz = { from = Color3.fromRGB(255, 120, 184), to = Color3.fromRGB(122, 77, 255) } :: Pair
Kit.Sound = { from = Color3.fromRGB(94, 224, 255), to = Color3.fromRGB(45, 125, 255) } :: Pair

-- One white sheet of icons, 8 a row, shared with the owner's other games. From game-icons.net,
-- CC BY 3.0: the credit in VolumePanel.luau has to stay.
local SHEET = "rbxassetid://102441781627423"
local CELL = 128
local ICONS = { music = 5, close = 10, next = 16, speaker = 24 }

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
	return made
end

function Kit.gradient(parent: Instance, pair: Pair, rotation: number): UIGradient
	local made = Instance.new("UIGradient")
	made.Color = ColorSequence.new(pair.from, pair.to)
	made.Rotation = rotation
	made.Parent = parent
	return made
end

-- The thin two-colour edge of a panel.
function Kit.edge(panel: GuiObject, pair: Pair)
	Kit.gradient(Kit.outline(panel, 2.5, Kit.White), pair, 20)
end

-- An icon centred at x, y.
function Kit.icon(parent: Instance, name: string, x: number, y: number, size: number): ImageLabel
	local made = Instance.new("ImageLabel")
	made.BackgroundTransparency = 1
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(size, size)
	made.Image = SHEET
	made.ImageRectSize = Vector2.new(CELL, CELL)
	made.Parent = parent
	Kit.setIcon(made, name)
	return made
end

function Kit.setIcon(image: ImageLabel, name: string)
	local index = ICONS[name] - 1
	image.ImageRectOffset = Vector2.new(index % 8, index // 8) * CELL
end

-- The slanted title tab that sticks out past a window's top left corner.
local TAB, SLANT = 42, 18
function Kit.tab(panel: Frame, icon: string, title: string, width: number, pair: Pair)
	local tab = Kit.frame(panel, -10, -22, width, TAB)
	tab.BackgroundTransparency = 0
	tab.BackgroundColor3 = Kit.White
	tab.ZIndex = 3
	Kit.gradient(tab, pair, 0)
	Kit.icon(tab, icon, 26, TAB / 2, 26)
	local text = Kit.text(tab, 48, 6, width - 50, TAB - 12, 24)
	text.Text = title
	text.TextXAlignment = Enum.TextXAlignment.Left
	Kit.outline(text, 1.5)
	local tip = Kit.frame(tab, width, 0, SLANT, TAB)
	tip.BackgroundTransparency = 0
	tip.BackgroundColor3 = pair.to
	local slant = Instance.new("UIGradient")
	slant.Rotation = math.deg(math.atan(SLANT / TAB))
	slant.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.48, 0),
		NumberSequenceKeypoint.new(0.52, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	slant.Parent = tip
end

-- Makes a button give a little while it is held down.
function Kit.squish(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function to(size: number)
		TweenService:Create(scale, TweenInfo.new(0.09), { Scale = size }):Play()
	end
	button.MouseButton1Down:Connect(function()
		to(0.88)
	end)
	for _, ended in { button.MouseButton1Up, button.MouseLeave } do
		(ended :: RBXScriptSignal):Connect(function()
			to(1)
		end)
	end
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
