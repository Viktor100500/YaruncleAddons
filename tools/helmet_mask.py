"""The cloth mask of the original novice, sewn for every face.

In the game's novice the mask is a part of his head: green cloth over the nose, a
dark hem along the jaw, one strap over the crown and one below the hair. All of it
is painted on the polygons of the face. Most faces of the game share that layout of
the texture, so the same outline cuts the same mask out of their own polygons, and
it sits on each of them just as on the novice. Faces with another layout get the
novice's one from the place on his head that corresponds.

The cut-out lies THICK above the skin and is closed along its edge. Nothing of the
head, the hood or the collar moves. No game data is embedded here.
"""
import copy

import numpy as np

import splice_ogf as ogf
from helmet_collar import blend, four_links
from helmet_mesh import points_of
from helmet_skull import CENTRE as MIDPOINT

CENTRE = np.array(MIDPOINT)
TEXTURE, SHADER = 'act\\act_face_mask_03', 'models\\model'
DONOR = 'stalker_neutral/stalker_neutral_1'
# The texture is the same on both sides of this line.
MIDDLE = .5537
# Outline of the painted mask, left half: strap over the crown, upper edge of the
# cloth, chin, strap below the hair, around the ear and up again.
OUTLINE = (
    (.4185, 0.), (.414, .100), (.404, .150), (.396, .210), (.390, .280), (.382, .330), (.378, .380), (.377, .430),
    (.383, .490), (.395, .529), (.408, .547), (.450, .534), (.480, .524), (.500, .513), (.520, .490), (.537, .467),
    (MIDDLE, .456), (MIDDLE, .876), (.530, .874), (.500, .867), (.470, .862), (.450, .859), (.430, .843), (.410, .820),
    (.390, .795), (.360, .765), (.330, .738), (.300, .722), (.280, .717), (.250, .716), (.225, .699), (.205, .676),
    (.185, .658), (.150, .667), (.104, .681), (.104, .608), (.150, .602), (.190, .600), (.205, .609), (.225, .628),
    (.250, .646), (.270, .640), (.300, .632), (.320, .619), (.335, .602), (.345, .580), (.350, .550), (.350, .510),
    (.342, .485), (.334, .460), (.327, .420), (.319, .370), (.317, .320), (.320, .270), (.329, .210), (.336, .170),
    (.339, .120), (.342, .060), (.344, 0.))
THICK = .0015
# Faces whose texture is laid out in another way.
OTHER_LAYOUT = ('soldier', 'dolg', 'bandan', 'head_mask', 'balaclava')

# Heads in a cloth cap that ends low on the nape, and how far that is below the novice's strap.
CAPPED, CAP_EDGE = ('face_soldier', 'face_dolg'), .020


def _area(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def _joined(one, two):
    """Both convex pieces as one, if they share an edge and that is convex, too."""
    for i, a in enumerate(one):
        b = one[(i + 1) % len(one)]
        if a in two and b in two and two[(two.index(b) + 1) % len(two)] == a:
            j = two.index(a)
            shape = one[i + 1:] + one[:i + 1] + (two[j + 1:] + two[:j + 1])[:-2]
            if all(_area(shape[k - 2], shape[k - 1], p) > 1e-12 for k, p in enumerate(shape)):
                return shape
    return None


def _tiles():
    """The outline as triangles that share whole edges, both halves, all turning one way."""
    left = list(OUTLINE)
    if sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(left, left[1:] + left[:1])) < 0:
        left.reverse()
    result = []
    while len(left) > 3:
        ears = []
        for i, b in enumerate(left):
            a, c = left[i - 1], left[(i + 1) % len(left)]
            if _area(a, b, c) > 1e-12 and not any(
                    p not in (a, b, c) and min(_area(a, b, p), _area(b, c, p), _area(c, a, p)) >= 0 for p in left):
                ears.append((np.hypot(a[0] - c[0], a[1] - c[1]), i, (a, b, c)))
        _, i, ear = min(ears)
        result.append(ear)
        del left[i]
    result.append(tuple(left))
    # Fewer and larger convex pieces leave fewer cuts in the cloth.
    merged = True
    while merged:
        merged = False
        for n, one in enumerate(result):
            for m in range(n + 1, len(result)):
                joined = _joined(one, result[m])
                if joined:
                    result[n], merged = joined, True
                    del result[m]
                    break
            if merged:
                break
    return result + [tuple((2 * MIDDLE - u, v) for u, v in reversed(t)) for t in result]


