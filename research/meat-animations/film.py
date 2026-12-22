# args: mode(old|new) type out step samples  -> jpg frames
from lib import *
import math
mode,T,out,step,smp=sys.argv[1:6]; frames=[int(x) for x in sys.argv[6].split(',')] if len(sys.argv)>6 else None
if mode=='new':
    bpy.ops.wm.open_mainfile(filepath=f'/tmp/g/build/{T}_asm.blend')
else:
    G='/tmp/g/en3/main/gamedata/meshes/'; H="/tmp/g/x/G.A.M.M.A/modpack_addons/Teivaz's Gunslinger Exo Animations Port/gamedata/meshes/anomaly_weapons/hands/wpn_hand_exo.ogf"
    for p,m in((H,'anomaly_weapons/hud_hands_animation/liz_plate.omf'),(G+f'dynamics/liz/liz_plate_{T}_hud.ogf','anomaly_weapons/hud_animation/liz_plate_hud_animation.omf')):
        A=ogf(p); o=[x for x in A if x.type=='ARMATURE'][0]; a=omf(o,G+m)[0]; o.animation_data_create(); o.animation_data.action=a; o.animation_data.action_slot=a.slots[0]
S=bpy.context.scene; import mathutils
def shade(m):
    m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0],o.inputs[0]); n=m.name.split('.')[0]; b.inputs['Roughness'].default_value=.55
    nrm=None
    if 'yar_meat' in n:
        k=n.split('\\')[-1]; t,q=k.rsplit('_',1); p=f'/tmp/g/build/{k}_d.png'; nrm=f'/tmp/g/build/{t}_{"fn" if q=="food" else "tn"}.png'; b.inputs['Roughness'].default_value=.38 if q=='food' else .42
    else: p='/tmp/g/tex/'+n.replace('\\','/')+'.dds'
    if os.path.exists(p):
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(p); nt.links.new(t.outputs[0],b.inputs[0])
    else: b.inputs[0].default_value=(.035,.032,.024,1) if 'glove' in n else (.06,.065,.045,1); b.inputs['Roughness'].default_value=.8
    if 'fork' in n: b.inputs['Metallic'].default_value=.6
    if nrm:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(nrm); t.image.colorspace_settings.name='Non-Color'; q=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0],q.inputs[1]); nt.links.new(q.outputs[0],b.inputs['Normal'])
for m in bpy.data.materials: shade(m)
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); S.collection.objects.link(co); S.camera=co; co.location=(0,.005,0); co.rotation_euler=(math.pi/2,0,0); cam.sensor_fit='VERTICAL'; cam.angle=math.radians(45); cam.clip_start=.01
l=bpy.data.lights.new('s','SUN'); l.energy=2.6; l.angle=.15; l.color=(1,.93,.82); lo=bpy.data.objects.new('s',l); lo.rotation_euler=(.75,.5,0); S.collection.objects.link(lo)
w=S.world or bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.34,.37,.36,1); bg.inputs[1].default_value=.9
S.view_settings.view_transform='Standard'
S.render.engine='CYCLES'; S.cycles.samples=int(smp); S.cycles.use_denoising=False; S.cycles.max_bounces=3; S.render.resolution_x,S.render.resolution_y=800,450; S.render.use_persistent_data=True; S.render.image_settings.file_format='JPEG'; S.render.image_settings.quality=93; S.cycles.seed=1
if os.environ.get('THR'): S.render.threads_mode='FIXED'; S.render.threads=int(os.environ['THR'])
for f in frames or range(0,226,int(step)):
    S.frame_set(f); S.render.filepath=f'{out}_{f:04d}.jpg'; bpy.ops.render.render(write_still=True)
