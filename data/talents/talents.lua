damDesc = Talents.main_env.damDesc

techs_con_req1 = Talents.main_env.techs_con_req1
techs_con_req2 = Talents.main_env.techs_con_req2
techs_con_req3 = Talents.main_env.techs_con_req3
techs_con_req4 = Talents.main_env.techs_con_req4

if not Talents.talents_types_def["spell/lapidary"] then
    newTalentType{ allow_random=true, no_silence=true, is_spell=true, type="spell/lapidary", name = _t"lapidary", description = _t"Crush alchemist gems to release the power of stone." }
    load("/data-earthmage/talents/spells/lapidary.lua")
end
