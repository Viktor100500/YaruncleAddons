import sys,bpy,os
sys.path.insert(0,'/tmp/g/bl/addons')
import addon_utils
addon_utils.enable('io_scene_xray',default_set=True)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def ogf(p):
    a=set(bpy.data.objects); bpy.ops.xray_import.ogf(directory=os.path.dirname(p)+'/',files=[{'name':os.path.basename(p)}])
    return [o for o in bpy.data.objects if o not in a]
def omf(arm,p):
    a=set(bpy.data.actions); bpy.context.view_layer.objects.active=arm; arm.select_set(True)
    bpy.ops.xray_import.omf(directory=os.path.dirname(p)+'/',files=[{'name':os.path.basename(p)}])
    return [x for x in bpy.data.actions if x not in a]
