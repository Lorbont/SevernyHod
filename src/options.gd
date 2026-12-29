extends RefCounted

const DEFAULTS={"volume":.86,"machinery":1.,"effects":1.,"distance":1./3.,"sens":.5}
const LABELS={"volume":"Общая громкость","machinery":"Поезд и станки","effects":"Звуковые эффекты","distance":"Дальность прорисовки"}

static func get_amount(prefs:ConfigFile,key:String)->float:
	return clampf(prefs.get_value("game",key,DEFAULTS[key]),0.,1.)

static func distance(value:float)->int:
	return (1+roundi(value*3.))*128

static func display(key:String,value:float)->String:
	if key=="distance": return "%d м"%distance(value)
	return "%d %%"%roundi(25.+150.*value if key=="sens" else 100.*value)

const UHD_SCALES=[75,85,100]

static func eco(prefs:ConfigFile)->bool:
	return prefs.get_value("game","uhd620",false)

static func scale_percent(prefs:ConfigFile)->int:
	var percent=prefs.get_value("game","uhd_scale",85)
	return percent if percent in UHD_SCALES else 85

static func cycle_scale(prefs:ConfigFile):
	var index=UHD_SCALES.find(scale_percent(prefs))
	prefs.set_value("game","uhd_scale",UHD_SCALES[(index+1)%UHD_SCALES.size()])

static func apply_video(prefs:ConfigFile,viewport:Viewport):
	var enabled=eco(prefs)
	var scale_3d:=1.
	if enabled:
		# Canvas uses layout units. Only the 3D buffer should follow the pixel cap.
		var px=viewport.get_window().size
		scale_3d=minf(scale_percent(prefs)*.01,minf(1280./maxi(1,px.x),720./maxi(1,px.y)))
	viewport.msaa_3d=Viewport.MSAA_2X if not enabled and prefs.get_value("game","msaa",true) else Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale=clampf(scale_3d,.1,1.)

static func audio(prefs:ConfigFile):
	for key in ["volume","machinery","effects"]:
		var bus_name={"volume":"Master","machinery":"Machinery","effects":"Effects"}[key]
		var bus=AudioServer.get_bus_index(bus_name)
		if bus<0:
			AudioServer.add_bus()
			bus=AudioServer.bus_count-1
			AudioServer.set_bus_name(bus,bus_name)
		var level=get_amount(prefs,key)
		AudioServer.set_bus_mute(bus,level<=0.)
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(.0001,level)))
