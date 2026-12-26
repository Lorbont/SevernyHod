"""Blender 4.5: generate the editable character and export Godot's skinned GLB.
Run from the project root: blender -b --factory-startup --python tools/character/railworker.py
Dimensions below are metres in game space, facing -Z, Y up. Right hand is +X.
"""
import bpy
import bmesh
import math
from math import sin, cos, pi, radians, tau, sqrt
from pathlib import Path
from mathutils import Vector, Quaternion, Matrix

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent
OUT = PROJECT / 'src' / 'player'
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0

def world(p):
    return Vector((p[0], -p[2], p[1]))

def activate(o):
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = o
    o.select_set(True)

arm = bpy.data.armatures.new('CrewSkeleton')
rig = bpy.data.objects.new('RailWorker', arm)
scene.collection.objects.link(rig)
activate(rig)
arm.display_type = 'OCTAHEDRAL'
bpy.ops.object.mode_set(mode='EDIT')
def bone(name, a, b, parent=None):
    item = arm.edit_bones.new(name)
    item.head = world(a)
    item.tail = world(b)
    if parent:
        item.parent = arm.edit_bones[parent]
        item.use_connect = (item.head-item.parent.tail).length < 0.00001
    return item

bone('Root',(0,0,0),(0,.15,0))
bone('Hips',(0,.891,0),(0,1.005,0),'Root')
bone('Spine',(0,1.005,0),(0,1.175,0),'Hips')
bone('Chest',(0,1.175,0),(0,1.302,0),'Spine')
bone('UpperChest',(0,1.302,0),(0,1.422,0),'Chest')
bone('Neck',(0,1.422,0),(0,1.515,-.012),'UpperChest')
bone('Head',(0,1.515,-.012),(0,1.79,-.014),'Neck')
bone('Jaw',(0,1.592,-.046),(0,1.538,-.129),'Head')
sides = [(-1,'L'), (1,'R')]
digits = ['Index','Middle','Ring','Little']
for sign, side in sides:
    a = (.218*sign,1.339,0)
    b = (.312*sign,1.072,.022)
    c = (.345*sign,.834,-.041)
    d = (.348*sign,.743,-.066)
    bone('Clavicle_'+side,(.033*sign,1.363,0),a,'UpperChest')
    bone('UpperArm_'+side,a,b,'Clavicle_'+side)
    bone('Forearm_'+side,b,c,'UpperArm_'+side)
    bone('Hand_'+side,c,d,'Forearm_'+side)
    for j,digit in enumerate(digits):
        z=-.115+.034*j
        p=Vector((.35*sign,.742,z))
        n='Hand_'+side
        for k,dy in enumerate([.043,.032,.024]):
            q=p+Vector(([-.004,-.013,-.019][k]*sign,-dy*[.94,1,.95,.79][j],.004))
            key=digit+str(k+1)+'_'+side
            bone(key,p,q,n)
            p,n=q,key
    p=Vector((.32*sign,.792,-.094))
    n='Hand_'+side
    for k,(x,y,z) in enumerate([(.297,.767,-.127),(.298,.731,-.145),(.301,.706,-.147)]):
        key='Thumb'+str(k+1)+'_'+side
        q=Vector((x*sign,y,z))
        bone(key,p,q,n)
        p,n=q,key
    bone('Thigh_'+side,(.099*sign,.886,0),(.129*sign,.474,-.03),'Hips')
    bone('Shin_'+side,(.129*sign,.474,-.03),(.147*sign,.118,.004),'Thigh_'+side)
    bone('Foot_'+side,(.147*sign,.118,.004),(.147*sign,.055,-.132),'Shin_'+side)
    bone('Toes_'+side,(.147*sign,.055,-.132),(.147*sign,.043,-.208),'Foot_'+side)
    bone('Eye_'+side,(.046*sign,1.659,-.129),(.046*sign,1.659,-.152),'Head')
bpy.ops.object.mode_set(mode='OBJECT')

