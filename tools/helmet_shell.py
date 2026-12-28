"""What closes the gap between a head and an outfit that was not made for it.

Everything here hangs from the lower rim of a real game mesh, the scientists'
hood or a knitted balaclava, spreads like cloth and ends inside the outfit's own
collar. Head bone's frame: x up, y sideways, z forward, metres.
"""
import collections
import math

import numpy as np

import splice_ogf as ogf
from helmet_mesh import corners, cut_by, new_part, points_of, ray, rim_edges
from helmet_suit import join

COLUMNS, ROWS = 48, 9
ANGLES = np.arange(COLUMNS) * 2 * math.pi / COLUMNS  # 0 is forward
SPREAD = np.stack([np.zeros(COLUMNS), np.sin(ANGLES), np.cos(ANGLES)], 1)
KNIT = 'act\\act_face_mask_01'
CLOTH = 'act\\act_scientist_suit_red'


def _near(values, how, reach=1):
    return how([np.roll(values, k) for k in range(-reach, reach + 1)], axis=0)


def _smooth(values, times):
    for _ in range(times):
        values = (np.roll(values, 1) + 2 * values + np.roll(values, -1)) / 4
    return values


class Collar:
    """The inside of an outfit's collar around the neck."""

    def __init__(self, model, parts):
        self.model, self.parts = model, parts
        every = corners(model, parts)
        middle = every.mean(1)
        self.triangles = every[(np.hypot(middle[:, 1], middle[:, 2]) < .30) & (middle[:, 0] > -.42) & (middle[:, 0] < .12)]
        self.levels = np.arange(.03, -.30, -.012)
        table = [ray(self.triangles, [np.array([h, 0., -.012])] * COLUMNS, SPREAD, last=False) for h in self.levels]
        self.table = np.array(table)
        self.table[(self.table < .045) | (self.table > .21)] = np.nan
        self._weights()

    def _weights(self):
        head = {i for i, n in enumerate(self.model.bones) if n in ogf.HEAD_BONES}
        places, links = [], []
        for part in self.parts:
            points = points_of(self.model, part)
            wanted = np.where((np.hypot(points[:, 1], points[:, 2]) < .24) & (points[:, 0] > -.40))[0]
            for i in wanted:
                weights = {b: w for b, w in part.weights(part.vertices[i]) if b not in head and w > .01}
                if weights:
                    places.append(points[i])
                    links.append(weights)
        self.places, self.links = np.array(places), links

    def weights_at(self, point):
        return self.links[int(((self.places - point) ** 2).sum(1).argmin())]

    def rim(self, depth, inner=False, highest=-.02):
        """(heights, distances) of a line inside the collar, depth below its edge.

        inner: under an open coat take the edge of the shirt, not of the lapels.
        """
        heights, reach = np.zeros(COLUMNS), np.zeros(COLUMNS)
        usable = self.levels <= highest
        for j in range(COLUMNS):
            found = np.where(~np.isnan(self.table[:, j]) & usable)[0]
            if inner and len(found):
                near = found[self.levels[found] > -.17]
                near = near if len(near) else found
                found = near[self.table[near, j] <= self.table[near, j].min() + .025]
            heights[j] = self.levels[found[0]] if len(found) else np.nan
        good = ~np.isnan(heights)
        if not good.any():
            return np.full(COLUMNS, -.20), np.full(COLUMNS, .10)
        around = np.arange(COLUMNS)
        heights = np.interp(around, np.concatenate([around[good] - COLUMNS, around[good], around[good] + COLUMNS]),
                            np.tile(heights[good], 3))
        heights = _smooth(np.minimum(_near(heights, np.min), heights), 3) - depth
        for j in range(COLUMNS):
            column = self.table[:, j]
            known = ~np.isnan(column)
            reach[j] = np.interp(-heights[j], -self.levels[known], column[known]) if known.any() else np.nan
        good = ~np.isnan(reach)
        reach = np.interp(around, np.concatenate([around[good] - COLUMNS, around[good], around[good] + COLUMNS]),
                          np.tile(reach[good], 3))
        # Just short of the cloth, so that the end never shows on its outer side.
        reach = np.minimum(reach, _smooth(_near(reach, np.min, 2), 2)) - .006
        return heights, np.clip(reach, .050, .125)

    def limit(self, points):
        """Largest distance from the axis that stays inside the collar at each point."""
        result = np.full(len(points), np.inf)
        for i, (x, y, z) in enumerate(points):
            j = int(round(math.atan2(y, z + .012) / (2 * math.pi) * COLUMNS)) % COLUMNS
            level = (self.levels[0] - x) / .012
            for k in (int(math.floor(level)), int(math.ceil(level))):
                if 0 <= k < len(self.levels):
                    for side in (-1, 0, 1):
                        value = self.table[k, (j + side) % COLUMNS]
                        if not np.isnan(value):
                            result[i] = min(result[i], value)
        return result


