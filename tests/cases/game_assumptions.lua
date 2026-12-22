-- What the addon takes for granted about ToME and leprechaun_behavior.lua doesn't cover. Runs in the
-- integration suite only, and fails where the game isn't installed. Run it after every ToME update.

local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"

local tests = {}

function tests.test_actors_still_get_the_saves_the_addon_changes()
	gamecode.need()
	local combat = gamecode.tome("mod/class/interface/Combat.lua")
	for _, name in ipairs{"combatPhysicalResistRaw", "combatSpellResistRaw", "combatMentalResistRaw"} do
		local _, params = gamecode.source(combat, name)
		lu.assertEquals(params, "fake, add", name)
	end
	local parents = assert(gamecode.tome("mod/class/Actor.lua"):match("class%.inherit(%b())"),
		"Actor.lua no longer uses class.inherit")
	gamecode.assertHas(parents, "mod.class.interface.Combat", "what Actor.lua inherits")
end

function tests.test_the_addon_loads_after_the_halflings_it_builds_on()
	gamecode.need()
	local load = gamecode.tome("mod/load.lua")
	local births = 'Birther:loadDefinition("/data/birth/descriptors.lua")'
	local hook = 'class:triggerHook{"ToME:load"'
	gamecode.assertHas(load, births, "load.lua")
	gamecode.assertHas(load, hook, "load.lua")
	lu.assertTrue(load:find(births, 1, true) < load:find(hook, 1, true), "ToME now loads addons before its halflings")
end

function tests.test_the_names_the_addon_uses_exist()
	gamecode.need()
	-- Lucky by Design's confusion resistance: ToME turns each status type into <type>_immune.
	local actor = gamecode.tome("mod/class/Actor.lua")
	local statuses = assert(actor:match("\n_M%.StatusTypes = (%b{})"), "Actor.lua no longer defines StatusTypes")
	gamecode.assertHas(statuses, "confusion=true", "StatusTypes in Actor.lua")
	gamecode.assertHas(actor, '_M.StatusTypes[what] = what .. "_immune"', "Actor.lua")
	-- Too Clever by Half's healing effect, which ToME's own talents also use.
	local talents = gamecode.tome("data/talents")
	gamecode.assertHas(talents, 'Particles.new("shader_shield_temp", 1, {toback=true', "data/talents")
	gamecode.assertHas(talents, 'img="healgreen"', "data/talents")
end

return tests