palette = {
    'Jacket':'495d7b','Cuff':'556d8c','Yoke':'394d67','Pants':'2b3040','Hem':'373d4f',
    'Leather':'5e3626','Strap':'72402a','Glove':'834931','Palm':'68351f','Boot':'4e3026',
    'Sole':'30201c','Welt':'70432b','Pouch':'8d5031','Scarf':'a83f29','Band':'792c20',
    'Cap':'343d53','Peak':'1b1b24','Skin':'c68155','Ear':'b16c47','Hair':'3e261c',
    'Beard':'482b20','Lips':'6e392d','Eyes':'221916','Brass':'e5a84e','Gold':'ffcc6d'
}
mats={}
for name,hexcolor in palette.items():
    material=bpy.data.materials.new(name)
    material.use_nodes=True
    rgb=tuple((int(hexcolor[i:i+2],16)/255.0)**2.2 for i in [0,2,4])+(1,)
    bsdf=material.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=rgb
    bsdf.inputs['Roughness'].default_value=.34 if name in ['Brass','Gold'] else .83
    bsdf.inputs['Metallic'].default_value=.39 if name in ['Brass','Gold'] else 0
    material.diffuse_color=rgb
    mats[name]=material

def mix(b,c,t):
    return {b:1-t,c:t}

# The loops across joints are bound to both adjacent bones. Hard accessories use one.
class Part:
    def __init__(self,name):
        self.name=name
        self.v=[]
        self.w=[]
        self.faces=[]
        self.colors=[]
    def add(self,p,w):
        self.v.append(world(p))
        self.w.append({w:1.} if isinstance(w,str) else w)
        return len(self.v)-1
    def face(self,ids,m):
        self.faces.append(ids)
        self.colors.append(m)
    def join(self,rows,m,closed=True):
        if closed:
            self.face(rows[0][::-1],m)
        for lower,upper in zip(rows,rows[1:]):
            for i in range(len(lower)):
                self.face([lower[i-1],lower[i],upper[i],upper[i-1]],m)
        if closed:
            self.face(rows[-1],m)
    def finish(self):
        data=bpy.data.meshes.new(self.name)
        data.from_pydata(self.v,[],self.faces)
        data.validate()
        keys=list(dict.fromkeys(self.colors))
        for key in keys:
            data.materials.append(mats[key])
        for face,m in zip(data.polygons,self.colors):
            face.material_index=keys.index(m)
        bm=bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(data)
        bm.free()
        data.update()
        obj=bpy.data.objects.new(self.name,data)
        scene.collection.objects.link(obj)
        obj.parent=rig
        groups={}
        for i,weights in enumerate(self.w):
            assert abs(sum(weights.values())-1)<.0001
            for key,weight in weights.items():
                assert key in arm.bones,key
                if key not in groups: groups[key]=obj.vertex_groups.new(name=key)
                if weight>0: groups[key].add([i],weight,'REPLACE')
        mod=obj.modifiers.new('Skin','ARMATURE')
        mod.object=rig
        return obj

def power(a,e):
    return math.copysign(abs(a)**e,a)

def loft(m,sections,n=12,ex=.83,offset=.5,modify=None):
    # each ring: height, center X, center Z, radii X/Z, weight map
    rows=[]
    for j,(y,x,z,w,d,b) in enumerate(sections):
        row=[]
        for i in range(n):
            angle=tau*(i+offset)/n
            p=Vector((x+w*power(sin(angle),ex),y,z-d*power(cos(angle),ex)))
            if modify: p=modify(p,j,angle)
            row.append(piece.add(p,b))
        rows.append(row)
    piece.join(rows,m)

def tube(m,a,b,r,weights,n=10,r2=None):
    a=Vector(a); b=Vector(b)
    axis=(b-a).normalized()
    x=axis.cross(Vector((0,1,0) if abs(axis.y)<.9 else (0,0,1))).normalized()
    z=axis.cross(x)
    rows=[]
    for p,radius in [(a,r),(b,r2 if r2 is not None else r)]:
        rows.append([piece.add(p+(x*cos(i*tau/n)+z*sin(i*tau/n))*radius,weights) for i in range(n)])
    piece.join(rows,m)

def strip(m,path,width,depth,axis='x'):
    # Sweep rectangular cross sections over the shoulder or across the back.
    rows=[]
    points=[Vector(x[0]) for x in path]
    for i,(pt,bone_id) in enumerate(path):
        tangent=(points[min(i+1,len(path)-1)]-points[max(i-1,0)]).normalized()
        u=Vector((1,0,0)) if axis=='x' else Vector((0,1,0))
        v=tangent.cross(u).normalized()
        rows.append([piece.add(Vector(pt)+u*s*width/2+v*t*depth/2,bone_id) for s,t in [(1,1),(1,-1),(-1,-1),(-1,1)]])
    piece.join(rows,m)

