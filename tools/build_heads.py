"""Build one model per outfit that carries every head the player can have.

The game script then shows one head and hides the rest by giving them an
invisible texture, so there is no separate model per outfit and head pair.

Usage: python3 build_heads.py --base EXTRACTED_GAMEDATA --out DIR VISUAL [VISUAL ...]
VISUAL is an outfit's actor_visual, for example actors\\stalker_neutral\\stalker_neutral_1
"""
import argparse
import copy
import math
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import splice_ogf as ogf  # noqa: E402
from helmet_clearance import clear_nape, fit_helmet, rest_straps  # noqa: E402
from helmet_cloth import fabric_part  # noqa: E402
from helmet_collar import line_inside  # noqa: E402
from helmet_face import BACK, NOSE, align_face  # noqa: E402
from helmet_filter import attach_gp5_filter, check_gp5_filter, split_ppm_filter  # noqa: E402
from helmet_hood import MASKS, _dome, _pieces, is_net, respirator  # noqa: E402
from helmet_hose import hose_variants, inlets, take_hoses  # noqa: E402
from helmet_mask import DONOR, TEXTURE as CLOTH, Tailor, alike  # noqa: E402
from helmet_mesh import corners, cut_by, points_of, ray, rim_edges, shift_part  # noqa: E402
from helmet_native import native_head  # noqa: E402
from helmet_neck import clean_helmet  # noqa: E402
from helmet_outfits import BALACLAVA, BARE, FACTION_HOODS, HEADS, LOOSE_HOODS, NO_MOUTH, OPEN_HEADS, PAINTED, \
    SEWN_MASKS, TABLE, TWINS, short  # noqa: E402
from helmet_shell import Collar, closed_front, contour, cowl, knit_neck, scientist_shell, settle_hood  # noqa: E402
from helmet_skull import Inside, Skull, move, outer_points  # noqa: E402
from helmet_straps import KINDS, harness, shapes  # noqa: E402
from helmet_suit import divide, head_points, set_texture, take  # noqa: E402
from helmet_textures import STANDS_FOR, write as write_textures  # noqa: E402

MO2 = os.path.expanduser('~/Library/Application Support/CrossOver/Bottles/STALKER/drive_c/Games/GAMMA')

# id: (face texture, model to take it from). The face part includes the neck.
FACES = {
    'f00': ('act_face_00', 'stalker_dolg/stalker_dolg_sunrise_sts_4'),
    'f01': ('act_face_01', 'stalker_merc/3_5'),
    'f03': ('act_face_03', 'stalker_ecologist/stalker_ecolog_stslc_3'),
    'f04': ('act_face_04', 'stalker_bandit/stalker_band_brokenexolight_2'),
    'f07': ('act_face_07', 'stalker_neutral/stalker_neutral_exolight_battle_helm_5'),
    'camo': ('act_face_camo', 'stalker_isg/stalker_isg_tactical_lc_1'),
    'dolg': ('act_face_dolg_01', 'stalker_soldier/1_4'),  # on the head of army2, see FITS
    'greh1': ('act_face_greh_01', 'stalker_greh/stalker_greh_dynamic_lc_2'),
    'greh6': ('act_face_greh_06', 'stalker_greh/stalker_greh_sunrise_new_3'),
    'greh8': ('act_face_greh_08', 'stalker_greh/stalker_greh_1b_face_08'),
    'hero': ('act_face_hero', 'stalker_renegade/stalker_dynamic_renegade_lc_4'),
    'isg': ('act_face_isg_01', 'stalker_merc/stalker_merc_ps5_alternate_5'),
    'max': ('act_face_max', 'stalker_renegade/stalker_renegade_sun_head_3'),
    'mono2': ('act_face_mono_02', 'stalker_monolith/2_ballon'),
    'mono3': ('act_face_mono_03', 'stalker_monolith/2_ballon_1'),
    'paint': ('act_face_painted_01', 'stalker_neutral/2_face_ballon_1'),
    'rngd1': ('act_face_rngd_01', 'stalker_renegade/stalker_renegade_veteran_2'),
    'rngd2': ('act_face_rngd_02', 'stalker_merc/stalker_merc_nbc_suit_7'),
    'army2': ('act_face_soldier_02', 'stalker_soldier/1_4'),
    'army3': ('act_face_soldier_03', 'stalker_soldier/4_13'),
    'army4': ('act_face_soldier_04', 'stalker_soldier/stalker_soldier1g_ppm'),
}
# The model with this face has no back of the head. Its texture is laid out like that
# of another soldier, who has a whole one.
FITS = {'act_face_dolg_01': 'act_face_soldier_02'}
# The usual face of a faction's men, as in trio_head.script, by folder of the outfit.
FACTION_FACES = {'neutral': 'f07', 'oa_ee': 'f07', 'bandit': 'paint', 'nebo': 'f01', 'dolg': 'dolg', 'freedom': 'camo',
                 'merc': 'isg', 'ecologist': 'f03', 'ucheniy': 'f03', 'soldier': 'army3', 'monolith': 'mono2',
                 'renegade': 'rngd1', 'greh': 'greh1', 'isg': 'isg'}
