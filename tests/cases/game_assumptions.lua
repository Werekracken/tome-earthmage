-- What the addon takes for granted about ToME and the other tests don't cover. Runs in the integration
-- suite only, and fails where the game isn't installed. Run it after every ToME update.

local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"

local tests = {}

function tests.test_living_stones_bonuses_still_have_an_effect()
	gamecode.need()
	-- Setting a bonus ToME doesn't read does nothing, without an error.
	local actor = gamecode.tome("mod/class/Actor.lua")
	gamecode.assertHas(actor, 'self:attr("teleport_immune")')
	gamecode.assertHas(actor, 'self:attr("knockback_immune")')
	gamecode.assertHas(gamecode.source(gamecode.tome("mod/class/Player.lua"), "onRestStart"),
		'self:attr("equilibrium_regen_on_rest")')
end

function tests.test_talents_still_get_their_target_the_same_way()
	gamecode.need()
	-- Liquefaction and Cleansing Crystals pick from these results by their position.
	gamecode.assertHas(gamecode.source(gamecode.engine("engine/interface/ActorProject.lua"), "canProject"),
		"return is_hit, stop_x, stop_y, stop_radius_x, stop_radius_y")
end

function tests.test_the_ai_still_passes_the_talent_and_target_to_tactics()
	gamecode.need()
	gamecode.assertHas(gamecode.source(gamecode.tome("mod/class/interface/ActorAI.lua"), "aiTalentTactics"), "val(self, t, act)")
end

function tests.test_a_new_earth_mages_equipment_exists()
	gamecode.need()
	local f = assert(io.open("data/birth/classes/mage.lua"))
	local items = gamecode.tome("data/general/objects")
	local checked = 0
	for name in f:read("*a"):gmatch('{type="[^"]+", subtype="[^"]+", name="([^"]+)"') do
		gamecode.assertHas(items, 'name = "'..name..'"')
		checked = checked + 1
	end
	f:close()
	lu.assertEquals(checked, 2)
end

function tests.test_random_bosses_still_skip_classes_that_ask_for_it()
	gamecode.need()
	gamecode.assertHas(gamecode.tome("mod/class/GameState.lua"), "not cdata.not_on_random_boss")
end

return tests