def block(m,center,size,w,bevel=.003,rotation=None):
    a,b,c=[s*.5 for s in size]
    r=min(bevel,a*.45,b*.45,c*.45)
    rows=[]
    for z,shrink in [(-c,r),(-c+r,0),(c-r,0),(c,r)]:
        x=a-shrink; y=b-shrink
        ring=[]
        for dx,dy in [(-x+r,-y),(x-r,-y),(x,-y+r),(x,y-r),(x-r,y),(-x+r,y),(-x,y-r),(-x,-y+r)]:
            p=Vector((dx,dy,z))
            if rotation: p=rotation@p
            ring.append(piece.add(Vector(center)+p,w))
        rows.append(ring)
    piece.join(rows,m)

def slab(m,points,depth,w):
    piece.join([[piece.add(Vector(p)+Vector((0,0,d)),w) for p in points] for d in [0,depth]],m)

def ellipsoid(m,pos,radii,w,n=10):
    x,y,z=pos
    a,b,c=radii
    loft(m,[(y+sin(t)*b,x,z,a*cos(t),c*cos(t),w) for t in [-1.4,-.79,0,.79,1.4]],n,1)

# Head, beard and cap. The face is backed by a dark hair shell instead of a texture.
H='Head'
piece=Part('Portrait')
loft('Skin',[(1.36,0,0,.076,.084,'UpperChest'),
    (1.45,0,0,.088,.083,'Neck'),(1.575,0,-.013,.09,.08,H)])
loft('Skin',[(1.508,0,-.027,.073,.086,H),(1.541,0,-.023,.095,.105,H),
    (1.594,0,-.016,.113,.124,H),(1.626,0,-.019,.119,.122,H),
    (1.669,0,-.011,.117,.125,H),(1.722,0,-.006,.116,.13,H),
    (1.763,0,.004,.098,.123,H),(1.785,0,.002,.07,.092,H)],12,.67)
loft('Hair',[(1.533,0,.063,.071,.056,H),(1.574,0,.063,.106,.08,H),
    (1.64,0,.054,.127,.106,H),(1.721,0,.03,.13,.129,H),
    (1.79,0,.012,.097,.119,H)],14)
loft('Beard',[(1.491,0,-.036,.068,.084,'Jaw'),(1.504,0,-.033,.084,.093,'Jaw'),
    (1.523,0,-.023,.097,.104,'Jaw'),(1.54,0,-.003,.104,.102,H)],12,.66)
for s,side in sides:
    ellipsoid('Skin',(.121*s,1.612,.006),(.031,.046,.023),H)
    ellipsoid('Ear',(.142*s,1.612,-.005),(.011,.026,.014),H,8)
    slab('Beard',[(.071*s,1.516,-.105),(.109*s,1.532,-.073),
        (.126*s,1.624,-.057),(.105*s,1.603,-.087),(.092*s,1.545,-.091)],.047,H)
    block('Hair',(.116*s,1.669,-.048),(.024,.121,.043),H,.005)
    ellipsoid('Eyes',(.045*s,1.652,-.132),(.0115,.014,.007),'Eye_'+side)
    slab('Hair',[(.017*s,1.67,-.14),(.022*s,1.689,-.14),
        (.078*s,1.688,-.126),(.086*s,1.669,-.126)],.032,H)
loft('Skin',[(1.597,0,-.142,.018,.009,H),(1.608,0,-.151,.025,.024,H),
    (1.665,0,-.131,.013,.012,H)],6,.65)
slab('Lips',[(-.045,1.571,-.134),(.042,1.572,-.134),(.035,1.567,-.134),(-.036,1.566,-.134)],.007,'Jaw')
piece.finish()
piece=Part('RailCap')
loft('Peak',[(1.708,0,-.002,.137,.157,H),(1.718,0,-.002,.145,.165,H),
    (1.755,0,.002,.148,.166,H)],24,1)
loft('Cap',[(1.747,0,.001,.153,.17,H),(1.755,0,.001,.158,.172,H),
    (1.838,0,.0,.169,.185,H),(1.845,0,0,.163,.182,H),
    (1.847,0,0,.152,.175,H)],24,.96)
