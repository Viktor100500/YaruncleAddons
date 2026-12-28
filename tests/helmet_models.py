"""Check every generated outfit model against its catalog and for broken geometry.
Usage: python3 tests/helmet_models.py /path/to/generated/gamedata
"""
import math
from multiprocessing import Pool
from pathlib import Path
import re
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import splice_ogf as ogf


def check(job):
    path, count = job
    model = ogf.Model(str(path))
    assert len(model.parts) == count, (path.name, len(model.parts), count)
    for part in model.parts:
        assert part.triangles and len(part.vertices) < 65536, path.name
        assert max(map(max, part.triangles)) < len(part.vertices), path.name
        # The game's own models have weights a little below zero.
        start = 0 if part.links == 1 else part.links
        for vertex in part.vertices:
            assert all(map(math.isfinite, vertex[:start + 6])) and all(map(math.isfinite, vertex[-3:])), path.name
            weights = part.weights(vertex)
            assert abs(sum(w for _, w in weights) - 1) < 1e-3, (path.name, weights)
            assert all(0 <= bone < len(model.bones) and w > -.05 for bone, w in weights), (path.name, weights)
    return len(model.parts), sum(len(p.triangles) for p in model.parts)


if __name__ == '__main__':
    root = Path(sys.argv[1])
    catalog = (root / 'scripts/trio_head_data.script').read_text()
    suits = re.findall(r'\["model"\]="trio_head\\\\([^"]+)".*?\["parts"\]=(\d+)', catalog)
    assert suits and len(suits) == catalog.count('["model"]')
    with Pool() as pool:
        done = pool.map(check, [(root / 'meshes/trio_head' / (name + '.ogf'), int(n)) for name, n in suits], chunksize=4)
    print('PASS', len(done), 'models: parts as in the catalog, finite geometry, weights; up to',
          max(n for n, _ in done), 'parts and', max(t for _, t in done), 'triangles')
