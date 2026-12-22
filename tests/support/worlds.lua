-- A small world with a map, actors and alchemist gems, and the addon loaded, in two versions:
--   simple()         a short imitation of the ToME functions the addon calls, for the unit tests
--   real(gamecode)   ToME's own functions, effects and gems, for the integration tests. The names the addon
--                    uses for ToME's sounds, particles, talents and so on must exist too.
-- Both run the same tests (see tests/run.lua), so the imitation can't drift from the game without a test
-- failing.

local engine = require "support.engine"

local M = {}

local ADDON_TREE = "spell/lapidary"

local function noop() end

local function define(class, functions)
	for name, f in pairs(functions) do class[name] = f end
end

-- What both worlds start from. exists(kind, name) fails if ToME has no such thing.
local function newParts(exists)
	local p = {
		Actor = {inven_def = {}},
		Talents = {talents_def = {}, talents_types_def = {}},
		Birther = {birth_descriptor_def = {}},
		Map = {ACTOR = "actor"},
		-- A test can replace these to choose what is picked.
		rng = {
			percent = function() return true end,
			range = function(min) return min end,
			tableRemove = function(t) return table.remove(t, 1) end,
		},
		game = {logPlayer = noop, logSeen = noop, hasEntity = function() return true end},
		core = {shader = {active = function() return false end}},
		resolvers = engine.strict({}, function(name)
			exists("resolver", name)
			return function(...) return {__resolver = name, ...} end
		end),
		Particles = {new = function(kind) exists("particle", kind) return {} end},
		DamageType = {},
		effects = {}, -- ToME's definitions of the effects the tests use, by id
	}

	function p.game.playSoundNear(_, _, sound) exists("sound", sound) end
	function p.DamageType:get(kind) -- luacheck: ignore 212
		exists("damage type", kind)
		return {projector = function(_, x, y, _, dam)
			local target = p.game.level.map(x, y, p.Map.ACTOR)
			if target then target.damage_taken = target.damage_taken + dam end
		end}
	end
	engine.strict(p.DamageType, function(kind) exists("damage type", kind) return kind end)

	for id, name in ipairs{"INVEN", "QUIVER"} do
		p.Actor["INVEN_"..name] = id
		p.Actor.inven_def[id] = {id = id, name = name, short_name = name, is_worn = name ~= "INVEN"}
	end
	return p
end

