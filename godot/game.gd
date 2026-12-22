# Zasady gry: mapa, pieniądze, prąd, woda, kanalizacja, wyspy, ulepszenia
extends RefCounted

const N := 96
const ISL := [Rect2i(23,23,50,50), Rect2i(33,2,30,18), Rect2i(33,76,30,18), Rect2i(2,33,18,30), Rect2i(76,33,18,30)]
const NAMES := ["główna","północna","południowa","zachodnia","wschodnia"]
const PRICE := [3000,5000,8000,12000]
const T := {"road":["Droga",10],"house":["Dom",50],"shop":["Sklep",80],"fac":["Fabryka",120],"power":["Prąd",300],"park":["Park",40],"pipe":["Rury",5],"pump":["Ujęcie wody",200],"sew":["Oczyszczalnia",350],"wind":["Wiatrak",100],"school":["Szkoła",200],"clinic":["Przychodnia",250],"fire":["Straż",180],"kinder":["Przedszkole",150],"office":["Biurowiec",300],"hotel":["Hotel",250],"airport":["Lotnisko",800],"bwood":["Drewniany",60],"bstone":["Kamienny",120],"bsteel":["Stalowy",180],"bsusp":["Wiszący",250],"up":["Ulepsz",0],"doze":["Burz",5],"pan":["Info",0]}
const BIZ := ["house","shop","fac","office","hotel","airport"]
const NEED := {"fac":3,"office":3,"hotel":2,"airport":6}
const JOBS := {"shop":8,"fac":20,"office":30,"hotel":12,"airport":40}
const UP := {"power":15,"park":3,"wind":4,"pump":10,"sew":20,"school":20,"clinic":25,"fire":15,"kinder":15,"road":1}
const DIRS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
const SAVE := "user://miasto.json"

var g: Array = []
var money := 2000
var month := 0
var own: Array = []
var st := {}

func region(x: int, y: int) -> int:
	for r in ISL.size():
		if ISL[r].has_point(Vector2i(x,y)): return r
	return -1

func locked(r: int) -> bool:
	return r > 0 and not own.has(r)

func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < N and y < N

func type_at(x: int, y: int) -> String:
	return g[y*N+x].t if inside(x,y) else "-"

func by_road(x: int, y: int) -> bool:
	for d in DIRS:
		if type_at(x+d.x, y+d.y) == "road": return true
	return false

func cell(t: String) -> Dictionary:
	return {"t":t,"l":1,"p":false,"br":"","on":false,"water":false,"sew":false,"wet":false}

func fresh() -> void:
	g = []
	money = 2000
	month = 0
	own = []
	for y in N:
		for x in N:
			var r := region(x,y)
			var t := "water"
			if r >= 0 and not (r == 0 and abs(x - 55 - roundi(3.0*sin((y-32)/4.0))) < 2):
				var chance := 0.1 if r > 0 else (0.35 if x < 29 or y < 29 else 0.05)
				t = "tree" if randf() < chance else ""
			g.append(cell(t))
	calc()

func save() -> void:
	var cells := []
	for c in g: cells.append([c.t, c.l, c.p, c.br])
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"g":cells,"money":money,"month":month,"own":own}))

func load_game() -> void:
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary and d.get("g", []).size() == N*N:
			g = []
			for a in d.g:
				var c := cell(a[0])
				c.l = int(a[1])
				c.p = bool(a[2])
				c.br = a[3]
				g.append(c)
			money = int(d.money)
			month = int(d.month)
			own = []
			for r in d.own: own.append(int(r))
			calc()
			return
	fresh()

func near(i: int) -> Array:
	var a := [i]
	if i % N > 0: a.append(i-1)
	if i % N < N-1: a.append(i+1)
	if i >= N: a.append(i-N)
	if i + N < N*N: a.append(i+N)
	return a

func node_cell(c: Dictionary) -> bool:
	return c.p or c.t == "pump" or c.t == "sew"

