-- The parts of ToME that a leprechaun meets: character creation, learning and using talents, timed
-- effects, saves, critical hits, defense, inscriptions and healing.
--   simple: a short imitation of ToME's code, for the unit tests.
--   real:   ToME's own code, read from the installed game, for the integration tests.
-- Both load the whole addon. cases/leprechaun_behavior.lua runs the same tests on each, so if they
-- disagree, the imitation is out of date.

local engine = require "support.engine"

local M = {}

local function noop() end

-- What both worlds share: a bare actor, and the parts of ToME that don't matter to the addon.
local function newWorld()
	local Birther = {birth_descriptor_def = {}, birth_auto = {}}
	local Talents = {talents_def = {}, talents_types_def = {}}
	local Effects = {tempeffect_def = {}}
	local Actor = setmetatable({}, {__index = function(_, k) -- an actor inherits from both
		if Talents[k] ~= nil then return Talents[k] end
		return Effects[k]
	end})

	function Actor:getName() return "someone" end
	function Actor:him_her() return "them" end
	function Actor:his_her() return "their" end
	function Actor:getStat(stat) return self.stats[stat] or error("no stat "..tostring(stat)) end
	function Actor:incIncStat(stat, v) self.stats[stat] = self:getStat(stat) + v end
	for _, stat in ipairs{"Str", "Dex", "Con", "Mag", "Wil", "Cun", "Lck"} do
		Actor["get"..stat] = function(self) return self:getStat(stat:lower()) end
	end
	function Actor.addParticles() end
	function Actor.checkOnDefenseCall() return 7 end -- a bonus that only applies in a real check

	local world = {Birther = Birther, Talents = Talents, Effects = Effects, Actor = Actor}

	--- An ordinary actor, who isn't a leprechaun.
	function world.newActor()
		return setmetatable({
			stats = {str = 10, dex = 10, con = 10, mag = 10, wil = 10, cun = 10, lck = 50},
			level = 1, money = 0, life = 10, max_life = 1000, die_at = 0, exp_mod = 1, size_category = 3,
			talents = {}, talents_types = {}, talents_types_mastery = {}, talents_learn_vals = {},
			talents_auto = {}, sustain_talents = {}, tmp = {},
			max_inscriptions = 3, inscriptions_data = {},
			combat_physresist = 10, combat_spellresist = 10, combat_mentalresist = 10,
			combat_physcrit = 0, combat_spellcrit = 0, combat_mindcrit = 0, combat_def = 0,
			resting = true, -- so that healing isn't also drawn on the map
		}, {__index = Actor})
	end

	--- Create a character the way ToME's Birther does.
	function world.newLeprechaun()
		local actor = world.newActor()
		local race, subrace = Birther:getBirthDescriptor("race", "Halfling"), Birther:getBirthDescriptor("subrace", "Leprechaun")
		assert(race and subrace, "no leprechauns to choose")
		Birther.apply{actor = actor, descriptors = {race, subrace}}
		return actor
	end

	--- Load the addon, keeping ToME's own save functions in world.stock to compare with.
	function world.loadAddon(stubs)
		world.stock = {}
		for _, name in ipairs{"combatPhysicalResistRaw", "combatSpellResistRaw", "combatMentalResistRaw"} do
			world.stock[name] = assert(Actor[name])
		end
		engine.loadAddon(Actor, {
			["engine.Birther"] = Birther,
			["engine.interface.ActorTalents"] = Talents,
			["engine.interface.ActorTemporaryEffects"] = Effects,
		}, stubs)
		-- Three things to be cured of, and one that Too Clever by Half should leave alone.
		for name, def in pairs{
			POISON = {"physical", "detrimental"}, CURSE = {"magical", "detrimental"}, FEAR = {"mental", "detrimental"},
			DOOM = {"other", "detrimental"},
		} do Effects:newEffect{name = name, desc = name, type = def[1], status = def[2], subtype = {}} end
		return world
	end

	return world
end

local function newGame()
	return {logSeen = noop, party = {hasMember = function() return true end}}
end

-- Globals that ToME gives the addon.
local function addonStubs(game)
	return {
		game = game,
		core = {shader = {active = function() return true end}},
		rng = {tableRemove = function(t) return table.remove(t, 1) end},
	}
