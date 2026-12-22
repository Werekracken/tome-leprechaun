-- ToME runs addons on LuaJIT (Lua 5.1).
std = "luajit"
codes = true
max_line_length = false

exclude_files = {
  ".luarocks",
  ".install",
  "tests/vendor",
}

-- Talent, effect and hook callbacks get arguments fixed by the game (self, t,
-- eff, err, ...) that are often unused.
unused_args = false

-- Extensions provided by the T-Engine4 environment.
read_globals = {
  table = { fields = { "clone", "merge" } },
  "_t", "util", "rng", "core", "game", "engine",
}

-- init.lua declares the addon by setting these globals; any other global there
-- (for example a typo such as `hook = true`) is reported.
files["init.lua"] = {
  globals = {
    "long_name", "short_name", "for_module", "version", "addon_version",
    "weight", "author", "tags", "homepage", "description",
    "overload", "superload", "hooks", "data",
  },
}

-- Data files run in the game's definition loader environments.
files["data/birth/"] = {
  read_globals = { "newBirthDescriptor", "getBirthDescriptor" },
}
files["data/talents/"] = {
  read_globals = { "newTalentType", "newTalent", "Particles" },
}
files["data/timed_effects.lua"] = {
  read_globals = { "newEffect" },
}

-- Superloaded files extend the game's file with loadPrevious.
files["superload/"] = {
  read_globals = { "loadPrevious" },
}
