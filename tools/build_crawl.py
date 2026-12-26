"""Author four looping, rifle-ready crawl cycles using the local actor rig.

Input is the winning GAMMA smart-cover OMF. Only the 47-bone partition
and a single prone reference posture are needed. The output is a separate
motion bank, never a replacement for any of the stock animation files.
"""
import argparse
from math import cos, sin, pi
from pathlib import Path
import struct
import zlib
import numpy as np
from splice_ogf import chunks, pack

FRAMES = 42
REFERENCE = b'loophole_9_attack_idle_0'
BANK = 'meshes/actors/modded_stalker_animations/trio_crawl.omf'
# Order from the stalker rig. The hand, finger, jaw and eye locals stay put.
PARENT = {1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 2, 8: 7, 9: 8, 10: 9,
          11: 2, 12: 11, 13: 12, 14: 13, 15: 14,
          20: 14, 21: 20, 22: 21, 23: 22, 33: 14, 34: 33, 35: 34, 36: 35}


def read_partition(data):
    version, parts = struct.unpack_from('<HH', data)
    assert version in (3, 4) and parts == 3
    names, offset = {}, 4
    for i in range(parts):
        offset = data.index(0, offset) + 1
        count, = struct.unpack_from('<H', data, offset)
        offset += 2
        for _ in range(count):
            end = data.index(0, offset)
            key, = struct.unpack_from('<I', data, end + 1)
            names[key] = data[offset:end].lower()
            offset = end + 5
    assert sorted(names) == list(range(47))
    assert [names[i] for i in (0, 2, 3, 8, 11, 14, 15, 22, 35)] == [
        b'root_stalker', b'bip01_pelvis', b'bip01_l_thigh', b'bip01_r_calf',
        b'bip01_spine', b'bip01_neck', b'bip01_head', b'bip01_l_forearm', b'bip01_r_forearm']
    return struct.pack('<H', 3) + data[2:offset]


def decode(data):
    pos = data.index(0) + 1
    frames, = struct.unpack_from('<I', data, pos)
    pos += 4
    rotations, offsets = [], []
    for i in range(47):
        flags = data[pos]
        pos += 1
        single = bool(flags & 2)
        pos += 0 if single else 4
        q = np.frombuffer(data, '<i2', (1 if single else frames)*4, pos).reshape(-1, 4)
        pos += q.size*2
        rotations.append(q / np.linalg.norm(q, axis=1, keepdims=True))
        if flags & 1:
            pos += 4
            keys = np.frombuffer(data, '<i2' if flags & 4 else 'i1', frames*3, pos).reshape(-1, 3)
            pos += keys.nbytes
            offset = keys * np.frombuffer(data, '<f4', 3, pos) + np.frombuffer(data, '<f4', 3, pos+12)
            pos += 24
        else:
            offset = np.frombuffer(data, '<f4', 3, pos).reshape(1, 3)
            pos += 12
        offsets.append(offset)
    assert pos == len(data)
    return rotations, offsets


def matrix(q):
    x, y, z, w = q
    return np.array([[1-2*(y*y+z*z), 2*(x*y+w*z), 2*(x*z-w*y)],
                     [2*(x*y-w*z), 1-2*(x*x+z*z), 2*(y*z+w*x)],
                     [2*(x*z+w*y), 2*(y*z-w*x), 1-2*(x*x+y*y)]])


def quat(m):
    # Largest eigenvector, in X-Ray's transposed rotation convention.
    a, b, c = m.diagonal()
    x, y, z = m[1, 2]-m[2, 1], m[2, 0]-m[0, 2], m[0, 1]-m[1, 0]
    d, e, f = m[0, 1]+m[1, 0], m[0, 2]+m[2, 0], m[1, 2]+m[2, 1]
    q = np.linalg.eigh([[a-b-c,d,e,x], [d,b-a-c,f,y], [e,f,c-a-b,z], [x,y,z,a+b+c]])[1][:,-1]
    assert np.max(abs(matrix(q)-m)) < 1e-6
    return q


def yaw(t):
    return np.array([[cos(t),0,sin(t)], [0,1,0], [-sin(t),0,cos(t)]])


def roll(t):
    return np.array([[cos(t),-sin(t),0], [sin(t),cos(t),0], [0,0,1]])


