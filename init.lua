long_name = "Earth Mage"
short_name = "earthmage"
for_module = "tome"
version = {1,7,6}
addon_version = {1,0,2}
weight = 2000
author = {"werekracken"}
tags = {"class", "earth", "mage", "wilder", "stone", "archmage", "stone warden"}
homepage = "https://te4.org/user/102798/addons"
description = [[
Adds the Earth Mage, a mage class that blends earth magic with wild gifts. Earth Mages know the basics of making and throwing alchemist gems, and have found their own uses for them.

Earth Mages run on both mana and equilibrium. Magic is their most important stat, followed by Willpower and Constitution. They draw on talent trees from the Archmage, Alchemist and Stone Warden, plus a new class tree: Spell / Lapidary. Expect to fight several enemies at once with area and damage-over-time spells, backed by plenty of ways to stay alive.

https://github.com/Werekracken/tome-earthmage

-- Generic talents
Spell / Stone alchemy
Spell / Conveyance
Wild-gift / Harmony
Cunning / Survival (locked)

-- Class talents
Spell / Earth (x1.0 mastery instead of the usual x1.3, so Pulverizing Auger isn't the only spell worth casting)
Spell / Explosive admixtures
Spell / Eldritch stone
Wild-gift / Earthen vines
Spell / Lapidary
Spell / Stone (locked)
Spell / Deeprock (locked)

-- Spell / Lapidary

Living Stone (sustain)
Like stone, you are hard to move and hard to hurt. While active, you resist teleportation and knockback, gain physical resistance that grows with Constitution, and lose equilibrium faster while resting.

Liquefaction
Crush an alchemist gem to shake the ground until it partly liquefies. For several turns, enemies in the area take physical damage each turn and may be stunned. You and your allies are unaffected. Higher-tier gems deal more damage and cover a wider area, from radius 1 up to 4.

Rejuvenation
Crush two alchemist gems to greatly boost your life and mana regeneration for a few turns. Life regeneration grows with Constitution and with the tier of the gems. It can't be used while a Regeneration or Mana Surge effect is active (such as from a Regeneration infusion or Manasurge rune), and those can't be used while Rejuvenation lasts.

Cleansing Crystals
Crush five alchemist gems to strip beneficial effects and sustains from an enemy, or harmful effects from yourself or an ally. Below talent level 3 it affects only you. Tier 4 and 5 gems remove one extra effect.


-- Changelog

v1.0.2
Updated for ToME 1.7.6.
Lapidary talents now get stronger with higher-tier alchemist gems.
Cleansing Crystals no longer wastes removals on effects that can't be dispelled.
Living Stone's resting equilibrium bonus now applies only while the sustain is active.
Liquefaction now damages only enemies.
Rejuvenation now explains when it's blocked by Regeneration or Mana Surge effects.
Starting gear now uses the Alchemist's auto-equip rules, so gems go to the quiver.
Earth Mages no longer appear as random bosses.
Rewrote the talent tooltips and fixed typos.

v1.0.1
Fixed Cleansing Crystals to clean more than just magic effects as intended.

v1.0.0
Initial release
]]
overload = true
superload = false
hooks = true
data = true
