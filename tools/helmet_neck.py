"""Connected pieces of a mesh, and the steel helmet without its donor's collar."""
import collections

import splice_ogf as ogf


def components(model, part):
    """Weld position seams for connectivity; never weld the actual mesh."""
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    keys = [tuple(round(x, 5) for x in p) for p in points]
    adjacent = collections.defaultdict(set)
    for tri in part.triangles:
        for a in tri:
            adjacent[keys[a]].update(keys[b] for b in tri)
    unseen = set(adjacent)
    result = []
    while unseen:
        stack = [min(unseen)]; found = set()
        while stack:
            p = stack.pop()
            if p in found:
                continue
            found.add(p); unseen.discard(p); stack.extend(adjacent[p] - found)
        result.append(([t for t in part.triangles if keys[t[0]] in found], found))
    return result


def clean_helmet(ident, model, parts):
    """Remove the verified steel donor's disconnected collar, keeping straps.

    No generic size filter: small isolated glass, filters and buckles are real.
    The spatial guard prevents a future donor change from deleting helmet parts.
    """
    removed = 0
    if ident != 'steel':
        return removed
    for part in parts:
        if part.texture.lower() != 'act\\act_stalker_nebo_2':
            continue
        rejected = set()
        for triangles, points in components(model, part):
            low = [min(p[k] for p in points) for k in range(3)]
            high = [max(p[k] for p in points) for k in range(3)]
            if len(triangles) == 18 and low[0] < -.08 and high[0] < .045:
                rejected.update(map(tuple, triangles))
        if rejected:
            removed += len(rejected)
            part.keep(lambda t: tuple(t) not in rejected)
    return removed