loft('Peak',[(1.716,0,-.139,.129,.097,H),(1.724,0,-.138,.139,.104,H),
    (1.743,0,-.119,.133,.105,H)],20,.8,modify=lambda p,j,t: Vector((p.x,p.y-.008*p.x*p.x/.022+min(0,p.z+.12)*.08,p.z)))
# Spoked railway emblem.
tube('Peak',(0,1.793,-.165),(0,1.793,-.186),.031,H,20)
for j in range(12):
    a=j*tau/12
    b=(j+1)*tau/12
    end=(.028*sin(a),1.793+.028*cos(a),-.188)
    tube('Brass',end,(.028*sin(b),1.793+.028*cos(b),-.188),.004,H,6)
    if j%3!=1: tube('Gold',(0,1.793,-.188),end,.0029,H,5)
tube('Gold',(0,1.793,-.19),(0,1.793,-.195),.008,H,10)
piece.finish()

# Tailored shirt, the crested collar, scarf, placket and leather webbing.
C='UpperChest'
M='Chest'
P='Hips'
S='Spine'
piece=Part('Jacket')
loft('Jacket',[(.922,0,0,.155,.112,P),(.978,0,0,.169,.122,mix(P,S,.5)),
    (1.041,0,0,.167,.118,S),(1.115,0,0,.184,.128,mix(S,M,.31)),
    (1.206,0,0,.206,.137,M),(1.29,0,0,.222,.14,mix(M,C,.77)),
    (1.348,0,.0,.23,.123,C),(1.378,0,0,.2,.11,C),
    (1.417,0,.002,.093,.092,C)],14,.71)
strip('Yoke',[((0,.963,-.122),P),((0,1.045,-.12),S),((0,1.204,-.138),M),
              ((0,1.314,-.14),C)],.005,.004)
loft('Cuff',[(1.36,0,.012,.143,.122,C),(1.384,0,.01,.134,.119,C),
    (1.432,0,.011,.106,.097,C)],14,.73)
loft('Band',[(1.41,0,0,.104,.104,C),(1.461,0,0,.099,.098,mix(C,'Neck',.22))])
slab('Scarf',[(-.101,1.45,-.08),(0,1.419,-.097),(.101,1.45,-.08),
             (0,1.296,-.147)],.033,C)
for s,_ in sides:
    slab('Cuff',[(s*.095,1.43,-.092),(s*.157,1.367,-.112),
                 (s*.123,1.332,-.129),(s*.067,1.373,-.144)],.035,C)
piece.finish()
piece=Part('Suspenders')
for s,_ in sides:
    path=[(.088,.97,-.119,P),(.093,1.04,-.118,S),(.109,1.202,-.137,M),
        (.131,1.332,-.119,C),(.141,1.378,-.089,C),(.145,1.397,-.031,C),
        (.145,1.394,.034,C),(.141,1.371,.098,C),(.13,1.32,.132,C),
        (.112,1.21,.135,M),(.092,1.04,.117,S),(.087,.967,.116,P)]
    strip('Strap',[((x*s,y,z),b) for x,y,z,b in path],.047,.018)
    for z in [-.146,.146]:
        block('Brass',(s*.115,1.223,z),(.066,.065,.022),M,.006)
        block('Leather',(s*.115,1.223,z*1.082),(.037,.031,.003),M,.001)
strip('Leather',[((-.113,1.223,.139),M),((.113,1.223,.139),M)],.042,.016,'y')
piece.finish()
piece=Part('Belt')
loft('Leather',[(.928,0,0,.176,.129,P),(.935,0,0,.18,.134,P),
    (.989,0,0,.18,.133,P),(.995,0,0,.174,.129,P)],16,.65)
block('Brass',(0,.961,-.139),(.092,.083,.026),P,.009)
block('Leather',(0,.961,-.154),(.061,.047,.005),P,.002)
first_pouch_vertex=len(piece.v)
block('Leather',(.159,.871,-.094),(.131,.157,.081),P,.012)
block('Pouch',(.16,.872,-.129),(.118,.139,.032),P,.008)
slab('Strap',[(.094,.95,-.149),(.224,.95,-.149),(.224,.886,-.149),
    (.159,.862,-.149),(.094,.886,-.149)],.018,P)