--- Make a world from its parts, and load the addon into it.
local function newWorld(p)
	local Actor, Talents, Map, game = p.Actor, p.Talents, p.Map, p.game
	local world = {rng = p.rng, core = p.core, trees = Talents.talents_types_def, birth = p.Birther.birth_descriptor_def}
	local actors = {}

	game.level = {map = setmetatable({effects = {}}, {
		__index = Map,
		__call = function(_, x, y, layer)
			assert(layer == Map.ACTOR)
			for _, actor in ipairs(actors) do if actor.x == x and actor.y == y then return actor end end
		end,
	})}
	function Map:particleEmitter(_, _, _, kind) return p.Particles.new(kind) end -- luacheck: ignore 212
	Map.removeParticleEmitter = noop

	-- The same in both worlds: choices made by the player, and rules the addon has no part in.
	define(Actor, {
		addParticles = function(_, particle) return particle end, removeParticles = noop,
		getName = function(self) return self.name end,
		getStat = function(self, name) return assert(self.stats[name], name) end,
		combatSpellpower = function(self) return self.spellpower end,
		spellCrit = function(_, dam) return dam end,
		getTalentLevel = function(self, t) return self:getTalentLevelRaw(t) end, -- a mastery of 1
		reactionToward = function(self, target) return self.faction == target.faction and 100 or -100 end,
		canBe = function() return true end, -- no immunities
		getTarget = function(self) if self.aim then return self.aim.x, self.aim.y end end, -- nil if canceled
		-- What was hit, then the last tile before it, where an area is centered.
		canProject = function(_, _, x, y) return true, x, y, x, y end,
		sortInven = noop,
		-- ToME turns a sustain off by using it again.
		forceUseTalent = function(self, tid) return world.use(self, Talents.talents_def[tid].name) end,
	})
	Actor.tempeffect_def = p.effects
	for id in pairs(p.effects) do Actor[id] = id end

	-- A talent or effect id that doesn't exist is an error, not a silent nil.
	local function idOrFail(name)
		local id = Talents[name]
		if not id and type(name) == "string" and (name:match("^T_") or name:match("^EFF_")) then
			error("no talent or effect "..name.." (if ToME has it, add it to this file)", 3)
		end
		return id
	end
	engine.strict(Actor, idOrFail)

	local modules = {
		["engine.interface.ActorTalents"] = Talents,
		["engine.Birther"] = p.Birther,
		["engine.Particles"] = p.Particles,
	}
	engine.loadAddon(modules, engine.env{
		Talents = Talents, DamageType = p.DamageType, Particles = p.Particles, Map = Map,
		game = game, rng = p.rng, core = p.core,
		newTalent = function(t) Talents:newTalent(t) end,
		newTalentType = function(t) Talents:newTalentType(t) end,
	}, engine.env{
		ActorTalents = engine.strict({}, idOrFail), resolvers = p.resolvers, core = p.core, require = engine.requirer(modules),
		newBirthDescriptor = function(d) p.Birther:newBirthDescriptor(d) end,
		getBirthDescriptor = function(type, name) return p.Birther:getBirthDescriptor(type, name) end,
	})

	world.lapidary = Talents.talents_types_def[ADDON_TREE].talents
	local by_name = {}
	for _, t in ipairs(world.lapidary) do by_name[t.name] = t end

	--- A stack of alchemist gems.
	world.gems = p.gems

	--- An actor at x, y. props can set its talent level (level), faction, readied gems, and so on.
	function world.actor(x, y, props)
		local actor = setmetatable(props or {}, {__index = Actor})
		actor.x, actor.y, actor.name = x, y, "actor"
		actor.faction = actor.faction or "players"
		actor.stats, actor.spellpower, actor.mana_regen = {con = 50}, 30, 0.5
		actor.life_regen, actor.damage_taken = 0, 0
		actor.tmp, actor.sustain_talents, actor.talents = {}, {}, {}
		for _, t in ipairs(world.lapidary) do actor.talents[t.id] = actor.level or 1 end
		actor.inven = {}
		for id, def in ipairs(Actor.inven_def) do
			actor.inven[id] = {id = id, name = def.name, worn = def.is_worn, max = def.is_worn and 1 or 1000}
		end
		actor.inven[Actor.INVEN_QUIVER][1] = actor.gems
		table.insert(actors, actor)
		return actor
	end

	--- How many gems the actor has readied.
	function world.gemsLeft(actor)
		local gem = actor:getInven("QUIVER")[1]
		return gem and gem:getNumber() or 0
	end

	--- Use a Lapidary talent as ToME does, aimed at an actor or tile. Returns whether ToME would charge for it.
	function world.use(actor, name, aim)
		local t = by_name[name]
		actor.aim = aim
		if t.mode == "sustained" then
			local active = actor.sustain_talents[t.id]
			if active then
				actor.sustain_talents[t.id] = nil
				return t.deactivate(actor, t, active)
			end
			actor.sustain_talents[t.id] = t.activate(actor, t)
			return true
		end
		if t.on_pre_use and not t.on_pre_use(actor, t) then return false end
		return t.action(actor, t) == true
	end

	--- Let a turn pass for effects on the map.
	function world.turn() game.level.map:processEffects() end

	return world
end

