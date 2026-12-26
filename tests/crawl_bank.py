"""Validate every key in the private crawl bank. Run with its gamedata path."""
from pathlib import Path
import struct
import sys
import zlib

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from build_crawl import BANK, FRAMES, PARENT, decode, matrix, read_partition
from splice_ogf import chunks


def validate_keys(data):
    off = data.index(0) + 1
    assert struct.unpack_from("<I", data, off)[0] == FRAMES
    off += 4

    def crc(offset, size):
        expected, = struct.unpack_from("<I", data, offset)
        end = offset + 4 + size
        assert zlib.crc32(data[offset + 4:end]) == expected
        return end

    for i in range(47):
        flags = data[off]
        assert flags in (0, 1, 2)
        off += 1
        off = off + 8 if flags & 2 else crc(off, 8 * FRAMES)
        if flags & 1:
            assert i == 2
            off = crc(off, 3 * FRAMES) + 24
        else:
            off += 12
    assert off == len(data)


def pose(data):
    qs, ts = decode(data)
    pos, rot = {}, {}
    for bone in [0] + list(PARENT):
        r = np.array([matrix(v) for v in qs[bone]])
        if not bone:
            pos[0], rot[0] = ts[0], r
        else:
            parent = PARENT[bone]
            pos[bone] = pos[parent] + (rot[parent] @ ts[bone][..., None]).squeeze(-1)
            rot[bone] = rot[parent] @ r
    for b in (2, 4, 5, 6, 8, 9, 10, 15, 22, 23, 35, 36):
        xyz = pos[b]
        assert np.isfinite(xyz).all() and xyz[:, 1].min() > 0
        # Last to first matters as much as ordinary frames.
        assert np.linalg.norm(np.roll(xyz, -1, axis=0) - xyz, axis=1).max() < .060
    assert pos[2][:, 1].max() < .18 and pos[15][:, 1].max() < .4
    assert np.ptp(pos[4][:, 2]) > .1 and np.ptp(pos[8][:, 2]) > .1
    # Remove the forward displacement of the pelvis before measuring
    # opposing leg movement. Peaks should be half a cycle apart.
    knees = [(pos[i] - pos[2])[:, 2] for i in (4, 8)]
    assert np.corrcoef(*knees)[0, 1] < -.70
    assert abs(abs(knees[0].argmax() - knees[1].argmax()) - FRAMES / 2) <= 2
    return pos


def validate(path):
    data = dict(chunks(path.read_bytes()))
    meta = data[15]
    off = len(read_partition(meta))
    assert struct.unpack_from("<H", meta)[0] == 3 and struct.unpack_from("<H", meta, off)[0] == 4
    off += 2
    motions = dict(chunks(data[14]))
    assert len(motions) == 5 and motions[0] == struct.pack("<I", 4)
    poses = {}
    for index, direction in enumerate(("fwd", "back", "left", "right")):
        motion = motions[index + 1]
        name = ("trio_crawl_" + direction).encode() + b"\0"
        assert meta[off:].startswith(name) and motion.startswith(name)
        off += len(name)
        flags, part, number, speed, power, rise, fall = struct.unpack_from("<IHH4f", meta, off)
        off += 24
        assert flags == 0 and part == 0xffff and number == index
        assert speed == power == 1 and rise > 0 and fall > 0
        validate_keys(motion)
        poses[direction] = pose(motion)
    assert off == len(meta)
    assert np.allclose(poses["fwd"][4][1:], poses["back"][4][:0:-1], atol=.001)
    assert np.abs(poses["left"][5] - poses["right"][5]).max() > .20


if __name__ == "__main__":
    validate(Path(sys.argv[1]) / BANK)
    print("PASS four prone loops, 47-bone partition, CRC, 168 frames and joint trajectories")
