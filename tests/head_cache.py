"""A shared rest pose cannot reuse donor indices across different bone orders."""
from pathlib import Path
from unittest.mock import patch
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import build_heads as heads
import splice_ogf as ogf

class Part:
    texture = 'body'
    triangles = [(0, 0, 0)]
    def __init__(self): self.indices = []
    def keep(self, predicate): pass
    def bounds(self): return [0, 0, 0], [1, 1, 1]
    def remap(self, table): self.indices = table
    def build(self): return bytes(self.indices)

class Body:
    def __init__(self, order):
        self.bones = order
        self.parts = [Part()]
        self.chunks = [(ogf.BONES, repr(order).encode()), (ogf.IKDATA, b'same pose'), (ogf.CHILDREN, b'')]
    def head_share(self, *args): return 0
    def is_neck(self, *args): return False

class Source:
    def find(self, visual): return visual

cache = {}
donor = Body(['head', 'root'])
with patch.object(ogf, 'Model', side_effect=lambda v: Body(['head','root'] if v == 'a' else ['root','head'])), patch.object(ogf, 'moves', return_value=None):
    a, _, _ = heads.build(Source(), 'a', [('face', [Part()], donor)], cache)
    b, _, _ = heads.build(Source(), 'b', [('face', [Part()], donor)], cache)
    heads.build(Source(), 'a', [('face', [Part()], donor)], cache)
assert len(cache) == 2
assert dict(ogf.chunks(dict(ogf.chunks(a))[ogf.CHILDREN]))[1] == bytes([0, 1])
assert dict(ogf.chunks(dict(ogf.chunks(b))[ogf.CHILDREN]))[1] == bytes([1, 0])
print('PASS head_cache: shared IKDATA, different bone order, cache reuse')

class FailingPart(Part):
    fail_once = True
    def remap(self, table):
        if FailingPart.fail_once:
            FailingPart.fail_once = False
            raise ValueError('missing donor bone')
        super().remap(table)

partial = {}
with patch.object(ogf, 'Model', side_effect=lambda v: Body(['head','root'])), patch.object(ogf, 'moves', return_value=None):
    donors = [('face', [Part(), FailingPart()], donor)]
    try:
        heads.build(Source(), 'a', donors, partial)
    except ValueError:
        pass
    else:
        raise AssertionError('expected failed remap')
    assert not partial, 'failed remap must not publish a partial cache'
    result, _, _ = heads.build(Source(), 'a', donors, partial)
    assert len(list(ogf.chunks(dict(ogf.chunks(result))[ogf.CHILDREN]))) == 3
print('PASS head_cache: failed remap leaves no partial cache; next body complete')