tube('Brass',(.159,.895,-.151),(.159,.895,-.161),.013,P,10)
for i in range(first_pouch_vertex,len(piece.v)):
    pt=piece.v[i]
    pt.x+=.012
    pt.y+=.018
    piece.w[i]=mix(P,'Thigh_R',max(0,min(.65,(.95-pt.z)*4.3)))
piece.finish()


piece=Part('Trousers')
loft('Pants',[(.795,0,0,.147,.089,P),(.839,0,0,.175,.119,P),
    (.91,0,.004,.171,.124,P),(.961,0,0,.161,.117,P)],14,.68)
for s,side in sides:
    t='Thigh_'+side
    l='Shin_'+side
    f='Foot_'+side
    toe='Toes_'+side
    def shift(sections):
        return [(y,x*s,z,r,d,w) for y,x,z,r,d,w in sections]
    loft('Pants',shift([(.142,.147,.0,.077,.08,l),
        (.248,.144,0,.084,.085,l),(.359,.138,-.003,.09,.093,l),
        (.414,.134,-.018,.083,.082,l),(.448,.13,-.03,.089,.092,mix(t,l,.8)),
        (.482,.13,-.032,.094,.1,mix(t,l,.44)),(.517,.126,-.019,.09,.096,mix(t,l,.12)),
        (.646,.114,-.01,.097,.106,t),(.775,.103,.003,.101,.114,mix(t,P,.1)),
        (.846,.095,.006,.097,.115,mix(t,P,.42)),(.916,.093,0,.082,.107,P)]),10,.73)
    loft('Hem',shift([(.15,.146,.002,.087,.089,l),(.157,.146,.002,.09,.096,l),
        (.216,.146,.002,.091,.094,l),(.225,.146,0,.086,.091,l)]),12,.71)
piece.finish()

for s,side in sides:
    piece=Part('Boot_'+side)
    f='Foot_'+side
    toe='Toes_'+side
    loft('Sole',[(0,s*.147,-.058,.09,.164,f),(.009,s*.147,-.058,.096,.167,f),
        (.035,s*.147,-.058,.096,.167,f)],14,.53)
    loft('Welt',[(.035,s*.147,-.059,.097,.166,f),(.044,s*.147,-.059,.095,.166,f)],14,.53)
    loft('Boot',[(.044,s*.147,-.059,.095,.165,f),(.077,s*.147,-.055,.091,.164,f),
        (.091,s*.147,-.054,.088,.153,f),(.104,s*.147,-.026,.08,.134,f),
        (.131,s*.147,.002,.074,.091,f),(.18,s*.147,.002,.072,.077,f)],14,.60)
    for i,pt in enumerate(piece.v):
        if pt.y>.122:
            piece.w[i]=mix(f,toe,min(1,(pt.y-.122)*14))
    piece.finish()

    u='UpperArm_'+side
    a='Forearm_'+side
    h='Hand_'+side
    shoulder='Clavicle_'+side
    piece=Part('Sleeve_'+side)
    loft('Jacket',shift([(.863,.344,-.034,.058,.06,a),
        (.914,.34,-.022,.066,.071,a),(.984,.333,.002,.082,.087,a),
        (1.041,.322,.016,.075,.079,mix(u,a,.86)),
        (1.064,.316,.025,.085,.082,mix(u,a,.62)),
        (1.092,.303,.021,.081,.088,mix(u,a,.29)),
        (1.118,.297,.018,.079,.081,u),(1.24,.255,.007,.088,.09,u),
        (1.302,.237,0,.092,.096,mix(u,shoulder,.14)),
        (1.354,.212,0,.083,.088,mix(u,shoulder,.52)),
        (1.38,.191,0,.057,.071,shoulder)]),10,.82)
    loft('Cuff',shift([(.853,.345,-.035,.059,.068,a),(.86,.345,-.035,.067,.071,a),
        (.913,.337,-.021,.073,.079,a),(.92,.338,-.021,.067,.072,a)]),12,.78)
    piece.finish()
    piece=Part('Glove_'+side)
    loft('Palm',shift([(.817,.346,-.049,.054,.064,h),
        (.846,.345,-.039,.056,.063,mix(a,h,.6)),(.86,.346,-.037,.053,.062,a)]),12,.7)
    loft('Glove',shift([(.723,.351,-.061,.042,.063,h),(.745,.35,-.061,.049,.075,h),
        (.777,.35,-.06,.049,.076,h),(.822,.345,-.047,.042,.061,h),
        (.835,.345,-.043,.044,.058,h)]),10,.72)
    for j,digit in enumerate(digits+['Thumb']):
        rings=[]
        for k in range(3):
            key=digit+str(k+1)+'_'+side
            data=arm.bones[key]
            x,y,z=data.head_local
            r=(.026 if digit=='Thumb' else .019)*(1-.065*k)
            prev=h if k==0 else digit+str(k)+'_'+side
            rings.append((z,x,-y,r*1.28,r,mix(prev,key,.52)))
            x,y,z=data.head_local.lerp(data.tail_local,.58)
            rings.append((z,x,-y,r*1.26,r,key))
        x,y,z=data.tail_local
        rings.append((z,x,-y,r*.8,r*.8,key))
        loft('Glove',rings,8,.81)
    piece.finish()

