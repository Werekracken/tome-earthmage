# Earth Mage

- [Earth Mage](#earth-mage)
  - [Generic talents](#generic-talents)
  - [Class talents](#class-talents)
    - [Spell / Lapidary](#spell--lapidary)
      - [__Living Stone__](#living-stone)
      - [__Liquefaction__](#liquefaction)
      - [__Rejuvenation__](#rejuvenation)
      - [__Cleansing Crystals__](#cleansing-crystals)
  - [Testing](#testing)
  - [AI disclosure](#ai-disclosure)
  - [License](#license)
  - [Changelog](#changelog)

---

This addon for [Tales of Maj'Eyal](https://te4.org/) adds the Earth Mage, a mage class that blends earth magic with wild gifts. Earth Mages know the basics of making and throwing alchemist gems, and have found their own uses for them.

Earth Mages run on both mana and equilibrium. Magic is their most important stat, followed by Willpower and Constitution. They draw on talent trees from the Archmage, Alchemist and Stone Warden, plus a new class tree: Spell / Lapidary. Expect to fight several enemies at once with area and damage-over-time spells, backed by plenty of ways to stay alive.

[Download](https://te4.org/games/addons/tome/earthmage)

[Forum](https://forums.te4.org/viewtopic.php?f=50&t=52021&sid=ea70523876a510542ec09a7df86201a2)

## Generic talents

- Spell / Stone alchemy
- Spell / Conveyance
- Wild-gift / Harmony
- Cunning / Survival (locked)

## Class talents

- Spell / Earth (x1.0 mastery instead of the usual x1.3, so Pulverizing Auger isn't the only spell worth casting)
- Spell / Explosive admixtures
- Spell / Eldritch stone
- Wild-gift / Earthen vines
- Spell / Lapidary
- Spell / Stone (locked)
- Spell / Deeprock (locked)

### Spell / Lapidary

#### __Living Stone__

Sustain. Like stone, you are hard to move and hard to hurt. While active, you resist teleportation and knockback, gain physical resistance that grows with Constitution, and lose equilibrium faster while resting.

#### __Liquefaction__

Crush an alchemist gem to shake the ground until it partly liquefies. For several turns, enemies in the area take physical damage each turn and may be stunned. You and your allies are unaffected.

Damage increases with Spellpower and with the power of the gem in your quiver. The radius equals the gem's tier, up to 4.

#### __Rejuvenation__

Crush two alchemist gems to greatly boost your life and mana regeneration for a few turns. Life regeneration grows with Constitution and with the tier of the gems.

It can't be used while a Regeneration or Surging mana effect is active (such as from a Regeneration infusion or Manasurge rune), and while Rejuvenation lasts you can't use those either.

#### __Cleansing Crystals__

Crush five alchemist gems to strip beneficial effects and sustains from an enemy, or harmful effects from yourself or an ally. Tier 4 and 5 gems remove one extra effect.

Below talent level 3 it affects only you; from talent level 3 you can target others.

## Testing

See [TESTING.md](TESTING.md) for how the addon is tested and how to run the checks.

## AI disclosure

Sometimes AI assistance is used for code and documentation, but not for art or audio.

## License

The code is licensed under the [GNU GPL v3](LICENSE), the same license as ToME's.

## Changelog

v1.0.3
Fixed an error that could occur when a computer-controlled character, such as the Doomed Shade copy of you in the Shadow Crypt, considered using Cleansing Crystals.

v1.0.2
Updated for ToME 1.7.6. Lapidary talents now grow stronger with higher-tier alchemist gems, and Liquefaction's area starts small and widens with the gem's tier. Fixed Cleansing Crystals, Living Stone and Liquefaction not working as described, starting gems now go to the quiver, Earth Mages no longer appear as random bosses, and the talent text was rewritten.

v1.0.1
Fixed Cleansing Crystals to clean more than just magic effects as intended.

v1.0.0
Initial release.
