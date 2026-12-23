extends RefCounted
## Avläsning för översikten. Inga ändringar i fabriken och inga sökningar längs banden.
const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Production = preload("res://scripts/sim/production.gd")

class Row:
	var item: String
	var title: String
	var liquid: bool
	var rates := Vector3.ZERO
	var net := 0.0
	var stock := 0
	var waiting := 0
	var target := {}
	var consumer := {}
	var dock_wait := false
	var source := {}

	func _init(key: String):
		item = key
		liquid = B.FLUIDS.has(key)
		title = B.fluid_name(key) if liquid else B.item_name(key)

	func shortage() -> bool:
		return dock_wait or waiting > 0 or net < 0

	func use_at(e: Dictionary, missing: bool) -> void:
		if consumer.is_empty():
			consumer = e
		if missing:
			waiting += 1
			if target.is_empty():
				target = e

var rows := {}
var elapsed := 0

func _row(it: String) -> Row:
	if not rows.has(it):
		rows[it] = Row.new(it)
	return rows[it]

func read(s, period: int) -> void:
	rows.clear()
	var total := period == Production.TOTAL
	elapsed = s.production.total_seconds if total else mini(s.production.seconds, period)
	var rates: Dictionary = s.production.totals() if total else s.production.rates(period)
	for it in rates:
		var r := _row(it)
		r.rates = rates[it]
		r.net = snappedf(r.rates.x - r.rates.y - r.rates.z, 0.01)
	for e in s.depots():
		for it in e.get("inv", {}):
			_row(it).stock += int(e.inv[it])
	for net in s.fluid_nets:
		if net.kind != "" and net.amount > 0:
			_row(net.kind).stock += int(net.amount)
	# En tömd buffert kan ge noll i både förbrukning och netto. Läs därför
	# också aktuella stopp. Räkna en maskin en gång även med två lika inlopp.
	for e in s.containers():
		var version = s.get_version(e.module_id, e.version)
		if version == null:
			continue
		var missing := str(e.flow.reason) if e.flow.status == "starve" else ""
		for port in version.card.inputs:
			_row(port.item).use_at(e, port.item == missing)
			if port.item == missing:
				missing = ""
		for port in version.card.outputs:
			_row(port.item)
	for net in s.power_nets:
		for bank in net.get("banks", []):
			var waiting: bool = net.demand > net.supply and bank.fuel == 0 and bank.burn <= 0
			_row("laddat").use_at(bank, waiting and bank.get("out", {}).get("batteri", 0) < B.BATTERY_CAP)
	for e in s._fluid_active:
		if e.kind != "vatska" or not B.FLUID_PARTS[e.vt].get("machine", false):
			continue
		var rc := Grid.fluid_recipe(e)
		for it in rc.solid:
			_row(it).use_at(e, e.st == "wait" and not rc.get("harvest", false) and e.buf.get(it, 0) < rc.solid[it])
		for it in rc.ins:
			_row(it).use_at(e, e.st == "wait" and s._fluid_source(e, it, rc.ins[it]) == null)
	if s.expedition_open() and not s.loaded():
		for it in B.EXPEDITION:
			var r := _row(it)
			r.dock_wait = s.reserve_ticks(it) <= 0
			if r.dock_wait:
				r.source = stalled_source(s, it)
	if s.phase == "bench":
		for e in s.bench.grid.entities:
			if e.kind == "machine" and e.recipe != null:
				for it in B.RECIPES[e.recipe].inputs:
					var row := _row(it)
					if e.status == "starve" and e.get("missing") == it:
						row.waiting += 1
						if row.target.is_empty():
							var wb = s.world.at(B.WORKBENCH_POS.x, B.WORKBENCH_POS.y)
							if wb != null and wb.kind == "workbench":
								row.target = wb

## En stillastående utleverans kan ha noll i alla kolumner. Koppla
## bristen vid kajen till en stoppad producent av just den varan.
static func stalled_source(s, item: String) -> Dictionary:
	for e in s.containers():
		if e.flow.status not in ["starve", "noel", "block"]:
			continue
		var version = s.get_version(e.module_id, e.version)
		if version != null:
			for port in version.card.outputs:
				if port.item == item:
					return e
	if item == "drivcell":
		for e in s._fluid_active:
			if e.kind == "vatska" and e.vt == "tappverk" and e.st != "work":
				return e
	if item == "is":
		for t in s.troubles():
			if t.what == "drill":
				var e = s.world.find_id(t.id)
				if e != null and e.item == item:
					return e
	return {}

static func running_lines(s) -> Dictionary:
	var running := {}
	for e in s.containers():
		if e.flow.status != "work":
			continue
		var v = s.get_version(e.module_id, e.version)
		if v != null:
			for output in v.card.outputs:
				if output.rate > 0:
					running[output.item] = true
	return running

static func duration(seconds: int) -> String:
	if seconds >= 3600:
		return "%d h %02d min" % [seconds / 3600, seconds / 60 % 60]
	if seconds >= 60:
		return "%d min %02d s" % [seconds / 60, seconds % 60] if seconds % 60 else "%d min" % (seconds / 60)
	return "%d s" % seconds

static func compact(v: float, signed := false) -> String:
	if absf(v) >= 1000000.0:
		return number(snappedf(v / 1000000.0, 0.1), signed) + "M"
	if absf(v) >= 1000.0:
		return number(snappedf(v / 1000.0, 0.1), signed) + "k"
	return number(v, signed)

static func number(v: float, signed := false) -> String:
	if absf(v) < 0.005:
		return "0"
	var val := String.num(absf(v), 2).trim_suffix(".0")
	if B.lang == "sv":
		val = val.replace(".", ",")
	return ("−" if v < 0 else ("+" if signed else "")) + val
