"""Shape of the aligned faces, used to lay straps, masks and cloth on them.

Head bone's frame: x up, y sideways, z forward, metres.
"""
import math

import numpy as np

import splice_ogf as ogf

CENTRE = (.080, 0., .020)
STEP = math.radians(3)
ROWS, COLUMNS = int(math.pi / STEP) + 1, int(2 * math.pi / STEP) + 1


def _polar(point):
    x, y, z = (point[k] - CENTRE[k] for k in range(3))
    radius = math.sqrt(x * x + y * y + z * z)
    return radius, math.acos(max(-1, min(1, x / radius))), math.atan2(y, z) % (2 * math.pi)


def _surface(model, part):
    """Largest distance from CENTRE per direction, by sampling the triangles."""
    turn, shift = (np.array(x) for x in ogf.inverse(model.pose['bip01_head']))
    points = np.array([part.position(v) for v in part.vertices]) @ turn.T + shift
    corner = points[np.array(part.triangles, int).reshape(-1, 3)]
    longest = np.linalg.norm(corner - np.roll(corner, 1, 1), axis=2).max(1)
    steps = np.maximum(1, (longest / .003).astype(int))
    grid = np.zeros((ROWS + 1, COLUMNS + 1))
    for n in np.unique(steps):
        share = np.array([(i, j, n - i - j) for i in range(n + 1) for j in range(n + 1 - i)]) / n
        away = np.einsum('sc,tck->stk', share, corner[steps == n]).reshape(-1, 3) - CENTRE
        radius = np.linalg.norm(away, axis=1)
        down = np.arccos(np.clip(away[:, 0] / radius, -1, 1))
        around = np.arctan2(away[:, 1], away[:, 2]) % (2 * math.pi)
        np.maximum.at(grid, ((down / STEP).astype(int), (around / STEP).astype(int)), radius)
    return {(int(r), int(c)): float(grid[r, c]) for r, c in zip(*grid.nonzero())}


class Skull:
    """share=1 covers every given face, share=.5 the middle one."""

    def __init__(self, faces, share):
        grids = [_surface(model, part) for model, part in faces]
        self.grid = {}
        for key in set().union(*grids):
            values = sorted(g.get(key, 0.) for g in grids)
            self.grid[key] = values[min(len(values) - 1, int(len(values) * share))]

    def radius(self, down, around):
        """Surface distance, taken over the neighbouring directions as well."""
        row, column = int(down / STEP), int(around / STEP)
        found = [self.grid[key] for key in
                 ((row + i, (column + j) % COLUMNS) for i in (-1, 0, 1) for j in (-1, 0, 1)) if key in self.grid]
        return max(found) if found else None

    def fit(self, point, gap, slack, weight=1.):
        """Point moved to between gap and gap + slack above the surface."""
        radius, down, around = _polar(point)
        surface = self.radius(down, around)
        if surface is None or weight <= 0:
            return list(point)
        goal = max(surface + gap, min(radius, surface + gap + slack))
        scale = 1 + (goal / radius - 1) * weight
        return [CENTRE[k] + (point[k] - CENTRE[k]) * scale for k in range(3)]

    def widen(self, points, gap, weight, limit=1.):
        """Change that makes room for the surface plus gap under all points.

        Neighbours move together, so layers keep their order.
        weight(point) fades the change out towards a seam. A need above limit
        is no fit problem but a point inside the head, and is left alone.
        """
        tight = []
        for point in points:
            radius, down, around = _polar(point)
            surface = self.radius(down, around)
            if surface is not None and weight(point) > 0 and 0 < surface + gap - radius < limit:
                tight.append(([(point[k] - CENTRE[k]) / radius for k in range(3)], surface + gap - radius))

        others = np.array([way for way, _ in tight]).reshape(-1, 3)
        needs = np.array([need for _, need in tight])

        def change(point):
            radius = _polar(point)[0]
            way = [(point[k] - CENTRE[k]) / radius for k in range(3)]
            push = 0.
            if len(needs):
                turn = np.degrees(np.arccos(np.clip(others @ way, -1, 1)))
                push = float((needs * np.clip((30 - turn) / 22, 0, 1)).max()) * weight(point)
            return [point[k] + way[k] * push for k in range(3)]
        return change