# id: (model that wears the helmet, helmet item sections that look like it)
HELMETS = {
    'sphere': ('stalker_soldier/stalker_soldier_4', ('helm_battle', 'helm_spartan')),
    'sphere08': ('stalker_soldier/3_2', ('helm_tactic', 'helm_metro')),
    'steel': ('stalker_nebo/stalker_nebo2a', ('helm_hardhat', 'helm_hardhat_snag')),
    'pbf': ('stalker_neutral/stalker_neutral_2', ('helm_respirator', 'helm_respirator_old')),
    'gp5': ('stalker_neutral/stalker_neutral2c_gp5', ('helm_respirator_gp5',)),
    'ppm88': ('stalker_neutral/stalker_neutral2c_ppm', ('helm_ppm88',)),
    'm40': ('stalker_monolith/stalker_monolith_2_helm_m40', ('helm_m40',)),
    'm50': ('stalker_freedom/stalker_freedom1a_with_m50', ('helm_m50',)),
    'ssp99': ('stalker_ecologist/stalker_ecolog', ('helm_protective',)),
    'gp10': ('stalker_neutral/stalker_neutral_dynamic_lc_battle_helm_gp10', ('helm_ranger',)),
    'exo': ('stalker_freedom/stalker_freedom_1_tactic_exo_mask', ('helm_exo',)),
    'ach7': ('stalker_freedom/stalker_freedom_berill_ach7', ('helm_ach7', 'helm_ach7ex')),
    'resp': ('stalker_monolith/2_respirator', ('helm_resp',)),
    'bala': ('stalker_dolg/stalker_dolg_veteran_gp21_custom', ('helm_rp_bala',)),
    'clothmask': (DONOR, ('helm_cloth_mask',)),
    'bandana': ('stalker_monolith/2_respirator', ('helm_bandana',)),
}


# New donors have an explicit material allowlist. In particular, a gas mask must
# not bring its donor's hood, helmet or shoulder material onto every outfit.
HELMET_PARTS = {
    'gp5': ('act\\variation mod\\act_neutral\\gas_mask_glass', 'act\\variation mod\\act_neutral\\gp5a'),
    'ppm88': ('act\\mask_briz\\mask_briz', 'act\\mask_briz\\mask_briz_glass'),
    'm40': ('act\\act_stalker_merc_2', 'act\\act_stalker_head_glass'),
    'm50': ('act\\act_stalker_freedom_lc_2',),
    'ach7': ('act\\helmet_ach\\helmet_ach_freedom', 'act\\helmet_ach\\helmet_ach',
             'act\\dev4\\t_military_gasmask2_color_skin1', 'act\\act_stalker_head_glass_02_alt'),
    'gp10': ('act\\duty\\duty_glass', 'act\\duty\\duty_gasmask_2'),
    'resp': ('act\\act_stalker_monolith_2',),
    'bala': ('act\\act_face_08',),
}
# These materials contain a complete, already masked head, not replaceable skin.
MASKED_HEADS = {'bala'}
# Masks that leave some of the face in sight, so a face is shown behind them.
OPEN_MASKS = {'m40', 'm50', 'ppm88', 'gp10', 'resp', 'pbf'}
# Masks that must never let the face behind them through.
OPAQUE = {'m40', 'm50', 'pbf', 'gp10'}
# Faces with a cloth cap that is much wider than a head: these masks press it
# down instead of standing off everybody else's forehead.
CAPS = {'dolg', 'army2', 'army3', 'army4'}
OWN_CAP = 'act\\act_face_soldier_15'  # an outfit's own head like these
# Straps to put around the head for masks whose own ones are missing or loose.
STRAPS = {'bandana': 'half', 'm40': 'full', 'm50': 'full', 'ppm88': 'full', 'gp10': 'full', 'pbf': 'full', 'resp': 'half'}
# Tip of the hidden nose in helmets modelled for a head at another place. All
# others were made for, or are fitted to, helmet_face.NOSE.
NATIVE_NOSE = {'sphere': (.063, .148), 'sphere08': (.066, .152), 'pbf': (.040, .131)}
# A neck of knitted cloth for heads that end at the jaw.
BALACLAVA_NECK = ('act\\act_face_08', 'stalker_dolg/stalker_dolg_veteran_gp21_custom')
# Below this line, height at two depths, a face is neck.
JAW = (-.090, .030), (.075, -.042)
# Item visuals reuse meshes across these variants; the actor donor is an analogue
# rather than a claim of an exact standalone item-to-NPC mesh correspondence.
HELMET_ANALOGUES = {
    'helm_cloth_mask': 'The mask painted on the face of the novice, cut out of every face by its outline',
    'helm_bandana': 'Separate triangular fabric bandana shaped from actor face; visual analogue of shared cloth_mask item',
    'helm_spartan': 'sphere-family actor; item shares helm_battle visual',
    'helm_metro': 'tactical actor; item shares helm_tactic visual',
    'helm_ach7ex': 'ACH-7 actor set, no separately verified ACH-7EX actor mesh',
    'helm_respirator_old': 'PBF actor mask; worn Monolith item variant',
    'helm_rp_bala': 'cloth-covered actor head; generic balaclava analogue',
    'helm_exo': 'actor tactical exoskeleton mask and helmet assembly',
}
UNAVAILABLE_HELMETS = {}


