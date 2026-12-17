local Particles = require "engine.Particles"

-- Same auto-equip rules as the base game's Mage subclasses, plus the Alchemist's gem quiver rule
local earthmage_equip_filters = resolvers.auto_equip_filters{
	MAINHAND = {type="weapon", subtype="staff"},
	OFFHAND = {special=function(e, filter) -- only allow if there is a 1H weapon in MAINHAND
		local who = filter._equipping_entity
		if who then
			local mh = who:getInven(who.INVEN_MAINHAND) mh = mh and mh[1]
			if mh and (not mh.slot_forbid or not who:slotForbidCheck(e, who.INVEN_MAINHAND)) then return true end
		end
		return false
	end},
	QUIVER = {type="alchemist-gem"},
}

newBirthDescriptor{
	type = "subclass",
	name = "Earth Mage",
	desc = {
		_t"Earth Mages are spellcasters who blend earth magic with wild gifts.",
		_t"They crush alchemist gems to fuel their Lapidary spells, and stronger gems make stronger spells.",
		_t"Their most important stat is Magic, followed by Willpower and Constitution.",
		_t"#GOLD#Stat modifiers:",
		_t"#LIGHT_BLUE# * +0 Strength, +0 Dexterity, +2 Constitution",
		_t"#LIGHT_BLUE# * +2 Magic, +2 Willpower, +0 Cunning",
		_t"#GOLD#Life per level:#LIGHT_BLUE# -3",
	},
	power_source = {arcane=true, nature=true},
	not_on_random_boss = true,
	stats = { mag=2, wil=2, con=2 },
	birth_example_particles = {
		function(actor)
			if core.shader.active(4) then
				actor:addParticles(Particles.new("shader_ring_rotating", 1, {toback=true, rotation=0, radius=1}, {type="stone", hide_center=1, color1={0.5, 0.5, 0.5, 1}, color2={0.4, 0.3, 0.2, 1}, time_factor = 700000}))
			else
				actor:addParticles(Particles.new("crystalline_focus", 1))
			end
		end,
	},
	talents_types = {
		-- generic
		["spell/stone-alchemy"]={true, 0.3},
		["spell/conveyance"]={true, 0.3},
		["wild-gift/harmony"]={true, 0.3},
		["cunning/survival"]={false, 0.1},

		-- class
		["spell/earth"]={true, 0},
		["spell/eldritch-stone"]={true, 0.3},
		["spell/explosives"]={true, 0.3},
		["wild-gift/earthen-vines"]={true, 0.3},
		["spell/lapidary"]={true, 0.3},
		["spell/stone"]={false, 0.3},
		["spell/deeprock"]={false, 0.3},
	},
	talents = {
		[ActorTalents.T_CREATE_ALCHEMIST_GEMS] = 1,
		[ActorTalents.T_EXTRACT_GEMS] = 1,
		[ActorTalents.T_THROW_BOMB] = 1,
		[ActorTalents.T_WK_LIVING_STONE] = 1,
		[ActorTalents.T_STONE_VINES] = 1,
	},
	-- mana_regen and the Manasurge rune come from the Mage class descriptor
	copy = {
		max_life = 90,
		earthmage_equip_filters,
		resolvers.equipbirth{ id=true,
			{type="weapon", subtype="staff", name="elm staff", autoreq=true, ego_chance=-1000},
			{type="armor", subtype="cloth", name="linen robe", autoreq=true, ego_chance=-1000},
		},
		resolvers.generic(function(self) self:birth_create_alchemist_gems() end),
		birth_create_alchemist_gems = function(self)
			-- Make and wield some alchemist gems
			local t = self:getTalentFromId(self.T_CREATE_ALCHEMIST_GEMS)
			local gem = t.make_gem(self, t, "GEM_AGATE")
			self:wearObject(gem, true, true)
			self:sortInven()
		end,
	},
	copy_add = {
		life_rating = -3,
	},
}

getBirthDescriptor("class", "Mage").descriptor_choices.subclass["Earth Mage"] = "allow"
