extends RefCounted
class_name EquipmentUI

# Shared weapon stat calculation and segmented bar helper (used by InventoryUI & Armory).

static func _weapon_stat_bars(wep_id: String, skin_id: String) -> Array:
	var w: Dictionary = GameData.WEAPONS.get(wep_id, GameData.WEAPONS["rifle"])
	var sk := GameData.get_skin_bonuses(skin_id)
	var dmg := float(w["damage"]) * float(w["pellets"]) * float(sk.get("dmg_mult", 1.0))
	var rate := float(w["rate"]) * float(sk.get("rate_mult", 1.0))
	var spread := float(w["spread"])
	var mob := clampf(95.0 - float(w["length"]) * 38.0 + float(sk.get("speed_bonus", 0.0)) * 120.0, 28.0, 99.0)
	var rng := clampf(38.0 + float(w["length"]) * 62.0 - spread * 240.0 + float(sk.get("dmg_mult", 1.0) - 1.0) * 25.0, 22.0, 98.0)
	return [
		["DANO", clampi(int(round(dmg * 0.68)), 18, 100)],
		["VEL. DISPARO", clampi(int(round(rate * 6.8)), 14, 100)],
		["ALCANCE", clampi(int(round(rng)), 22, 100)],
		["PRECISÃO", clampi(int(round((1.0 - clampf(spread / 0.075, 0.0, 0.92)) * 100.0)), 18, 100)],
		["MOBILIDADE", clampi(int(round(mob)), 20, 100)],
	]

static func _make_segmented_bar(pct: int, fill_col: Color) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	hb.custom_minimum_size = Vector2(92, 10)
	var lit := int(round(float(pct) / 10.0))
	for i in 10:
		var seg := ColorRect.new()
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.custom_minimum_size = Vector2(6, 8)
		seg.color = fill_col if i < lit else Color("#1e293b")
		hb.add_child(seg)
	return hb
