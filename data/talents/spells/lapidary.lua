-- Tier (1-5) and alchemist power (20-70) of the gem readied in the quiver.
-- With no gem readied, returns tier 1 and power 0, the same fallback Throw Bomb uses.
local function readiedGem(self)
	local ammo = self:hasAlchemistWeapon()
	if not ammo then return 1, 0 end
	return ammo.material_level or 1, ammo.alchemist_power or 0
end

newTalent{
	name = "Living Stone", short_name = "WK_LIVING_STONE",
	type = {"spell/lapidary",1},
	image = "talents/livingstone.png",
	require = techs_con_req1,
	points = 5,
	sustain_mana = 20,
	sustain_equilibrium = 5,
	cooldown = 10,
	mode = "sustained",
	tactical = { BUFF = 2 },
	getImmunity = function(self, t) return .2 * math.ceil(self:getTalentLevelRaw(t)) end,
	getResist = function(self) return self:combatStatScale("con", 12, 50, 0.75) end,
	restingRegen = function(self, t) return self:combatTalentScale(t, 0.5, 2.5, 0.75) end,
	activate = function(self, t)
		-- Before v1.0.2 the resting bonus was applied passively; clear it out of older saves
		local old = self.talents_learn_vals and self.talents_learn_vals[t.id]
		if old and old.__tmpvals then
			for _, v in ipairs(old.__tmpvals) do self:removeTemporaryValue(v[1], v[2]) end
			old.__tmpvals = nil
		end

		game:playSoundNear(self, "talents/spell_generic")
		local ret = {
			teleport = self:addTemporaryValue("teleport_immune", t.getImmunity(self, t)),
			knockback = self:addTemporaryValue("knockback_immune", t.getImmunity(self, t)),
			resPhys = self:addTemporaryValue("resists", {[DamageType.PHYSICAL]=t.getResist(self, t)}),
			restRegen = self:addTemporaryValue("equilibrium_regen_on_rest", -t.restingRegen(self, t)),
		}
		return ret
	end,
	deactivate = function(self, t, p) -- luacheck: ignore 212
		self:removeTemporaryValue("teleport_immune", p.teleport)
		self:removeTemporaryValue("knockback_immune", p.knockback)
		self:removeTemporaryValue("resists", p.resPhys)
		-- Sustains activated before v1.0.2 have no restRegen value
		if p.restRegen then self:removeTemporaryValue("equilibrium_regen_on_rest", p.restRegen) end
		if p.particle then self:removeParticles(p.particle) end
		return true
	end,
	info = function(self, t)
		local immune = t.getImmunity(self, t) * 100
		local resist = t.getResist(self, t)
		local rest = t.restingRegen(self, t)
		return ([[Like stone, you are hard to move and hard to hurt. While active, you gain %d%% resistance to teleportation and knockback, %d%% physical resistance, and your equilibrium decreases by %0.2f per turn while you rest.
		Physical resistance increases with Constitution.]]):
		tformat(immune, resist, rest)
	end,
}