class Source:
    """Finds a model the way the game would: the highest priority mod wins."""

    def __init__(self, base, profile, mo2):
        with open(os.path.join(mo2, 'profiles', profile, 'modlist.txt'), encoding='utf-8-sig') as handle:
            enabled = [line.rstrip('\r\n')[1:] for line in handle if line.startswith('+')]
        self.roots = [os.path.join(mo2, 'mods', name, 'gamedata', 'meshes') for name in enabled]
        self.roots.append(os.path.join(base, 'meshes'))

    def find(self, visual):
        relative = visual.replace('\\', '/') + '.ogf'
        for root in self.roots:
            path = os.path.join(root, relative)
            if os.path.isfile(path):
                return path
        raise FileNotFoundError(relative)

    def texture(self, name):
        relative = name.replace('\\', '/') + '.dds'
        for root in self.roots:
            path = os.path.join(os.path.dirname(root), 'textures', relative)
            if os.path.isfile(path):
                return path
        raise FileNotFoundError(relative)


def is_face(part):
    return part.texture.lower().replace('/', '\\').startswith('act\\act_face')


def neck_line(points):
    """Below 0 for the neck of a face whose nose is at NOSE."""
    result = []
    for x, _, z in points:
        share = min(1, max(0, (z - JAW[0][0]) / (JAW[1][0] - JAW[0][0])))
        result.append(max(x - JAW[0][1] - (JAW[1][1] - JAW[0][1]) * share, z - .080))
    return result


class Head:
    """A face, mask or helmet: front parts, then those a raised hood covers."""

    def __init__(self, ident, model, front, back=(), open_face=False, filter_at=-1):
        self.ident, self.model, self.front, self.back = ident, model, list(front), list(back)
        self.open, self.filter = open_face, filter_at
        self.shape = -1
        self.pattern, self.cloth = None, -1  # of the cloth mask, and which outfit parts show it

    @property
    def parts(self):
        return self.front + self.back


def halves(model, parts, offset=(0., 0., 0.)):
    """(front parts, back parts) split where a hood starts to cover the head."""
    front, back = [], []
    for part in parts:
        a, b = cut_by(part, points_of(model, part)[:, 2] - offset[2] - BACK)
        front += [a] if a else []
        back += [b] if b else []
    return front, back