class Inside:
    """The room under a hood, used to tuck in the hair and hats that are wider."""

    LIMIT = .020  # a deeper point is no fit problem
    REACH = 22.  # degrees over which the change fades out

    def __init__(self, model, pieces):
        self.grid = {}
        for piece in pieces:
            for key, radius in _surface(model, piece).items():
                self.grid[key] = max(self.grid.get(key, 0.), radius)

    def _need(self, point, gap, crown, floor):
        radius, down, around = _polar(point)
        row, column = int(down / STEP), int(around / STEP)

        def near(cells):  # columns are narrow close to the crown
            wide = min(COLUMNS // 2, math.ceil(cells / max(math.sin((row + .5) * STEP), .01)))
            return [self.grid[key] for key in ((row + i, (column + j) % COLUMNS) for i in range(-cells, cells + 1)
                                               for j in range(-wide, wide + 1)) if key in self.grid]
        if (row, column) in self.grid or down < 5 * STEP:
            found = near(1)
        elif point[0] > .14:  # just outside of the hood's edge, over the forehead
            found = near(3)
        else:
            return 0.
        if not found:
            return 0.
        room = min(found) - gap
        under = floor and floor.radius(down, around)
        if under:  # a mask never sinks into the forehead
            room = max(room, under + .005)
        need, most = radius - room, max(self.LIMIT, crown if point[0] > .11 or point[2] < .060 else 0.)
        if crown and point[0] <= .11 and need > most + .005:
            return 0.  # a filter hangs outside
        return min(most, need)

    def tuck(self, model, fronts, parts, gap, crown=0., floor=None, above=.11, low=-1.):
        """Move parts so that fronts, some of them, get gap below the hood.

        crown: how much a mask that is larger than the hood may give way above
        the eyes and at its rear edge; filters and lenses stay out of the hood.
        above: large triangles are looked at up from here, filters keep their shape.
        low: only points above this height count, ears beside a mask do not.
        floor: Skull of the face below a mask, which stays covered.
        Neighbours move together, so the shape stays smooth and closed.
        """
        inv, tight = ogf.inverse(model.pose['bip01_head']), {}
        for part in fronts:
            corner = np.array([ogf.apply(inv, part.position(v)) for v in part.vertices])[np.array(part.triangles)]
            # A large triangle can come through between its corners.
            between = np.concatenate([corner.mean(1)] + [(corner[:, k] + corner[:, k - 1]) / 2 for k in range(3)])
            places = np.concatenate([corner.reshape(-1, 3), between[between[:, 0] > above]])
            for point in np.unique(places[places[:, 0] > low].round(5), axis=0).tolist():
                need = self._need(point, gap, crown, floor)
                if need > 0:
                    radius, down, around = _polar(point)
                    key = int(down / STEP), int(around / STEP)
                    if need > tight.get(key, (0.,))[0]:
                        tight[key] = need, [(point[k] - CENTRE[k]) / radius for k in range(3)]
        if not tight:
            return
        needs = np.array([need for need, _ in tight.values()])
        ways = np.array([way for _, way in tight.values()])

        def change(point):
            radius = _polar(point)[0]
            way = [(point[k] - CENTRE[k]) / radius for k in range(3)]
            turn = np.degrees(np.arccos(np.clip(ways @ way, -1, 1)))
            pull = float((needs * np.clip((1 - turn / self.REACH) * 1.4, 0, 1)).max())
            return [point[k] - way[k] * pull for k in range(3)]
        for part in parts:
            move(model, part, change)


def move(model, part, change):
    """Replace every position by change(local position)."""
    pose = model.pose['bip01_head']
    inv = ogf.inverse(pose)
    start = 0 if part.links == 1 else part.links
    for vertex in part.vertices:
        vertex[start:start + 3] = ogf.apply(pose, change(ogf.apply(inv, part.position(vertex))))


def outward(points, normals):
    """Whether a triangle shows its outer side, away from the head."""
    middle = [sum(p[k] for p in points) / 3 - CENTRE[k] for k in range(3)]
    return sum(middle[k] * n[k] for n in normals for k in range(3)) > 0


def outer_points(model, part):
    """Corners, edge middles and centres of the outer triangles.

    A flat side can cut into a round nape between its corners.
    """
    inv = ogf.inverse(model.pose['bip01_head'])
    start = 0 if part.links == 1 else part.links
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    result = []
    for t in part.triangles:
        corners = [points[i] for i in t]
        normals = [ogf.apply((inv[0], (0, 0, 0)), part.vertices[i][start + 3:start + 6]) for i in t]
        if outward(corners, normals):
            result += corners + [[sum(p[k] for p in corners) / 3 for k in range(3)]]
            result += [[(a[k] + b[k]) / 2 for k in range(3)] for a, b in zip(corners, corners[1:] + corners[:1])]
    return result
