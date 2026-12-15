-- Race: Leprechaun
-- Adds Pot o' Gold's bonus to Physical, Spell and Mental saves.

local _M = loadPrevious(...)

local function potOGoldSaves(self, add)
	add = add or 0
	if self:knowTalent(self.T_WK_LEPRECHAUN_GOLD) then
		add = add + self:callTalent(self.T_WK_LEPRECHAUN_GOLD, "getSaves")
	end
	return add
end

for _, name in ipairs{"combatPhysicalResistRaw", "combatSpellResistRaw", "combatMentalResistRaw"} do
	local base = _M[name]
	_M[name] = function(self, fake, add)
		return base(self, fake, potOGoldSaves(self, add))
	end
end

return _M
