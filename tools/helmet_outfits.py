"""What every outfit's original model wears, from a review of all 201 models.

Outfits in one row share the geometry of the head and the hood. No game data is
embedded here.
"""
import re

# (models, height and depth of the tip of the nose in millimetres in the head
# bone's frame, helmet the original model already wears). The nose of a head that
# is hidden by its mask was measured from the mask.
ROWS = (
    ('oa_ee/ghillie', 42, 125, ''),
    ('bandit/band_2_mask greh/greh_3c_merc isg/isg_1a_merc isg/isg_1b_merc isg/isg_1c_merc '
     'merc/merc2a merc/merc2b merc/merc2c merc/merc_2', 70, 138, 'm40'),
    ('bandit/bandit1b bandit/bandit_1', 68, 139, 'clothmask'),
    ('bandit/bandit4b', 33, 137, 'pbf'),
    ('bandit/bandit_2a isg/isg_outfit', 72, 117, 'resp'),
    ('bandit/bandit_2a_gp5', 35, 147, 'gp5'),
    ('bandit/bandit_3', 50, 133, 'bala'),
    ('bandit/bandit_3_mask greh/greh_1a_face_01', 50, 133, 'bala'),
    ('bandit/bandit_5_gasmask dolg/dolg_berill freedom/freedom_3 soldier/soldier_3', 66, 153, 'sphere08'),
    ('bandit/bandit_seva1', 40, 131, ''),
    ('bandit/bondit_zara', 40, 131, 'bala'),
    ('bandit/merc_10 merc/merc_sun1_old nebo/nebo_s_old neutral/neutral2f_old', 52, 110, ''),
    ('bandit/soldier_b', 68, 139, ''),
    ('dolg/dark_dolg freedom/dark_free', 31, 145, 'pbf'),
    ('dolg/dolg1a dolg/dolg1d dolg/dolg_1 freedom/free_0 isg/isg_scientific merc/mercenary3 '
     'merc/mercenary4 monolith/monolith_1 monolith/monolith_nauchni3 nebo/nebo_seva_2 '
     'nebo/nebo_seva_3 neutral/neutral_nauchni2 neutral/neutral_nauchniy renegade/renegade_3', 40, 131, ''),
    ('dolg/dolg1b freedom/light_free isg/light_isg monolith/light_mono neutral/light_neutral '
     'soldier/light_voen', 43, 146, ''),
    ('dolg/dolg1b_2', 34, 131, ''),
    ('dolg/dolg2a dolg/dolg_2', 40, 131, 'pbf'),
    ('dolg/dolg2a_mas3', 30, 136, 'clothmask'),
    ('dolg/dolg2a_old', 52, 110, ''),
    ('dolg/dolg3b dolg/dolg_3 freedom/freedom_military nebo/nebo_military soldier/soldier_4', 63, 148, 'sphere'),
    ('dolg/dolg4nosorog freedom/freedom4nosorog isg/isg_nosorog merc/merc4nosorog '
     'monolith/monolith4nosorog soldier/soldier4nosorog', 40, 131, ''),
    ('dolg/dolg_0 freedom/freedom_0', 68, 139, 'clothmask'),
    ('dolg/dolg_2_balloon_on_helm_tactic', 40, 131, ''),
    ('dolg/dolg_2_proto soldier/soldier_9_proto', 63, 148, 'sphere'),
    ('dolg/dolg_2_tactic_custom_2', 40, 131, ''),
    ('dolg/dolg_2a_gp5 freedom/freedom_2a_gp5 merc/merc_2a_gp5 monolith/monolith2_gp5 nebo/nebo_s_gp5', 43, 150, ''),
    ('dolg/dolg_4 freedom/freedom_4 isg/isg_exoskeleton merc/merc4a merc/merc_4 monolith/monolith_4 '
     'nebo/nebo_exo_1 neutral/neutral4a neutral/neutral_4 renegade/renegade_4a soldier/military_exo', 50, 131, 'exo'),
    ('dolg/dolg_4_proto freedom/freedom_4_proto greh/greh_4 monolith/monolith_4_proto '
     'nebo/nebo_1_proto neutral/exo_proto', 40, 131, 'pbf'),
    ('dolg/dolg_berill_2ndgen_2', 46, 134, ''),
    ('dolg/dolg_berill_special_helm', 30, 129, ''),
    ('dolg/dolg_exolight_dy_mask_1 dolg/dolg_exolight_dy_mask_2', 50, 131, ''),
    ('dolg/dolg_skat_gp21_altyn_1 dolg/dolg_skat_gp21_altyn_2', 54, 149, ''),
    ('dolg/dolg_veteran_gp21_custom', 34, 137, ''),
    ('dolg/dolg_voin', 39, 134, ''),
    ('dolg/dolgexo4a dolg/dolgexo4b dolg/dolgexo4c dolg/dolgexo_4 freedom/freedom5a '
     'isg/isg_radiationsuit merc/mercexo4a merc/mercexo_4 monolith/monolith3a nebo/radexo4a '
     'neutral/neutral3b neutral/neutral_3 soldier/neutral_reinforced', 50, 131, 'exo'),
    ('ecologist/ecolog ecologist/ecolog_blue ecologist/ecolog_military ecologist/ecolog_red '
     'ecologist/ecolog_white ecologist/ecolog_yellow', 40, 131, 'ssp99'),
    ('ecologist/ecolog_guard freedom/freedom_1', 72, 117, 'resp'),
    ('ecologist/ecolog_s_b_pbf_backpack', 38, 135, 'pbf'),
    ('ecologist/ecologist_proto', 44, 131, 'pbf'),
    ('freedom/light_free_custom_2', 45, 127, ''),
    ('freedom/freedom_13_custom_2', 44, 121, ''),
    ('freedom/freedom_2 greh/greh_2a_mask merc/merc_sun1 monolith/monolith_2 neutral/neutral2a '
     'neutral/neutral2b neutral/neutral2d neutral/neutral2e neutral/neutral2g neutral/neutral_2', 40, 131, 'pbf'),
    ('freedom/freedom_berill_2ndgen_1', 46, 134, ''),
    ('freedom/freedom_berill_ach7', 30, 140, 'ach7'),
    ('freedom/freedom_ps5m_flecktarn_6', 40, 131, ''),
    ('freedom/freedom_skat9_fdcamo_largebackpack', 63, 148, 'sphere'),
    # Its muzzle of grey cloth is not the novice's mask, and the other wears a balaclava.
    ('greh/greh_3c renegade/renegade_1b_face_1', 45, 136, ''),
    ('isg/isg_merc merc/merc_sun1_merc neutral/neutral2c_merc', 30, 136, 'm40'),
    ('isg/isg_proto', 55, 143, ''),
    ('merc/ki_antigas', 60, 138, 'm40'),
    ('merc/ki_mask', 48, 132, 'bala'),
    ('merc/merc_6', 43, 146, ''),
    ('merc/merc_berill_specnaz', 42, 136, ''),
    ('merc/merc_custom_skat_lc', 60, 128, ''),
    ('merc/merc_exo_w_dy_mask_2', 50, 131, ''),
    ('merc/merc_exolight_dy_mask_1', 50, 131, ''),
    ('merc/merc_military', 64, 150, 'sphere'),
    ('merc/merc_ps5m_gasmask_1', 53, 164, ''),
    ('merc/merc_ps5m_tactic_1', 40, 131, 'sphere08'),
    ('merc/merc_riot_tactical_lc_1 merc/merc_riot_tactical_lc_2', 41, 119, ''),
    ('merc/merc_riot_tactical_lc_5', 41, 119, ''),
    ('merc/merc_riot_tactical_lc_7', 41, 119, ''),
    ('merc/merc_seva_skat_armour_1 merc/merc_seva_skat_armour_2', 40, 131, ''),
    ('merc/merc_western_mask_6', 52, 141, ''),
    ('monolith/monolith_preacher', 50, 133, ''),
    ('monolith/monolith_skat_mk2', 58, 129, ''),
    ('monolith/soldier_4_monolith soldier/soldier_4_skat', 60, 140, ''),
    ('nebo/nebo1b_dy_mask', 43, 128, ''),
    ('nebo/nebo_1', 43, 128, 'clothmask'),
    ('nebo/nebo_2', 45, 130, ''),
    ('nebo/nebo_3', 50, 130, ''),
    ('nebo/nebo_3_steel_helm_gp5_2', 40, 131, ''),
    ('nebo/nebo_aztec', 44, 163, ''),
    ('nebo/nebo_b', 45, 130, ''),
    ('nebo/nebo_exo_m150', 50, 131, ''),
    ('nebo/nebo_exolight_gp21_1', 39, 134, ''),
    ('nebo/nebo_lc_custom_1', 54, 121, 'clothmask'),
    ('nebo/nebo_lc_custom_5', 54, 121, 'pbf'),
    ('nebo/nebo_lc_custom_6', 54, 121, ''),
    ('nebo/nebo_r neutral/neutral_1', 63, 138, 'clothmask'),
    ('nebo/nebo_skat_w_berill', 58, 156, ''),
    ('neutral/st_nt_1', 30, 136, 'bala'),
    ('neutral/neutral2apex', 52, 110, ''),
    ('neutral/neutral2g_goggles_ghillieponcho', 30, 136, 'clothmask'),
    ('neutral/neutral4hunter', 45, 125, ''),
    ('neutral/neutral_2_gp5', 35, 122, 'gp5'),
    ('neutral/neutral_6', 35, 131, 'ppm88'),
    ('neutral/neutral_exolight_legend_2', 50, 131, ''),
    ('neutral/neutral_nauchni4', 40, 131, ''),
    ('neutral/neutral_sunrise_mk2_3_gp10', 35, 131, ''),
    ('neutral/neutraltbearth', 50, 131, 'exo'),
    ('renegade/renegade_1_2', 43, 128, 'clothmask'),
    ('soldier/military_exo_skat_visor', 50, 135, ''),
    ('soldier/soldier1e', 37, 128, ''),
    ('soldier/soldier_ssu_berill_10', 60, 140, ''),
    ('soldier/soldier_sunrise_custom_9', 30, 129, ''),
    ('ucheniy/nauchniy_exo', 50, 131, 'exo'),
)
# The outfit's own head is made of these textures besides the act_face ones.
HEADS = ('act\\act_stalker_head_mask', 'act\\act_sold_bandan_head_3', 'act\\act_head_mask',
         'act\\aztec_dolg\\act_head_balaclava', 'act\\aztec_dolg\\act_rus_eng_eye_d')
