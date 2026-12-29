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
