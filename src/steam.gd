extends RefCounted

# State lives entirely in the engine snapshot (kg, minutes, litres, bar and °C).
# The six firebed cells are ordered far-to-near, left-to-right.
const Pipes=preload("res://src/pipes.gd")

static func prepare(s:Dictionary,c:Dictionary,cold:bool):
	s.merge({
		"cold":cold, "lit":not cold, "ash":0., "heat":[], "bed":[],
		"purge":false, "condensate":100. if cold else 0.,
		"generator":0. if cold else 65., "compressor":0. if cold else 70.,
		"pump":0. if cold else 70., "oil":100., "bearing_temp":22.,
		"brake_temp":22., "air":0. if cold else 100., "voltage":0. if cold else 100.,
		"aux_demand":0., "leak":false, "bypass":false, "pipe_stress":0.,
		"speed_limit":80, "next_limit":80, "limit_distance":0., "next_grade":0.,
		"overrun":0., "feed_loss":0., "steam_balance":0.
	}, true)
	preload("res://src/orders.gd").setup(s)
	if cold:
		s.pressure=0.
		s.temperature=22.
		s.brake=100.
		s.pipe=c.pipeBar-c.serviceDropBar
		for car in s.cars: car.pipe=s.pipe
	Pipes.prepare(s,true)
	rebed(s)
	for i in 6: s.heat.append(22. if cold else 730.)

static func rebed(s):
	s.bed.clear()
	for i in 6:
		s.bed.append(s.fire/6.)

static func reconcile(s):
	# A restored legacy trip (or a bench test) can set the total directly.
	var mass:=0.
	for kg in s.bed: mass+=kg
	if absf(mass-s.fire)>.0001: rebed(s)

static func stoke(s,c,kg:float,zone:int)->float:
	if s.door<1 or not s.opening or kg<=0. or zone< -1 or zone>5: return 0.
	reconcile(s)
	var left=kg
	var cap:float=c.fireboxKg/6.
	var count=1 if zone>=0 else 6
	# Split a full bucket over the grate. Pass overflow to cells with room.
	for pass_id in count:
		var free:=0
		for j in count:
			if s.bed[zone if zone>=0 else j]<cap-.00001: free+=1
		if left<.00001 or free==0: break
		var share=left/free
		for j in count:
			var i=zone if zone>=0 else j
			var add=clampf(cap-s.bed[i],0.,share)
			if add<=0.: continue
			s.bed[i]+=add
			s.heat[i]=maxf(22.,s.heat[i]-add*14.)
			left-=add
	s.fire+=kg-left
	return kg-left

static func burn(s,c,dt:float):
	reconcile(s)
	var intake:float=c.burnMin+c.burnPerPct*s.damper
	var draft:float=(1.-.72*s.ash*.01)*(1.-s.door*.14)
	if s.draft_loss: draft*=1.-c.draftPenalty
	if s.tunnel: draft*=.88
	var consumed:=0.
	var useful:=0.
	var total:=0.
	var response:=1.-exp(-dt/c.heatLagSec)
	for i in 6:
		var mass:float=s.bed[i]
		var coverage:=clampf(mass/10.,0.,1.)
		var air:=1.-.62*smoothstep(30.,50.,mass)
		var rate:float=intake/6.*draft*coverage*air if s.lit else 0.
		var target:float=22.+(530.+4.7*s.damper)*coverage*air*draft if rate>0. else 22.
		s.heat[i]=lerpf(s.heat[i],target,response)
		var amount:=minf(mass,rate*dt/60.)
		s.bed[i]-=amount
		consumed+=amount
		total+=s.bed[i]
		useful+=amount*clampf((s.heat[i]-90.)/710.,0.,1.12)
	s.fire=total
	s.burn=consumed*60./dt
	s.flame=useful*60./dt
	s.ash=minf(100.,s.ash+consumed*c.ashPerKg)
	if s.fire<.01:
		s.fire=0.
		s.lit=false
		rebed(s)

static func compressor_rate(s)->float:
	return clampf(s.air/30.,0.,1.)