newTalent{
	name = "Liquefaction", short_name = "WK_LIQUEFACTION",
	type = {"spell/lapidary", 2},
	image = "talents/liquefaction.png",
	require = techs_con_req2,
	points = 5,
	mana = 20,
	equilibrium = 10,
	cooldown = 12,
	tactical = { ATTACKAREA = {PHYSICAL = 2}, DISABLE = 2 },
	range = 6,
	-- Radius equals the gem tier, capped at 4 (tier 5 gems add damage, not radius)
	radius = function(self)
		local tier = readiedGem(self)
		return math.min(tier, 4)
	end,
	direct_hit = true,
	requires_target = true,
	target = function(self, t)
		return {type="ball", range=self:getTalentRange(t), radius=self:getTalentRadius(t), talent=t, selffire=false, friendlyfire=false}
	end,
	-- Like Throw Bomb, uses the average of the gem's power and your Spellpower in place of Spellpower
	getDamage = function(self, t)
		local _, power = readiedGem(self)
		return self:combatTalentSpellDamage(t, 4, 120, (power + self:combatSpellpower()) / 2)
	end,
	getDuration = function(self, t) return math.floor(self:combatTalentScale(t, 3, 6)) end,
	action = function(self, t)
		local ammo = self:hasAlchemistWeapon()
		if not ammo then
			game.logPlayer(self, _t"You need to ready an alchemist gem in your quiver.")
			return
		end

		local tg = self:getTalentTarget(t)
		local x, y = self:getTarget(tg)
		if not x or not y then return nil end
		local _ _, _, _, x, y = self:canProject(tg, x, y)

		-- Add a lasting map effect
		local dam = self:spellCrit(t.getDamage(self, t))
		game.level.map:addEffect(self,
			x, y, t.getDuration(self,t),
			DamageType.PHYSICAL_STUN, dam,
			self:getTalentRadius(t),
			5, nil,
			{type="gravity_well2"},
			nil, false, false -- no update_fct, no selffire, no friendlyfire
		)

		ammo = self:removeObject(self:getInven("QUIVER"), 1)
		if not ammo then return end

		game:playSoundNear(self, "talents/earth")
		return true
	end,
	info = function(self, t)
		local damage = t.getDamage(self, t)
		local duration = t.getDuration(self, t)
		local radius = self:getTalentRadius(t)
		local _, power = readiedGem(self)
		return ([[Crush an alchemist gem and use its power to shake the ground so fast that it partly liquefies. Enemies in a radius %d area take %d physical damage per turn, with a 25%% chance to be stunned, for %d turns.
		You control the vibrations well enough that they never harm you or your allies.
		Damage increases with Spellpower and with the power of the gem in your quiver (currently %d), and the radius equals the gem's tier, up to 4.]]):tformat(radius, damDesc(self, DamageType.PHYSICAL, damage), duration, power)
	end,
}

newTalent{
	name = "Rejuvenation", short_name = "WK_REJUVINATION",
	type = {"spell/lapidary", 3},
	image = "talents/rejuvination.png",
	require = techs_con_req3,
	points = 5,
	mana = 10,
	equilibrium = 3,
	tactical = { HEAL = 2, BUFF = 2 },
	on_pre_use = function(self, _, silent)
		if self:hasEffect(self.EFF_MANASURGE) or self:hasEffect(self.EFF_REGENERATION) then
			if not silent then game.logPlayer(self, _t"You can't use Rejuvenation while a Regeneration or Surging mana effect is active.") end
			return false
		end
		return true
	end,
	cooldown = function(self, t) return self:combatTalentLimit(t, 10, 30, 16) end,
	getDuration = function(self, t) return 4 + math.ceil(self:getTalentLevelRaw(t)) end,
	-- +10% life regeneration for each gem tier above 1
	getGemBonus = function(self)
		local tier = readiedGem(self)
		return 0.1 * (tier - 1)
	end,
	getRegen = function(self, t)
		local base = self:combatStatScale("con", 3, 7, 1.25) + (self:getTalentLevel(t) * 10)
		return base * (1 + t.getGemBonus(self, t))
	end,
	action = function(self, t)
		local ammo = self:hasAlchemistWeapon()
		if not ammo or ammo:getNumber() < 2 then
			game.logPlayer(self, _t"You need to ready at least two alchemist gems in your quiver.")
			return
		end

		-- Read the gem bonus before the gems are used up
		local dur = t.getDuration(self, t)
		local regen = t.getRegen(self, t)

		self:removeObject(self:getInven("QUIVER"), 1)
		ammo = self:removeObject(self:getInven("QUIVER"), 1)
		if not ammo then return end

		self:setEffect(self.EFF_REGENERATION, dur, {power=regen})
		self:setEffect(self.EFF_MANASURGE, dur, {power=self.mana_regen * 10})
		return true
	end,
	info = function(self, t)
		local dur = t.getDuration(self, t)
		local regen = t.getRegen(self, t)
		local tier = readiedGem(self)
		return ([[Crush two alchemist gems to surround yourself with a rejuvenating aura for %d turns, increasing life regeneration by %d and mana regeneration by 1000%%.
		You can't use this while a Regeneration or Surging mana effect is active (such as from a Regeneration infusion or Manasurge rune), and while Rejuvenation lasts you can't use those either.
		Life regeneration increases with Constitution, and by 10%% for each gem tier above 1 (your tier %d gem gives +%d%%).]]):
		tformat(dur, regen, tier, t.getGemBonus(self, t) * 100)
	end,
}

newTalent{
	name = "Cleansing Crystals", short_name = "WK_CLEANSING_CRYSTALS",
	type = {"spell/lapidary",4},
	image = "talents/cleansing_crystals.png",
	require = techs_con_req4,
	points = 5,
	mana = 25,
	equilibrium = 5,
	cooldown = function(self, t) return self:combatTalentLimit(t, 10, 30, 16) end,
	requires_target = function(self, t) return self:getTalentLevel(t) >= 3 and (self.player or t.tactical.cure(self, t) <= 0) end,
	tactical = { CURE = function(self)
		local nb = 0
		for eff_id, p in pairs(self.tmp) do
			local e = self.tempeffect_def[eff_id]
			if e.status == "detrimental" then nb = nb + 1 end
		end
		return nb
	end,
	DISABLE = function(self, t, aitarget)
		local nb = 0
		for eff_id, p in pairs(aitarget.tmp) do
			local e = self.tempeffect_def[eff_id]
			if e.status == "beneficial" then nb = nb + 1 end
		end
		for tid, act in pairs(aitarget.sustain_talents) do
			if act then
				local talent = aitarget:getTalentFromId(tid)
				if talent.is_spell then nb = nb + 1 end
			end
		end
		return nb^0.5
	end},
	range = 10,
	-- One extra removal with a tier 4 or 5 gem
	getGemBonus = function(self)
		local tier = readiedGem(self)
		return tier >= 4 and 1 or 0
	end,
	getRemoveCount = function(self, t) return math.floor(self:combatTalentScale(t, 1, 5, "log")) + t.getGemBonus(self, t) end,
	action = function(self, t)
		local ammo = self:hasAlchemistWeapon()
		if not ammo or ammo:getNumber() < 5 then
			game.logPlayer(self, _t"You need to ready at least five alchemist gems in your quiver.")
			return
		end

		local target = self

		if self:getTalentLevel(t) >= 3 then
			local tg = {type="hit", range=self:getTalentRange(t)}
			local tx, ty = self:getTarget(tg)
			if tx and ty and game.level.map(tx, ty, Map.ACTOR) then
				local _ _, tx, ty = self:canProject(tg, tx, ty)
				if not tx then return nil end
				target = game.level.map(tx, ty, Map.ACTOR)
				if not target then return nil end

				target = game.level.map(tx, ty, Map.ACTOR)
			else return nil
			end
		end

		local effs = {}

		-- Go through all spell effects
		if self:reactionToward(target) < 0 then
			for eff_id, p in pairs(target.tmp) do
				local e = target.tempeffect_def[eff_id]
				-- "other" effects can never be dispelled, so don't spend a removal on them
				if e.status == "beneficial" and e.type ~= "other" then
					effs[#effs+1] = {"effect", eff_id}
				end
			end

			-- Go through all sustained spells
			for tid, act in pairs(target.sustain_talents) do
				if act then
					--local talent = target:getTalentFromId(tid)
					effs[#effs+1] = {"talent", tid}
				end
			end
		else
			for eff_id, p in pairs(target.tmp) do
				local e = target.tempeffect_def[eff_id]
				if e.status == "detrimental" and e.type ~= "other" then
					effs[#effs+1] = {"effect", eff_id}
				end
			end
		end

		for i = 1, t.getRemoveCount(self, t) do
			if #effs == 0 then break end
			local eff = rng.tableRemove(effs)

			target:dispel(eff[2], self)
		end

		for i = 1, 5 do self:removeObject(self:getInven("QUIVER"), 1) end
		game:playSoundNear(self, "talents/spell_generic")
		return true
	end,
	info = function(self, t)
		local count = t.getRemoveCount(self, t)
		local tier = readiedGem(self)
		return ([[Crush five alchemist gems to remove up to %d effects from the target: beneficial effects and sustains from an enemy, or harmful effects from yourself or an ally.
		Below talent level 3 it affects only you; from talent level 3 you can target others.
		A tier 4 or 5 gem removes one extra effect, included above (your gem is tier %d).]]):
		tformat(count, tier)
	end,
}