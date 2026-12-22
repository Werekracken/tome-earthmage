-- The Lapidary talents do what they say when used, to the right actors, for the right number of gems.
-- Runs in both suites: on an imitation of ToME's code (unit) and on ToME's own (integration). See
-- support/worlds.lua.

local lu = require "vendor.luaunit"

--- newWorld: returns a new world from support/worlds.lua.
return function(newWorld)
	local tests = {}

	-- The ids of the effects on an actor.
	local function effects(actor)
		local ids = {}
		for id in pairs(actor.tmp) do ids[id] = true end
		return ids
	end

	local function give(actor, ...)
		for _, id in ipairs{...} do actor:setEffect(id, 5, {power = 10, stacks = 1}) end
	end

	function tests.test_the_tree_has_four_talents_with_icons_and_working_tooltips()
		local world = newWorld()
		lu.assertEquals(#world.lapidary, 4)
		for i, t in ipairs(world.lapidary) do
			lu.assertEquals(t.type[2], i, t.name)
			local icon = io.open("overload/data/gfx/"..t.image, "rb")
			lu.assertNotNil(icon, t.image)
			icon:close()
			-- With and without a gem readied. Fails if the text and its values don't match up.
			for _, gems in ipairs{world.gems(5, 1), false} do
				local mage = world.actor(0, 0, {gems = gems or nil})
				lu.assertIsString(t.info(mage, t), t.name)
				local cooldown = type(t.cooldown) == "function" and t.cooldown(mage, t) or t.cooldown
				lu.assertTrue(cooldown >= 10, t.name)
			end
		end
	end

	-- Living Stone

	local function livingStone(mage)
		return {
			teleport = mage.teleport_immune or 0, knockback = mage.knockback_immune or 0,
			physical = mage.resists and mage.resists.PHYSICAL or 0, resting = mage.equilibrium_regen_on_rest or 0,
		}
	end
	local none = {teleport = 0, knockback = 0, physical = 0, resting = 0}

	function tests.test_living_stone_protects_only_while_active()
		local world = newWorld()
		local mage = world.actor(0, 0)
		lu.assertTrue(world.use(mage, "Living Stone"))
		local bonus = livingStone(mage)
		lu.assertTrue(bonus.teleport > 0)
		lu.assertTrue(bonus.knockback > 0)
		lu.assertTrue(bonus.physical > 0)
		lu.assertTrue(bonus.resting < 0) -- losing equilibrium is good
		lu.assertTrue(world.use(mage, "Living Stone"))
		lu.assertEquals(livingStone(mage), none)
	end

	function tests.test_living_stone_works_in_saves_from_before_v1_0_2()
		local world = newWorld()
		local mage = world.actor(0, 0)
		-- Back then the resting bonus was a passive one, and not part of the sustain.
		mage.talents_learn_vals = {T_WK_LIVING_STONE = {__tmpvals = {
			{"equilibrium_regen_on_rest", mage:addTemporaryValue("equilibrium_regen_on_rest", -1)},
		}}}
		mage.sustain_talents.T_WK_LIVING_STONE = {
			teleport = mage:addTemporaryValue("teleport_immune", 0.2),
			knockback = mage:addTemporaryValue("knockback_immune", 0.2),
			resPhys = mage:addTemporaryValue("resists", {PHYSICAL = 10}),
		}
		lu.assertTrue(world.use(mage, "Living Stone")) -- off
		for _ = 1, 2 do -- the old bonus must be cleared only once
			world.use(mage, "Living Stone") -- on
			world.use(mage, "Living Stone") -- off
			lu.assertEquals(livingStone(mage), none)
		end
	end

	-- Liquefaction

	function tests.test_liquefaction_hurts_enemies_in_its_area_and_nobody_else()
		local world = newWorld()
		-- The last gem: it must count for the damage and area even though it's used up.
		local mage = world.actor(0, 0, {gems = world.gems(3, 1)})
		local ally = world.actor(1, 0)
		local near = world.actor(3, 0, {faction = "enemies"})
		local far = world.actor(4, 0, {faction = "enemies"})
		local preview = mage:getTalentTarget(world.lapidary[2]) -- the area shown while aiming
		lu.assertEquals({preview.radius, preview.selffire, preview.friendlyfire}, {3, false, false})
		lu.assertTrue(world.use(mage, "Liquefaction", {x = 0, y = 0}))
		lu.assertEquals(world.gemsLeft(mage), 0)

		world.turn()
		local first = near.damage_taken
		lu.assertTrue(first > 0)
		world.turn()
		lu.assertTrue(near.damage_taken > first)
		for _ = 1, 10 do world.turn() end
		local total = near.damage_taken
		world.turn()
		lu.assertEquals(near.damage_taken, total) -- it ends
		for _, spared in ipairs{mage, ally, far} do lu.assertEquals(spared.damage_taken, 0) end
	end

	-- Gems

	function tests.test_better_gems_make_stronger_spells()
		local damage, regen = 0, 0
		for tier, expected in ipairs{{radius = 1, removed = 1}, {radius = 2, removed = 1}, {radius = 3, removed = 1},
			{radius = 4, removed = 2}, {radius = 4, removed = 2}} do
			local message = "tier "..tier

			local world = newWorld()
			local mage = world.actor(0, 0, {gems = world.gems(tier, 1)})
			local enemies = {}
			for x = 1, 6 do enemies[x] = world.actor(x, 0, {faction = "enemies"}) end
			world.use(mage, "Liquefaction", {x = 0, y = 0})
			world.turn()
			local reached = 0
			for x, enemy in ipairs(enemies) do if enemy.damage_taken > 0 then reached = x end end
			lu.assertEquals(reached, expected.radius, message)
			lu.assertTrue(enemies[1].damage_taken > damage, message)
			damage = enemies[1].damage_taken

			mage = world.actor(0, 0, {gems = world.gems(tier, 2)}) -- used up here too
			world.use(mage, "Rejuvenation")
			lu.assertTrue(mage.life_regen > regen, message)
			regen = mage.life_regen

			mage = world.actor(0, 0, {gems = world.gems(tier, 5)})
			give(mage, "EFF_POISONED", "EFF_CONFUSED")
			world.use(mage, "Cleansing Crystals")
			local left = (mage:hasEffect("EFF_POISONED") and 1 or 0) + (mage:hasEffect("EFF_CONFUSED") and 1 or 0)
			lu.assertEquals(2 - left, expected.removed, message)
		end
	end

	function tests.test_talents_that_cannot_be_used_cost_no_gems()
		local world = newWorld()
		local here = {x = 0, y = 0}
		local function assertRefuses(name, number, aim, setup)
			local mage = world.actor(0, 0, {level = 5, gems = number > 0 and world.gems(1, number) or nil})
			if setup then setup(mage) end
			local message = name.." with "..number.." gems"
			lu.assertFalse(world.use(mage, name, aim), message)
			lu.assertEquals(world.gemsLeft(mage), number, message)
		end
		-- Too few gems
		assertRefuses("Liquefaction", 0, here)
		for _, number in ipairs{0, 1} do assertRefuses("Rejuvenation", number) end
		for _, number in ipairs{0, 4} do assertRefuses("Cleansing Crystals", number, here) end
		-- Canceled, or aimed at an empty tile
		assertRefuses("Liquefaction", 10, nil)
		assertRefuses("Cleansing Crystals", 10, nil)
		assertRefuses("Cleansing Crystals", 10, {x = 5, y = 5})
		-- Rejuvenation doesn't combine with a Regeneration infusion or Manasurge rune.
		for _, id in ipairs{"EFF_REGENERATION", "EFF_MANASURGE"} do
			assertRefuses("Rejuvenation", 10, nil, function(mage) give(mage, id) end)
		end
	end

	-- Rejuvenation

	function tests.test_rejuvenation_restores_life_and_mana_for_two_gems()
		local world = newWorld()
		local mage = world.actor(0, 0, {gems = world.gems(1, 10)})
		local mana_regen = mage.mana_regen
		lu.assertTrue(world.use(mage, "Rejuvenation"))
		lu.assertEquals(world.gemsLeft(mage), 8)
		lu.assertTrue(mage.life_regen > 0)
		lu.assertAlmostEquals(mage.mana_regen, mana_regen * 11, 1e-9) -- 1000% more, as its tooltip says
	end

	-- Cleansing Crystals

	local all = {
		"EFF_FREE_ACTION", "EFF_ELEMENTAL_SURGE_ARCANE", -- beneficial. The second is of type other, which can't be removed.
		"EFF_POISONED", "EFF_CONFUSED", "EFF_ETHEREAL_FORM", -- detrimental. The last is of type other.
	}

	function tests.test_cleansing_crystals_removes_only_what_it_should()
		for target_name, expected in pairs{
			enemy = {left = {EFF_ELEMENTAL_SURGE_ARCANE = true, EFF_POISONED = true, EFF_CONFUSED = true, EFF_ETHEREAL_FORM = true}},
			ally = {left = {EFF_FREE_ACTION = true, EFF_ELEMENTAL_SURGE_ARCANE = true, EFF_ETHEREAL_FORM = true}, sustained = true},
			self = {left = {EFF_FREE_ACTION = true, EFF_ELEMENTAL_SURGE_ARCANE = true, EFF_ETHEREAL_FORM = true}, sustained = true},
		} do
			local world = newWorld()
			local mage = world.actor(0, 0, {level = 5, gems = world.gems(1, 10)})
			local target = target_name == "self" and mage
				or world.actor(3, 0, {faction = target_name == "enemy" and "enemies" or nil})
			world.use(target, "Living Stone")
			give(target, unpack(all))
			lu.assertTrue(world.use(mage, "Cleansing Crystals", target), target_name)
			lu.assertEquals(world.gemsLeft(mage), 5, target_name)
			lu.assertEquals(effects(target), expected.left, target_name)
			lu.assertEquals(target.sustain_talents.T_WK_LIVING_STONE ~= nil, expected.sustained or false, target_name)
			if not expected.sustained then lu.assertEquals(livingStone(target), none) end
		end
	end

	function tests.test_low_level_cleansing_crystals_affects_only_its_user()
		local world = newWorld()
		local mage = world.actor(0, 0, {gems = world.gems(1, 5)})
		local ally = world.actor(3, 0)
		give(mage, "EFF_POISONED")
		give(ally, "EFF_POISONED")
		lu.assertTrue(world.use(mage, "Cleansing Crystals", ally)) -- it doesn't ask for a target
		lu.assertEquals(effects(mage), {})
		lu.assertEquals(effects(ally), {EFF_POISONED = true})
	end

	function tests.test_cleansing_crystals_spends_no_removals_on_effects_that_cannot_be_removed()
		-- Each target has exactly as many removable effects as can be removed, so wasting one leaves one.
		-- Picking from either end reaches the irremovable effect wherever it is in the list.
		for _, pick in ipairs{function() return 1 end, function(t) return #t end} do
			local world = newWorld()
			world.rng.tableRemove = function(t) return table.remove(t, pick(t)) end

			local mage = world.actor(0, 0, {level = 1, gems = world.gems(1, 5)})
			give(mage, "EFF_POISONED", "EFF_ETHEREAL_FORM")
			world.use(mage, "Cleansing Crystals")
			lu.assertEquals(effects(mage), {EFF_ETHEREAL_FORM = true})

			mage = world.actor(0, 1, {level = 3, gems = world.gems(1, 5)}) -- removes three
			local enemy = world.actor(3, 0, {faction = "enemies"})
			world.use(enemy, "Living Stone")
			give(enemy, "EFF_FREE_ACTION", "EFF_REGENERATION", "EFF_ELEMENTAL_SURGE_ARCANE")
			world.use(mage, "Cleansing Crystals", enemy)
			lu.assertEquals(effects(enemy), {EFF_ELEMENTAL_SURGE_ARCANE = true})
			lu.assertNil(enemy.sustain_talents.T_WK_LIVING_STONE)
		end
	end

	-- AI-controlled copies of the player, such as the Doomed Shade, use this talent too.
	function tests.test_the_ai_can_judge_when_to_use_cleansing_crystals()
		local world = newWorld()
		local mage = world.actor(0, 0)
		local enemy = world.actor(3, 0, {faction = "enemies"})
		local t = world.lapidary[4]
		-- ToME calls these with the talent and then the target.
		local function judge(tactic) return t.tactical[tactic](mage, t, enemy) end
		lu.assertEquals({judge("CURE"), judge("DISABLE")}, {0, 0})
		give(mage, "EFF_POISONED")
		give(enemy, "EFF_FREE_ACTION")
		world.use(enemy, "Living Stone")
		lu.assertTrue(judge("CURE") > 0)
		lu.assertTrue(judge("DISABLE") > 0)
	end

	return tests
end