static func machinery(s,c,dt:float):
	var speed:=absf(s.speed)
	# A charged reservoir closes its governor even when the valve is open.
	var intake:=Pipes.opening(s,1)*clampf((100.-s.air)/6.,0.,1.)
	var purge_cost:=32. if s.purge and s.pressure>1. else 0.
	var aux:=Pipes.opening(s,0)*13.+Pipes.opening(s,2)*8.5+intake*30.
	Pipes.distribute(s,c,dt,cylinder_demand(s,c)+purge_cost,aux+c.injectorSteamMin*s.flow/c.injectorLMin)
	var supply:=clampf(s.aux_bar/8.,0.,1.)
	var drive:=clampf(s.main_bar/8.,0.,1.)
	var electric:=minf(1.,Pipes.opening(s,0)/.60)*supply
	s.voltage=move_toward(s.voltage,electric*100.,dt*35.)
	s.air=minf(100.,s.air+intake*supply*dt*4.)
	if purge_cost>0.:
		s.condensate=maxf(0.,s.condensate-18.*dt*drive)
	elif speed<.35 and s.regulator<.1:
		s.condensate=minf(100.,s.condensate+dt*.46)
	elif speed>1.:
		s.condensate=maxf(0.,s.condensate-dt*1.1)
	s.aux_demand=supply*aux+drive*purge_cost+s.leak_flow
	Pipes.heat(s,dt,intake)
	var kmh:=speed*3.6
	var excess:=maxf(0.,kmh-s.speed_limit-1.)
	s.overrun=move_toward(s.overrun,1. if excess>0. else 0.,dt*(.08 if excess>0. else .22))
	s.oil=maxf(0.,s.oil-speed*dt*(.023+.00065*excess))
	var friction:=1.-smoothstep(0.,36.,s.oil)
	var target:=22.+speed*(1.9+7.8*friction)+excess*2.7
	s.bearing_temp=lerpf(s.bearing_temp,target,1.-exp(-dt/38.))
	var power:float=s.brake_n*speed*.000001
	s.brake_temp=maxf(22.,s.brake_temp+dt*(power*2.95-(s.brake_temp-22.)*(.006+speed*.00045)))
	var overload:bool=(s.bearing_temp>110. or (s.condensate>50. and s.regulator>45. and s.pressure>=c.minBar) or (s.overrun>.99 and excess>13.) or s.pressure>15.5)
	if not s.bypass and not s.leak:
		s.pipe_stress=clampf(s.pipe_stress+dt*(5. if overload else -.65),0.,100.)
		if s.pipe_stress>=100.: s.leak=true

static func cylinder_demand(s,c)->float:
	var valve:float=0. if s.emergency or s.recharging or s.water_lock else s.regulator*.01
	var speed:=clampf(absf(s.wheel_speed)*3.6/c.maxKmh,0.,1.)
	var rpm:=lerpf(c.minSpeedFactor,1.,speed)
	var expansion:=pow(s.cutoff/75.,1.48)
	return c.cylindersSteamMin*valve*expansion*rpm

static func steam_cost(s,c)->float:
	var pull:=cylinder_demand(s,c)*clampf((s.main_bar-4.)/4.,0.,1.)
	return c.idleSteamMin+s.aux_demand+pull+c.injectorSteamMin*s.flow/c.injectorLMin

static func report(s,alerts):
	if not s.lit: alerts["РАЗОЖГИТЕ ТОПКУ"] = false
	elif s.ash>=55.: alerts["ОЧИСТИТЕ ЗОЛЬНИК"] = false
	if s.condensate>=20. and s.pressure>=6. and not s.purge: alerts["ПРОДУЙТЕ ЦИЛИНДРЫ  ·  P"] = false
	if s.purge and s.condensate<1.: alerts["ЗАКРОЙТЕ ПРОДУВКУ  ·  P"] = false
	if s.oil<24.: alerts["МАСЛО  ·  ВАГОН 01"] = false
	if s.bearing_temp>=85.: alerts["ГРЕЮТСЯ БУКСЫ"] = true
	if s.brake_temp>185.: alerts["ПЕРЕГРЕВ ТОРМОЗОВ"] = true
	Pipes.report(s,alerts)
	if s.air<30. and s.pressure>=6.: alerts["МАЛО ВОЗДУХА  ·  КОМПРЕССОР"] = true
	if s.overrun>.12: alerts["СНИЗЬТЕ СКОРОСТЬ  ·  %d КМ/Ч"%s.speed_limit] = true

