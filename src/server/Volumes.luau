--!strict
-- Remembers each player's music and effects volume between visits. The values live on the
-- player as the attributes MusicVolume and EffectsVolume, which their own game reads.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MIXES = { "Music", "Effects" }

local Volumes = {}

local changed: { [Player]: boolean } = {}

-- A place that was never published has no data stores; the volumes then last one visit.
local ok, result = pcall(function()
	return DataStoreService:GetDataStore("Volumes")
end)
local store: DataStore? = if ok then result else nil

local function valid(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value <= 1
end

local function load(player: Player)
	if not store then
		return
	end
	local found, saved = pcall(function()
		return (store :: DataStore):GetAsync(tostring(player.UserId))
	end)
	if not found then
		warn(`[Volumes] Could not load: {saved}`)
		return
	end
	-- Whatever the player chose while this was loading stays.
	if type(saved) == "table" and not changed[player] and player.Parent == Players then
		for _, mix in MIXES do
			if valid(saved[mix]) then
				player:SetAttribute(mix .. "Volume", saved[mix])
			end
		end
	end
end

local function save(player: Player)
	if not store or not changed[player] then
		return
	end
	changed[player] = nil
	local values = {}
	for _, mix in MIXES do
		values[mix] = player:GetAttribute(mix .. "Volume")
	end
	local done, problem = pcall(function()
		(store :: DataStore):SetAsync(tostring(player.UserId), values)
	end)
	if not done then
		warn(`[Volumes] Could not save: {problem}`)
	end
end

function Volumes.start()
	local remote = Instance.new("RemoteEvent")
	remote.Name = "SetVolume"
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(function(player, mix, value)
		if type(mix) == "string" and table.find(MIXES, mix) and valid(value) then
			changed[player] = true
			player:SetAttribute(mix .. "Volume", value)
		end
	end)
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		changed[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	game:BindToClose(function()
		local left = 0
		for _, player in Players:GetPlayers() do
			left += 1
			task.spawn(function()
				save(player)
				left -= 1
			end)
		end
		while left > 0 do
			task.wait()
		end
	end)
end

return Volumes
