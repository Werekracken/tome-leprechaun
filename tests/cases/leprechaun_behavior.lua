-- Playing a leprechaun: creating one, learning the racial talents and using each of them, and leaving
-- everyone else alone. Runs in both suites: unit on the simple world, integration on the real one (see
-- support/worlds.lua). Every test loads the whole addon through init.lua and its hook.

local lu = require "vendor.luaunit"

local saves = {"combatPhysicalResist", "combatSpellResist", "combatMentalResist"}

return function(newWorld)
	local tests = {}

	-- A leprechaun of the highest level who learned the talent (T_WK_LEPRECHAUN_...) to this level.
	local function expert(world, name, level)
		local actor, id = world.newLeprechaun(), "T_WK_LEPRECHAUN_"..name
		actor.level = 50
		while actor:getTalentLevelRaw(id) < level do actor:learnTalent(id, true) end
		return actor, world.Talents.talents_def[id]
	end

	local function use(actor, t)
		lu.assertTrue(t.action(actor, t), t.name) -- otherwise ToME doesn't start its cooldown
	end

	function tests.test_a_leprechaun_can_be_created_among_the_halflings()
		local world = newWorld()
		local halfling = world.Birther:getBirthDescriptor("race", "Halfling")
		local choices = halfling.descriptor_choices.subrace
		lu.assertEquals(choices.Leprechaun, "allow")
		lu.assertEquals(choices.Halfling, "allow") -- ToME's own are still there

		local leprechaun = world.newLeprechaun() -- fails on a stat or talent that doesn't exist
		lu.assertTrue(leprechaun:knowTalent("T_WK_LEPRECHAUN_LUCK"))
		lu.assertTrue(leprechaun:getCun() > world.newActor():getCun())

		-- They look like halflings and borrow their names, images and hair.
		local def = world.Birther:getBirthDescriptor("subrace", "Leprechaun")
		local stock = world.Birther:getBirthDescriptor("subrace", "Halfling").copy
		lu.assertEquals(leprechaun.moddable_tile, stock.moddable_tile)
		lu.assertEquals(leprechaun.random_name_def, stock.random_name_def)
		for _, default in ipairs(def.default_cosmetics) do
			local found = false
			for _, option in ipairs(halfling.cosmetic_options[default[1]]) do found = found or option.name == default[2] end
			lu.assertTrue(found, default[2])
		end
	end

	function tests.test_every_talent_can_be_learned_in_turn_and_has_a_tooltip_and_image()
		local world = newWorld()
		local actor = world.newLeprechaun()
		local talents = world.Talents.talents_types_def["race/leprechaun"].talents
		lu.assertEquals(#talents, 4)
		lu.assertFalse(actor:learnTalent(talents[2].id) or false, "learned too early")
		actor.level = 50
		for _, t in ipairs(talents) do
			while actor:getTalentLevelRaw(t.id) < t.points do
				lu.assertTrue(actor:learnTalent(t.id), t.name)
				lu.assertIsString(t.info(actor, t), t.name) -- fails if its text and values don't match up
				if t.action then lu.assertTrue(t.cooldown(actor, t) > 0, t.name) end
			end
			local image = io.open("overload/data/gfx/"..t.image, "rb")
			lu.assertNotNil(image, "missing "..t.image)
			image:close()
		end
	end

	function tests.test_luck_raises_critical_chance_and_defense_until_it_ends()
		local world = newWorld()
		local actor, t = expert(world, "LUCK", 1)
		local bonuses = {"combatCrit", "combatSpellCrit", "combatMindCrit", "combatDefense", "combatDefenseRanged"}
		local before = {}
		for _, name in ipairs(bonuses) do before[name] = actor[name](actor) end

		use(actor, t)
		use(actor, t) -- again before it ends: the bonuses don't add up
		local promised = t.getParams(actor, t)
		for i, name in ipairs(bonuses) do
			local gain = actor[name](actor) - before[name]
			if i <= 3 then lu.assertAlmostEquals(gain, promised.crit, 1e-9, name) else lu.assertTrue(gain > 0, name) end
		end
		-- ToME already counts defense against projectiles, so a separate bonus would count twice.
		lu.assertEquals(actor:combatDefenseRanged() - before.combatDefenseRanged, actor:combatDefense() - before.combatDefense)
		local eff = actor:hasEffect(actor.EFF_WK_LEPRECHAUN_LUCK)
		lu.assertIsString(world.Effects.tempeffect_def[actor.EFF_WK_LEPRECHAUN_LUCK].long_desc(actor, eff))

		actor:removeEffect(actor.EFF_WK_LEPRECHAUN_LUCK)
		for _, name in ipairs(bonuses) do lu.assertAlmostEquals(actor[name](actor), before[name], 1e-9, name) end
	end

	function tests.test_gold_raises_every_save_but_only_with_pot_o_gold()
		-- Before v1.0.3 the tooltip showed this bonus, but the saves never got it.
		local world = newWorld()
		local actor, t = expert(world, "GOLD", 5)
		for _, name in ipairs(saves) do
			local function bonus(money)
				actor.money = money
				return actor[name.."Raw"](actor, true, 5) - world.stock[name.."Raw"](actor, true, 5)
			end
			lu.assertEquals(bonus(0), 0, name)
			lu.assertAlmostEquals(bonus(600), t.getSaves(actor, t), 1e-9, name)
			lu.assertTrue(bonus(600) > 0 and bonus(600) < bonus(1e6), name)
			lu.assertAlmostEquals(bonus(1e6), t.getMaxSaves(actor, t), 1e-9, name)
			local rich = actor[name](actor, true)
			actor.money = 0
			lu.assertTrue(rich > actor[name](actor, true), name) -- the save that ToME checks, too
		end

		for _, other in ipairs{world.newActor(), world.newLeprechaun()} do
			other.money = 1e6
			for _, name in ipairs(saves) do
				name = name.."Raw"
				for _, fake in ipairs{true, false} do
					lu.assertEquals(other[name](other, fake), world.stock[name](other, fake), name)
					lu.assertEquals(other[name](other, fake, 5), world.stock[name](other, fake, 5), name)
				end
			end
		end
	end

	function tests.test_lucky_by_design_improves_inscriptions_and_can_be_unlearned()
		local world = newWorld()
		local actor, t = expert(world, "DESIGN", 0)
		actor.inscriptions_data.INFUSION = {use_stat = "cun", use_stat_mod = 1}
		local function power() return actor:getInscriptionData("INFUSION").inc_stat end
		local plain, slots = power(), actor.max_inscriptions

		for _ = 1, 2 do -- learning it again mustn't give a second slot
			for level = 1, 5 do
				actor:learnTalent(t.id, true)
				lu.assertAlmostEquals(power(), plain * (1 + t.getMult(actor, t)), 1e-9)
				lu.assertAlmostEquals(actor.confusion_immune, t.getImmune(actor, t), 1e-9)
				lu.assertEquals(actor.max_inscriptions, level == 5 and slots + 1 or slots)
			end
			lu.assertTrue(power() > plain and power() < plain * 2) -- a modest improvement, not a percentage used as a factor
			lu.assertTrue(actor.confusion_immune > 0 and actor.confusion_immune < 1) -- 1 is immune
			for _ = 1, 5 do
				actor:unlearnTalent(t.id)
				lu.assertEquals(actor.max_inscriptions, slots)
			end
			lu.assertAlmostEquals(power(), plain, 1e-9)
			lu.assertAlmostEquals(actor.confusion_immune, 0, 1e-9)
		end
	end

	local function afflict(actor)
		for _, name in ipairs{"POISON", "CURSE", "FEAR", "DOOM", "WK_LEPRECHAUN_LUCK"} do actor:setEffect("EFF_"..name, 5, {}) end
	end
	local function count(actor)
		local n = 0
		for _ in pairs(actor.tmp) do n = n + 1 end
		return n
	end

	function tests.test_too_clever_by_half_cures_and_heals()
		local world = newWorld()
		for level, cured in pairs{[1] = 1, [5] = 3} do
			local actor, t = expert(world, "CLEVER", level)
			afflict(actor)
			lu.assertAlmostEquals(t.tactical.CURE(actor, t), 3^0.5, 1e-9) -- how much the AI wants to use it
			local life = actor.life
			use(actor, t)
			lu.assertEquals(count(actor), 5 - cured)
			lu.assertNotNil(actor.tmp.EFF_WK_LEPRECHAUN_LUCK) -- it only removes what it should
			lu.assertNotNil(actor.tmp.EFF_DOOM)
			lu.assertAlmostEquals(actor.life, life + t.heal(actor, t), 1e-9)
		end
	end

	function tests.test_too_clever_by_half_heals_like_other_direct_healing()
		local world = newWorld()
		local actor, t = expert(world, "CLEVER", 5)
		actor.arcane_shield = 50 -- Arcane Shield turns part of direct healing into a shield
		use(actor, t) -- with nothing to cure
		lu.assertNotNil(actor.tmp.EFF_DAMAGE_SHIELD)
		lu.assertNil(actor:attr("allow_on_heal")) -- otherwise regeneration would trigger it from now on

		actor = expert(world, "CLEVER", 5)
		afflict(actor)
		actor.no_healing = 1
		local life = actor.life
		use(actor, t)
		lu.assertEquals(actor.life, life)
		lu.assertEquals(count(actor), 2) -- it still cures
	end

	return tests
end
