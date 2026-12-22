# args: item.ogf item.omf item_motion hands.omf hands_motion hudfov px py pz pitch out nframes [speed]
from lib import *
import math,mathutils,subprocess
from PIL import Image
a=sys.argv[1:]; H="/tmp/g/x/G.A.M.M.A/modpack_addons/Teivaz's Gunslinger Exo Animations Port/gamedata/meshes/anomaly_weapons/hands/wpn_hand_exo.ogf"
def pick(acts,n):
    for x in acts:
        if x.name==n or x.name.startswith(n): return x
    print('available',[x.name for x in acts]); return acts[0]
def load(p,om,mn):
    o=ogf(p); arm=[x for x in o if x.type=='ARMATURE'][0]
    act=pick(omf(arm,om),mn); arm.animation_data_create(); arm.animation_data.action=act
    if hasattr(arm.animation_data,'action_slot') and act.slots: arm.animation_data.action_slot=act.slots[0]
    return o,arm,act
ho,harm,hact=load(H,a[3],a[4]); io,iarm,iact=load(a[0],a[1],a[2])
print('len',hact.frame_range[:],iact.frame_range[:],hact.xray.speed,iact.xray.speed)
# item follows lead_gun
iarm.parent=harm
print('rest lead_gun',harm.data.bones['lead_gun'].matrix_local, 'rest wpn_body',iarm.data.bones[0].matrix_local)
px,py,pz,pitch=map(float,a[6:10])
harm.location=(px,pz,py); harm.rotation_euler=(math.radians(-pitch),0,0)
for m in bpy.data.materials:
    img=None
    p='/tmp/g/tex/'+m.name.split('.')[0].replace('\\','/')+'.dds'
    m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
    out=nt.nodes.new('ShaderNodeOutputMaterial'); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); b.inputs['Roughness'].default_value=.6
    if os.path.exists(p):
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(p); nt.links.new(t.outputs[0],b.inputs[0])
    else: print('no tex',m.name)
    nt.links.new(b.outputs[0],out.inputs[0])
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); S=bpy.context.scene; S.collection.objects.link(co); S.camera=co
co.rotation_euler=(math.pi/2,0,0); cam.sensor_fit='VERTICAL'; cam.angle=math.radians(75*float(a[5])); cam.clip_start=.01
l=bpy.data.lights.new('s','SUN'); l.energy=3; lo=bpy.data.objects.new('s',l); lo.rotation_euler=(.6,.4,0); S.collection.objects.link(lo)
w=S.world or bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.35,.38,.36,1)
S.render.engine='CYCLES'; S.cycles.samples=8; S.cycles.use_denoising=False; S.cycles.max_bounces=2; S.render.resolution_x=480; S.render.resolution_y=270; S.render.use_persistent_data=True; S.render.image_settings.file_format='JPEG'
n=int(a[11]); e=hact.frame_range[1]; ims=[]
for i in range(n):
    f=int(e*i/(n-1)); S.frame_set(f)
    if i==n//2: print('mid lead_gun',(harm.matrix_world@harm.pose.bones['lead_gun'].matrix).translation, 'item',iarm.matrix_world.translation)
    S.render.filepath=f'{a[10]}_{f:04d}.jpg'; bpy.ops.render.render(write_still=True); ims.append((f,S.render.filepath))
W=4; sh=Image.new('RGB',(480*W,270*((n+W-1)//W)))
from PIL import ImageDraw
for i,(f,p) in enumerate(ims):
    im=Image.open(p); ImageDraw.Draw(im).text((8,8),str(f),fill='yellow'); sh.paste(im,(480*(i%W),270*(i//W)))
sh.save(a[10]+'_sheet.jpg',quality=85)
