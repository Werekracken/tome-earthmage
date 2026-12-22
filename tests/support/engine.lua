-- The few pieces of ToME that the addon's files need in order to load outside the game.
-- Keep it small: if a stub needs ToME's own rules to be useful, test against the real game code
-- instead (see gamecode.lua). A short imitation of those rules is fine when the same tests also run on
-- ToME's own code (see worlds.lua).

local M = {}

-- ToME adds these to Lua's own libraries. The real tformat also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143
function string.capitalize(s) return s:sub(1, 1):upper()..s:sub(2) end -- luacheck: ignore 122 142 143
function table.clone(t) -- luacheck: ignore 122 142 143
	local copy = {}
	for k, v in pairs(t) do copy[k] = v end
	return copy
end

--- An environment for addon and game files. Using a global that is neither standard Lua nor in
-- stubs is an error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	stubs._t = stubs._t or function(s) return s end
	stubs.print = function() end -- ToME prints to the game's log
	return M.strict(stubs, function(name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 3) end
		return value
	end)
end

--- Make looking up a name that isn't in t call missing(name).
function M.strict(t, missing)
	return setmetatable(t, {__index = function(_, name) return missing(name) end})
end

--- Run one of the addon's files in env.
function M.load(path, env)
	return setfenv(assert(loadfile(path)), env)()
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

--- Load the addon the way ToME does: init.lua turns its parts on, and its hook loads its data.
-- talent_env and birth_env: the environments ToME runs talent and birth files in.
function M.loadAddon(modules, talent_env, birth_env)
	local init = {}
	setfenv(assert(loadfile("init.lua")), init)()
	-- ToME ignores a folder that init.lua doesn't turn on, without any error.
	for _, part in ipairs{"data", "hooks", "overload"} do
		assert(init[part], "init.lua doesn't turn on "..part..", so ToME ignores that folder")
	end

	local function loader(env)
		env.load = function(path)
			-- ToME mounts the data folder as /data-<short_name>/.
			local file, found = path:gsub("^/data%-"..init.short_name.."/", "data/")
			assert(found == 1, path.." isn't in the addon's data folder")
			M.load(file, env)
		end
		return function(_, path) env.load(path) end
	end
	modules["engine.interface.ActorTalents"].loadDefinition = loader(talent_env)
	modules["engine.Birther"].loadDefinition = loader(birth_env)

	local hooks = {}
	modules["engine.class"] = {bindHook = function(_, name, f) hooks[name] = f end}
	M.load("hooks/load.lua", M.env{require = M.requirer(modules)})
	assert(hooks["ToME:load"], "nothing is hooked to ToME:load")()
end

return M