function M.simple()
	local p = newParts(noop)
	local Actor, Talents, Birther, Map = p.Actor, p.Talents, p.Birther, p.Map

	-- Talents and birth

	function Talents:newTalentType(def)
		def.talents = {}
		self.talents_types_def[def.type] = def
	end
	function Talents:newTalent(t)
		t.id, t.mode = "T_"..t.short_name, t.mode or "activated"
		self.talents_def[t.id], self[t.id] = t, t.id
		table.insert(self.talents_types_def[t.type[1]].talents, t)
	end
	Talents.main_env = {damDesc = function(_, _, dam) return dam end}
	for i = 1, 4 do Talents.main_env["techs_con_req"..i] = {} end
	for _, tree in ipairs{
		"spell/stone-alchemy", "spell/conveyance", "wild-gift/harmony", "cunning/survival", "spell/earth",
		"spell/eldritch-stone", "spell/explosives", "wild-gift/earthen-vines", "spell/stone", "spell/deeprock",
	} do Talents:newTalentType{type = tree} end
	for _, id in ipairs{"T_EXTRACT_GEMS", "T_THROW_BOMB", "T_STONE_VINES", "T_CREATE_ALCHEMIST_GEMS"} do
		Talents[id], Talents.talents_def[id] = id, {id = id}
	end

	function Birther:newBirthDescriptor(d)
		self.birth_descriptor_def[d.type] = self.birth_descriptor_def[d.type] or {}
		self.birth_descriptor_def[d.type][d.name] = d
	end
	function Birther:getBirthDescriptor(type, name) return self.birth_descriptor_def[type][name] end
	Birther:newBirthDescriptor{type = "class", name = "Mage", descriptor_choices = {subclass = {}}}

	-- Gems

	function p.gems(tier, number)
		return {
			type = "alchemist-gem", material_level = tier, alchemist_power = tier * 10, number = number,
			getNumber = function(self) return self.number end,
		}
	end
	function Talents.talents_def.T_CREATE_ALCHEMIST_GEMS.make_gem(_, _, name)
		return name == "GEM_AGATE" and p.gems(1, 40) or nil
	end
	function Actor:getInven(id) return type(id) == "table" and id or self.inven[self["INVEN_"..id]] end
	function Actor:wearObject(gem) table.insert(self:getInven("QUIVER"), gem) end
	function Actor:removeObject(inven, item) -- luacheck: ignore 212
		local gem = inven[item]
		if not gem then return nil end
		gem.number = gem.number - 1
		if gem.number == 0 then table.remove(inven, item) end
		return gem
	end
	function Actor:hasAlchemistWeapon() return self:getInven("QUIVER")[1] end

	-- Numbers

	function Actor:getTalentFromId(id) return Talents.talents_def[id] end -- luacheck: ignore 212
	function Actor:getTalentLevelRaw(t) return self.talents[t.id] end
	function Actor:getTalentRange(t) return t.range end -- luacheck: ignore 212
	function Actor:getTalentRadius(t) return t.radius(self, t) end
	function Actor:getTalentTarget(t) return t.target(self, t) end
	function Actor:combatTalentScale(t, low, high, power)
		local level = self:getTalentLevel(t)
		return low + (high - low) * (power == "log" and math.log(level) / math.log(5) or (level - 1) / 4)
	end
	function Actor:combatTalentLimit(t, limit, low, high)
		return math.max(limit, low + (high - low) * (self:getTalentLevel(t) - 1) / 4)
	end
	function Actor:combatStatScale(stat, low, high) return low + (high - low) * (self:getStat(stat) - 10) / 90 end
	function Actor:combatTalentSpellDamage(t, base, max, spellpower)
		return (base + spellpower) * max / (base + 100) * self:getTalentLevel(t) / 5
	end

	-- Bonuses
	local function change(actor, name, value, sign)
		if type(value) ~= "table" then
			actor[name] = (actor[name] or 0) + sign * value
			return
		end
		actor[name] = actor[name] or {}
		for k, v in pairs(value) do change(actor[name], k, v, sign) end
	end
	function Actor:addTemporaryValue(name, value)
		change(self, name, value, 1)
		return {name = name, value = value}
	end
	function Actor:removeTemporaryValue(name, id)
		assert(id.name == name, "that id isn't for "..name)
		change(self, name, id.value, -1)
	end

	-- Effects

	for id, def in pairs{
		EFF_REGENERATION = {status = "beneficial", type = "physical", raises = "life_regen"},
		EFF_MANASURGE = {status = "beneficial", type = "magical", raises = "mana_regen"},
		EFF_FREE_ACTION = {status = "beneficial", type = "physical"},
		EFF_ELEMENTAL_SURGE_ARCANE = {status = "beneficial", type = "other"},
		EFF_POISONED = {status = "detrimental", type = "physical"},
		EFF_CONFUSED = {status = "detrimental", type = "mental"},
		EFF_ETHEREAL_FORM = {status = "detrimental", type = "other"},
	} do p.effects[id] = def end
	function Actor:hasEffect(id) return self.tmp[id] end
	function Actor:setEffect(id, _, params)
		self.tmp[id] = params
		local raises = self.tempeffect_def[id].raises
		if raises then self:addTemporaryValue(raises, params.power) end
	end
	function Actor:dispel(id)
		if self.sustain_talents[id] then return self:forceUseTalent(id) end
		if self.tempeffect_def[id] and self.tempeffect_def[id].type ~= "other" then self.tmp[id] = nil end
	end

	-- Effects on the map

	function Map:addEffect(src, x, y, duration, damtype, dam, radius, _, _, overlay, _, selffire, friendlyfire)
		self:particleEmitter(x, y, radius, overlay.type)
		table.insert(self.effects, {
			src = src, x = x, y = y, duration = duration, damtype = damtype, dam = dam, radius = radius,
			selffire = selffire ~= false, friendlyfire = friendlyfire ~= false,
		})
	end
	function Map:processEffects()
		for _, e in ipairs(self.effects) do
			for x = e.x - e.radius, e.x + e.radius do
				for y = e.y - e.radius, e.y + e.radius do
					local target = e.duration > 0 and self(x, y, Map.ACTOR)
					local spared = target and (target == e.src and not e.selffire
						or target ~= e.src and e.src:reactionToward(target) >= 0 and not e.friendlyfire)
					if target and not spared then p.DamageType:get(e.damtype).projector(e.src, x, y, e.damtype, e.dam) end
				end
			end
			e.duration = e.duration - 1
		end
	end

	return newWorld(p)
