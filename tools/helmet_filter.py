"""Native GP5 front canister from the compatible GP5 actor variant."""
import copy
import splice_ogf as ogf

FILTER_DONOR = 'actors/stalker_neutral/stalker_neutral2c_gp5_w_filter'
GP5_FILTER = r'act\hakimmodels\neutrals\neutral05\gasmask01'

def attach_gp5_filter(source, model, parts):
    """Copy the complete native canister, align GP5 frames and bind it to head."""
    donor = ogf.Model(source.find(FILTER_DONOR))
    part = copy.deepcopy(next(p for p in donor.parts if p.texture.lower() == GP5_FILTER))
    assert (len(part.vertices),len(part.triangles)) == (175,228), 'GP5 canister donor changed'
    moves=ogf.moves(donor,model)
    if moves:part.transfer(moves)
    part.remap([model.bones.index(n) for n in donor.bones])
    pose=model.pose['bip01_head']; inv=ogf.inverse(pose); bone=model.bones.index('bip01_head')
    off=0 if part.links==1 else part.links
    for vertex in part.vertices:
        x,y,z=ogf.apply(inv,part.position(vertex))
        vertex[off:off+3]=ogf.apply(pose,(x+.013,y,z+.0045))
        if part.links==1:vertex[-1]=bone
        else:
            vertex[:part.links]=[bone]*part.links
            vertex[off+12:off+12+part.links-1]=[0.]*(part.links-1)
    # The original donor's material is a hose to a shoulder bottle, not a canister.
    parts[:]=[p for p in parts if p.texture.lower()!=r'act\act_stalker_neutral_2']
    parts.append(part)
    check_gp5_filter(model,parts)
    return parts

def check_gp5_filter(model, parts):
    selected=[p for p in parts if p.texture.lower()==GP5_FILTER]
    assert len(selected)==1, 'GP5 native canister missing or duplicated'
    part=selected[0]
    assert (len(part.vertices),len(part.triangles))==(175,228), 'GP5 canister shape changed'
    inv=ogf.inverse(model.pose['bip01_head'])
    points=[ogf.apply(inv,part.position(v)) for v in part.vertices]
    low,high=([f(c) for c in zip(*points)] for f in (min,max))
    expected=((- .0954,-.0657,.1189),(.012,.0598,.2456))
    assert all(abs(a-b)<.0002 for actual,wanted in zip((low,high),expected) for a,b in zip(actual,wanted)), 'GP5 canister bounds changed'
    assert all(all(model.bones[b]=='bip01_head' for b,w in part.weights(v) if w>0) and abs(sum(w for _,w in part.weights(v))-1)<1e-6 for v in part.vertices), 'GP5 canister must follow head'
    return part


def split_ppm_filter(model, parts):
    """Make the PPM-88 canister a part of its own, last in the list."""
    index = next(i for i, p in enumerate(parts) if 'glass' not in p.texture.lower())
    mask = parts[index]
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, mask.position(v)) for v in mask.vertices]
    # The canister is everything in front of its thread, along the inlet.
    canister = {tuple(t) for t in mask.triangles
                if all(points[i][2] - .75 * points[i][0] > .183 and abs(points[i][1]) < .045 and points[i][0] < -.01 for i in t)}
    part = copy.deepcopy(mask)
    part.keep(lambda t: tuple(t) in canister)
    mask.keep(lambda t: tuple(t) not in canister)
    assert len(part.triangles) > 500, 'PPM-88 canister donor changed'
    parts.append(part)
