extends RefCounted

const MODEL=preload("res://src/pk.scn")
const OPTIONS={"edge_long":"edge","booster_eco":"booster","tsuba_light":"tsuba","wrap_thick":"wrap","pommel_heavy":"pommel","barrel_long":"barrel","feed_large":"feed","adjuster_eco":"adjuster","foreend_light":"foreend","butt_short":"butt"}
# Centre and dimensions in weapon space, muzzle along +X.
const FIT={
 "barrel":[Vector3(.247,.032,0),Vector3(.155,.036,.018)],
 "foreend":[Vector3(.119,.022,0),Vector3(.121,.055,.035)],
 "adjuster":[Vector3(.009,.036,0),Vector3(.122,.075,.045)],
 "body":[Vector3(-.078,.005,0),Vector3(.151,.107,.035)],
 "feed":[Vector3(-.018,-.011,0),Vector3(.036,.041,.033)],
 "butt":[Vector3(-.187,.003,0),Vector3(.162,.091,.032)]}

static func slot(k):
 return OPTIONS.get(k,k)

static func has(r,k)->bool:
 return r!=null and r.parts.any(func(t):return t.k==k)

static func signature(r)->String:
 var s:=""
 for k in OPTIONS:
  if has(r,k): s+=k
 return s

static func capacity(r)->int:
 return 9 if has(r,"feed_large") else 6

static func fit(n,r):
 for m in n.get_children():
  if not FIT.has(str(m.name)): continue
  var spec=FIT[str(m.name)]
  var size:Vector3=spec[1]
  var pos:Vector3=spec[0]
  match str(m.name):
   "barrel":
    if has(r,"barrel_long"):
     size.x+=.043
     pos.x+=.0215
   "butt":
    if has(r,"butt_short"):
     size.x-=.047
     pos.x+=.0235
   "foreend":
    if has(r,"foreend_light"):
     size.y*=.77
     size.z*=.8
   "feed":
    if has(r,"feed_large"):
     size.y+=.022
     pos.y-=.011
   "adjuster":
    if has(r,"adjuster_eco"):
     size.z*=1.24
     size.y*=1.14
  m.scale=size/m.mesh.get_aabb().size
  m.position=pos-m.scale*m.mesh.get_aabb().get_center()

static func build(n,k,r=null):
 var model=MODEL.instantiate()
 n.add_child(model)
 model.name="PK"
 if k=="carbine":
  fit(model,r)
 else:
  var part=model.get_node(NodePath(slot(k)))
  for child in model.get_children():
   if child!=part: child.free()
  fit(model,{"parts":[{"k":k}]})
  var dims=part.mesh.get_aabb().size*part.scale
  part.position=-part.mesh.get_aabb().get_center()*part.scale
  model.scale=Vector3.ONE*.45/dims[dims.max_axis_index()]
 return model
