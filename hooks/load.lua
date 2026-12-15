-- Race: Leprechaun
-- Loads the Leprechaun subrace, its talents and its timed effect after the
-- game loads its own definitions.

local class = require "engine.class"
local ActorTalents = require "engine.interface.ActorTalents"
local ActorTemporaryEffects = require "engine.interface.ActorTemporaryEffects"
local Birther = require "engine.Birther"

class:bindHook("ToME:load", function(self, data)
	Birther:loadDefinition("/data-leprechaun/birth/halfling.lua")
	ActorTalents:loadDefinition("/data-leprechaun/talents/leprechaun.lua")
	ActorTemporaryEffects:loadDefinition("/data-leprechaun/timed_effects.lua")
end)