def frames(rot, pos, direction):
    rest = {0: matrix(rot[0])}
    for i, parent in PARENT.items():
        rest[i] = rest[parent] @ matrix(rot[i])
    side = {'left': -1, 'right': 1}.get(direction, 0)
    for j in range(FRAMES):
        t = 2*pi*j/FRAMES * (-1 if direction == 'back' else 1)
        swing = sin(t)
        # Alternating outward knee recovery, with opposite shin rotation
        # to tuck the boot back towards the hip. Weight follows the braced
        # elbow. Counter-rotate the shoulders to keep the rifle on target.
        angles = {2: yaw(.16*swing) @ roll(.045*cos(t)),
                  11: yaw(-.074*swing) @ roll(-.04*cos(t)),
                  14: yaw(-.105*swing) @ roll(.054*cos(t)),
                  15: yaw(-.038*swing)}
        for sign, thigh in [(-1, 3), (1, 7)]:
            tuck = (.5+.5*sign*swing)**1.45
            angles[thigh] = yaw(-sign*(.07+.85*tuck) - side*.19*cos(t)) @ roll(sign*.045*tuck)
            angles[thigh+1] = yaw(sign*(.07+.65*tuck) - side*.33*cos(t))
            angles[thigh+2] = yaw(sign*.25*tuck)
        # Advance one shoulder while the opposite knee pushes.
        for sign, arm in [(-1, 21), (1, 34)]:
            angles[arm] = yaw(-.14*swing+side*.11*cos(t)) @ roll(-.07*cos(t))
            angles[arm+1] = yaw(-.06*swing) @ roll(-.09*cos(t))
            angles[arm+2] = angles[14]
        qs, ts = rot.copy(), pos.copy()
        world = {0: rest[0]}
        for i, parent in PARENT.items():
            if i in angles:
                world[i] = angles[i] @ rest[i]
                qs[i] = quat(world[parent].T @ world[i])
            else:
                world[i] = world[parent] @ matrix(rot[i])
        ts[2] += rest[1].T @ np.array([.044*cos(t)+side*.038*sin(2*t), .015+.012*cos(2*t), .035*sin(2*t)])
        yield qs, ts


def crc(data):
    return struct.pack('<I', zlib.crc32(data)) + data


def encode(direction, rot, pos):
    keys, trans = map(np.array, zip(*frames(rot, pos, direction)))
    out = bytearray(b'trio_crawl_' + direction.encode() + b'\0' + struct.pack('<I', FRAMES))
    for i in range(47):
        q = keys[:,i]
        for j in range(1, FRAMES):
            if q[j] @ q[j-1] < 0:
                q[j] *= -1
        static = np.ptp(q, axis=0).max()<1e-6
        out.append((2 if static else 0) | (1 if i==2 else 0))
        data = np.rint(q*32767).astype('<i2').tobytes()
        out.extend(data[:8] if static else crc(data))
        t = trans[:,i]
        if i==2:
            center = t.mean(axis=0)
            scale = np.maximum(abs(t-center).max(axis=0)/127, 1e-8)
            out.extend(crc(np.rint((t-center)/scale).astype('i1').tobytes()))
            out.extend(struct.pack('<6f', *scale, *center))
        else:
            out.extend(struct.pack('<3f', *t[0]))
    decode(out)
    return bytes(out)


def build(bank):
    source = dict(chunks(bank))
    ref, = [b for i,b in chunks(source[14]) if i and b.startswith(REFERENCE+b'\0')]
    rotation, position = decode(ref)
    rot, pos = (np.array([k[0] for k in values], dtype=float) for values in (rotation, position))
    directions = ['fwd','back','left','right']
    metadata = read_partition(source[15]) + struct.pack('<H', len(directions))
    motions = [(0, struct.pack('<I', len(directions)))]
    for i,direction in enumerate(directions):
        motion = encode(direction, rot, pos)
        motions.append((i+1,motion))
        metadata += motion.split(b'\0',1)[0]+b'\0'+struct.pack('<IHH4f',0,65535,i,1,1,6,6)
    return pack([(14,pack(motions)),(15,metadata)])


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('source', type=Path)
    p.add_argument('out', type=Path)
    args = p.parse_args()
    data = build(args.source.read_bytes())
    target = args.out/BANK
    target.parent.mkdir(exist_ok=True, parents=True)
    target.write_bytes(data)
    print(target, len(data))
