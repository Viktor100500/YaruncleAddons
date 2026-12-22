from lib import *
A='/tmp/g/addon/gamedata/meshes/'; H="/tmp/g/x/G.A.M.M.A/modpack_addons/Teivaz's Gunslinger Exo Animations Port/gamedata/meshes/anomaly_weapons/hands/wpn_hand_exo.ogf"
bpy.ops.wm.open_mainfile(filepath='/tmp/g/build/anim.blend'); S=bpy.context.scene
ref={}
for o in [x for x in bpy.data.objects if x.type=='ARMATURE']:
    k='h' if 'wpn_hand' in o.name else 'i'
    for f in range(0,226,5): S.frame_set(f); ref[k,f]={b.name:b.matrix.copy() for b in o.pose.bones}
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
import glob
g=sorted(glob.glob(A+'dynamics/yar_meat/*.ogf'))
for k,p,m in(('h',H,A+'anomaly_weapons/hud_hands_animation/yar_meat_hands.omf'),*((('i',g[0],A+'anomaly_weapons/hud_animation/yar_meat_hud_animation.omf'),) if g else ())):
    o=[x for x in ogf(p) if x.type=='ARMATURE'][0]; a=omf(o,m)[0]; print(k,a.name,a.frame_range[:],a.xray.fps); o.animation_data_create(); o.animation_data.action=a; o.animation_data.action_slot=a.slots[0]; e=0
    for f in range(0,226,5):
        S.frame_set(f)
        for b in o.pose.bones: e=max(e,(b.matrix.translation-ref[k,f][b.name].translation).length)
    print(k,'max position error, m',e)
for p in g:
    o=ogf(p); print(os.path.basename(p),[(x.name,len(x.data.vertices),[m.name for m in x.data.materials]) for x in o if x.type=='MESH'])
