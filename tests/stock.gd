extends SceneTree
var g = preload("res://src/crew.gd").new()
var w = g.stock
var checks := 0
var failures := 0
var sequence := 0


func expect(ok,label):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label," ",w.message)


func act(id,op,key := "",num := 0,recipe := "",n := 1,cell := -1,rot := false,peer := 0):
	sequence += 1
	return w.command(g,id,sequence,op,key,num,recipe,n,cell,rot,peer,w.data.jobs.get(key,{}).get("v",0))


func approach(id,key):
	g.players[id].pos = Vector3(0,0,w.data.sites[key].pos.z)


func _initialize():
	g.join(1)
	g.join(2)
	expect(w.items.size()==64 and w.recipes.size()==54,"catalog")
	var pile = w.data.bins.rack1[0]
	expect(not act(1,"fetch","rack1",pile.id),"distance")
	approach(1,"rack1")
	approach(2,"rack1")
	expect(act(1,"fetch","rack1",pile.id,"",6),"fetch")
	expect(not act(2,"fetch","rack1",pile.id,"",6),"double take")
	expect(not w.command(g,1,1,"drop","",pile.id),"replay")
	expect(act(1,"split","",pile.id,"",3),"split")
	expect(w.data.bins.bag1.size()==2,"two stacks")
	expect(act(1,"move","",pile.id,"",3,12,true),"rotation")
	expect(not act(1,"move","",pile.id,"",3,47,true),"bounds")
	expect(act(1,"give","",pile.id,"",3,-1,false,2),"give")
	expect(w.count(w.data.bins.bag2,"iron")==3,"correct quantity")
	expect(act(2,"drop","",pile.id,"",3),"drop")
	var loose := "loose"+str(pile.id)
	expect(act(1,"fetch",loose,pile.id,"",3),"pickup")
	expect(not w.data.sites.has(loose),"no ghost")
	expect(act(1,"store","rack1",w.data.bins.bag1[0].id,"",6),"return")
	approach(1,"box1")
	expect(act(1,"lift","box1"),"carry")
	expect(not act(2,"lift","box1"),"exclusive carry")
	expect(act(1,"place"),"put down")
	approach(1,"wreck1")
	expect(act(1,"salvage","wreck1"),"different scrap")
	expect(not act(1,"salvage","wreck1"),"one time salvage")
	g.leave(1)
	expect(w.data.sites.values().any(func(s):return s.kind=="pack"),"disconnect bag remains")
	g.join(1)
	approach(1,"bunker")
	var before: float = g.loco.s.coal
	expect(act(1,"withdraw","bunker",0,"",5) and g.loco.s.coal==before-5,"actual coal")
	expect(act(1,"deposit","bunker",w.data.bins.bag1[0].id,"",5) and g.loco.s.coal==before,"coal return")
	for k in w.recipes:
		var recipe = w.recipes[k]
		var key = recipe.site
		approach(1,key)
		approach(2,key)
		w.data.bins.bag1 = []
		expect(not act(1,"load",key,0,k),"missing "+k)
		for mat in recipe.needs:
			w.fill_bin("bag1",mat,int(recipe.needs[mat]))
		expect(act(1,"load",key,0,k),"load "+k)
		expect(act(2,"return",key),"cancel "+k)
		expect(act(2,"load",key,0,k),"reload "+k)
		expect(not act(1,"load",key,0,k),"conflict "+k)
		expect(act(1,"run",key),"start "+k)
		expect(not act(1,"collect",key),"wait "+k)
		g.players[1].pos=Vector3.ZERO
		g.time+=recipe.seconds+0.01
		w.tick(g.time)
		expect(w.data.jobs[key].phase=="ready","complete "+k)
		expect(act(2,"collect",key),"collect "+k)
		expect(not act(2,"collect",key),"one output "+k)
		expect(w.count(w.data.bins.bag2,k)==recipe.qty,"output "+k)
		if k in ["piston","cylinder","valve"]:
			approach(2,"assembly")
			var item = w.data.bins.bag2[0]
			item.parts[0].hp=44
			expect(act(2,"unpack","assembly",item.id),"unpack")
			expect(w.data.bins.bag2[0].hp==44,"preserve component state")
		w.data.bins.bag2=[]
	print("STOCK ",checks," checks, ",failures," failures")
	quit(int(failures>0))

