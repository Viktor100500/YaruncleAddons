"""Bring every bare face to one place on the skull so that masks fit all of them.

The donor faces come from characters whose heads sit up to 45 mm apart on the
same skeleton. A mask fitted to one of them left another one's nose outside.
Head bone's frame: x up, y sideways, z forward, metres.
"""
import splice_ogf as ogf

NOSE = (.034, 0., .135)
# Behind this plane a raised hood covers the head completely.
BACK = -.005


def nose_tip(model, part):
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    return max((p for p in points if abs(p[1]) < .012 and .01 < p[0] < .08), key=lambda p: p[2])


def align_face(model, part):
    """Move the whole face so that the tip of its nose is at NOSE."""
    tip = nose_tip(model, part)
    shift = [NOSE[k] - tip[k] for k in range(3)]
    if abs(shift[1]) < .003:
        shift[1] = 0.
    assert max(map(abs, shift)) < .05, 'unexpected face position'
    pose = model.pose['bip01_head']
    move = ogf.apply((pose[0], (0, 0, 0)), shift)
    start = 0 if part.links == 1 else part.links
    for vertex in part.vertices:
        for k in range(3):
            vertex[start + k] += move[k]
    # Three soldiers' faces trail needle-thin shards from the knot of their cap.
    inv = ogf.inverse(pose)
    behind = {i for i, v in enumerate(part.vertices)
              for up, _, front in [ogf.apply(inv, part.position(v))] if up < 0. and front < -.095}
    part.keep(lambda t: not behind.intersection(t))
    return shift
