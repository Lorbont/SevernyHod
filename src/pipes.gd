extends RefCounted

const KEYS=["generator","compressor","pump"]
const NAMES=["ГЕНЕРАТОР","КОМПРЕССОР","НАСОС"]
const PIPE=3
const TRIP=115.
const COOL=80.

static func prepare(s,reset:=false):
	# A saved journey from before the divider starts at balanced distribution.
	preload("res://src/kit.gd").prepare(s,reset)
	s.merge({"joint":-1,"divider":50., "line_bar":0. if s.bypass else s.pressure,
		"main_bar":s.pressure,"aux_bar":s.pressure,"leak_flow":0.,
		"unit_temp":[22.,22.,22.],"tripped":[false,false,false]},reset)

static func opening(s,i:int)->float:
	return 0. if s.tripped[i] else .01*s[KEYS[i]]

# Flow resistance rises with the square of the requested flow. Both branches
# share a header, and the bypass is narrower than the normal feed. Surplus
# capacity is idle when a consumer closes its valve.
static func distribute(s,c,dt:float,traction:float,aux:float):
	var bias:float=s.divider*.02-1.
	var feed:float=c.headerKgMin*(.46 if s.bypass else 1.)
	var leak:float=c.leakKgMin if s.leak and not s.bypass else 0.
	var header:float=s.pressure/(1.+pow((traction+aux+leak)/feed,2.))
	if s.bypass:
		s.line_bar=move_toward(s.line_bar,0.,dt*3.)
	else:
		s.line_bar=header
	s.leak_flow=leak*clampf(s.line_bar/8.,0.,1.)
	var main_cap:float=c.mainKgMin*(1.+bias*.84)
	var aux_cap:float=c.auxKgMin*(1.-bias*.90)
	var main_target:float=header/(1.+pow(traction/main_cap,2.))
	var aux_target:float=header/(1.+pow(aux/aux_cap,2.))
	var blend:=1.-exp(-dt/.48)
	s.main_bar=minf(s.pressure,lerpf(s.main_bar,main_target,blend))
	s.aux_bar=minf(s.pressure,lerpf(s.aux_bar,aux_target,blend))

static func heat(s,dt:float,intake:float):
	var supply:=clampf(s.aux_bar/10.,0.,1.06)
	var dry:=1.-smoothstep(0.,35.,s.oil)
	for i in 3:
		var load:=opening(s,i)
		if i==1: load=intake
		var target:=22.+supply*load*(35.+80.*load+70.*dry)
		var cooling:bool=target<s.unit_temp[i]
		s.unit_temp[i]=lerpf(s.unit_temp[i],target,1.-exp(-dt/(24. if cooling else 45.)))
		if s.unit_temp[i]>=TRIP: s.tripped[i]=true

static func repair_target(s)->int:
	return PIPE if s.leak else s.tripped.find(true)

static func blocked(s,target:int)->String:
	if target<0: return "Все механизмы исправны"
	if target==PIPE:
		if not s.bypass: return "Сначала откройте обходной клапан"
		if s.line_bar>1.: return "Дождитесь сброса давления до 1 бар"
	else:
		if s[KEYS[target]]>0.: return NAMES[target]+" · Закройте вентиль до 0 %"
		if s.unit_temp[target]>COOL: return NAMES[target]+" · Остудите до 80 °C"
	return ""

static func report(s,alerts):
	for i in 3:
		if s.tripped[i]:
			var next="РЕМОНТ" if s.unit_temp[i]<=COOL else "ОХЛАЖДЕНИЕ"
			if s[KEYS[i]]>0.: next="ЗАКРОЙТЕ ВЕНТИЛЬ"
			alerts[NAMES[i]+"  ·  "+next]=true
		elif s.unit_temp[i]>=95.:
			alerts[NAMES[i]+"  ·  СНИЗЬТЕ НАГРУЗКУ"]=false
	if s.leak:
		var action="СБРОС ДАВЛЕНИЯ" if s.line_bar>1. else "КЛЮЧ НА СТЫКЕ"
		alerts["УТЕЧКА  ·  "+(action if s.bypass else "ВКЛЮЧИТЕ ОБХОД")]=true
	elif s.bypass:
		alerts["ВЕРНИТЕ ОСНОВНОЙ КОНТУР"]=false
	elif s.pipe_stress>55.:
		alerts["ПЕРЕГРУЗКА МАГИСТРАЛИ"]=false
