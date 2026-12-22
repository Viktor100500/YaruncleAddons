from lib import *
O='/tmp/g/addon/gamedata/'
def sel(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
if sys.argv[1]=='omf':
    bpy.ops.wm.open_mainfile(filepath='/tmp/g/build/anim.blend')
    A=[o for o in bpy.data.objects if o.type=='ARMATURE']
    for o in A:
        hand='wpn_hand' in o.name; act='yar_eat_meat_hands' if hand else 'yar_eat_meat'; d=O+'meshes/anomaly_weapons/'+('hud_hands_animation/' if hand else 'hud_animation/'); os.makedirs(d,exist_ok=True)
        print(o.name,[(c.name,len(c.bones)) for c in o.data.collections_all],[m.name for m in o.xray.motions_collection])
        c=o.data.collections.new('default')
        for b in o.data.bones: c.assign(b)
        o.xray.motions_collection.clear(); m=o.xray.motions_collection.add(); m.name=act; sel(o)
        print(bpy.ops.xray_export.omf_file(filepath=d+('yar_meat_hands.omf' if hand else 'yar_meat_hud_animation.omf'),export_mode='OVERWRITE',export_motions=True,export_bone_parts=True,fmt_ver='cscop',high_quality=True))
else:
    for T in sys.argv[2:]:
        bpy.ops.wm.open_mainfile(filepath=f'/tmp/g/build/{T}_asm.blend')
        for o in list(bpy.data.objects):
            if 'wpn_hand' in o.name: bpy.data.objects.remove(o)
        arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; arm.animation_data_clear()
        for p in arm.pose.bones: p.location=(0,0,0); p.rotation_quaternion=(1,0,0,0)
        for m in bpy.data.materials:
            if m.name.startswith('usable_items') and m.node_tree:
                for n in m.node_tree.nodes:
                    if n.type=='TEX_IMAGE': n.name=m.name.split('.')[0]
        arm.xray.motions_collection.clear(); sel(arm)
        d=O+'meshes/dynamics/yar_meat/'; print(T,bpy.ops.xray_export.ogf_file(filepath=d+f'yar_meat_{T}_hud.ogf',texture_name_from_image_path=False,export_motions=False,fmt_version='cscop',use_export_paths=False,hq_export=False))