end

-- Reading a whole archive's list of files takes a while, so do it once.
local lists = {}
local function hasFile(gamecode, archive, path)
	lists[archive] = lists[archive] or "\n"..gamecode.list(archive)
	return lists[archive]:find("\n"..path.."\n", 1, true)
end

-- The top-level definition of the given kind and name in one of ToME's data files, as source.
local function definition(text, kind, name)
	return assert(text:match("\n"..kind..'{%s*name = "'..name..'".-\n}'), "ToME no longer defines "..name)
end

-- An object that any use of gives another one, for parts of ToME's data files the tests don't look at.
local anything = {}
setmetatable(anything, {__index = function() return anything end, __call = function() return anything end})

--- gamecode is support/gamecode.lua.
function M.real(gamecode)
	local p = newParts(function(kind, name)
		local found
		if kind == "sound" then
			found = hasFile(gamecode, "tome", "data/sound/"..name..".ogg")
		elseif kind == "particle" then
			found = hasFile(gamecode, "gfx", "data/gfx/particles/"..name..".lua")
		elseif kind == "damage type" then
			found = gamecode.tome("data/damage_types.lua"):find('type = "'..name..'"', 1, true)
		elseif kind == "resolver" then
			found = (gamecode.tome("mod/resolvers.lua")..gamecode.engine("engine/resolvers.lua")):find("\nfunction resolvers."..name.."(", 1, true)
		end
		if not found then error("ToME has no "..kind.." "..tostring(name), 3) end
	end)
	local Actor, Talents, Birther, Map = p.Actor, p.Talents, p.Birther, p.Map
	local Object = {}

	p.core.fov = {circle_grids = function(x, y, radius)
		local grids = {}
		for gx = x - radius, x + radius do
			grids[gx] = {}
			for gy = y - radius, y + radius do grids[gx][gy] = true end
		end
		return grids
	end}
	local env = engine.env{
		game = p.game, rng = p.rng, core = p.core, DamageType = p.DamageType, engine = {Map = Map},
		util = {send_error_backtrace = error, bound = function(i, min, max) return math.min(math.max(i, min), max) end},
		require = engine.requirer{["engine.interface.ActorInventory"] = Actor},
	}
	-- Use ToME's own version of these methods. fields: tables they expect their class to have.
	local function useReal(class, text, names, fields)
		local methods = gamecode.functions(text, names, env)
		define(class, methods)
		for name, value in pairs(fields or {}) do methods[name], class[name] = value, value end
	end
	local interface = "engine/interface/"

	-- Talents and birth

	useReal(Talents, gamecode.engine(interface.."ActorTalents.lua"), {"newTalent", "newTalentType"})
	local all_talents = gamecode.tome("data/talents")
	for tree in all_talents:gmatch('newTalentType{[^\n]-type%s*=%s*"([^"]+)"') do
		Talents.talents_types_def[tree] = {talents = {}}
	end
	for name, rest in all_talents:gmatch('newTalent%s*{%s*name%s*=%s*"([^"]+)"([^\n]*\n[^\n]*)') do
		name = rest:match('short_name%s*=%s*"([^"]+)"') or name
		local id = "T_"..name:upper():gsub("[ ']", "_") -- as in ToME's ActorTalents:newTalent
		Talents[id], Talents.talents_def[id] = id, {id = id}
	end
	setfenv(assert(loadstring(definition(
		gamecode.tome("data/talents/spells/stone-alchemy.lua"), "newTalent", "Create Alchemist Gems"
	))), engine.env{
		spells_req1 = {}, game = p.game, rng = p.rng,
		newTalent = function(t) Talents.talents_def.T_CREATE_ALCHEMIST_GEMS = t end,
	})()
	Talents.main_env = {}
	for name, file in pairs{
		damDesc = "data/talents.lua", techs_con_req1 = "data/talents/techniques/techniques.lua",
		techs_con_req2 = "data/talents/techniques/techniques.lua", techs_con_req3 = "data/talents/techniques/techniques.lua",
		techs_con_req4 = "data/talents/techniques/techniques.lua",
	} do
		if gamecode.tome(file):find("\n"..name.." = ", 1, true) then
			Talents.main_env[name] = name == "damDesc" and function(_, _, dam) return dam end or {}
		end
	end

	useReal(Birther, gamecode.engine("engine/Birther.lua"), {"newBirthDescriptor", "getBirthDescriptor"})
	setfenv(assert(loadstring(gamecode.tome("data/birth/classes/mage.lua"))), engine.env{
		require = function() return anything end, ActorTalents = engine.strict({}, function(id) return id end),
		resolvers = anything,
		newBirthDescriptor = function(d) Birther:newBirthDescriptor(d) end,
	})()

	-- Gems

	local gems = {}
	setfenv(assert(loadstring(gamecode.tome("data/general/objects/gem.lua"))), engine.env{
		class = {triggerHook = noop}, colors = anything, resolvers = anything, require = function() return anything end,
		newEntity = function(def)
			local gem = setmetatable({}, {__index = Object})
			for k, v in pairs(gems[def.base] or {}) do if k ~= "define_as" then gem[k] = v end end
			for k, v in pairs(def) do gem[k] = v end
			table.insert(gems, gem)
			gems[def.define_as] = gem
		end,
	})()
	function Object:clone()
		return setmetatable(table.clone(self), {__index = Object})
	end
	function Object:getName() return self.name end
	p.game.zone = {makeEntityByName = function(_, _, _, name) return gems[name] and gems[name]:clone() end}
	function p.gems(tier, number)
		for _, gem in ipairs(gems) do
			if gem.type == "alchemist-gem" and gem.material_level == tier then
				local stack = gem:clone()
				for _ = 2, number do stack:stack(gem:clone()) end
				return stack
			end
		end
		error("no alchemist gem of tier "..tier)
	end

	-- What wearing and taking off items changes has nothing to do with the talents.
	for _, name in ipairs{"onAddObject", "onRemoveObject", "onTakeoff", "onWear"} do Actor[name] = noop end
	useReal(Actor, gamecode.engine(interface.."ActorInventory.lua"), {
		"addObject", "canWearObject", "getInven", "getObjectOffslot", "invenStackLimit", "removeObject",
		"slotForbidCheck", "takeoffObject", "wearObject",
	})
	useReal(Object, gamecode.engine("engine/Object.lua"), {
		"canStack", "getNumber", "stack", "stackable", "unstack", "wornInven",
	})
	local entity = gamecode.engine("engine/Entity.lua")
	useReal(Object, entity, {"check"})

	-- Numbers and bonuses

	useReal(Actor, gamecode.tome("mod/class/interface/Combat.lua"), {
		"combatStatScale", "combatTalentLimit", "combatTalentScale", "combatTalentSpellDamage", "hasAlchemistWeapon",
		"rescaleDamage",
	})
	useReal(Actor, gamecode.engine(interface.."ActorTalents.lua"), {
		"getTalentFromId", "getTalentLevelRaw", "getTalentRadius", "getTalentRange", "getTalentTarget", "isTalentActive",
	}, {talents_def = Talents.talents_def})
	Actor.getCurrentTalentMode = noop
	useReal(Actor, entity, {"addTemporaryValue", "attr", "check", "removeTemporaryValue"}, {temporary_values_conf = {}})
	Actor.onTemporaryValueChange = noop

	-- Effects

	local effects = gamecode.tome("data/timed_effects")
	for _, name in ipairs{
		"REGENERATION", "MANASURGE", "FREE_ACTION", "ELEMENTAL_SURGE_ARCANE", "POISONED", "CONFUSED", "ETHEREAL_FORM",
	} do
		setfenv(assert(loadstring(definition(effects, "newEffect", name))), engine.env{
			core = p.core, util = env.util, game = p.game,
			newEffect = function(def)
				def.on_gain, def.on_lose = nil, nil -- only messages
				p.effects["EFF_"..name] = def
			end,
		})()
	end
	useReal(Actor, gamecode.engine(interface.."ActorTemporaryEffects.lua"), {
		"effectTemporaryValue", "getEffectFromId", "hasEffect", "removeEffect", "setEffect",
	}, {tempeffect_def = p.effects})
	Actor.fireTalentCheck = noop -- other talents and items reacting to a dispel
	useReal(Actor, gamecode.tome("mod/class/Actor.lua"), {"dispel"})

	useReal(Map, gamecode.engine("engine/Map.lua"), {"addEffect", "processEffects"})

	return newWorld(p)
end

return M