TILES = _tiles()


def _clip(shape, tile):
    """Part of a convex shape inside a tile. Corners are (u, v, shares of the triangle's corners)."""
    for a, b in zip(tile, tile[1:] + tile[:1]):
        side = [_area(a, b, p) for p in shape]
        result = []
        for i, p in enumerate(shape):
            q, s, t = shape[i - 1], side[i - 1], side[i]
            if s * t < 0 and min(abs(s), abs(t)) > 1e-10:
                share = s / (s - t)
                result.append(tuple(x + (y - x) * share for x, y in zip(q, p)))
            if t >= -1e-10:
                result.append(p)
        shape = result
        if len(shape) < 3:
            return []
    return shape


def layout(part):
    """Texture coordinates of a part, n x 2."""
    return np.array([v[-3:-1] if part.links == 1 else v[-2:] for v in part.vertices], float)


def weld(points, near=.0002):
    """A number for every point, the same for all at one place."""
    group = np.arange(len(points))
    for i in np.argsort(points[:, 0], kind='stable').tolist():
        close = np.flatnonzero((abs(points - points[i]) < near).all(1))
        names = np.unique(group[close])
        if len(names) > 1:
            group[np.isin(group, names)] = names[0]
    return group


def alike(one, two, near=.001):
    """Whether each point of either cloud has one of the other near it."""
    away = np.array([((two - p) ** 2).sum(1).min() for p in one]), np.array([((one - p) ** 2).sum(1).min() for p in two])
    return max(a.max() for a in away) < near ** 2