end

local Particles = {new = function(name) return assert(name) end}

--- A short imitation of ToME's code, with simpler arithmetic.
function M.simple()
	local world = newWorld()
	local Birther, Talents, Effects, Actor = world.Birther, world.Talents, world.Effects, world.Actor

	-- Character creation
	function Birther:newBirthDescriptor(def)
		assert(def.name and def.type and def.desc)
		local defs = self.birth_descriptor_def
		defs[def.type] = defs[def.type] or {}
		defs[def.type][def.name] = def
	end
	function Birther:getBirthDescriptor(type, name)
		return self.birth_descriptor_def[type] and self.birth_descriptor_def[type][name]
	end
	function Birther:apply()
		for _, def in ipairs(self.descriptors) do
			table.merge(self.actor, def.copy)
			for stat, v in pairs(def.inc_stats or {}) do self.actor:incIncStat(stat, v) end
			for tree, v in pairs(def.talents_types or {}) do self.actor.talents_types[tree] = v[1] end
			for id, level in pairs(def.talents or {}) do
				for _ = 1, level do self.actor:learnTalent(id, true) end
			end
		end
	end

	-- Talents
	function Talents:newTalentType(def)
		def.talents = {}
		self.talents_types_def[assert(def.type)] = def
	end
	function Talents:newTalent(def)
		def.id = "T_"..def.short_name
		self[def.id], self.talents_def[def.id] = def.id, def
		table.insert(self.talents_types_def[def.type[1]].talents, def)
	end
	function Actor:getTalentLevelRaw(id) return self.talents[type(id) == "table" and id.id or id] or 0 end
	function Actor:getTalentFromId(id) return Talents.talents_def[id] end
	function Actor:knowTalent(id) return self:getTalentLevelRaw(id) > 0 end
	function Actor:callTalent(id, name) return Talents.talents_def[id][name](self, Talents.talents_def[id]) end
	function Actor:canLearnTalent(t)
		local known = 0
		for id in pairs(self.talents) do
			local other = Talents.talents_def[id]
			if other.type[1] == t.type[1] and other.type[2] < t.type[2] then known = known + 1 end
		end
		return self.talents_types[t.type[1]] and known >= t.type[2] - 1
			and self.level >= t.require.level(self:getTalentLevelRaw(t) + 1)
	end
	local function updatePassives(self, t)
		for _, v in ipairs((self.talents_learn_vals[t.id] or {}).__tmpvals or {}) do self:removeTemporaryValue(v[1], v[2]) end
		self.talents_learn_vals[t.id] = {}
		if t.passives and self:knowTalent(t.id) then t.passives(self, t, self.talents_learn_vals[t.id]) end
	end
	function Actor:learnTalent(id, force)
		local t = assert(Talents.talents_def[id], "no such talent")
		if not force and not self:canLearnTalent(t) then return nil end
		self.talents[id] = self:getTalentLevelRaw(id) + 1
		if t.on_learn then t.on_learn(self, t) end
		updatePassives(self, t)
		return true
	end
	function Actor:unlearnTalent(id)
		local t, level = Talents.talents_def[id], self.talents[id] - 1
		self.talents[id] = level > 0 and level or nil
		if t.on_unlearn then t.on_unlearn(self, t) end
		updatePassives(self, t)
		return true
	end

	-- Timed effects and bonuses
	function Effects:newEffect(def)
		def.id = "EFF_"..def.name
		self[def.id], self.tempeffect_def[def.id] = def.id, def
	end
	function Actor:setEffect(id, dur, eff)
		local def = assert(Effects.tempeffect_def[id], "no such effect")
		self:removeEffect(id)
		eff.dur, self.tmp[id] = dur, eff
		if def.on_gain then assert(def.on_gain(self, eff)) end
		if def.activate then def.activate(self, eff) end
	end
	function Actor:removeEffect(id)
		local eff, def = self.tmp[id], Effects.tempeffect_def[id]
		if not eff then return end
		self.tmp[id] = nil
		if def.on_lose then assert(def.on_lose(self, eff)) end
		for _, v in ipairs(eff.__tmpvals or {}) do self:removeTemporaryValue(v[1], v[2]) end
	end
	function Actor:hasEffect(id) return self.tmp[id] end
	function Actor:attr(name, v)
		if v then self[name] = (self[name] or 0) + v else return self[name] ~= 0 and self[name] or nil end
	end
	function Actor:addTemporaryValue(name, v) self:attr(name, v) return v end
	function Actor:removeTemporaryValue(name, v) self:attr(name, -v) end
	function Actor:effectTemporaryValue(eff, name, v)
		eff.__tmpvals = eff.__tmpvals or {}
		table.insert(eff.__tmpvals, {name, self:addTemporaryValue(name, v)})
	end
	Actor.talentTemporaryValue = Actor.effectTemporaryValue

	-- Combat. The amounts go evenly from low at talent level 1 to high at 5.
	function Actor:combatTalentScale(t, low, high)
		return math.max(0, low + (high - low) * (self:getTalentLevelRaw(t) - 1) / 4)
	end
	function Actor:combatTalentLimit(t, _, low, high) return self:combatTalentScale(t, low, high) end
	function Actor:combatStatScale(stat, low, high) return low + (high - low) * (self:getStat(stat) - 10) / 90 end
	function Actor:combatTalentStatDamage(t, stat, low, high)
		return self:combatTalentScale(t, low, high) * self:getStat(stat) / 100
	end
	for save, stat in pairs{Physical = "con", Spell = "mag", Mental = "cun"} do
		Actor["combat"..save.."ResistRaw"] = function(self, fake, add)
			return 10 + self:getStat(stat) * 0.35 + (add or 0) + (fake and 0 or self:checkOnDefenseCall())
		end
		Actor["combat"..save.."Resist"] = function(self, fake, add)
			return math.floor(self["combat"..save.."ResistRaw"](self, fake, add))
		end
	end
	for _, name in ipairs{"combatCrit", "combatSpellCrit", "combatMindCrit"} do
		Actor[name] = function(self) return self:getStat("cun") * 0.3 + (self.combat_generic_crit or 0) end
	end
	function Actor:combatDefense() return math.floor(self.combat_def) end
	function Actor:combatDefenseRanged() return math.floor(self.combat_def + (self.combat_def_ranged or 0)) end
	function Actor:getInscriptionData(name)
		local data = self.inscriptions_data[name]
		return {inc_stat = self:getStat(data.use_stat) * data.use_stat_mod * (1 + (self.inscriptions_stat_multiplier or 0))}
	end
	function Actor:heal(value)
		if self:attr("no_healing") then return end
		if self:attr("arcane_shield") and self:attr("allow_on_heal") then self:setEffect("EFF_DAMAGE_SHIELD", 3, {}) end
		self.life = math.min(self.life + value * (self.healing_factor or 1), self.max_life)
	end

	-- ToME's halflings, which the addon builds on
	Birther:newBirthDescriptor{
		type = "race", name = "Halfling", desc = {},
		descriptor_choices = {subrace = {__ALL__ = "disallow", Halfling = "allow"}},
		copy = {type = "humanoid", subtype = "halfling"},
		cosmetic_options = {hairs = {{name = "Dark Hair 4"}}},
	}
	Birther:newBirthDescriptor{
		type = "subrace", name = "Halfling", desc = {},
		copy = {moddable_tile = "halfling_#sex#", random_name_def = "halfling_#sex#"},
	}

	-- The globals that each loadDefinition gives the addon's files
	local stubs = addonStubs(newGame())
	local function loader(name, globals)
		return function(self, path)
			local env = table.clone(addonStubs(stubs.game))
			table.merge(env, globals)
			env[name] = function(def) self[name](self, def) end
			engine.load(engine.dataPath(path), engine.env(env))
		end
	end
	Birther.loadDefinition = loader("newBirthDescriptor", {
		getBirthDescriptor = function(...) return Birther:getBirthDescriptor(...) end,
	})
	Talents.loadDefinition = loader("newTalent", {
		Particles = Particles, newTalentType = function(def) Talents:newTalentType(def) end,
	})
	Effects.loadDefinition = loader("newEffect", {})

	Effects:newEffect{name = "DAMAGE_SHIELD"}
	return world.loadAddon(stubs)
