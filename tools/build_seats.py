"""Align installed GAMMA actor motions with the physical seat, in metres."""
import struct
import sys
from pathlib import Path
import numpy as np
from build_crawl import chunks, pack, read_partition, decode, crc, matrix, quat, yaw

# Anchor in front of the seat, avoiding collision with the physical prop.
# Key, root depth, height correction for cushion/rim.
SEATS = {'seat': (.68, 0.), 'sofa': (.68, -.10), 'wc': (.68, .15)}
SOURCES = ['in_1','idle_1','out_1','idle_rnd_1','idle_rnd_3']
for family in ['drink','eat','guitar']:
    for phase in ['in_1','in_2','idle_1' if family=='guitar' else 'idle_rnd_2','out_1','out_2']:
        SOURCES.append(family+'_'+phase)


def align(data, suffix, name, depth, height):
    """Change just the root. Preserve the original timing and local joint curves."""
    rs,ts=decode(data)
    start=data.index(0)+1
    n,=struct.unpack_from('<I',data,start)
    flags=data[start+4]
    end=start+5+(8 if flags&2 else 4+8*n)+(28+n*(6 if flags&4 else 3) if flags&1 else 12)
    r=np.broadcast_to(rs[0],(n,4)).copy()
    t=np.broadcast_to(ts[0],(n,3)).astype(float).copy()
    if suffix=='in_1':
        # Native approach turns 180 degrees before sitting. End facing +Z.
        turn=yaw(np.pi)
        r=np.array([quat(turn@matrix(q)) for q in r])
        t=t@turn.T
        t[:,2]+=0.5
    t[:,2]-=depth
    if suffix in ('in_1','out_1'):
        f=np.linspace(0,1,n)
        if suffix=='out_1': f=1-f
        t[:,1]+=height*f*f*(3-2*f)
    else:
        t[:,1]+=height
    for i in range(1,n):
        if r[i]@r[i-1]<0: r[i]*=-1
    mid=(t.max(0)+t.min(0))/2
    scale=np.maximum(np.abs(t-mid).max(0)/32767,1e-9)
    out=(name+b'\0'+struct.pack('<IB',n,5)+crc(np.rint(r*32767).astype('<i2').tobytes())
         +crc(np.rint((t-mid)/scale).astype('<i2').tobytes())+struct.pack('<6f',*scale,*mid)+data[end:])
    decode(out)
    return out


def build(path):
    src=dict(chunks(path.read_bytes()))
    clips={data.split(b'\0',1)[0]:data for i,data in chunks(src[14]) if i}
    total=len(SEATS)*len(SOURCES)
    meta=read_partition(src[15])+struct.pack('<H',total)
    records=[(0,struct.pack('<I',total))]
    for seat,(depth,height) in SEATS.items():
        for suffix in SOURCES:
            key=('animpoint_sit_normal_'+suffix).encode()
            name=('ya_'+seat+'_'+suffix).encode()
            params=src[15].index(key+b'\0')+len(key)+1
            flags,part,_,speed,power,accrue,falloff=struct.unpack_from('<IHH4f',src[15],params)
            assert part==65535 and flags==2
            meta+=name+b'\0'+struct.pack('<IHH4f',flags,part,len(records)-1,speed,power,accrue,falloff)
            records.append((len(records),align(clips[key],suffix,name,depth,height)))
    return pack([(14,pack(records)),(15,meta)])


if __name__=='__main__':
    target=Path('gamedata/meshes/actors/modded_stalker_animations/trio_seats.omf')
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_bytes(build(Path(sys.argv[1])))
    print(target,target.stat().st_size)
