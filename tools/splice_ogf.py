"""Splice two STALKER character models: head and helmet from one, body from another.

Usage: python3 splice_ogf.py DONOR.ogf BODY.ogf OUT.ogf

Both models are OGF v4 skinned meshes. A triangle belongs to the "head" when the
head, eye, eyelid and jaw bones hold more than half of its skinning weight.
The result takes head triangles from DONOR and everything else from BODY, and
keeps BODY's skeleton, hit shapes and animation references.

Some models are authored with a different rest pose (facing backwards, for one),
so the donor's vertices are first moved into BODY's rest pose bone by bone.

Hooded suits have no neck mesh: the hood covers it and is weighted to the head.
So the low rear edge of BODY's head stays in place and serves as the neck.
"""
import math
import struct
import sys

HEADER, TEXTURE, VERTICES, INDICES, SWIDATA, CHILDREN, BONES, IKDATA, LODS = 1, 2, 3, 4, 6, 9, 13, 16, 23
STATIC_SKINNED = 5  # OGF model type for a skinned mesh without progressive detail levels
HEAD_BONES = ('bip01_head', 'eye_left', 'eye_right', 'eyelid_1', 'jaw_1')
# In the head bone's own frame, in metres: X is up, Z is forward. Head triangles
# of BODY below and behind these limits are kept.
NECK_TOP, NECK_FRONT = 0.024, 0.057
LINKS = {1: 1, 2: 2, 3: 3, 4: 4, 0x12071980: 1, 0x240E3300: 2, 0x36154C80: 3, 0x481C6600: 4}
# vertex layouts: bone ids, position, normal, tangent, binormal, weights, uv
LAYOUT = {1: '<12f2fI', 2: '<2H12ff2f', 3: '<3H12f2f2f', 4: '<4H12f3f2f'}


def chunks(data):
    at = 0
    while at < len(data):
        ident, size = struct.unpack_from('<II', data, at)
        assert at + 8 + size <= len(data), 'truncated chunk %d' % ident
        yield ident, data[at + 8:at + 8 + size]
        at += 8 + size


def pack(items):
    return b''.join(struct.pack('<II', i, len(d)) + d for i, d in items)


def bone_names(data):
    count, = struct.unpack_from('<I', data)
    at, names = 4, []
    for _ in range(count):
        end = data.index(0, at)
        names.append(data[at:end].decode('latin1').lower())
        at = data.index(0, end + 1) + 1 + 60
    return names


# A transform is (3x3 rotation as rows, translation).
def rotation(x, y, z):
    """The engine's setXYZi, which OGF rest poses use."""
    h, p, b = -y, -x, -z
    sh, ch, sp, cp, sb, cb = math.sin(h), math.cos(h), math.sin(p), math.cos(p), math.sin(b), math.cos(b)
    i = (ch * cb - sh * sp * sb, -cp * sb, ch * sb * sp + sh * cb)
    j = (sp * sh * cb + ch * sb, cb * cp, sh * sb - sp * ch * cb)
    k = (-cp * sh, sp, cp * ch)
    return [[i[n], j[n], k[n]] for n in range(3)]


def apply(transform, point):
    r, t = transform
    return [r[n][0] * point[0] + r[n][1] * point[1] + r[n][2] * point[2] + t[n] for n in range(3)]


def compose(a, b):
    columns = [apply((a[0], (0, 0, 0)), [b[0][n][c] for n in range(3)]) for c in range(3)]
    return [[columns[c][n] for c in range(3)] for n in range(3)], apply(a, b[1])


def inverse(a):
    r = [[a[0][c][n] for c in range(3)] for n in range(3)]
    return r, [-v for v in apply((r, (0, 0, 0)), a[1])]


def rest_pose(bone_data, ik_data, names):
    """Model-space transform of every bone."""
    at, parents = 4, []
    for _ in names:
        at = bone_data.index(0, at) + 1
        end = bone_data.index(0, at)
        parents.append(bone_data[at:end].decode('latin1').lower())
        at = end + 1 + 60
    at, world = 0, {}
    for name, parent in zip(names, parents):
        at = ik_data.index(0, at + 4) + 1 + 112 + 4 + 48 + 8 + 4 + 8 + 4  # skip material, shape and joint
        values = struct.unpack_from('<6f', ik_data, at)
        at += 24 + 4 + 12  # mass and centre of mass
        local = rotation(*values[:3]), list(values[3:])
        world[name] = compose(world[parent], local) if parent else local
    assert at == len(ik_data), 'unexpected bone data'
    return world


def moves(source, target):
    """Per source bone index, the transform from source rest pose to target's, or None if equal."""
    table = [compose(target.pose[name], inverse(source.pose[name])) for name in source.bones]
    same = all(abs(r[n][c] - (n == c)) < 1e-3 for r, _ in table for n in range(3) for c in range(3))
    same = same and all(abs(v) < 1e-3 for _, t in table for v in t)
    return None if same else table


