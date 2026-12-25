# Renders a hero's head from four sides with the cap at any fit, on the CPU, so a cap can be checked without the game.
#   Blender -b --factory-startup --python tools/hat_check.py -- godot/assets outdir ben=1,1.03,1.1,1.0,0,0.24,0.012
#   HERO=path.glb picks another hero. name=back(0/1),wide,deep,tall,drop,tilt,behind: the numbers map to hat_fit
#   Vector3(wide, tall, deep), hat_tilt and hat_ahead (= -behind) in main.gd HEROES. Always look at all four pictures.
import bpy,sys,math,os
from mathutils import Matrix,Vector
a=sys.argv[sys.argv.index("--")+1:]; root,out=a[0],a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=__import__("os").environ.get("HERO",root+"/ben.glb"))
arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]; arm.data.pose_position="REST"
bpy.context.view_layer.update()
g=lambda n:arm.matrix_world@arm.data.bones[n].head_local
names=[b.name for b in arm.data.bones]; print("BONES",names)
hb,tip,fr=g([n for n in names if n.lower()=="head"][0]),g("head_end"),g("headfront"); print("MARK",hb,tip,fr)
ms=[o for o in bpy.data.objects if o.type=="MESH" and len(o.data.vertices)>500]
vs=[o.matrix_world@v.co for o in ms for v in o.data.vertices]
top=max(v.z for v in vs); print("TOP",top)
for z in range(0,26,2):
    s=[v for v in vs if abs(v.z-(top-z/100))<.01]
    if s: print("SLICE -%dcm x %.3f %.3f y %.3f %.3f"%(z,min(v.x for v in s),max(v.x for v in s),min(v.y for v in s),max(v.y for v in s)))
sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.cycles.device="CPU"; sc.cycles.samples=12; sc.render.threads_mode="FIXED"; sc.render.threads=3
sc.render.resolution_x=sc.render.resolution_y=420
w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.75,.8,.85,1)
c=bpy.data.objects.new("c",bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera=c; c.data.lens=70
t=Vector((hb.x,hb.y,tip.z-.1))

views=dict(front=(0,-1,.05),q=(-.7,-.7,.15),side=(-1,0,.05),back=(0,1,.1))
def shoot(tag):
    for n,d in views.items():
        c.location=t+Vector(d).normalized()*.95; c.rotation_euler=(t-c.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=out+"/"+tag+"_"+n+".png"; bpy.ops.render.render(write_still=True)
shoot("bare")
bpy.ops.import_scene.gltf(filepath=root+"/snapback.glb"); new=list(bpy.context.selected_objects); base={o:o.matrix_world.copy() for o in new if o.parent is None}
def put(back,fit,drop,tilt,zoff):
    sx,sy,sz=fit
    pos=Vector((hb.x,(hb.y+fr.y)/2+zoff,tip.z-.088-drop))
    M=Matrix.Translation(pos)@Matrix.Rotation(math.pi*back,4,'Z')@Matrix.Rotation(tilt,4,'X')@Matrix.Diagonal((sx,sy,sz,1))
    for o,m in base.items(): o.matrix_world=M@m
for v in a[2:]:
    tag,x=v.split("="); x=[float(q) for q in x.split(",")]
    put(int(x[0]),x[1:4],*x[4:7]); shoot(tag)