def head_parts(source):
    """All faces, masks and helmets, with the nose at NOSE.

    Returns (heads, {mask: hose inlets}, balaclava neck, triangles of each shape of head).
    """
    result, targets, faces = [], {}, []
    for ident, (texture, visual) in FACES.items():
        model = ogf.Model(source.find('actors/' + visual))
        shown = 'act\\' + FITS.get(texture, texture)
        parts = [p for p in model.parts if p.texture.lower() == shown]
        assert parts, 'no %s in %s' % (shown, visual)
        for part in parts:
            align_face(model, part)
            dress(part, 'act\\' + texture)
        faces.append((ident, parts, model))
    every = Skull([(model, parts[0]) for _, parts, model in faces], 1.)
    bare = Skull([(model, parts[0]) for ident, parts, model in faces if ident not in CAPS], 1.)
    middle = Skull([(model, parts[0]) for _, parts, model in faces], .5)
    member, skulls = shapes([corners(model, parts) for _, parts, model in faces])
    novice = ogf.Model(source.find('actors/' + DONOR))
    painted = next(p for p in novice.parts if p.texture.lower() == CLOTH)
    align_face(novice, painted)
    tailor, places = Tailor(novice, painted), []
    for (ident, parts, model), shape in zip(faces, member):
        head = Head(ident, model, *halves(model, parts))
        head.shape = shape
        # Faces on one mesh share the cloth mask that is cut from it.
        head.pattern = tailor.pattern(model, head.parts)
        place = np.concatenate([points_of(model, p) for p in parts])
        place = place[(place[:, 0] > -.050) & (place[:, 2] > -.080)]  # the neck is not under it
        head.cloth = next((i for i, q in enumerate(places) if alike(q, place)), len(places))
        if head.cloth == len(places):
            places.append(place)
        result.append(head)
    sections = [s for _, values in HELMETS.values() for s in values]
    assert len(sections) == len(set(sections)), 'duplicate helmet section'
    for ident, (visual, _) in HELMETS.items():
        assert ident.isascii() and ident.isalnum(), 'head id must match runtime protocol'
        model = ogf.Model(source.find('actors/' + visual))
        if ident == 'clothmask':  # sewn on every face apart, see fitted_heads
            result.append(Head(ident, model, [], open_face=True))
            continue
        if ident == 'bandana':
            align_face(model, next(p for p in model.parts if is_face(p)))
            result.append(Head(ident, model, *halves(model, [fabric_part(model, ident, every, middle)]), open_face=True))
            continue
        parts = []
        allowed = HELMET_PARTS.get(ident)
        face_present = any(is_face(p) for p in model.parts)
        for part in model.parts:
            material = part.texture.lower().replace('/', '\\')
            if allowed is not None and material not in allowed:
                continue
            # The scientists' hood is cut from the suit by helmet_shell.
            if not (ident == 'ssp99' and material == 'act\\act_scientist_suit_red'):
                part.keep(lambda t: model.head_share(part, t) > 0.5)
            if part.triangles and (ident in MASKED_HEADS or not is_face(part)):
                parts.append(part)
        assert parts and all(p.vertices and p.triangles for p in parts), 'empty helmet donor: ' + ident
        if allowed is not None:
            assert set(allowed) == {p.texture.lower().replace('/', '\\') for p in parts}, 'missing donor material: ' + ident
        if ident == 'resp':
            assert len(parts) == 1
            parts = [respirator(model, parts[0])]
        if ident == 'pbf':  # the hood of its wearer stays behind
            parts = [_pieces(model, p, lambda low, high: low[2] > .005) for p in parts]
            parts = [p for p in parts if p.triangles]
        if ident == 'bala':
            align_face(model, parts[0])
            # Its neck is the knitted neck that every outfit gets.
            parts = [cut_by(parts[0], neck_line(points_of(model, parts[0])))[0]]
        if ident == 'ppm88':  # its straps were made for one head only
            parts = [p if 'glass' in p.texture.lower() else _pieces(model, p, lambda low, high: low[2] > -.05) for p in parts]
        if ident in NATIVE_NOSE:
            up, front = NATIVE_NOSE[ident]
            parts = [shift_part(model, p, (NOSE[0] - up, 0., NOSE[2] - front)) for p in parts]
        if ident == 'gp5':
            attach_gp5_filter(source, model, parts)
        clean_helmet(ident, model, parts)
        if ident == 'ssp99':
            parts, outline = scientist_shell(model, parts)
            head = Head(ident, model, parts)
            head.outline = outline
            result.append(head)
            targets[ident] = inlets(ident, model, parts)
            continue
        fit_helmet(ident, model, parts)
        if ident == 'gp10':  # the stiff ends of its straps stood off the head, ours go on from here
            def stub(q):  # the two on the forehead are shorter
                return q[:, 2] - .025 - .037 * np.clip((q[:, 0] - .145) / .020, 0, 1)
            parts = [p for p in (cut_by(p, stub(points_of(model, p)))[0] for p in parts) if p]
        rest_straps(ident, model, parts, middle)
        if ident in OPAQUE:
            for _ in range(2):  # large triangles follow their corners only in part
                room = bare.widen([q for p in parts for q in outer_points(model, p)], .005, lambda q: 1., .030)
                for part in parts:
                    move(model, part, room)
        clear_nape(ident, model, parts, every)
        if ident == 'gp5':
            check_gp5_filter(model, parts)
        if ident == 'ppm88':
            split_ppm_filter(model, parts)
        targets[ident] = inlets(ident, model, parts[:-1] if ident in ('gp5', 'ppm88') else parts)
        if ident == 'bala':  # some outfits' own man wears it under a mask
            shape = len(skulls)
            skulls.append(corners(model, parts))
        if ident in MASKS:
            for part in parts:
                outer = len(part.vertices)
                line_inside(model, part, lambda points: True)
                if ident == 'bala':  # plain wool inside, without the lips
                    at = len(part.vertices[0]) - (3 if part.links == 1 else 2)
                    for vertex in part.vertices[outer:]:
                        vertex[at:at + 2] = .35, .80
            last = parts[-1]
            front, back = halves(model, parts)
            head = Head(ident, model, front, back)
            if ident == 'bala':
                head.shape = shape
            if ident in ('gp5', 'ppm88'):
                head.filter = front.index(last)
        else:
            head = Head(ident, model, parts)
        head.open = ident in OPEN_MASKS or face_present and ident not in MASKED_HEADS and ident != 'gp5'
        result.append(head)
    texture, visual = BALACLAVA_NECK
    model = ogf.Model(source.find('actors/' + visual))
    part = next(p for p in model.parts if p.texture.lower() == texture)
    align_face(model, part)
    _, neck = cut_by(part, neck_line(points_of(model, part)))
    # Its upper end goes well inside of whatever sits above it.
    def slim(q):
        share = min(1., max(0., (q[0] + .080) / .035)) * min(1., max(0., (.02 - q[2]) / .03))
        return [q[0], q[1] * (1 - .34 * share), (q[2] + .012) * (1 - .34 * share) - .012]
    move(model, neck, slim)
    own = points_of(model, neck)
    line = {tuple(p): v for p, v in zip(own.round(4).tolist(), neck_line(own))}
    edges = [e for e in rim_edges(own, neck.triangles) if max(line[e[0]], line[e[1]]) < -.012]
    knitted = Head('neck', model, [neck])
    knitted.outline = contour(edges)
    return result, {k: v for k, v in targets.items() if v}, knitted, skulls, tailor