class Pattern:
    """How the mask is cut from the polygons of one head, wherever these are moved later."""

    def __init__(self, points, triangles, donor=None):
        """triangles: (corners, texture coordinates of the corners) per triangle.

        donor: triangles and texture coordinates of the novice's head, if this one has another layout.
        """
        corner = np.array([t for t, _ in triangles])
        source, share = np.arange(len(corner)), np.tile(np.eye(3), (len(corner), 1, 1))
        if donor:
            source, share, uv = _borrow(points, corner, *donor)
        else:
            uv = np.array([uv for _, uv in triangles])
        self.corner, self.share, self.uv, self.triangles = [], [], [], []
        names, low, high = {}, uv.min(1), uv.max(1)
        for tile in TILES:
            t = np.array(tile)
            for n in np.flatnonzero((low < t.max(0)).all(1) & (high > t.min(0)).all(1)).tolist():
                shape = _clip([(*uv[n, k].tolist(), *share[n, k].tolist()) for k in range(3)], tile)
                three, own = corner[source[n]], []
                for u, v, *part in shape:
                    place = np.dot(part, points[three]).round(5).tolist()
                    key = (*place, round(u, 4), round(v, 4))
                    if key not in names:
                        names[key] = len(self.uv)
                        self.corner.append(three)
                        self.share.append(part)
                        self.uv.append((u, v))
                    if names[key] not in own:
                        own.append(names[key])
                self.triangles += [(own[0], own[j], own[j + 1]) for j in range(1, len(own) - 1)]
        assert len(self.triangles) > 150, 'no mask on this face'
        self.corner, self.share, self.uv = np.array(self.corner), np.array(self.share), np.array(self.uv)
        self.group = weld(self.place(points))
        self.corner, self.share = self.corner[self.group], self.share[self.group]  # leaves no hair cracks
        self.triangles = [t for t in self.triangles if len({int(self.group[i]) for i in t}) == 3]
        self._close(self.place(points))

    def place(self, values):
        return (values[self.corner] * self.share[:, :, None]).sum(1)

    def _rim(self):
        """Open edges as (a, b) in the direction of their triangle, by welded place."""
        edges = {}
        for t in self.triangles:
            for a, b in zip(t, t[1:] + t[:1]):
                key, back = (self.group[a], self.group[b]), (self.group[b], self.group[a])
                if edges.get(back):
                    edges[back].pop()
                else:
                    edges.setdefault(key, []).append((a, b))
        return [e for found in edges.values() for e in found]

    def _close(self, places):
        """Fill the slits that lips leave, and keep the edge of the mask."""
        self.rim = self._rim()
        follow = {self.group[a]: (a, b) for a, b in self.rim}
        while follow:
            loop, at = [], next(iter(follow))
            while at in follow:
                a, b = follow.pop(at)
                loop.append(a)
                at = self.group[b]
            if self.group[loop[0]] != at or len(loop) < 3 or max(_beyond(self.uv[i]) for i in loop) < .004 or \
                    len(loop) > 60 or min(_beyond(self.uv[i]) for i in loop) < .004:
                continue
            while len(loop) > 2:
                i = min(range(len(loop)), key=lambda k: np.linalg.norm(places[loop[k - 1]] - places[loop[(k + 1) % len(loop)]]))
                self.triangles.append((loop[i], loop[i - 1], loop[(i + 1) % len(loop)]))
                del loop[i]
        self.rim = self._rim()

    def normals(self, places):
        """Of the smooth surface."""
        t = places[np.array(self.triangles)]
        face, total = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), np.zeros((len(places), 3))
        for k in range(3):
            np.add.at(total, self.group[[t[k] for t in self.triangles]], face)
        total = total[self.group]
        return total / np.maximum(np.linalg.norm(total, axis=1), 1e-12)[:, None]

    def sew(self, model, parts):
        """The mask on these parts, which are those the pattern was made from, moved or not."""
        whole, vertices = None, []
        for part in parts:
            part = copy.copy(part)
            part.chunks, part.vertices = list(part.chunks), [list(v) for v in part.vertices]
            four_links(part)
            whole = whole or part
            vertices += part.vertices
        skin = self.place(np.concatenate([points_of(model, p) for p in parts]))
        away = self.normals(skin)
        turn, shift = (np.array(x) for x in model.pose['bip01_head'])
        outer = (skin + away * THICK) @ turn.T + shift
        inner = (skin - away * .0004) @ turn.T + shift
        result = []
        for (a, b, c), (s, t, u), uv, place in zip(self.corner.tolist(), self.share.tolist(), self.uv.tolist(), outer.tolist()):
            vertex = blend(whole, vertices[a], vertices[b], t / (s + t) if s + t > 1e-9 else 0.)
            vertex = blend(whole, vertex, vertices[c], min(1., max(0., u)))
            vertex[4:7], vertex[-2:] = place, uv
            result.append(vertex)
        triangles, hem = [tuple(map(int, t)) for t in self.triangles], {}
        for a, b in self.rim:  # the thickness of the cloth
            way = np.cross(outer[b] - outer[a], (away[a] + away[b]) @ turn.T)
            way /= max(np.linalg.norm(way), 1e-12)
            for i in (a, b):
                hem.setdefault(i, []).append(way)
        for i, ways in hem.items():
            way = sum(ways) / max(np.linalg.norm(sum(ways)), 1e-12)
            hem[i] = len(result)
            for place in (outer[i], inner[i]):
                vertex = list(result[i])
                vertex[4:10] = place.tolist() + way.tolist()
                result.append(vertex)
        for a, b in self.rim:
            a, b = hem[a], hem[b]
            triangles += [(b, a, a + 1), (b, a + 1, b + 1)]
        whole.vertices, whole.triangles, whole.texture = result, triangles, TEXTURE
        whole.chunks = [(i, TEXTURE.encode('ascii') + b'\0' + SHADER.encode('ascii') + b'\0' if i == ogf.TEXTURE else d)
                        for i, d in whole.chunks]
        return whole


def _beyond(uv):
    """Distance of a texture coordinate from the outline."""
    a = np.array(OUTLINE)
    way, point = np.roll(a, -1, 0) - a, np.array([min(uv[0], 2 * MIDDLE - uv[0]), uv[1]])
    share = np.clip(((point - a) * way).sum(1) / (way ** 2).sum(1), 0, 1)
    return float(np.linalg.norm(a + way * share[:, None] - point, axis=1).min())