func calc() -> void:
	var n := {}
	var lv := {}
	for k in T: n[k] = 0; lv[k] = 0
	var pop := 0; var jobs := 0; var used := 0; var hot := 0; var air := 0
	var all := 0; var dry := 0; var dirty := 0; var pipes := 0; var cap := 0
	var net := {}
	for c in g:
		c.water = false; c.sew = false; c.wet = false
		if c.t == "power": cap += 30*c.l
		elif c.t == "wind": cap += 10*c.l
	for i in g.size():
		var c: Dictionary = g[i]
		if c.p: pipes += 1
		if not node_cell(c) or net.has(i): continue
		var k := {"w":0,"s":0,"cells":[i]}
		net[i] = k
		var a := 0
		while a < k.cells.size():
			var j: int = k.cells[a]
			if g[j].t == "pump": k.w += 30*g[j].l
			if g[j].t == "sew": k.s += 30*g[j].l
			for m in near(j):
				if not net.has(m) and node_cell(g[m]):
					net[m] = k
					k.cells.append(m)
			a += 1
		if k.w > 0:
			for j in k.cells: g[j].wet = true
	for i in g.size():
		var c: Dictionary = g[i]
		var t: String = c.t
		if n.has(t): n[t] += 1; lv[t] += c.l
		c.on = false
		if t in BIZ:
			var need: int = NEED.get(t, 1)
			if by_road(i % N, i / N) and used + need <= cap:
				c.on = true
				used += need
				if t == "house": pop += c.l*6
				else: jobs += JOBS[t]*c.l
				if t == "hotel": hot += c.l
				if t == "airport": air += c.l
			var w = null
			var s = null
			for j in near(i):
				if net.has(j):
					if w == null and net[j].w >= need: w = net[j]
					if s == null and net[j].s >= need: s = net[j]
			all += 1
			if w != null: w.w -= need; c.water = true
			else: dry += 1
			if s != null: s.s -= need; c.sew = true
			else: dirty += 1
	var happy: float = 70.0 + lv.park*4 - n.fac*3 - n.airport*4 - max(0, pop-jobs)/3.0 - (15 if n.house > 4 and n.shop == 0 else 0)
	if all > 0: happy -= 15.0*dry/all + 15.0*dirty/all
	for k in ["school","clinic","fire","kinder"]:
		if n[k] > 0 and lv[k]*200 >= pop: happy += 6
		elif pop > 60: happy -= 4
	var income := roundi(pop*1.2 + min(jobs,pop)*1.5 - n.road - n.power*15 - n.park*3 - n.wind*4 - n.pump*10 - n.sew*20 - n.school*20 - n.clinic*25 - n.fire*15 - n.kinder*15 - pipes*0.2 + hot*(50 if air > 0 else 25) + air*60)
	st = {"pop":pop,"jobs":jobs,"used":used,"cap":cap,"happy":roundi(clamp(happy,0,100)),"income":income,"water":all-dry,"clean":all-dirty,"all":all,"net":net,"airport":air > 0}

func tick() -> void:
	calc()
	month += 1
	money += st.income
	for c in g:
		if c.t == "house" and c.on:
			var top := 3 if c.water and c.sew else 1
			if st.happy > 60 and c.l < top and randf() < 0.08: c.l += 1
			elif st.happy < 35 and c.l > 1 and randf() < 0.1: c.l -= 1
	calc()

func up_price(c: Dictionary) -> int:
	if not T.has(c.t) or c.t == "road" or c.l >= 3: return 0
	return roundi(T[c.t][1]*c.l*0.8)

# Zwraca komunikat ("" = bez komunikatu). Zmienione pole -> calc().
func build(tool: String, x: int, y: int) -> String:
	var c: Dictionary = g[y*N+x]
	var cost: int = T[tool][1]
	if tool.begins_with("b"):
		if c.t != "water": return "Most można budować tylko na wodzie."
		if money < cost: return "Za mało pieniędzy. Poczekaj na podatki."
		money -= cost; c.t = "road"; c.br = tool; c.l = 1
		calc()
		return ""
	if c.t == "water": return "Na wodzie nie można budować."
	if tool == "up":
		if c.t in ["","road","tree"]: return "Tu nie ma czego ulepszyć."
		if c.l >= 3: return "To już najwyższy poziom."
		var price := up_price(c)
		if money < price: return "Ulepszenie kosztuje %d zł. Brakuje pieniędzy." % price
		money -= price; c.l += 1
		calc()
		return "%s: poziom %d (−%d zł)." % [T[c.t][0], c.l, price]
	if tool == "pipe":
		if c.p: return ""
	elif tool == "pump":
		var river := false
		for d in DIRS:
			var j: Vector2i = Vector2i(x,y)+d
			if inside(j.x,j.y) and (g[j.y*N+j.x].t == "water" or g[j.y*N+j.x].br != ""): river = true
		if not river: return "Ujęcie wody musi stać przy rzece."
		if c.t == tool: return ""
		if c.t not in ["","tree"]: return "To pole jest zajęte. Najpierw je zburz."
	elif tool == "doze":
		if c.t == "" and not c.p: return ""
	elif c.t == tool: return ""
	elif c.t not in ["","tree"]: return "To pole jest zajęte. Najpierw je zburz."
	if money < cost: return "Za mało pieniędzy. Poczekaj na podatki."
	money -= cost
	if tool == "pipe": c.p = true
	elif tool == "doze":
		c.p = false
		c.t = "water" if c.br != "" else ""
		c.br = ""; c.l = 1
	else:
		c.t = tool; c.l = 1
	calc()
	if c.t in BIZ and not c.on: return "Budynek potrzebuje drogi obok i wolnego prądu."
	return ""

func buy(r: int) -> String:
	var price: int = PRICE[own.size()]
	if money < price: return "Wyspa kosztuje %d zł. Brakuje pieniędzy." % price
	money -= price
	own.append(r)
	calc()
	return "Wyspa %s jest Twoja. Połącz ją mostem." % NAMES[r]