print('ARMATURE',len(arm.bones),'bones')
print('MESHES',len([o for o in scene.objects if o.type=='MESH']))
print('TRIANGLES',sum(len(o.data.loop_triangles) for o in scene.objects if o.type=='MESH'))
activate(rig)


# Author body-relative poses in game axes and convert to each bone's Blender rest space.
# The same clips are available to animators as Blender actions and to Godot's AnimationPlayer.
axes=[world((1,0,0)),world((0,1,0)),world((0,0,1))]
modes={'Idle':90,'Walk':30,'Backstep':30,'LeftStep':30,'RightStep':30,
       'Carry':30,'CarryWalk':30,'Lift':24,'SetDown':24,'Stoke':75,'Fill':60,
       'ReachLeft':18,'ReachRight':18,'Wheel':30,'Pull':18,'Crouch':36,'Grip':12}
rig.animation_data_create()
basis={b.name:b.matrix_local.to_quaternion() for b in arm.bones}

def pose(key,x=0,y=0,z=0):
    q=Quaternion(axes[1],radians(y)) @ Quaternion(axes[0],radians(x)) @ Quaternion(axes[2],radians(z))
    p=rig.pose.bones[key]
    p.rotation_quaternion=basis[key].inverted() @ q @ basis[key]

def frame(mode,t):
    phase=t*tau
    wave=sin(phase)
    steps=mode in ['Walk','Backstep','LeftStep','RightStep','CarryWalk']
    lateral=mode in ['LeftStep','RightStep']
    load=mode in ['Carry','CarryWalk','Stoke','Fill','Lift','SetDown']
    pulse=sin(pi*t)**2
    squat=0.0
    grasp=0.0
    carry=1.0 if load else 0
    reach=0.0
    for p in rig.pose.bones:
        p.rotation_quaternion=Quaternion()
        p.location=Vector((0,0,0))
    if mode in ['Lift','SetDown']:
        t0=t if mode=='Lift' else 1-t
        squat=sin(pi*t0)**2
        carry=min(1.,t0*1.65)
    if mode=='Crouch': squat=pulse
    if mode=='Stoke': squat=.32*pulse
    if mode=='Grip': grasp=t
    if mode in ['ReachLeft','ReachRight','Wheel','Pull']:
        reach=1 if mode=='Wheel' else sin(min(1,t*1.6)*pi/2)**2
    pitch=(-6 if steps else 0)-11*carry-29*squat-13*reach
    bob, sway, twist=0,0,0
    if steps:
        sway=.027*sin(phase)
        twist=5*cos(phase)
        bob=-.040-.029*cos(phase*2)
    elif mode=='Idle':
        bob=.003*wave
        sway=.006*sin(phase)
        pose('Head',1.4*wave,-3.3*wave,.9*wave)
    elif load: bob=.004*wave
    rig.pose.bones['Hips'].location=basis['Hips'].inverted() @ world((sway,bob-.191*squat,.094*squat))
    pose('Hips',0,twist,1.9*wave if steps else 0)
    pose('Spine',pitch*.42+.6*wave,-twist*.86)
    pose('Chest',pitch*.37+.8*wave,-twist*.63,-1.7*wave if steps else 0)
    pose('UpperChest',pitch*.21,-twist*.27)
    pose('Neck',-pitch*.58-13*squat-4*carry)
    for s,side in sides:
        upper,elbow,open_angle=-5.,11.,1.
        hip,knee,ankle,toe,roll=0.,0.,0.,0.,0.
        grip=grasp
        if steps:
            u=(t+(.5 if s==-1 else 0))%1
            forward= -1 if mode=='Backstep' else 1
            if u<.5:
                along=1-4*u
                lift=0
            else:
                along=-cos((u-.5)*tau)
                lift=sin((u-.5)*tau)**1.4
            if mode=='Backstep': along=-along
            if lateral:
                roll=(1 if mode=='RightStep' else -1)*along*14
                along*=.15
            # Solve knee angle from desired heel height and stride.
            a,b=.414,.358
            height=.768+bob-.127*lift
            stride=.282*along
            dist=min(.771,sqrt(height**2+stride**2))
            hip=math.degrees(math.atan2(stride,height)+math.acos((a*a+dist*dist-b*b)/(2*a*dist)))-4.3
            knee=9.7-math.degrees(math.acos((dist*dist-a*a-b*b)/(2*a*b)))
            ankle=-hip-knee+lift*(-16+16*along)
            toe=max(0,cos(phase)*s*-1)*10
            upper=-17*forward*s*cos(phase)-6
            elbow=19+6*sin(phase)*s
        elif squat>0:
            hip=36*squat
            knee=-72*squat
            ankle=36*squat
        else:
            upper+=wave*1.7
            elbow+=wave
        if load:
            upper=upper*(1-carry)+(42+9*squat)*carry
            elbow=elbow*(1-carry)+(47-36*squat)*carry
            open_angle=-23*carry
            grip=carry
            if mode=='Stoke':
                upper+=pulse*(27+6*s)
                elbow+=pulse*(-25+13*s)
            if mode=='Fill':
                upper+=pulse*30
                elbow-=pulse*12
        if reach and ((mode=='ReachLeft' and s<0) or (mode!='ReachLeft' and s>0)):
            upper+=reach*(112 if mode=='Pull' else 69)
            elbow+=reach*24
            open_angle-=reach*12
            grip=reach
            if mode=='Wheel':
                upper+=18*cos(phase)
                open_angle+=18*wave
        pose('Thigh_'+side,hip,0,roll)
        pose('Shin_'+side,knee)
        pose('Foot_'+side,ankle,0,-roll)
        pose('Toes_'+side,toe)
        pose('Clavicle_'+side,0,reach*s*7,1.5*s*wave)
        pose('UpperArm_'+side,upper,0,s*open_angle)
        pose('Forearm_'+side,elbow)
        pose('Hand_'+side,0,-s*grip*34)
        for digit in digits+['Thumb']:
            for k,ang in enumerate([29,45,28]):
                amount=ang if digit!='Thumb' else -ang*.37
                pose(digit+str(k+1)+'_'+side,0,0,-s*amount*grip)

