-- The few pieces of ToME that the addon's files need in order to load outside the game, and the
-- loading itself. Keep it small: ToME's rules belong in worlds.lua, where the tests also run on ToME's
-- own code.

local M = {}

-- ToME adds these to Lua's own libraries. The real tformat also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143
function string.capitalize(s) return s:sub(1, 1):upper()..s:sub(2) end -- luacheck: ignore 122 142 143
function string.noun_sub(s, tag, noun) return (s:gsub(tag, noun)) end -- luacheck: ignore 122 142 143
function table.clone(t, deep) -- luacheck: ignore 122 142 143
	local copy = {}
	for k, v in pairs(t) do copy[k] = deep and type(v) == "table" and table.clone(v, true) or v end
	return copy
end
function table.merge(into, from) -- luacheck: ignore 122 142 143
	for k, v in pairs(from) do into[k] = v end
end

local util = {}
function util.bound(i, min, max) return math.min(math.max(i, min), max) end
function util.getval(value, ...)
	if type(value) == "function" then return value(...) end
	return value
end

--- An environment for addon and game files. Using a global that is neither standard Lua nor in
-- stubs is an error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	stubs.util = stubs.util or util
	stubs.print = function() end -- ToME prints to the game's log
	return setmetatable(stubs, {__index = function(_, name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- Run one of the addon's files in env.
function M.load(path, env, ...)
	return setfenv(assert(loadfile(path)), env)(...)
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

--- Turn the path of a file in the addon's data folder in the game into its path in this repo.
function M.dataPath(path) return (path:gsub("^/data%-leprechaun/", "data/")) end

--- Load the whole addon as ToME does: superload Combat.lua, then run what the hook asks for.
-- ToME ignores a folder that init.lua doesn't turn on, without any error.
function M.loadAddon(Actor, modules, stubs)
	local init = {}
	M.load("init.lua", init)
	for _, part in ipairs{"data", "hooks", "overload", "superload"} do
		assert(init[part], part.." isn't turned on in init.lua")
	end
	assert(init.short_name == "leprechaun", "ToME mounts the data folder as /data-<short_name>/")

	stubs.loadPrevious = function() return Actor end
	assert(M.load("superload/mod/class/interface/Combat.lua", M.env(stubs)) == Actor)

	local hooks = {}
	modules["engine.class"] = {bindHook = function(_, name, f) hooks[name] = f end}
	stubs.require = M.requirer(modules)
	M.load("hooks/load.lua", stubs)
	assert(hooks["ToME:load"], "nothing is hooked to ToME:load")(modules["engine.class"], {})
end

return M