def contour(edges):
    """The outline of a rim, one point per column, seen from the neck's axis."""
    result = np.full((COLUMNS, 3), np.nan)
    for a, b in edges:
        a, b = np.array(a), np.array(b)
        first, second = (math.atan2(p[1], p[2] + .012) for p in (a, b))
        if abs(first - second) > math.pi:
            second += math.copysign(2 * math.pi, first - second)
        low, high = min(first, second), max(first, second)
        for k in range(math.ceil(low / (2 * math.pi) * COLUMNS - 1e-9), math.floor(high / (2 * math.pi) * COLUMNS + 1e-9) + 1):
            angle = 2 * math.pi * k / COLUMNS
            share = (angle - first) / (second - first) if abs(second - first) > 1e-9 else 0.
            point, j = a + (b - a) * share, k % COLUMNS
            if np.isnan(result[j, 0]) or math.hypot(point[1], point[2] + .012) > math.hypot(result[j, 1], result[j, 2] + .012):
                result[j] = point
    good = ~np.isnan(result[:, 0])
    assert good.sum() > COLUMNS / 2, 'open rim'
    around = np.arange(COLUMNS)
    at = np.concatenate([around[good] - COLUMNS, around[good], around[good] + COLUMNS])
    return np.stack([np.interp(around, at, np.tile(result[good, k], 3)) for k in range(3)], 1)


def skirt(collar, top, slope, texture, place, depth, top_weights, flare=.55, inner=False):
    """Cloth from the outline top down into the collar.

    slope: metres the cloth moves outwards per metre down where it starts.
    place(side 0..1, metres down) gives the texture coordinates.
    """
    model = collar.model
    heights, reach = collar.rim(depth, inner)
    radius = np.hypot(top[:, 1], top[:, 2] + .012)
    start = np.stack([top[:, 0], radius], 1)
    end = np.stack([np.minimum(heights, start[:, 0] - .012), reach], 1)
    length = np.linalg.norm(end - start, axis=1)
    first = start + np.stack([-np.ones(COLUMNS), np.full(COLUMNS, slope)], 1) * (length * .42)[:, None]
    last = end + np.stack([np.ones(COLUMNS), -np.full(COLUMNS, flare)], 1) * (length * .30)[:, None]
    points, down = [], []
    for t in np.linspace(0, 1, ROWS):
        s = 1 - t
        row = s ** 3 * start + 3 * s * s * t * first + 3 * s * t * t * last + t ** 3 * end
        place3 = np.stack([row[:, 0], row[:, 1] * np.sin(ANGLES), row[:, 1] * np.cos(ANGLES) - .012], 1)
        if t > 0:
            room = np.maximum(_near(collar.limit(place3), np.min) - .005, .048)
            tight = np.minimum(row[:, 1], room)
            row[:, 1] = np.minimum(tight, _smooth(tight, 2))
            place3 = np.stack([row[:, 0], row[:, 1] * np.sin(ANGLES), row[:, 1] * np.cos(ANGLES) - .012], 1)
        points.append(place3)
    # On below the edge along the inside of the outfit, so that no gap is left
    # to look through from above.
    # Deeper than the lowest point of the edge: one looks in over it, too.
    hem = np.maximum(.052, points[ROWS - 1][:, 0] - heights.min() + .030)
    for share in (.45, 1.):
        under = points[ROWS - 1] - hem[:, None] * [share, 0., 0.]
        room = _near(collar.limit(under), np.min) - .006
        old = np.hypot(points[-1][:, 1], points[-1][:, 2] + .012)
        wide = np.where(np.isfinite(room), np.clip(room, .048, .19), old + .012)
        wide = np.minimum(wide, _smooth(wide, 2))
        points.append(np.stack([under[:, 0], wide * np.sin(ANGLES), wide * np.cos(ANGLES) - .012], 1))
    points, rows = np.array(points), ROWS + 2
    down = np.concatenate([np.zeros((1, COLUMNS)), np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=2), 0)])
    ends = [collar.weights_at(p) for p in points[-1]]
    flat, uv, weights, faces = [], [], [], []
    for r in range(rows):
        t = min(1., 1.35 * r / (ROWS - 1))  # at the collar's edge it moves with the collar
        t = t * t * (3 - 2 * t)
        for j in list(range(COLUMNS)) + [0]:
            flat.append(points[r, j])
            side = 1 - abs(1 - 2 * j / COLUMNS)
            uv.append(place(side, down[r, j]))
            links = collections.Counter({b: w * (1 - t) for b, w in top_weights(top[j]).items()})
            for bone, weight in ends[j].items():
                links[bone] += weight * t
            weights.append(links)
    # The column at the seam is there twice, once for each end of the texture.
    wide = COLUMNS + 1
    for r in range(rows):
        flat[r * wide + COLUMNS] = flat[r * wide]
        weights[r * wide + COLUMNS] = weights[r * wide]
    for r in range(rows - 1):
        for j in range(COLUMNS):
            a, b = r * wide + j, r * wide + j + 1
            faces += [(a, b, a + wide), (b, b + wide, a + wide)]
    flat = np.array(flat)
    t = flat[np.array(faces)]
    out = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    if (out[:, 1:] * t.mean(1)[:, 1:]).sum() < 0:
        faces = [(a, c, b) for a, b, c in faces]
    return new_part(model, texture, 'models\\model', flat, faces, uv, weights)