def dress(part, texture=None):
    """Give a head the texture, or ours in its place."""
    texture = texture or part.texture.lower()
    set_texture(part, STANDS_FOR.get(texture, texture))


def own_head(model, name):
    """Take the outfit's own head out of its parts. Returns (parts, whether it is a bare face)."""
    found, bare = [], True
    sizes = PAINTED.get(name)
    for part in list(model.parts):
        texture = part.texture.lower()
        if sizes:
            piece = take(model, part, lambda size, points: size in sizes)
            bare = False
        elif is_face(part) or texture in HEADS:
            points = points_of(model, part)
            tip = points[(abs(points[:, 1]) < .02) & (points[:, 0] > .01) & (points[:, 0] < .11)]
            if texture not in HEADS and not (len(tip) and tip[:, 2].max() > .10):
                continue  # only the neck was left under a mask
            piece = part_copy(part)
            part.triangles = []
        else:
            continue
        if piece:
            dress(piece, BARE.get(texture))
            bare = bare and not any(word in texture for word in BALACLAVA)
            found.append(piece)
    model.parts = [p for p in model.parts if p.triangles]
    return found, bare


def part_copy(part):
    result = copy.copy(part)
    result.chunks, result.vertices, result.triangles = list(part.chunks), [list(v) for v in part.vertices], list(part.triangles)
    return result


def adopt(body, donor, parts):
    """Parts of a donor on the skeleton of the body, in its rest pose."""
    table, pose, result = [body.bones.index(name) for name in donor.bones], ogf.moves(donor, body), []
    for part in parts:
        part = part_copy(part)
        if pose:
            part.transfer(pose)
        part.remap(table)
        result.append(part)
    return result


def outfit_parts(source, visual):
    """(body, core, up, down, hooded, own head, whether that is bare, hoses, name)."""
    name = short(visual)
    body = ogf.Model(source.find(visual))
    sealed = any(_dome(body, part) for part in body.parts)
    hoses = []
    for part in body.parts:
        hoses += take_hoses(body, part)
    own, bare = own_head(body, name)
    core, up, down, hooded = [], [], [], False
    for part in body.parts:
        if not part.triangles:
            continue
        keep = 'act_cap' in part.texture.lower()  # a cap under a hood is clothing
        a, b, c, hood = divide(body, part, sealed, keep, name in LOOSE_HOODS)
        if a and name in SEWN_MASKS:
            place = head_points(body, a)
            a.keep(lambda t: body.head_share(a, t) < .3 or not SEWN_MASKS[name] and
                   any(abs(place[i][1]) > .076 or place[i][2] < .005 for i in t))
        if c and name in SEWN_MASKS:  # a rag of that mask in front of the throat is no collar
            place = head_points(body, c)
            c.keep(lambda t: body.head_share(c, t) < .9 or any(place[i][2] < .005 for i in t))
        core += [a] if a else []
        up += [b] if b else []
        down += [c] if c else []
        hooded = hooded or hood
    if name in FACTION_HOODS:
        donor = ogf.Model(source.find(FAMILY[FACTION_HOODS[name]]))
        own_head(donor, FACTION_HOODS[name])
        for part in donor.parts:
            _, hood, _, found = divide(donor, part)
            if found:
                up += adopt(body, donor, [hood])
                hooded = True
        assert hooded, 'no hood for ' + name
    return body, core, up, down, hooded, own, bare, hoses, name


FAMILY = {}  # short name: visual, filled in main