class Part:
    """One textured piece of a model."""

    def __init__(self, data):
        self.chunks = list(chunks(data))
        found = dict(self.chunks)
        self.texture = found[TEXTURE].decode('latin1').split('\0')[0]
        raw = found[VERTICES]
        fmt, count = struct.unpack_from('<II', raw)
        self.format, self.links = fmt, LINKS[fmt]
        layout = struct.Struct(LAYOUT[self.links])
        assert len(raw) == 8 + count * layout.size, 'unexpected vertex size in ' + self.texture
        self.vertices = [list(layout.unpack_from(raw, 8 + i * layout.size)) for i in range(count)]
        total, = struct.unpack_from('<I', found[INDICES])
        indices = struct.unpack_from('<%dH' % total, found[INDICES], 4)
        if SWIDATA in found:  # progressive mesh: keep only the most detailed level
            offset, triangles = struct.unpack_from('<IH', found[SWIDATA], 20)
            indices = indices[offset:offset + triangles * 3]
        self.triangles = [indices[i:i + 3] for i in range(0, len(indices), 3)]

    def position(self, vertex):
        start = 0 if self.links == 1 else self.links
        return vertex[start:start + 3]

    def weights(self, vertex):
        if self.links == 1:
            return [(vertex[-1], 1.0)]
        bones = vertex[:self.links]
        stored = vertex[self.links + 12:self.links + 12 + self.links - 1]
        if self.links == 2:  # the single stored value is the weight of the second bone
            stored = [1.0 - stored[0]]
        return list(zip(bones, list(stored) + [1.0 - sum(stored)]))

    def transfer(self, table):
        """Move vertices by the weighted bone transforms from moves()."""
        start = 0 if self.links == 1 else self.links
        for vertex in self.vertices:
            out = [0.0] * 12
            for bone, weight in self.weights(vertex):
                r, t = table[bone]
                for block in range(4):  # position, normal, tangent, binormal
                    moved = apply((r, t if block == 0 else (0, 0, 0)), vertex[start + block * 3:start + block * 3 + 3])
                    for n in range(3):
                        out[block * 3 + n] += weight * moved[n]
            vertex[start:start + 12] = out

    def remap(self, table):
        for vertex in self.vertices:
            if self.links == 1:
                vertex[-1] = table[vertex[-1]]
            else:
                vertex[:self.links] = [table[b] for b in vertex[:self.links]]

    def keep(self, wanted):
        """Drop every triangle for which wanted(triangle) is false."""
        triangles = [t for t in self.triangles if wanted(t)]
        used = sorted({i for t in triangles for i in t})
        new = {old: n for n, old in enumerate(used)}
        self.vertices = [self.vertices[i] for i in used]
        self.triangles = [[new[i] for i in t] for t in triangles]

    def bounds(self):
        points = [self.position(v) for v in self.vertices]
        return [min(c) for c in zip(*points)], [max(c) for c in zip(*points)]

    def build(self):
        layout = struct.Struct(LAYOUT[self.links])
        vertices = struct.pack('<II', self.format, len(self.vertices))
        vertices += b''.join(layout.pack(*v) for v in self.vertices)
        flat = [i for t in self.triangles for i in t]
        indices = struct.pack('<I%dH' % len(flat), len(flat), *flat)
        out = []
        for ident, data in self.chunks:
            if ident == SWIDATA:
                continue
            if ident == HEADER:
                version, _, shader = struct.unpack_from('<BBH', data)
                data = header(version, STATIC_SKINNED, shader, *self.bounds())
            elif ident == VERTICES:
                data = vertices
            elif ident == INDICES:
                data = indices
            out.append((ident, data))
        return pack(out)


def header(version, kind, shader, low, high):
    center = [(a + b) / 2 for a, b in zip(low, high)]
    radius = sum((b - c) ** 2 for b, c in zip(high, center)) ** 0.5
    return struct.pack('<BBH10f', version, kind, shader, *low, *high, *center, radius)


class Model:
    def __init__(self, path):
        with open(path, 'rb') as handle:
            self.chunks = list(chunks(handle.read()))
        found = dict(self.chunks)
        self.bones = bone_names(found[BONES])
        self.parts = [Part(data) for _, data in chunks(found[CHILDREN])]
        self.pose = rest_pose(found[BONES], found[IKDATA], self.bones)

    def head_share(self, part, triangle):
        head = {i for i, name in enumerate(self.bones) if name in HEAD_BONES}
        total = sum(w for i in triangle for bone, w in part.weights(part.vertices[i]) if bone in head)
        return total / 3

    def is_neck(self, part, triangle):
        to_head = inverse(self.pose['bip01_head'])
        points = [apply(to_head, part.position(part.vertices[i])) for i in triangle]
        return sum(p[0] for p in points) / 3 < NECK_TOP and sum(p[2] for p in points) / 3 < NECK_FRONT


def splice(donor, body):
    """Return the new file contents and a list of (source, texture, triangles) rows."""
    report, parts = [], []
    table = [body.bones.index(name) for name in donor.bones]
    pose = moves(donor, body)
    for label, model, want_head in (('body', body, False), ('donor', donor, True)):
        for part in model.parts:
            if want_head:
                part.keep(lambda t: model.head_share(part, t) > 0.5)
            else:
                part.keep(lambda t: model.head_share(part, t) <= 0.5 or model.is_neck(part, t))
            if not part.triangles:
                continue
            if model is donor:
                if pose:
                    part.transfer(pose)
                part.remap(table)
            report.append((label, part.texture, len(part.triangles)))
            parts.append(part)
    low = [min(c) for c in zip(*(p.bounds()[0] for p in parts))]
    high = [max(c) for c in zip(*(p.bounds()[1] for p in parts))]
    out = []
    for ident, data in body.chunks:
        if ident == LODS:  # a distant-view model would still show the old head
            continue
        if ident == HEADER:
            version, kind, shader = struct.unpack_from('<BBH', data)
            data = header(version, kind, shader, low, high)
        elif ident == CHILDREN:
            data = pack(enumerate(p.build() for p in parts))
        out.append((ident, data))
    return pack(out), report


def main(donor_path, body_path, out_path):
    data, report = splice(Model(donor_path), Model(body_path))
    with open(out_path, 'wb') as handle:
        handle.write(data)
    for source, texture, triangles in report:
        print('%-5s %6d triangles  %s' % (source, triangles, texture))
    Model(out_path)  # the written file must parse again
    print('written', out_path, len(data), 'bytes')


if __name__ == '__main__':
    main(*sys.argv[1:4])