# The scientists' helmet. Its dome is a third larger than every other head, so it
# is brought to the width of the SEVA suits' one.
SCALE, DROP, FORWARD = .77, -.004, .006
# The hood is kept down to where it starts to spread over the shoulders.
NAPE, CHIN = (-.078, .053), (.078, -.054)


def scientist_shell(model, parts):
    """Fit the donor's visor and hood: (parts, outline of the lower rim)."""
    turn, shift = (np.array(x) for x in model.pose['bip01_head'])
    result, edges = [], []
    for part in parts:
        points = points_of(model, part) * SCALE + [DROP, 0., FORWARD]
        world = points @ turn.T + shift
        start = 0 if part.links == 1 else part.links
        for vertex, p in zip(part.vertices, world):
            vertex[start:start + 3] = p.tolist()
        if 'glass' in part.texture.lower():
            result.append(part)
            continue
        share = np.clip((points[:, 2] - NAPE[0]) / (CHIN[0] - NAPE[0]), 0, 1)
        over = points[:, 0] - (NAPE[1] + (CHIN[1] - NAPE[1]) * share)
        shell, _ = cut_by(part, over)
        # Shoulder straps and the pack are cut off with the suit.
        result.append(shell)
        own = points_of(model, shell)
        share = np.clip((own[:, 2] - NAPE[0]) / (CHIN[0] - NAPE[0]), 0, 1)
        low = {tuple(p) for p in own[own[:, 0] - (NAPE[1] + (CHIN[1] - NAPE[1]) * share) < .010].round(4).tolist()}
        edges += [e for e in rim_edges(own, shell.triangles) if e[0] in low and e[1] in low]
    return result, contour(edges)


def _toward_axis(top, inward, up):
    result = top.copy()
    radius = np.hypot(top[:, 1], top[:, 2] + .012)
    share = (radius - inward) / radius
    result[:, 1] *= share
    result[:, 2] = (top[:, 2] + .012) * share - .012
    result[:, 0] += up
    return result


def _like(model, parts):
    """Weights for cloth that hangs from parts: those of their nearest vertex."""
    points = np.concatenate([points_of(model, p) for p in parts])
    links = [p.weights(v) for p in parts for v in p.vertices]
    return lambda q: {b: w for b, w in links[int(((points - q) ** 2).sum(1).argmin())] if w > 0}


def cowl(collar, outline, shell, sealed=False):
    """The orange cloth between the scientists' hood, the parts shell, and the outfit's collar.

    sealed: the collar is open in front, where the cloth is in the visor's shade.
    """
    top = _toward_axis(outline, .0025, .006)
    cloth = skirt(collar, top, .10, CLOTH, lambda side, down: (.075 + .33 * side, .56 + 1.05 * min(down, .12)), .016,
                  _like(collar.model, [p for p in shell if 'glass' not in p.texture.lower()]))
    if not sealed:
        return cloth
    front, rest = cut_by(cloth, points_of(collar.model, cloth)[:, 2] - .030)
    for vertex, p in zip(front.vertices, points_of(collar.model, front)):  # the black rubber of the same texture
        vertex[-2:] = [.21 + .5 * float(p[1]), .36 + .1 * min(.2, max(-.2, float(p[0]) + .10))]
    return join([rest, front])