for name,length in modes.items():
    action=bpy.data.actions.new(name)
    rig.animation_data.action=action
    action.use_fake_user=True
    for i in range(0,length+1,3):
        frame(name,i/length)
        for p in rig.pose.bones:
            p.keyframe_insert('rotation_quaternion',frame=1+i,group=p.name)
        rig.pose.bones['Hips'].keyframe_insert('location',frame=1+i,group='Hips')
    rig.animation_data.action=None
for p in rig.pose.bones:
    p.matrix_basis=Matrix.Identity(4)
scene.frame_start=1
scene.frame_end=91
scene.frame_set(1)
bpy.context.view_layer.update()
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=3.3
            area.spaces.active.region_3d.view_location=(0,0,.92)
            area.spaces.active.shading.color_type='MATERIAL'
            area.spaces.active.overlay.show_floor=False
            area.spaces.active.overlay.show_extras=False
bpy.ops.export_scene.gltf(
    filepath=str(OUT/'railworker.glb'),export_format='GLB',export_skins=True,
    export_animations=True,export_animation_mode='ACTIONS',export_rest_position_armature=True,
    export_force_sampling=True,export_frame_step=2,export_optimize_animation_size=True,
    export_cameras=False,export_lights=False,export_yup=True,export_materials='EXPORT')
rig.animation_data.action=bpy.data.actions.get('Idle')
rig.animation_data.action_slot=rig.animation_data.action.slots[0]
scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'RailWorker.blend'),compress=True)
print('Exported',OUT)

