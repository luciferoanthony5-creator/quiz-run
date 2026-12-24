--!strict
-- Loads the Blender scenery meshes listed in Models.luau and places copies of them. Scenery
-- never collides, is never touched and is skipped by raycasts.
local AssetService = game:GetService("AssetService")

local Models = require(script.Parent.Models)

local Kit = {}

local templates: { [string]: MeshPart } = {}

-- Fetches every mesh, all at once. A mesh that fails is reported and left out of the world.
function Kit.load()
	local waiting = 0
	for name, info in Models do
		waiting += 1
		task.spawn(function()
			local ok, result = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(info.id), {
					CollisionFidelity = Enum.CollisionFidelity.Box,
				})
			end)
			if ok then
				local part = result :: MeshPart
				part.Name = name
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.Material = Enum.Material.SmoothPlastic
				templates[name] = part
			else
				warn(`[Kit] Could not load {name}: {result}`)
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end

-- Puts a model down with its origin at `frame`, facing the frame's look direction.
function Kit.place(name: string, parent: Instance, frame: CFrame, scale: number)
	local template = templates[name]
	if not template then
		return
	end
	local info = Models[name]
	local part = template:Clone()
	part.Size = info.size * scale
	part.CFrame = frame * CFrame.new(info.center * scale)
	part.Parent = parent
end

return Kit