def fitted_heads(body, up, hooded, offset, heads, own, cache, tailor=None):
    """The parts of all heads at this outfit's place for a head, tucked under its hood.

    The second result is its own head, with a forehead that fits into every mask. The
    third are the cloth masks, (front, back) of each: one per mesh of the faces and,
    if there is a tailor, one for the own head.
    own: parts of the outfit's own head, or None when that is made from face f07.
    """
    chunks = dict(body.chunks)
    skeleton = chunks[ogf.BONES], chunks[ogf.IKDATA]  # names, order and rest pose
    if skeleton not in cache:
        cache[skeleton] = [adopt(body, h.model, h.parts) for h in heads]
    known = own is None  # the masks were already fitted to every face
    if known:
        own = [shift_part(body, p, offset) for h, parts in zip(heads, cache[skeleton]) if h.ident == 'f07' for p in parts]
    key = skeleton, offset, (bool(tailor), *(p.build() for p in (up if hooded else []) + own))
    if key not in cache:
        own = [part_copy(p) for p in own]
        pattern = tailor.pattern(body, [shift_part(body, p, [-x for x in offset]) for p in own]) if tailor else None
        for old in [k for k in cache if len(k) == 3][:-1]:
            del cache[old]  # outfits of one shape follow each other
        soft = hooded and not any(is_net(p) for p in up)
        inside, result = Inside(body, up) if soft else None, []
        placed = [shift_part(body, p, [-x for x in offset]) for p in own]
        capped = any(p.texture.lower() == OWN_CAP for p in own)
        skull = Skull([(body, p) for p in placed], 1.) if own and not known and not capped else None
        necks = [q for q in (cut_by(p, neck_line(points_of(body, p)))[1] for p in placed) if q]
        under = Skull([(body, p) for p in necks], 1.) if necks else None
        floor = Skull([(body, p) for p in own], 1.) if soft and own and not known else None
        for head, parts in zip(heads, cache[skeleton]):
            around = skull if head.ident in OPAQUE else under if head.ident == 'gp5' else None
            if around:  # its own head may be larger than any other
                parts = [part_copy(p) for p in parts]
                room = around.widen([q for p in parts for q in (points_of(body, p).tolist() if around is under
                                                                    else outer_points(body, p))],
                                    .005, lambda q: 1., .030)
                for part in parts:
                    move(body, part, room)
            parts = [shift_part(body, p, offset) for p in parts]
            if soft and (head.ident in FACES or head.ident in MASKS):
                inside.tuck(body, parts[:len(head.front)], parts, .008 if head.ident in FACES else .002,
                            .045, floor if head.open and head.ident in MASKS else None,
                            .05 if head.ident == 'pbf' else .11)
            result.append(parts)
        for mask, plates in zip(heads, result):
            if mask.ident in OPAQUE:  # it covers every forehead, also one that went in under the hood
                cover = Inside(body, plates)
                for head, parts in zip(heads, result):
                    if head.ident in (FACES if soft else CAPS):
                        cover.tuck(body, parts[:len(head.front)], parts, .005 if head.ident in CAPS else .003, .030, low=.10)
                if own and not known:
                    cover.tuck(body, own, own, .005 if capped else .003, .030, low=.10)
        cloth = []
        for head, parts in zip(heads, result):
            if head.cloth == len(cloth):
                cloth.append(head.pattern.sew(body, parts))
        if pattern:
            cloth.append(pattern.sew(body, own))
        cloth = [halves(body, [mask], offset) for mask in cloth]
        if hooded:  # the hood stays up over a cloth mask, so its straps behind are never seen
            cloth = [(front, []) for front, _ in cloth]
        cache[key] = result, own, cloth
    return cache[key]


