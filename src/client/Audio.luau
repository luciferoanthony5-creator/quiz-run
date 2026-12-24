--!strict
-- Plays the sounds picked in shared/Sounds.luau: one-shot effects, and one music track at a
-- time with a fade between tracks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds") :: ModuleScript)

local FADE = TweenInfo.new(1)

local Audio = {}

-- What the volume sliders control.
export type Mix = "Music" | "Effects"
local groups: { [Mix]: SoundGroup } = {}
for _, mix: Mix in { "Music" :: Mix, "Effects" :: Mix } do
	local group = Instance.new("SoundGroup")
	group.Name = mix
	group.Volume = 1
	group.Parent = SoundService
	groups[mix] = group
end
local volumeChanged = Instance.new("BindableEvent")
Audio.changed = volumeChanged.Event

local playing: { [string]: Sound } = {}
local track: string? = nil

local function make(slot: Sounds.Slot): Sound
	local sound = Instance.new("Sound")
	sound.Name = slot.name
	sound.SoundId = `rbxassetid://{slot.options[slot.pick].id}`
	sound.Volume = slot.volume
	sound.Looped = slot.music == true
	sound.SoundGroup = groups[if slot.music then "Music" else "Effects"]
	sound.Parent = SoundService
	return sound
end

for _, slot in Sounds do
	playing[slot.name] = make(slot)
end

function Audio.volume(mix: Mix): number
	return groups[mix].Volume
end

function Audio.setVolume(mix: Mix, volume: number)
	groups[mix].Volume = volume
	volumeChanged:Fire()
end

function Audio.play(name: string)
	playing[name].TimePosition = 0
	playing[name]:Play()
end

-- Fades to a music track, or to silence for nil.
function Audio.music(name: string?)
	if name == track then
		return
	end
	if track then
		local old = playing[track]
		local fade = TweenService:Create(old, FADE, { Volume = 0 })
		fade.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				old:Stop()
			end
		end)
		fade:Play()
	end
	track = name
	if name then
		for _, slot in Sounds do
			if slot.name == name then
				local new = playing[name]
				if not new.IsPlaying then
					new.Volume = 0
					new:Play()
				end
				TweenService:Create(new, FADE, { Volume = slot.volume }):Play()
			end
		end
	end
end

-- Swaps a slot to another option and plays it.
function Audio.choose(slot: Sounds.Slot, pick: number)
	slot.pick = pick
	local sound = playing[slot.name]
	sound.SoundId = `rbxassetid://{slot.options[pick].id}`
	if slot.music then
		if track == slot.name then
			sound:Play()
		else
			Audio.music(slot.name)
		end
	else
		Audio.play(slot.name)
	end
end

return Audio
