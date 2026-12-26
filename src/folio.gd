extends RefCounted

const WINTER=preload("res://src/winter.png")
const PAPER=Color("f1e8db")
const WOOD=Color("372f2b")
const SILVER=Color("cbbba6")
static var face:Font

static func font()->Font:
	if not face:
		var f=SystemFont.new()
		f.font_names=PackedStringArray(["Georgia","Cambria","Times New Roman","DejaVu Serif"])
		face=f
	return face

static func leaf(c,p:Vector2,s:float,col:Color):
	var stem=PackedVector2Array()
	for i in 25:
		var t=i/24.0
		stem.append(p+s*Vector2(t*82,-32*t+14*t*t))
	c.draw_polyline(stem,col,1.3,true)
	for j in 7:
		var a=stem[3+j*3]
		var d=Vector2(22,-23 if j%2==0 else 13)*s
		if j==6: d=Vector2(26,-6)*s
		var n=d.orthogonal().normalized()*absf(s)
		var blade=PackedVector2Array()
		for i in 13:
			var u=i/12.0
			blade.append(a+d*u+n*sin(PI*u)*6)
		for i in range(11,0,-1):
			var u=i/12.0
			blade.append(a+d*u-n*sin(PI*u)*1.5)
		c.draw_colored_polygon(blade,col)
		c.draw_line(a,a+d*.8,Color(WOOD,.34),.75,true)

static func paper(c,r):
	c.draw_rect(r,PAPER)
	c.draw_texture_rect_region(WINTER,r,Rect2(0,0,610,530),Color(1,1,1,.56))
	c.draw_rect(r,SILVER,false,1)

static func band(c,r):
	c.draw_rect(r,WOOD)
	c.draw_line(r.position+Vector2(0,3),Vector2(r.end.x,r.position.y+3),SILVER)
	c.draw_line(Vector2(r.position.x,r.end.y-3),r.end-Vector2(0,3),SILVER)

static func gauge(c,pos,rad,value):
	c.draw_circle(pos,rad+3,WOOD)
	c.draw_circle(pos,rad+1,SILVER)
	c.draw_circle(pos,rad-2,PAPER)
	for i in 21:
		var v=Vector2.from_angle(2.35+4.72*i/20.0)
		c.draw_line(pos+v*rad*(.62 if i%5==0 else .76),pos+v*rad*.87,WOOD,1.1,true)
	var dir=Vector2.from_angle(2.35+4.72*clampf(value,0,1))
	c.draw_line(pos-dir*rad*.22,pos+dir*rad*.74,WOOD,2,true)
	c.draw_circle(pos,2.7,WOOD)