def build(source, visual, heads, targets, knitted, skulls, tailor, cache):
    """Return (file contents, the catalog's entry of this outfit)."""
    body, core, up, down, hooded, own, bare, hoses, name = outfit_parts(source, visual)
    height, front, worn = TABLE[name]
    offset = height - NOSE[0], 0., front - NOSE[2]
    if name in FACTION_HOODS:  # what is left of a helmet's shell is a collar now and must not turn with the head
        head, neck = {i for i, n in enumerate(body.bones) if n in ogf.HEAD_BONES}, body.bones.index('bip01_neck')
        for part in core:
            part.remap([neck if i in head else i for i in range(len(body.bones))])
    collar = Collar(body, core + down)
    if name in FACTION_HOODS:
        for part in up:
            settle_hood(collar, part)
        front = closed_front(collar)
    # No cloth mask goes over a balaclava, nor on a head without a mouth: a bare face
    # takes its place.
    looks = OPEN_HEADS.get(name) or (own[0].texture.lower() if own else '')
    plain = NO_MOUTH.get(looks, '')
    if not bare or any(word in looks for word in BALACLAVA):
        plain = FACTION_FACES[name.split('/')[0]]
    fitted, fits, cloth = fitted_heads(body, up, hooded, offset, heads, None if name in OPEN_HEADS else own, cache,
                                       tailor if own and not plain and name not in OPEN_HEADS else None)
    own = fits if own else own
    head_of = {h.ident: (h, parts) for h, parts in zip(heads, fitted)}
    if name in OPEN_HEADS:
        own = [part_copy(p) for p in head_of['f07'][1]]
        for part in own:
            dress(part, OPEN_HEADS[name])
    # Knitted cloth between a head and the collar: under a bare face, and as a
    # whole neck under a helmet that hides the face.
    neck = [shift_part(body, p, offset) for p in adopt(body, knitted.model, knitted.front)]
    line, sealed = knitted.outline + offset, name in FACTION_HOODS
    under = halves(body, [knit_neck(collar, body, neck[0], line, sealed, .010, .012)], offset)
    nape = halves(body, neck + [knit_neck(collar, body, neck[0], line, sealed)], offset)
    segments = [[], [], [], []]  # face, neck; behind the hood's edge: head, neck
    for part in own:
        points = points_of(body, part) - offset
        for i, half in enumerate(cut_by(part, points[:, 2] - BACK)):
            if half:
                for j, piece in enumerate(cut_by(half, neck_line(points_of(body, half) - offset))):
                    if piece:
                        segments[2 * i + j].append(piece)
    straps, scalp = [], corners(body, own)
    # Is there a neck behind, too, or was a hood to cover its place?
    full = bool(own) and not np.isnan(ray(scalp - offset, [np.array([h, 0., -.012]) for h in (-.03, -.06 if hooded else -.045) for _ in range(9)],
                                          [np.array([0., math.sin(a), math.cos(a)]) for _ in range(2)
                                           for a in np.linspace(2., 4.28, 9)])).any()
    if own:  # the ends of a knotted scarf hang over the straps
        points = scalp - offset
        scalp = scalp[~((points[:, :, 0] < 0.) & (points[:, :, 2] < -.095)).any(1)]
    if own and scalp[:, :, 2].min() - offset[2] > -.06:  # a head that was modelled for a hood has no back
        scalp = np.concatenate([scalp, skulls[0] + offset])
    around = [t + offset for t in skulls]
    for ident in sorted(CAPS):  # those on one mesh differ a little, the last one counts
        around[head_of[ident][0].shape] = corners(body, head_of[ident][1])
    around[head_of['bala'][0].shape] = np.concatenate(
        [around[head_of['bala'][0].shape], corners(body, neck)])
    for kind in KINDS:
        for triangles in around + ([scalp] if own else []):
            a, b = halves(body, [harness(body, None, kind, triangles)], offset)
            assert len(a) == len(b) == 1
            straps += a + b
    if hooded and not any(is_net(p) for p in up):
        for cover in [up] + [parts for head, parts in head_of.values() if head.ident in OPAQUE]:
            Inside(body, cover).tuck(body, straps, straps, .001, .045 if cover is up else .030, low=-1. if cover is up else .10)
    shell = head_of['ssp99'][0]
    # The dome is not a part of the face: it stays near its place on the shoulders.
    rise = offset[0] * .35, 0., 0.
    moved = [shift_part(body, p, (rise[0] - offset[0], 0., -offset[2])) for p in head_of['ssp99'][1]]
    orange = cowl(collar, shell.outline + rise, moved, sealed)
    placed = {k: {n: ([a + b for a, b in zip(p, rise if k == 'ssp99' else offset)], w) for n, (p, w) in v.items()}
              for k, v in targets.items()}
    variants = hose_variants(body, hoses, placed.values(), collar.rim(0.), collar.triangles.tolist(),
                             corners(body, up).tolist() if hooded else ())
    if name in FACTION_HOODS and front:
        core.append(front)
    for part in core + down:
        line_inside(body, part)
    groups = [core, up, down, *under, *nape] + segments
    groups += [moved if h.ident == 'ssp99' else p for h, p in zip(heads, fitted)]
    groups += [straps] + [part for mask in cloth for part in mask] + [[orange]] + variants
    parts = [p for group in groups for p in group]
    low = [min(c) for c in zip(*(p.bounds()[0] for p in parts))]
    high = [max(c) for c in zip(*(p.bounds()[1] for p in parts))]
    out = []
    for ident, data in body.chunks:
        if ident == ogf.LODS:
            continue
        if ident == ogf.HEADER:
            version, kind, shader = struct.unpack_from('<BBH', data)
            data = ogf.header(version, kind, shader, low, high)
        elif ident == ogf.CHILDREN:
            data = ogf.pack(enumerate(p.build() for p in parts))
        out.append((ident, data))
    # A head made for a hood or a helmet has no nape. Without them another takes its
    # place: the same man among the faces, or the whole balaclava.
    faces = max(h.cloth for h in heads) + 1
    shown = own[0].texture.lower() if own and not full else None
    twin = TWINS.get(shown) or next((i for i, (t, _) in FACES.items() if shown == STANDS_FOR.get('act\\' + t, 'act\\' + t)), '')
    entry = {'model': 'trio_head\\' + model_name(visual), 'core': len(core), 'up': len(up), 'down': len(down),
             'hood': hooded, 'neck': [len(s) for s in (*under, *nape)], 'own': [len(s) for s in segments],
             'bare': bool(own) and bare, 'full': full, 'twin': twin, 'worn': worn,
             'cloth': (heads[[h.ident for h in heads].index('f07')].cloth + 1 if name in OPEN_HEADS else faces + 1) if own and not plain else 0,
             'sewn': [len(half) for half in cloth[-1]] if len(cloth) > faces else [0, 0],
             'plain': plain if own else '',
             'native': native_head(ogf.Model(source.find(visual))), 'hoses': len(hoses), 'parts': len(parts)}
    return ogf.pack(out), entry


