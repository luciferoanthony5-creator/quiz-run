--!strict
-- Draws a striped flag from its code: "color:weight,color:weight", top to bottom. The code
-- never names the flag, so a client cannot read the answer from it.
local Flag = {}

function Flag.draw(holder: GuiObject, code: string)
	for _, child in holder:GetChildren() do
		if child.Name == "Stripe" then
			child:Destroy()
		end
	end
	local stripes, total = {}, 0
	for color, weight in code:gmatch("(%x+):(%d+)") do
		local share = tonumber(weight) :: number
		table.insert(stripes, { color = Color3.fromHex(color), share = share })
		total += share
	end
	local top = 0
	for _, stripe in stripes do
		local made = Instance.new("Frame")
		made.Name = "Stripe"
		made.BorderSizePixel = 0
		made.BackgroundColor3 = stripe.color
		made.Position = UDim2.fromScale(0, top / total)
		made.Size = UDim2.fromScale(1, stripe.share / total)
		made.Parent = holder
		top += stripe.share
	end
end

return Flag
