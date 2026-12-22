# assemble <type>: skeleton+fork+tin+food, bake textures, export ogf ; args type
from lib import *
import time
T=sys.argv[1]; BK='nobake' not in sys.argv
bpy.ops.wm.open_mainfile(filepath='/tmp/g/build/anim.blend')
O='/tmp/g/addon/gamedata/'; TX=O+'textures/usable_items/yar_meat/'; MS=O+'meshes/dynamics/yar_meat/'
for d in(TX,MS): os.makedirs(d,exist_ok=True)
with bpy.data.libraries.load(f'/tmp/g/build/{T}.blend') as (s,d): d.objects=s.objects
new=[o for o in d.objects if o and o.type=='MESH']
S=bpy.context.scene
for o in new: S.collection.objects.link(o)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE' and 'liz_plate' in o.name][0]
bpy.context.view_layer.update()
G={0:'wpn_body',1:'d_food1',2:'d_food2',9:'d_meat'}
def sel(L):
    bpy.ops.object.select_all(action='DESELECT')
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active=L[0]
for o in new:
    g=o.vertex_groups.new(name=G[o['grp']]); g.add(range(len(o.data.vertices)),1,'REPLACE')
tin=[o for o in new if o.name.startswith('tin')][0]; food=[o for o in new if o is not tin]
# object coordinates must stay per-scene for baking: apply transforms first
sel(food); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); 
for o in food:
    while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
bpy.ops.object.join(); food=bpy.context.view_layer.objects.active; food.data.uv_layers.new(name='UVMap')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.2,island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
if BK:
    for o in bpy.data.objects: o.hide_render=o not in(food,tin)
    S.render.engine='CYCLES'; S.render.bake.margin=6
    img={}
    def bake(ob,k,t,smp,size,**kw):
        im=bpy.data.images.new(k,*size,alpha=False); img[k]=im
        if t in('NORMAL','AO'): im.colorspace_settings.name='Non-Color'
        for sl in ob.material_slots:
            nt=sl.material.node_tree; n=nt.nodes.new('ShaderNodeTexImage'); n.image=im; nt.nodes.active=n; n.select=True
        S.cycles.samples=smp; sel([ob]); bpy.ops.object.bake(type=t,**kw); im.filepath_raw=f'/tmp/g/build/{T}_{k}.png'; im.file_format='PNG'; im.save()
    t0=time.time()
    bake(food,'fc','DIFFUSE',2,(1024,1024),pass_filter={'COLOR'}); bake(food,'fn','NORMAL',2,(1024,1024)); bake(food,'fa','AO',16,(1024,1024)); bake(tin,'ta','AO',16,(1024,256)); print('bake',time.time()-t0)
def xm(n,tex):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.new(n,4,4); t.image.filepath=tex; t.image.source='FILE'; nt.links.new(t.outputs[0],nt.nodes['Principled BSDF'].inputs[0]); m.xray.eshader='models\\model'; m.xray.cshader='default'; m.xray.gamemtl='default_object'; return m
for ob,k in((food,'food'),(tin,'tin')):
    ob.data.materials.clear(); m=xm(f'usable_items\\yar_meat\\{T}_{k}',''); ob.data.materials.append(m)
    for p in ob.data.polygons: p.material_index=0
    ob.name=f'{T}_{k}'; ob.parent=arm; ob.modifiers.new('a','ARMATURE').object=arm; ob.hide_render=False
for o in bpy.data.objects: o.hide_render=False
arm.name=f'yar_meat_{T}_hud'; arm.xray.motionrefs_collection.clear(); r=arm.xray.motionrefs_collection.add(); r.name='anomaly_weapons\\hud_animation\\yar_meat_hud_animation'
bpy.ops.wm.save_as_mainfile(filepath=f'/tmp/g/build/{T}_asm.blend'); print(T,'assembled')