def model_name(visual):
    return visual.replace('\\', '/').lower().replace('actors/', '').replace('/', '__')


def family_visual(name):
    folder, model = name.split('/')
    return 'actors\\stalker_%s\\stalker_%s' % (folder, model)


def lua(value):
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, str):
        return '"%s"' % value.replace('\\', '\\\\')
    if isinstance(value, (list, tuple)):
        return '{%s}' % ','.join(lua(v) for v in value)
    if isinstance(value, dict):
        return '{%s}' % ','.join('[%s]=%s' % (lua(k), lua(v)) for k, v in value.items())
    return str(value)


def invisible_texture():
    """A 4x4 fully transparent 32-bit DDS."""
    pixel_format = struct.pack('<8I', 32, 0x41, 0, 32, 0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    head = struct.pack('<7I44x', 124, 0x100F, 4, 4, 16, 0, 0) + pixel_format + struct.pack('<5I', 0x1000, 0, 0, 0, 0)
    return b'DDS ' + head + bytes(4 * 4 * 4)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--base', required=True, help='unpacked game gamedata folder')
    parser.add_argument('--out', required=True, help='gamedata folder to write into')
    parser.add_argument('--mo2', default=MO2, help='MO2 directory containing profiles and mods')
    parser.add_argument('--profile', default='G.A.M.M.A S1632')
    parser.add_argument('--list', help='text file with one visual per line')
    parser.add_argument('visuals', nargs='*')
    args = parser.parse_args()
    if args.list:
        with open(args.list) as handle:
            args.visuals += handle.read().split()
    source = Source(args.base, args.profile, args.mo2)
    heads, targets, knitted, skulls, tailor = head_parts(source)
    meshes = os.path.join(args.out, 'meshes', 'trio_head')
    os.makedirs(meshes, exist_ok=True)
    suits, total, cache = {}, 0, {}
    wanted = {v.replace('/', '\\').lower() for v in args.visuals}
    wanted = {v[:-4] if v.endswith('.ogf') else v for v in wanted}  # configs spell it both ways
    order = {name: i for i, name in enumerate(TABLE)}
    FAMILY.update({name: family_visual(name) for name in FACTION_HOODS.values()})
    print(len(wanted), 'outfit models requested')
    for visual in sorted(wanted, key=lambda v: order.get(short(v), -1)):
        try:
            data, entry = build(source, visual, heads, targets, knitted, skulls, tailor, cache)
        except (FileNotFoundError, ValueError, AssertionError, KeyError) as error:
            print('skipped', visual, type(error).__name__, error)
            continue
        with open(os.path.join(meshes, model_name(visual) + '.ogf'), 'wb') as handle:
            handle.write(data)
        total += len(data)
        suits[visual] = entry
    table = [{'id': h.ident, 'front': len(h.front), 'back': len(h.back), 'open': h.open, 'filter': h.filter,
              'shape': h.shape + 1, 'strap': STRAPS.get(h.ident, ''), 'cloth': h.cloth + 1} for h in heads]
    helmets = {section: ident for ident, (_, sections) in HELMETS.items() for section in sections}
    scripts = os.path.join(args.out, 'scripts')
    os.makedirs(scripts, exist_ok=True)
    with open(os.path.join(scripts, 'trio_head_data.script'), 'w') as handle:
        handle.write('-- Generated by tools/build_heads.py; do not edit.\n')
        handle.write('-- The order of the parts in a model is told in trio_head.script.\n')
        inlet = {ident: i + 1 for i, ident in enumerate(targets)}
        handle.write('heads = %s\nhelmets = %s\nmasks = %s\ninlets = %s\nshapes = %d\ncloths = %d\nstraps = %s\nsuits = {\n%s\n}\n' % (
            lua(table), lua(helmets), lua({ident: True for ident in MASKS}), lua(inlet), len(skulls), max(h.cloth for h in heads) + 1,
            lua(list(KINDS)),
            ',\n'.join('[%s]=%s' % (lua(k), lua(v)) for k, v in sorted(suits.items()))))
    textures = os.path.join(args.out, 'textures', 'trio')
    os.makedirs(textures, exist_ok=True)
    with open(os.path.join(textures, 'invisible.dds'), 'wb') as handle:
        handle.write(invisible_texture())
    write_textures(source.texture, textures)
    print(len(suits), 'models,', len(heads), 'heads,', total // 1024, 'KB')


if __name__ == '__main__':
    main()