# Rows whose own head is painted into the outfit's texture: sizes of its pieces.
PAINTED = {'bandit/bandit_3': (347, 76, 40, 22, 15, 10)}
# The same man without the printed cloth mask, on the same mesh.
BARE = {'act\\act_face_mask_03': 'act\\act_face_07', 'act\\act_face_mask_08': 'act\\act_face_07',
        'act\\act_face_mask_22': 'act\\act_face_07', 'act\\act_face_greh_09': 'act\\act_face_greh_06',
        'act\\act_face_mask_04': 'act\\act_face_greh_06'}
# A knitted cap or balaclava with the eyes only: stays on under a respirator, and
# is no bare face.
BALACLAVA = ('mask_01', 'mask_12', 'mask_13', 'mask_14', 'mask_pl', 'act_face_08', 'head_balaclava', 'act_head_mask',
             'bandit_3')
# Wide loose hoods: nothing of them stays around a hard helmet, their cut edge
# would stand up beside it.
LOOSE_HOODS = {'neutral/st_nt_1', 'neutral/neutral4hunter'}
# Heads modelled for one mask or helmet only, with no mouth or no back: a whole head
# with this texture takes their place.
OPEN_HEADS = {'bandit/bandit_2a': 'act\\act_face_07', 'ecologist/ecolog_guard': 'act\\act_face_07',
              'renegade/renegade_1_2': 'act\\act_face_07', 'isg/isg_merc': 'act\\act_face_07',
              'merc/merc_sun1_merc': 'act\\act_face_07', 'neutral/neutral2c_merc': 'act\\act_face_07',
              'dolg/dolg_berill_special_helm': 'act\\act_face_01', 'freedom/light_free_custom_2': 'act\\act_face_mask_14',
              'monolith/monolith_skat_mk2': 'act\\act_face_01', 'monolith/soldier_4_monolith': 'act\\act_face_mask_01',
              'soldier/soldier_4_skat': 'act\\act_face_mask_01', 'bandit/bandit_3': 'act\\act_face_mask_01'}