end

--- ToME's own code. Learning and creating a character use the engine's functions. ToME adds to those
-- things like resource pools, which the addon doesn't use.
function M.real(gamecode)
	local world = newWorld()
	local Birther, Talents, Effects, Actor = world.Birther, world.Talents, world.Effects, world.Actor
	local interface = "engine/interface/"

	local stubs = addonStubs(newGame())
	stubs.util = {
		bound = engine.env{}.util.bound, getval = engine.env{}.util.getval,
		-- The real one also applies other addons' changes to the file.
		loadfilemods = function(path, env) return setfenv(assert(loadfile(engine.dataPath(path))), env) end,
	}
	local env = engine.env{
		game = stubs.game, rng = stubs.rng, util = stubs.util, Talents = Talents,
		require = engine.requirer{
			["engine.DamageType"] = {}, ["engine.Map"] = {}, ["engine.MapEffect"] = {},
			["engine.Particles"] = Particles, ["engine.interface.ActorTalents"] = Talents,
		},
	}
	-- ToME's functions find each other's definitions through the class they were defined in.
	local function add(class, text, names)
		local source = {}
		for _, name in ipairs(names) do table.insert(source, (gamecode.source(text, name))) end
		local chunk = assert(loadstring("local _M = ...\n"..table.concat(source, "\n")))
		setfenv(chunk, env)(class)
	end

	add(Birther, gamecode.engine("engine/Birther.lua"), {
		"apply", "getBirthDescriptor", "loadDefinition", "newBirthDescriptor",
	})
	add(Talents, gamecode.engine(interface.."ActorTalents.lua"), {
		"alterTalentLevelRaw", "callTalent", "canLearnTalent", "getTalentFromId", "getTalentLevel",
		"getTalentLevelRaw", "getTalentMastery", "getTalentTypeMastery", "isTalentActive", "knowTalent",
		"knowTalentType", "learnTalent", "learnTalentType", "loadDefinition", "newTalent", "newTalentType",
		"numberKnownTalent", "setCurrentTalentMode", "talentTemporaryValue", "unlearnTalent",
	})
	add(Effects, gamecode.engine(interface.."ActorTemporaryEffects.lua"), {
		"effectTemporaryValue", "hasEffect", "loadDefinition", "newEffect", "removeEffect", "setEffect",
	})
	add(Actor, gamecode.engine("engine/Entity.lua"), {"addTemporaryValue", "attr", "check", "removeTemporaryValue"})
	add(Actor, gamecode.engine(interface.."ActorLife.lua"), {"heal"})
	add(Actor, gamecode.tome("mod/class/Actor.lua"), {"onHeal"})
	add(Actor, gamecode.tome("mod/class/interface/ActorInscriptions.lua"), {"getInscriptionData"})
	add(Actor, gamecode.tome("mod/class/interface/Combat.lua"), {
		"combatCrit", "combatDefense", "combatDefenseBase", "combatDefenseRanged", "combatMentalResist",
		"combatMentalResistRaw", "combatMindCrit", "combatPhysicalResist", "combatPhysicalResistRaw",
		"combatSpellCrit", "combatSpellResist", "combatSpellResistRaw", "combatStatScale", "combatTalentLimit",
		"combatTalentScale", "combatTalentStatDamage", "rescaleCombatStats", "rescaleDamage",
	})
	Actor.temporary_values_conf = {}
	Actor.onTemporaryValueChange = noop
	function Actor.hasLightArmor() return false end
	function Actor.hasDualWeapon() return false end
	function Actor.iterCallbacks() return noop end

	-- ToME's halflings, which the addon builds on
	Talents.T_HALFLING_LUCK = "T_HALFLING_LUCK"
	local halflings = assert(loadstring(gamecode.tome("data/birth/races/halfling.lua")))
	setfenv(halflings, engine.env{
		ActorTalents = Talents,
		newBirthDescriptor = function(def) Birther:newBirthDescriptor(def) end,
		resolvers = {inscription = noop, inventory = noop},
	})()

	Effects:newEffect{name = "DAMAGE_SHIELD", desc = "Damage Shield", type = "magical", status = "beneficial"}
	return world.loadAddon(stubs)
end

return M