def _borrow(points, corner, surface, painted, capped):
    """Texture coordinates of the corresponding places on the novice's head.

    Returns (triangle, shares of its corners, texture coordinates) of smaller triangles.
    """
    source, share = np.arange(len(corner)), np.tile(np.eye(3), (len(corner), 1, 1))
    for _ in range(1):  # the outline is finer than the polygons of a cap
        a, b, c = share[:, 0], share[:, 1], share[:, 2]
        ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
        share = np.concatenate([np.stack(t, 1) for t in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca))])
        source = np.tile(source, 4)
    side = np.einsum('nkj,nj->nk', share, points[corner[source], 1])
    pieces = []
    for sign in (1, -1):
        whole = (side * sign >= -1e-7).all(1)
        pieces += [(source[whole], share[whole], np.full(whole.sum(), sign))]
        for n in np.flatnonzero(~whole & (side * sign > 1e-7).any(1)).tolist():
            shape = []
            for k in range(3):
                p, q, s, t = share[n, k - 1], share[n, k], side[n, k - 1] * sign, side[n, k] * sign
                if s * t < 0:
                    shape.append(p + (q - p) * s / (s - t))
                if t >= 0:
                    shape.append(q)
            for j in range(1, len(shape) - 1):
                pieces.append(([source[n]], [np.stack([shape[0], shape[j], shape[j + 1]])], [sign]))
    source, share, sign = (np.concatenate([p[k] for p in pieces]) for k in range(3))
    places = np.einsum('nkj,njc->nkc', share, points[corner[source]])
    flat = places.reshape(-1, 3).round(6)
    flat[:, 1] = np.maximum(abs(flat[:, 1]), 1e-4)
    if capped:  # the strap goes on the neck, below the edge of the cap
        flat[:, 0] += CAP_EDGE * np.clip((.005 - flat[:, 2]) / .045, 0, 1) * np.clip((.080 - flat[:, 0]) / .030, 0, 1)
    unique, back = np.unique(flat, axis=0, return_inverse=True)
    ways = unique - CENTRE
    ways /= np.linalg.norm(ways, axis=1)[:, None]
    uv = _look_up(surface, painted, ways)[back.reshape(-1)].reshape(-1, 3, 2)
    uv[sign < 0, :, 0] = 2 * MIDDLE - uv[sign < 0, :, 0]
    return source, share, uv


def _look_up(surface, painted, ways):
    """Texture coordinates where rays from the middle of the head leave the novice's skin."""
    a, e1, e2 = surface[:, 0], surface[:, 1] - surface[:, 0], surface[:, 2] - surface[:, 0]
    middle = surface.mean(1) - CENTRE
    middle /= np.linalg.norm(middle, axis=1)[:, None]
    result = np.zeros((len(ways), 2))
    for i, way in enumerate(ways):
        p = np.cross(way, e2)
        det = (e1 * p).sum(1)
        with np.errstate(divide='ignore', invalid='ignore'):
            s = CENTRE - a
            u, q = (s * p).sum(1) / det, np.cross(s, e1)
            v, t = (q @ way) / det, (e2 * q).sum(1) / det
        good = (abs(det) > 1e-13) & (u > -.02) & (v > -.02) & (u + v < 1.02) & (t > .02)
        if good.any():
            n = np.flatnonzero(good)[t[good].argmin()]
            result[i] = painted[n, 0] * (1 - u[n] - v[n]) + painted[n, 1] * u[n] + painted[n, 2] * v[n]
        else:
            result[i] = painted[(middle @ way).argmax()].mean(0)
    return result


class Tailor:
    """Cuts the pattern of the mask for any head whose nose is at helmet_face.NOSE."""

    def __init__(self, model, part):
        """The novice's own aligned head."""
        points, uv = points_of(model, part), layout(part)
        t = np.array([t for t in part.triangles
                      if .104 < uv[list(t), 0].min() and uv[list(t), 0].max() < MIDDLE + .001])
        surface = points[t]
        surface[:, :, 1] = abs(surface[:, :, 1])
        self.donor = surface, uv[t]

    def pattern(self, model, parts):
        points, triangles, at = [], [], 0
        other = any(word in p.texture.lower() for p in parts for word in OTHER_LAYOUT)
        for part in parts:
            uv = layout(part)
            triangles += [(tuple(i + at for i in t), uv[list(t)]) for t in part.triangles]
            points.append(points_of(model, part))
            at += len(uv)
        capped = any(word in p.texture.lower() for p in parts for word in CAPPED)
        return Pattern(np.concatenate(points), triangles, (*self.donor, capped) if other else None)
