--!strict
-- Every sound the game plays, with the options to choose from. `pick` is the option in use.
-- All ids come from Roblox's licensed libraries (APM music and Pro Sound Effects).
export type Slot = {
	name: string,
	label: string,
	music: boolean?,
	volume: number,
	pick: number,
	options: { { id: number, title: string } },
}

local Sounds: { Slot } = {
	{
		name = "Lobby",
		label = "Lobby music",
		music = true,
		volume = 0.3,
		pick = 4,
		options = {
			{ id = 1840907056, title = "Bossa Lounge" },
			{ id = 1839580471, title = "Happy Ukulele" },
			{ id = 1842179481, title = "Quiz Show" },
			{ id = 1842976958, title = "Arcade Weekend" },
		},
	},
	{
		name = "Race",
		label = "Race music",
		music = true,
		volume = 0.3,
		pick = 1,
		options = {
			{ id = 1839635662, title = "Big Beat" },
			{ id = 1847233991, title = "Surf Rock" },
			{ id = 1842230266, title = "Exclusive Blend" },
			{ id = 1842174239, title = "Game Show" },
		},
	},
	{
		name = "Sprint",
		label = "Final sprint music",
		music = true,
		volume = 0.35,
		pick = 3,
		options = {
			{ id = 1839336610, title = "Cartoon Chase" },
			{ id = 1837299865, title = "Surfing 'n' Rocking" },
			{ id = 1840018317, title = "Buzzin" },
		},
	},
	{
		name = "Go",
		label = "Race start",
		volume = 0.6,
		pick = 2,
		options = {
			{ id = 9120676127, title = "Whistle" },
			{ id = 9114402205, title = "Horn" },
			{ id = 9126073001, title = "Sparkle ding" },
		},
	},
	{
		name = "Tick",
		label = "Last seconds",
		volume = 0.5,
		pick = 1,
		options = {
			{ id = 9117060548, title = "Beep" },
			{ id = 9114556826, title = "Bell" },
			{ id = 9126073026, title = "Sparkle" },
		},
	},
	{
		name = "Right",
		label = "Right answer",
		volume = 0.6,
		pick = 1,
		options = {
			{ id = 1839997916, title = "Correct 1" },
			{ id = 1839997929, title = "Correct 2" },
			{ id = 1839997938, title = "Correct 3" },
		},
	},
	{
		name = "Wrong",
		label = "Wrong answer",
		volume = 0.6,
		pick = 1,
		options = {
			{ id = 1839997979, title = "Wrong 1" },
			{ id = 1839997989, title = "Wrong 3" },
			{ id = 1839998001, title = "Wrong 4" },
		},
	},
	{
		name = "Fling",
		label = "Flung off the course",
		volume = 0.5,
		pick = 1,
		options = {
			{ id = 9119198140, title = "Slide whistle" },
			{ id = 9119197920, title = "Long slide whistle" },
			{ id = 9114158497, title = "Whoosh" },
		},
	},
	{
		name = "Splash",
		label = "Fell in the river",
		volume = 0.5,
		pick = 1,
		options = {
			{ id = 9120585252, title = "Big splash" },
			{ id = 9125703162, title = "Small splash" },
			{ id = 9125702803, title = "Puddle" },
		},
	},
	{
		name = "Boost",
		label = "Boost pad",
		volume = 0.45,
		pick = 1,
		options = {
			{ id = 9114158497, title = "Whoosh" },
			{ id = 9126073001, title = "Sparkle ding" },
		},
	},
	{
		name = "Crumble",
		label = "Tile crumbles",
		volume = 0.3,
		pick = 1,
		options = {
			{ id = 9118614718, title = "Rock impact" },
			{ id = 9118664167, title = "Rocks" },
			{ id = 9118770617, title = "Sand" },
		},
	},
	{
		name = "Win",
		label = "Winner",
		volume = 0.6,
		pick = 1,
		options = {
			{ id = 1836473422, title = "Short fanfare" },
			{ id = 1836473398, title = "Long fanfare" },
			{ id = 9112766176, title = "Crowd cheer" },
		},
	},
}

return Sounds
