"""Identify original skin/cloth heads from actual head-weighted donor materials.

Only reviewed skin/hood/balaclava atlas families are native. Hard helmets,
glass respirators and sealed assemblies use the chosen face when unequipped.
No outfit-name heuristics: all sections sharing a donor get the same policy.
"""
import re

# Head-bearing cloth/body atlases reviewed across the 201 RC6 sources. A mixed
# assembly is native only when EVERY head-bearing material is skin or cloth.
_NATIVE = set(r"""
act\act_sold_bandan_head_3
majordolg\ghill
act\act_stalker_bandit_2
act\act_stalker_vandit_exo
act\act_stalker_bandit1b
act\act_stalker_bandit_1
act\act_stalker_bandit_2a
act\act_stalker_bandit_3a
act\act_stalker_neutral2c
act\act_stalker_bandit_3
act\act_stalker_bandit_1
act\act_stalker_head_mask
act\act_stalker_soldier_b
act\act_stalker_dolg_2
act\act_dark_dolg
act\act_stalker_dolg___0
act\act_stalker_dolg2a
act\act_dark_free
act\act_stalker_freedom0
act\act_stalker_freedom_2
act\act_stalker_freedom_1
act\act_stalker_greh_1a
act\act_stalker_greh_1b
act\act_stalker_greh_2a
act\act_stalker_greh_3c
act\act_mikluha_heat
act\act_stalker_greh_2b
act\act_stalker_greh_2c
act\isg\act_isg_merc_1
act\isg\act_isg_merc_2
act\isg\act_isg_merc_3
act\act_stalker_merc_6
act\act_head_mask
act\act_stalker_merc_sun1
act\act_stalker_merc_ps5
act\npc_remeik\act_cap2_black_camo
act\act_stalker_monolith_2
act\act_stalker_monolith0
act\act_stalker_monolith_rookie
act\metro\act_maska_leather
act\act_stalker_cskysun_2
act\act_stalker_nebo_lc
act\aztec_dolg\act_head_balaclava
act\aztec_dolg\act_rus_eng_eye_d
act\npc_remeik\act_cap2
act\stalker_nebo_zarya_b
act\act_stalker_nebo2a
act\act_stalker_nebo_rok1
act\act_stalker_neutral1f
act\act_stalker_neutral_1
act\act_stalker_neutral2g
act\act_stalker_nebo_b
act\act_stalker_neutral1e
act\act_stalker_freedom_nebob
act\act_stalker_renegade_lc_unique_1
act\csvars\act_nebo_a_rene_v2
act\act_stalker_renegade_0
act\act_stalker_renegd_2
act\act_mikluha_heat_brown
act\act_stalker_renegat3a
act\act_stalker_rngd_4
act\act_respirator
""".lower().split())

def head_materials(model):
    return {part.texture.lower().replace('/', '\\') for part in model.parts
            if any(model.head_share(part, tri) > .5 for tri in part.triangles)}

def native_head(model):
    materials = head_materials(model)
    return bool(materials) and all(texture in _NATIVE or
        re.fullmatch(r'act\\act_face_(?:[0-9]+|soldier_[0-9]+|greh_[0-9]+|mono_[0-9]+|rngd_[0-9]+|dolg_[0-9]+|painted_[0-9]+|isg_[0-9]+|hero|max|camo|mask_0[123])', texture)
        for texture in materials)
