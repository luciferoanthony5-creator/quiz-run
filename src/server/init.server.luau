--!strict
-- Bootstrap: optional specs, the arena, then rounds forever.
local ServerScriptService = game:GetService("ServerScriptService")

if ServerScriptService:GetAttribute("RunTests") == true then
	require(script.Tests).run()
end

local Arena = require(script.Arena)
local RoundService = require(script.RoundService)

Arena.build()
Arena.reset()
Arena.watchCharacters()
RoundService.start()