def knit_neck(collar, model, neck, outline, sealed=False, snug=0., drop=0.):
    """The knitted cloth between a balaclava's neck and the outfit's collar.

    sealed: the collar is wide and open in front, so the cloth spreads at once.
    snug, drop: start this much inside of and below the outline.
    """
    top = _toward_axis(outline, .0015 + snug, .006 - drop)
    return skirt(collar, top, 1.1 if sealed else .25, KNIT, lambda side, down: (.17 + .36 * side, .91 - 1.9 * down), .026,
                 _like(model, [neck]), inner=True)


def settle_hood(collar, part):
    """Tuck the lower edge of a hood from another outfit into this one's collar."""
    points = points_of(collar.model, part)
    turn, shift = (np.array(x) for x in collar.model.pose['bip01_head'])
    radius = np.hypot(points[:, 1], points[:, 2] + .012)
    room = np.minimum(collar.limit(points) - .004, 9.)
    low = np.clip((.045 - points[:, 0]) / .03, 0, 1)
    goal = np.where(room < radius, radius + (np.maximum(room, .055) - radius) * low, radius)
    share = goal / np.maximum(radius, 1e-6)
    points[:, 1] *= share
    points[:, 2] = (points[:, 2] + .012) * share - .012
    start = 0 if part.links == 1 else part.links
    for vertex, p in zip(part.vertices, points @ turn.T + shift):
        vertex[start:start + 3] = p.tolist()


# A collar that dips lower than this in front, below its sides, gets its front closed.
NOTCH = .020
WINGS = 8  # columns to each side of the middle
# Plain cloth of the collar in the texture all SEVA suits are laid out by: (middle, side), (top, bottom).
FOLDS = (.835, .905), (.297, .350)


def closed_front(collar):
    """Cloth that carries the sides of a low collar on across its front, or None.

    The collar of a sealed suit is open there, because the visor covered the place.
    """
    heights, reach = collar.rim(0.)
    if min(heights[WINGS], heights[-WINGS]) - heights[0] < NOTCH:
        return None
    columns, rows = np.arange(-WINGS, WINGS + 1), 5
    middle = 1 - abs(columns) / WINGS  # 1 in front, 0 where it runs into the collar
    top = heights[-WINGS] + (heights[WINGS] - heights[-WINGS]) * (columns + WINGS) / (2 * WINGS) + .006 - .008 * middle
    low = np.minimum(heights[columns], top) - .030
    # Close behind the cloth itself: rim() keeps some distance from it.
    level = np.clip(np.rint((collar.levels[0] - heights[columns] + .012) / .012).astype(int), 0, len(collar.levels) - 1)
    wall = np.clip(np.nan_to_num(collar.table[level, columns] - .001), reach[columns] + .004, reach[columns] + .018)
    def upright(part):
        points = points_of(collar.model, part) + [0., 0., .012]
        return ((np.hypot(points[:, 1], points[:, 2]) < .13) & (points[:, 0] > -.06)).sum()
    part = max(collar.parts, key=upright)
    if 'scientist' in part.texture:  # orange cloth of another cut, which is closed
        return None
    points, uv, weights, faces = [], [], [], []
    for r in range(rows):
        share = r / (rows - 1)
        for k, column in enumerate(columns):
            radius = wall[k] + (reach[column] - .004 - .010 * middle[k] - wall[k]) * share ** 2  # it leans to the neck
            points.append([low[k] + (top[k] - low[k]) * share, *(radius * SPREAD[column][1:])])
            points[-1][2] -= .012
            uv.append([FOLDS[0][0] + (FOLDS[0][1] - FOLDS[0][0]) * abs(column) / WINGS,
                       FOLDS[1][1] - (points[-1][0] - low.min()) / (top.max() - low.min()) * (FOLDS[1][1] - FOLDS[1][0])])
            weights.append(collar.weights_at(np.array(points[-1])))
            if r and k:
                a = r * len(columns) + k
                b = a - len(columns)
                faces += [(a, a - 1, b), (a - 1, b - 1, b)]
    points = np.array(points)
    t = points[np.array(faces)]
    out = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    if (out[:, 1:] * t.mean(1)[:, 1:]).sum() < 0:
        faces = [(a, c, b) for a, b, c in faces]
    shader = dict(part.chunks)[ogf.TEXTURE].split(b'\0')[1].decode('ascii')
    return new_part(collar.model, part.texture, shader, points, faces, uv, weights)
