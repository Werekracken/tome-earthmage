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

-- Loops over effect and sustain tables often need only the key or only the value.
ignore = { "213" }

-- Extensions provided by the T-Engine4 environment.
read_globals = {
  table = { fields = { "clone" } },
  "_t", "util", "rng", "core", "game", "engine", "resolvers", "colors",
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
  read_globals = { "newBirthDescriptor", "getBirthDescriptor", "ActorTalents" },
}

-- The talent loader environment provides these. talents.lua copies damDesc
-- and the talent requirement tables from the game's own talent environment,
-- so the talent files can use them.
local talent_env = {
  "newTalentType", "newTalent", "load", "Talents",
  "DamageType", "Map", "Particles",
}
local talent_shared = {
  "damDesc",
  "techs_con_req1", "techs_con_req2", "techs_con_req3", "techs_con_req4",
}
files["data/talents/talents.lua"] = {
  read_globals = talent_env,
  globals = talent_shared,
}
files["data/talents/spells/"] = {
  read_globals = (function()
    local all = {}
    for _, v in ipairs(talent_env) do all[#all + 1] = v end
    for _, v in ipairs(talent_shared) do all[#all + 1] = v end
    return all
  end)(),
}
