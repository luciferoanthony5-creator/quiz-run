--!strict
-- Bootstrap: optional specs, the course, then rounds forever.
local ServerScriptService = game:GetService("ServerScriptService")

if ServerScriptService:GetAttribute("RunTests") == true then
	require(script.Tests).run()
end

local Course = require(script.Course)
local RoundService = require(script.RoundService)

Course.build()
RoundService.start()