# The head under a respirator that has a hole for a mouth, and the same man with a whole face.
NO_MOUTH = {'act\\act_stalker_head_mask': 'f07'}
# Heads without a nape whose like is not among the faces: what stands for them under
# an open helmet, when no hood covers the place.
TWINS = {'act\\act_face_mask_01': 'bala', 'act\\act_face_08': 'bala', 'act\\act_head_mask': 'bala',
         'act\\act_stalker_head_mask': 'f07'}
# Outfits sewn to their mask or the bare neck in it: what the cut leaves of that is
# taken away: all that hangs from the head, or (False) only what lies on the face.
# Such an outfit without another helmet stays the original.
SEWN_MASKS = {'nebo/nebo_1': False, 'nebo/nebo1b_dy_mask': False, 'nebo/nebo_2': True, 'nebo/nebo_3': True, 'nebo/nebo_b': True,
              'renegade/renegade_1_2': False}
# Sealed suits have no hood of their own. Under a gas mask they get the hood of
# another outfit of the same faction.
FACTION_HOODS = {
    'bandit/bandit_seva1': 'bandit/bandit_2a',
    'dolg/dolg1a': 'dolg/dolg2a', 'dolg/dolg1d': 'dolg/dolg2a', 'dolg/dolg_1': 'dolg/dolg2a',
    'freedom/free_0': 'freedom/freedom_2',
    'isg/isg_scientific': 'isg/isg_merc',
    'merc/mercenary3': 'merc/merc_sun1', 'merc/mercenary4': 'merc/merc_sun1',
    'merc/merc_seva_skat_armour_1': 'merc/merc_sun1', 'merc/merc_seva_skat_armour_2': 'merc/merc_sun1',
    'monolith/monolith_1': 'monolith/monolith_2', 'monolith/monolith_nauchni3': 'monolith/monolith_2',
    'nebo/nebo_seva_2': 'nebo/nebo_1_proto', 'nebo/nebo_seva_3': 'nebo/nebo_1_proto',
    'neutral/neutral_nauchni2': 'neutral/neutral2a', 'neutral/neutral_nauchniy': 'neutral/neutral2a',
    'neutral/neutral_nauchni4': 'neutral/neutral2a',
    'renegade/renegade_3': 'renegade/renegade_1b_face_1',
    'ecologist/ecolog': 'ecologist/ecologist_proto', 'ecologist/ecolog_yellow': 'ecologist/ecologist_proto',
    'ecologist/ecolog_red': 'ecologist/ecologist_proto', 'ecologist/ecolog_white': 'ecologist/ecologist_proto',
    'ecologist/ecolog_military': 'ecologist/ecologist_proto', 'ecologist/ecolog_blue': 'ecologist/ecolog_guard',
}


def short(visual):
    """bandit/bandit_3 for actors\\stalker_bandit\\stalker_bandit_3"""
    return re.sub('stalker_', '', visual.replace('\\', '/').lower().split('actors/')[1])


TABLE = {name: (up / 1000, front / 1000, worn) for names, up, front, worn in ROWS for name in names.split()}
