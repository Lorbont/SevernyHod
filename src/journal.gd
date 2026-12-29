extends RefCounted
## Only the authority writes a journey. Older releases keep their own saves.
const Crew = preload("res://src/crew.gd")
const VERSION = 3
const DIRECTORY = "user://journeys"
const FIELDS = ["s","history","last_reg","surge","slip_time","grip_time","wheel_excess",
	"last_direction","neutral_passed","embers","last_fire","door_timer","whistle_program",
	"previous_alerts","clock","previous_brake","brake_reserve"]
var path: String
var status := ""
var enabled := true
var claimed := false


func _init(slot: String):
	path = ProjectSettings.globalize_path(DIRECTORY.path_join(slot)+".sav")


func claim() -> bool:
	# Two local windows may be running before the second joins over ENet.
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK:
		status="Нет доступа к папке сохранений"
		enabled=false
		return false
	var lock:=path+".owner"
	if FileAccess.file_exists(lock):
		var pid:=FileAccess.get_file_as_string(lock).to_int()
		if pid>0 and pid!=OS.get_process_id() and OS.is_process_running(pid):
			enabled=false
			status="Мир открыт в другом окне. Подключитесь по F2"
			return false
	var f=FileAccess.open(lock,FileAccess.WRITE)
	if not f:
		enabled=false
		status="Не удалось открыть мир для записи"
		return false
	f.store_string(str(OS.get_process_id()))
	f.close()
	claimed=true
	return true


func release():
	if claimed and FileAccess.file_exists(path+".owner") and FileAccess.get_file_as_string(path+".owner").to_int()==OS.get_process_id():
		DirAccess.remove_absolute(path+".owner")
	claimed=false


func snapshot(g) -> Dictionary:
	# Leave the live simulation untouched, including pending interactions.
	var copy = Crew.new()
	copy.apply(g.snapshot().duplicate(true))
	for id in copy.players.keys():
		if id!=1:
			copy.leave(id)
		else:
			copy.release(id)
			copy.players[id].move=Vector2.ZERO
			copy.players[id].seq=-1
	copy.loco.s.sander=false
	copy.loco.s.emergency_handle=float(copy.loco.s.emergency)
	var engine := {}
	for k in FIELDS:
		engine[k]=g.loco.get(k) if k!="s" else copy.loco.s
	return {"format":VERSION,"loco":engine,"time":copy.time,"bucket":copy.bucket,
		"host":copy.players.get(1,{}),"world_seed":copy.world_seed,"turns":copy.turns}


func read_file(name: String) -> Dictionary:
	if not FileAccess.file_exists(name):
		return {}
	var f=FileAccess.open(name,FileAccess.READ)
	if not f or f.get_length()<12:
		return {}
	var size=f.get_32()
	var checksum=f.get_32()
	if size!=f.get_length()-8 or size>134217728:
		return {}
	var bytes=f.get_buffer(size)
	if hash(bytes)!=checksum:
		return {}
	var record=bytes_to_var(bytes)
	if not record is Dictionary or record.get("format")!=VERSION:
		return {}
	for k in ["loco","time","bucket","host","world_seed","turns"]:
		if not record.has(k):
			return {}
	for k in FIELDS:
		if not record.loco.has(k):
			return {}
	return record


func save(g) -> bool:
	if not enabled:
		return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK:
		return false
	var bytes=var_to_bytes(snapshot(g))
	var temp=path+".tmp"
	var f=FileAccess.open(temp,FileAccess.WRITE)
	if not f:
		return false
	f.store_32(bytes.size())
	f.store_32(hash(bytes))
	f.store_buffer(bytes)
	f.flush()
	f.close()
	if read_file(temp).is_empty():
		return false
	if FileAccess.file_exists(path):
		if not read_file(path).is_empty():
			if FileAccess.file_exists(path+".bak") and DirAccess.remove_absolute(path+".bak")!=OK:
				return false
			if DirAccess.rename_absolute(path,path+".bak")!=OK:
				return false
		elif DirAccess.remove_absolute(path)!=OK:
			return false
	return DirAccess.rename_absolute(temp,path)==OK


func restore(g) -> bool:
	var found := false
	for name in [path,path+".tmp",path+".bak"]:
		if not FileAccess.file_exists(name):
			continue
		found=true
		var record=read_file(name)
		if record.is_empty():
			continue
		if record.host.is_empty()!=g.players.is_empty():
			continue
		for k in FIELDS:
			g.loco.set(k,record.loco[k])
		if not g.loco.s.has("bed"):
			g.loco.Steam.prepare(g.loco.s,g.loco.c,false)
		Crew.Orders.restore(g.loco.s,record.time)
		Crew.Pipes.prepare(g.loco.s)
		g.world_seed=record.world_seed
		g.turns=record.turns
		g.time=record.time
		g.bucket=record.bucket
		if not record.host.is_empty():
			g.players[1].merge(record.host,true)
			g.players[1].reading=false
			g.input_time[1]=g.time
		g.rebuild()
		status="Поездка продолжена" if name==path else "Мир восстановлен из резервной копии"
		return true
	if found:
		enabled=false
		status="Сохранение повреждено. Автозапись отключена"
	return false
