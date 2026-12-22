-- An Earth Mage can be created, and starts with what its talents need. Runs in both suites: on an
-- imitation of ToME's code (unit) and on ToME's own (integration). See support/worlds.lua.

local lu = require "vendor.luaunit"

--- newWorld: returns a new world from support/worlds.lua.
return function(newWorld)
	local tests = {}

	-- Loading the addon already fails if it names a talent ToME doesn't have.
	function tests.test_earth_mage_is_a_mage_class_with_trees_that_exist()
		local world = newWorld()
		lu.assertEquals(world.birth.class.Mage.descriptor_choices.subclass["Earth Mage"], "allow")
		local class = world.birth.subclass["Earth Mage"]
		lu.assertNotNil(class.talents_types["spell/lapidary"])
		for tree in pairs(class.talents_types) do lu.assertNotNil(world.trees[tree], tree) end
		-- Enemies aren't meant to use this class.
		lu.assertTrue(class.not_on_random_boss)
		-- The character creation screen shows these, with and without shaders.
		for _, shaders in ipairs{true, false} do
			world.core.shader.active = function() return shaders end
			for _, show in ipairs(class.birth_example_particles) do show(world.actor(0, 0)) end
		end
	end

	function tests.test_a_new_earth_mage_has_a_stack_of_gems_readied()
		local world = newWorld()
		local copy = world.birth.subclass["Earth Mage"].copy
		local mage = world.actor(0, 0, {birth_create_alchemist_gems = copy.birth_create_alchemist_gems})
		local resolved, filters = 0, nil
		for _, resolver in ipairs(copy) do
			if resolver.__resolver == "generic" then
				resolver[1](mage)
				resolved = resolved + 1
			elseif resolver.__resolver == "auto_equip_filters" then
				filters = resolver[1]
			end
		end
		lu.assertEquals(resolved, 1)
		lu.assertTrue(world.gemsLeft(mage) >= 40)
		-- Gems found later go to the quiver as well.
		lu.assertEquals(filters.QUIVER.type, mage:getInven("QUIVER")[1].type)
	end

	return tests
end
