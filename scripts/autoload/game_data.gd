extends Node

const SAVE_PATH := "user://voxel_zombie_bo2_save.json"

const START_POINTS := 500
const HIT_POINTS := 10
const KILL_POINTS := 60
const HEADSHOT_POINTS := 100
const PAP_COST := 5000
const BOX_COST := 950

const RARITY_COLORS := {
	"COMUM": Color("#94A3B8"),
	"INCOMUM": Color("#22C55E"),
	"RARA": Color("#3B82F6"),
	"ÉPICA": Color("#A855F7"),
	"LENDÁRIA": Color("#F59E0B"),
	"MÍTICA": Color("#EF4444"),
}

static var WEAPON_ROT_Y := {
	"pistol": 0.0,
	"mp5": 0.0,
	"ump": 0.0,
	"rifle": 0.0,
	"shotgun": 0.0,
	"famas": 0.0,
	"deagle": 0.0,
	"ak47": 0.0,
	"vector": 0.0,
	"p90": 0.0,
	"scar": -PI * 0.5,
	"aug": 0.0,
	"revolver": 0.0,
	"awp": 0.0,
	"autoShotgun": -PI * 0.5,
	"tacticalShotgun": -PI * 0.5,
	"burstRifle": -PI * 0.5,
	"lmg": PI * 0.5,
	"energy": PI * 0.5,
	"glock19": 0.0,
	"aks74u": 0.0,
	"m16a4": 0.0,
	"scar_h": 0.0,
	"spas12": 0.0,
	"rpd": 0.0,
	"barrett50": 0.0,
	"dragunov": 0.0,
	"ray_blaster": PI,
	"plasma_repeater": PI,
}

const SKIN_FAMILY_ROT_Y := {
	"t12": -PI * 0.5,
	"m338": -PI * 0.5,
	"x50": PI * 0.5,
}

static func skin_rot_y(weapon_id: String, skin_id: String = "standard") -> float:
	if skin_id != "standard" and WEAPON_SKINS.has(skin_id):
		var sk: Dictionary = WEAPON_SKINS[skin_id]
		if str(sk.get("glb", "")) != "":
			var fam := str(sk.get("family", ""))
			if SKIN_FAMILY_ROT_Y.has(fam):
				return float(SKIN_FAMILY_ROT_Y[fam])
	return float(WEAPON_ROT_Y.get(weapon_id, 0.0))

static var WEAPONS := {
	"pistol": {"name": "GLOCK-19 TACTICAL", "damage": 30.0, "head_mult": 2.1, "rate": 3.1, "mag": 8, "mag_step": 2, "reserve": 96, "unlock": 0, "pellets": 1, "spread": 0.005, "range": 60.0, "falloff": 22.0, "recoil": 0.024, "reload": 0.86, "rarity": "COMUM", "type": "pistol", "acquisition_source": "STARTER", "wall_price": 0, "ammo_price": 250, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/pistol.png", "model": "res://assets/weapons/models/pistols/glock_tactical.glb", "length": 0.36, "ads_fov": 62.0, "skin_family": "pistol", "pap_name": "MUSTANG & SALLY"},
	"glock19": {"name": "GLOCK-19 SPEC-OPS", "damage": 36.0, "head_mult": 2.1, "rate": 4.2, "mag": 15, "mag_step": 3, "reserve": 150, "unlock": 950, "pellets": 1, "spread": 0.006, "range": 62.0, "falloff": 24.0, "recoil": 0.021, "reload": 0.88, "rarity": "INCOMUM", "type": "pistol", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.80, "icon": "res://assets/ui/pistol.png", "model": "res://assets/weapons/models/pistols/glock_tactical.glb", "length": 0.36, "ads_fov": 62.0, "skin_family": "pistol", "pap_name": "VIPER G19-X"},
	"mp5": {"name": "DL-K4 HORNET SMG", "damage": 32.0, "head_mult": 1.8, "rate": 13.3, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 1000, "pellets": 1, "spread": 0.011, "range": 58.0, "falloff": 20.0, "recoil": 0.013, "reload": 0.90, "rarity": "INCOMUM", "type": "smg", "acquisition_source": "WALLBUY", "wall_price": 1000, "ammo_price": 500, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/mp5.png", "model": "res://assets/models/weapons/duskline/dlk4_smg.glb", "pbr_tex": "res://assets/models/weapons/duskline/dlk4_smg_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dlk4_smg_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dlk4_smg_normal.webp", "length": 0.62, "ads_fov": 58.0, "skin_family": "smg", "pap_name": "DL-K4 HYPERION"},
	"ump": {"name": "DL-K4 SPEC-45", "damage": 36.0, "head_mult": 1.8, "rate": 10.0, "mag": 25, "mag_step": 5, "reserve": 200, "unlock": 1400, "pellets": 1, "spread": 0.010, "range": 64.0, "falloff": 22.0, "recoil": 0.015, "reload": 0.98, "rarity": "RARA", "type": "smg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/ump.png", "model": "res://assets/models/weapons/duskline/dlk4_smg.glb", "pbr_tex": "res://assets/models/weapons/duskline/dlk4_smg_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dlk4_smg_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dlk4_smg_normal.webp", "length": 0.62, "ads_fov": 58.0, "skin_family": "smg", "pap_name": "UMBRA-45"},
	"aks74u": {"name": "AKS-74U", "damage": 39.0, "head_mult": 1.9, "rate": 11.8, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 1500, "pellets": 1, "spread": 0.011, "range": 66.0, "falloff": 24.0, "recoil": 0.014, "reload": 0.96, "rarity": "RARA", "type": "smg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/mp5.png", "model": "res://assets/weapons/models/smgs/aks74u_smg.glb", "length": 0.62, "ads_fov": 56.0, "skin_family": "smg", "pap_name": "KREMLIN 74-FU2"},
	"rifle": {"name": "DL-4 CARBINE", "damage": 46.0, "head_mult": 2.2, "rate": 12.5, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 1200, "pellets": 1, "spread": 0.008, "range": 90.0, "falloff": 34.0, "recoil": 0.017, "reload": 1.02, "rarity": "RARA", "type": "rifle", "acquisition_source": "WALLBUY", "wall_price": 1200, "ammo_price": 600, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/rifle.png", "model": "res://assets/models/weapons/duskline/dl4_carbine.glb", "pbr_tex": "res://assets/models/weapons/duskline/dl4_carbine_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dl4_carbine_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dl4_carbine_normal.webp", "length": 0.80, "ads_fov": 52.0, "skin_family": "rifle", "pap_name": "DL-4 PREDATOR-X"},
	"m16a4": {"name": "M16A4 TACTICAL", "damage": 52.0, "head_mult": 2.2, "rate": 11.5, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 1650, "pellets": 1, "spread": 0.007, "range": 94.0, "falloff": 36.0, "recoil": 0.016, "reload": 1.04, "rarity": "ÉPICA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.25, "pap_mag_mult": 1.75, "icon": "res://assets/ui/rifle.png", "model": "res://assets/weapons/models/rifles/m16_tactical.glb", "length": 0.80, "ads_fov": 52.0, "skin_family": "rifle", "pap_name": "SKULLCRUSHER M16"},
	"scar_h": {"name": "SCAR-H HEAVY", "damage": 64.0, "head_mult": 2.3, "rate": 9.4, "mag": 24, "mag_step": 4, "reserve": 192, "unlock": 2200, "pellets": 1, "spread": 0.008, "range": 96.0, "falloff": 38.0, "recoil": 0.020, "reload": 1.12, "rarity": "ÉPICA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.25, "pap_mag_mult": 1.75, "icon": "res://assets/ui/scar.png", "model": "res://assets/weapons/models/rifles/scar_h_heavy.glb", "length": 0.82, "ads_fov": 50.0, "skin_family": "rifle", "pap_name": "AGARTHAN REAPER"},
	"shotgun": {"name": "DL-12 IRONSIDE PUMP", "damage": 28.0, "head_mult": 1.5, "rate": 1.15, "mag": 8, "mag_step": 1, "reserve": 64, "unlock": 1000, "pellets": 8, "spread": 0.052, "range": 36.0, "falloff": 10.0, "recoil": 0.058, "reload": 1.18, "rarity": "INCOMUM", "type": "shotgun", "acquisition_source": "WALLBUY", "wall_price": 1000, "ammo_price": 500, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/shotgun.png", "model": "res://assets/models/weapons/duskline/dl12_shotgun.glb", "pbr_tex": "res://assets/models/weapons/duskline/dl12_shotgun_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dl12_shotgun_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dl12_shotgun_normal.webp", "length": 0.84, "ads_fov": 64.0, "skin_family": "t12", "pap_name": "DL-12 HADES BREACHER"},
	"spas12": {"name": "SPAS-12 COMBAT", "damage": 28.0, "head_mult": 1.5, "rate": 2.2, "mag": 8, "mag_step": 2, "reserve": 72, "unlock": 2100, "pellets": 8, "spread": 0.050, "range": 38.0, "falloff": 11.0, "recoil": 0.052, "reload": 1.22, "rarity": "ÉPICA", "type": "shotgun", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 2.0, "icon": "res://assets/ui/shotgun.png", "model": "res://assets/weapons/models/shotguns/spas12_auto.glb", "length": 0.80, "ads_fov": 64.0, "skin_family": "t12", "pap_name": "SPAZ-24 BREACHER"},
	"famas": {"name": "DL-K4 RAPID SMG", "damage": 33.0, "head_mult": 1.8, "rate": 13.5, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 1800, "pellets": 1, "spread": 0.012, "range": 60.0, "falloff": 20.0, "recoil": 0.014, "reload": 0.95, "rarity": "RARA", "type": "smg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/famas.png", "model": "res://assets/models/weapons/duskline/dlk4_smg.glb", "pbr_tex": "res://assets/models/weapons/duskline/dlk4_smg_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dlk4_smg_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dlk4_smg_normal.webp", "length": 0.62, "ads_fov": 56.0, "skin_family": "smg", "pap_name": "DL-K4 VIPER"},
	"deagle": {"name": "DESERT EAGLE .50", "damage": 84.0, "head_mult": 2.4, "rate": 2.0, "mag": 7, "mag_step": 1, "reserve": 70, "unlock": 1600, "pellets": 1, "spread": 0.006, "range": 74.0, "falloff": 30.0, "recoil": 0.038, "reload": 1.05, "rarity": "RARA", "type": "pistol", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/deagle.png", "model": "res://assets/weapons/models/pistols/glock_tactical.glb", "length": 0.40, "ads_fov": 60.0, "skin_family": "pistol", "pap_name": "GOLDEN REAPER"},
	"ak47": {"name": "DL-4 HEAVY CARBINE", "damage": 58.0, "head_mult": 2.2, "rate": 10.0, "mag": 30, "mag_step": 5, "reserve": 210, "unlock": 1500, "pellets": 1, "spread": 0.010, "range": 86.0, "falloff": 30.0, "recoil": 0.021, "reload": 1.12, "rarity": "ÉPICA", "type": "rifle", "acquisition_source": "WALLBUY", "wall_price": 1500, "ammo_price": 750, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/ak47.png", "model": "res://assets/models/weapons/duskline/dl4_carbine.glb", "pbr_tex": "res://assets/models/weapons/duskline/dl4_carbine_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dl4_carbine_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dl4_carbine_normal.webp", "length": 0.80, "ads_fov": 54.0, "skin_family": "rifle", "pap_name": "DL-4 REZURRECTOR"},
	"vector": {"name": "AKS-74U TACTICAL", "damage": 31.0, "head_mult": 1.8, "rate": 14.2, "mag": 36, "mag_step": 6, "reserve": 288, "unlock": 1650, "pellets": 1, "spread": 0.014, "range": 54.0, "falloff": 18.0, "recoil": 0.011, "reload": 0.92, "rarity": "ÉPICA", "type": "smg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/vector.png", "model": "res://assets/weapons/models/smgs/aks74u_smg.glb", "length": 0.62, "ads_fov": 58.0, "skin_family": "smg", "pap_name": "SPECTRE 74U"},
	"p90": {"name": "DL-K4 VECTOR 50", "damage": 34.0, "head_mult": 1.8, "rate": 13.8, "mag": 50, "mag_step": 5, "reserve": 300, "unlock": 2100, "pellets": 1, "spread": 0.013, "range": 58.0, "falloff": 19.0, "recoil": 0.012, "reload": 1.10, "rarity": "ÉPICA", "type": "smg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/p90.png", "model": "res://assets/models/weapons/duskline/dlk4_smg.glb", "pbr_tex": "res://assets/models/weapons/duskline/dlk4_smg_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dlk4_smg_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dlk4_smg_normal.webp", "length": 0.62, "ads_fov": 58.0, "skin_family": "smg", "pap_name": "VALKYRIE DL-50"},
	"scar": {"name": "T12 SANDSEA", "damage": 54.0, "head_mult": 2.2, "rate": 10.8, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 2600, "pellets": 1, "spread": 0.008, "range": 94.0, "falloff": 36.0, "recoil": 0.018, "reload": 1.14, "rarity": "ÉPICA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/scar.png", "model": "res://assets/models/weapon-skins/T12_Sandsea.glb", "length": 0.78, "ads_fov": 52.0, "skin_family": "t12", "pap_name": "AGARTHAN T12"},
	"aug": {"name": "DL-4 MARKSMAN", "damage": 50.0, "head_mult": 2.2, "rate": 11.5, "mag": 30, "mag_step": 5, "reserve": 240, "unlock": 2750, "pellets": 1, "spread": 0.007, "range": 96.0, "falloff": 38.0, "recoil": 0.015, "reload": 1.08, "rarity": "ÉPICA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/aug.png", "model": "res://assets/models/weapons/duskline/dl4_carbine.glb", "pbr_tex": "res://assets/models/weapons/duskline/dl4_carbine_albedo.webp", "pbr_arm": "res://assets/models/weapons/duskline/dl4_carbine_arm.webp", "pbr_norm": "res://assets/models/weapons/duskline/dl4_carbine_normal.webp", "length": 0.80, "ads_fov": 50.0, "skin_family": "m338", "pap_name": "DL-4 APEX"},
	"revolver": {"name": "PYTHON .357 TACTICAL", "damage": 102.0, "head_mult": 2.5, "rate": 1.65, "mag": 6, "mag_step": 1, "reserve": 54, "unlock": 2250, "pellets": 1, "spread": 0.004, "range": 78.0, "falloff": 32.0, "recoil": 0.044, "reload": 1.32, "rarity": "ÉPICA", "type": "pistol", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.25, "pap_mag_mult": 2.0, "icon": "res://assets/ui/revolver.png", "model": "res://assets/weapons/models/pistols/glock_tactical.glb", "length": 0.42, "ads_fov": 58.0, "skin_family": "pistol", "pap_name": "EXECUTIONER .357"},
	"awp": {"name": "BARRETT AWP .50", "damage": 240.0, "head_mult": 3.5, "rate": 0.80, "mag": 5, "mag_step": 1, "reserve": 40, "unlock": 2500, "pellets": 1, "spread": 0.001, "range": 160.0, "falloff": 90.0, "recoil": 0.070, "reload": 1.45, "rarity": "LENDÁRIA", "type": "sniper", "acquisition_source": "WALLBUY", "wall_price": 2500, "ammo_price": 1250, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.80, "icon": "res://assets/ui/awp.png", "model": "res://assets/weapons/models/snipers/barrett_50.glb", "length": 1.00, "ads_fov": 26.0, "skin_family": "m338", "pap_name": "CALAMITY .50"},
	"barrett50": {"name": "BARRETT .50 BMG", "damage": 290.0, "head_mult": 3.6, "rate": 1.15, "mag": 6, "mag_step": 1, "reserve": 48, "unlock": 3400, "pellets": 1, "spread": 0.001, "range": 180.0, "falloff": 100.0, "recoil": 0.076, "reload": 1.65, "rarity": "LENDÁRIA", "type": "sniper", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.3, "pap_mag_mult": 1.80, "icon": "res://assets/ui/awp.png", "model": "res://assets/weapons/models/snipers/barrett_50.glb", "length": 1.02, "ads_fov": 24.0, "skin_family": "m338", "pap_name": "MACRO ANNIHILATOR"},
	"dragunov": {"name": "DRAGUNOV SVD", "damage": 195.0, "head_mult": 3.2, "rate": 2.4, "mag": 10, "mag_step": 2, "reserve": 80, "unlock": 2900, "pellets": 1, "spread": 0.002, "range": 150.0, "falloff": 85.0, "recoil": 0.052, "reload": 1.38, "rarity": "LENDÁRIA", "type": "sniper", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.80, "icon": "res://assets/ui/awp.png", "model": "res://assets/weapons/models/snipers/dragunov_svd.glb", "length": 0.96, "ads_fov": 28.0, "skin_family": "m338", "pap_name": "PHANTOM SVD-X"},
	"autoShotgun": {"name": "T12 OCEAN", "damage": 22.0, "head_mult": 1.5, "rate": 3.2, "mag": 10, "mag_step": 2, "reserve": 80, "unlock": 2450, "pellets": 7, "spread": 0.058, "range": 34.0, "falloff": 9.0, "recoil": 0.044, "reload": 1.24, "rarity": "LENDÁRIA", "type": "shotgun", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.80, "icon": "res://assets/ui/auto-shotgun.png", "model": "res://assets/models/weapon-skins/T12_Ocean.glb", "length": 0.80, "ads_fov": 64.0, "skin_family": "t12", "pap_name": "HELLHOUND T12"},
	"tacticalShotgun": {"name": "T12 MAGMA", "damage": 30.0, "head_mult": 1.5, "rate": 1.65, "mag": 8, "mag_step": 2, "reserve": 72, "unlock": 2850, "pellets": 8, "spread": 0.048, "range": 40.0, "falloff": 11.0, "recoil": 0.054, "reload": 1.30, "rarity": "LENDÁRIA", "type": "shotgun", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/tactical-shotgun.png", "model": "res://assets/models/weapon-skins/T12_Magma.glb", "length": 0.80, "ads_fov": 62.0, "skin_family": "t12", "pap_name": "ZEUS CANNON"},
	"burstRifle": {"name": "M338 SNIPER", "damage": 62.0, "head_mult": 2.3, "rate": 8.5, "mag": 24, "mag_step": 4, "reserve": 192, "unlock": 3100, "pellets": 1, "spread": 0.005, "range": 105.0, "falloff": 44.0, "recoil": 0.019, "reload": 1.16, "rarity": "LENDÁRIA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/burst-rifle.png", "model": "res://assets/models/weapon-skins/M338_StarsStripes.glb", "length": 0.85, "ads_fov": 48.0, "skin_family": "m338", "pap_name": "CHRONO-M338"},
	"lmg": {"name": "X50 EMERALD", "damage": 48.0, "head_mult": 1.8, "rate": 11.2, "mag": 75, "mag_step": 10, "reserve": 375, "unlock": 3300, "pellets": 1, "spread": 0.014, "range": 86.0, "falloff": 28.0, "recoil": 0.014, "reload": 2.10, "rarity": "LENDÁRIA", "type": "lmg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/lmg.png", "model": "res://assets/models/weapon-skins/X50_Emerald_Graffiti.glb", "length": 0.86, "ads_fov": 56.0, "skin_family": "x50", "pap_name": "LAMENTATION X50"},
	"rpd": {"name": "RPD HEAVY LMG", "damage": 52.0, "head_mult": 1.8, "rate": 10.8, "mag": 90, "mag_step": 15, "reserve": 450, "unlock": 3500, "pellets": 1, "spread": 0.014, "range": 88.0, "falloff": 30.0, "recoil": 0.015, "reload": 2.25, "rarity": "LENDÁRIA", "type": "lmg", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.2, "pap_mag_mult": 1.75, "icon": "res://assets/ui/lmg.png", "model": "res://assets/weapons/models/lmgs/rpd_heavy.glb", "length": 0.86, "ads_fov": 56.0, "skin_family": "rifle", "pap_name": "RELATIVISTIC RPD"},
	"energy": {"name": "X50 BLACK HOLE", "damage": 60.0, "head_mult": 2.2, "rate": 12.2, "mag": 35, "mag_step": 5, "reserve": 245, "unlock": 4200, "pellets": 1, "spread": 0.004, "range": 115.0, "falloff": 50.0, "recoil": 0.013, "reload": 1.18, "rarity": "MÍTICA", "type": "rifle", "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.3, "pap_mag_mult": 1.80, "icon": "res://assets/ui/energy.png", "model": "res://assets/models/weapon-skins/X50_Black_Hole.glb", "length": 0.86, "ads_fov": 50.0, "skin_family": "x50", "pap_name": "RAY CANNON MK-II"},
	"ray_blaster": {"name": "RAY BLASTER MK-I", "damage": 165.0, "head_mult": 2.0, "rate": 3.2, "mag": 20, "mag_step": 4, "reserve": 160, "unlock": 5000, "pellets": 1, "spread": 0.003, "range": 110.0, "falloff": 55.0, "recoil": 0.020, "reload": 1.35, "rarity": "MÍTICA", "type": "special", "splash_radius": 2.8, "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.4, "pap_mag_mult": 2.0, "icon": "res://assets/ui/energy.png", "model": "res://assets/weapons/models/special/ray_blaster.glb", "length": 0.32, "ads_fov": 58.0, "skin_family": "pistol", "pap_name": "PORTER'S X2 RAY BLASTER"},
	"plasma_repeater": {"name": "PLASMA REPEATER", "damage": 82.0, "head_mult": 2.0, "rate": 8.8, "mag": 40, "mag_step": 8, "reserve": 280, "unlock": 5200, "pellets": 1, "spread": 0.005, "range": 110.0, "falloff": 50.0, "recoil": 0.012, "reload": 1.28, "rarity": "MÍTICA", "type": "special", "splash_radius": 1.9, "acquisition_source": "MYSTERY_BOX", "wall_price": 0, "ammo_price": 0, "pap_ammo_price": 4500, "pap_damage_mult": 2.35, "pap_mag_mult": 1.80, "icon": "res://assets/ui/energy.png", "model": "res://assets/weapons/models/special/plasma_repeater.glb", "length": 0.50, "ads_fov": 54.0, "skin_family": "smg", "pap_name": "HYPERNOVA MK-II"},
}

static var WEAPON_SKINS := {
	"standard": {"name": "PADRÃO (ESTOQUE)", "rarity": "COMUM", "cost": 0, "effect": "normal", "color": "#778995", "emissive": "", "tex": "", "glb": "", "family": "", "dmg_mult": 1.0, "rate_mult": 1.0, "reload_mult": 1.0, "mag_bonus": 0, "speed_bonus": 0.0, "lifesteal": 0, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Padrão de Fábrica", "power_desc": "Acabamento militar original balanceado sem modificações elementais."},
	"desert": {"name": "DESERT", "rarity": "INCOMUM", "cost": 700, "effect": "normal", "color": "#b89758", "emissive": "", "tex": "res://assets/textures/weapon-skins/desert_camo.jpg", "glb": "", "family": "", "dmg_mult": 1.08, "rate_mult": 1.04, "reload_mult": 1.0, "mag_bonus": 0, "speed_bonus": 0.05, "lifesteal": 0, "points_bonus": 5, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Miragem Tática", "power_desc": "+8% Dano, +5% Velocidade ao segurar e +$5 por abate."},
	"urban": {"name": "URBAN", "rarity": "INCOMUM", "cost": 720, "effect": "normal", "color": "#58646d", "emissive": "", "tex": "res://assets/textures/weapon-skins/urban_camo.jpg", "glb": "", "family": "", "dmg_mult": 1.05, "rate_mult": 1.12, "reload_mult": 0.90, "mag_bonus": 2, "speed_bonus": 0.04, "lifesteal": 0, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Operação Urbana", "power_desc": "+12% Cadência, -10% Recarga e +2 munições no pente."},
	"inferno": {"name": "INFERNO", "rarity": "RARA", "cost": 750, "effect": "fire", "color": "#ff4b1f", "emissive": "#ff2600", "tex": "res://assets/textures/weapon-skins/inferno_blaze.jpg", "glb": "", "family": "", "dmg_mult": 1.14, "rate_mult": 1.0, "reload_mult": 0.95, "mag_bonus": 0, "speed_bonus": 0.0, "lifesteal": 0, "points_bonus": 5, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Munição Incendiária", "power_desc": "+14% Dano e incendeia zumbis por 3.5s causando dano contínuo."},
	"tesla": {"name": "TESLA", "rarity": "RARA", "cost": 900, "effect": "electric", "color": "#45dfff", "emissive": "#00bfff", "tex": "res://assets/textures/weapon-skins/tesla_arc.jpg", "glb": "", "family": "", "dmg_mult": 1.12, "rate_mult": 1.10, "reload_mult": 0.92, "mag_bonus": 0, "speed_bonus": 0.03, "lifesteal": 0, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Bobina Tesla", "power_desc": "+12% Dano, +10% Cadência e dispara raio em cadeia em zumbis próximos."},
	"glacier": {"name": "GLACIAL", "rarity": "RARA", "cost": 900, "effect": "freeze", "color": "#bdeeff", "emissive": "#5da9ff", "tex": "res://assets/textures/weapon-skins/glacier_ice.jpg", "glb": "", "family": "", "dmg_mult": 1.12, "rate_mult": 1.0, "reload_mult": 0.92, "mag_bonus": 2, "speed_bonus": 0.0, "lifesteal": 0, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.05, "power_name": "Zero Absoluto", "power_desc": "+12% Dano e congela zumbis atingidos reduzindo a velocidade em 55%."},
	"blood": {"name": "BLOOD", "rarity": "RARA", "cost": 820, "effect": "vampire", "color": "#7e1522", "emissive": "#ef4444", "tex": "res://assets/textures/weapon-skins/blood_crimson.jpg", "glb": "", "family": "", "dmg_mult": 1.14, "rate_mult": 1.05, "reload_mult": 1.0, "mag_bonus": 0, "speed_bonus": 0.04, "lifesteal": 5, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Sede Vampírica", "power_desc": "+14% Dano e regenera +5 HP a cada zumbi eliminado."},
	"anime_slayer": {"name": "KIMONO SLAYER", "rarity": "RARA", "cost": 920, "effect": "fire", "color": "#10b981", "emissive": "#38bdf8", "tex": "res://assets/textures/weapon-skins/anime_slayer.jpg", "glb": "", "family": "", "dmg_mult": 1.16, "rate_mult": 1.08, "reload_mult": 0.90, "mag_bonus": 3, "speed_bonus": 0.06, "lifesteal": 2, "points_bonus": 10, "armor_mult": 1.0, "head_mult": 1.08, "power_name": "Respiração do Sol", "power_desc": "+16% Dano, +8% Cadência e corte flamejante em estilo anime samurai."},
	"ocean": {"name": "T12 OCEAN", "rarity": "RARA", "cost": 880, "effect": "freeze", "color": "#0ea5e9", "emissive": "#0284c7", "tex": "res://assets/textures/weapon-skins/ocean.png", "glb": "res://assets/models/weapon-skins/T12_Ocean.glb", "family": "t12", "dmg_mult": 1.16, "rate_mult": 1.06, "reload_mult": 0.85, "mag_bonus": 2, "speed_bonus": 0.05, "lifesteal": 0, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Maré Glacial", "power_desc": "+16% Dano, -15% Recarga e desacelera hordas com impacto gelado."},
	"paper_kite": {"name": "M338 PAPER KITE", "rarity": "RARA", "cost": 850, "effect": "normal", "color": "#38bdf8", "emissive": "", "tex": "res://assets/textures/weapon-skins/paper_kite.png", "glb": "res://assets/models/weapon-skins/M338_PaperKite.glb", "family": "m338", "dmg_mult": 1.12, "rate_mult": 1.08, "reload_mult": 0.88, "mag_bonus": 3, "speed_bonus": 0.08, "lifesteal": 0, "points_bonus": 10, "armor_mult": 1.0, "head_mult": 1.05, "power_name": "Vento Cortante", "power_desc": "+12% Dano, +8% Velocidade, -12% Recarga e +$10 por abate."},
	"cyber": {"name": "CYBER VOLT", "rarity": "ÉPICA", "cost": 1020, "effect": "electric", "color": "#22d3ee", "emissive": "#06b6d4", "tex": "res://assets/textures/weapon-skins/cyber_volt.jpg", "glb": "", "family": "", "dmg_mult": 1.16, "rate_mult": 1.15, "reload_mult": 0.85, "mag_bonus": 4, "speed_bonus": 0.06, "lifesteal": 0, "points_bonus": 5, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Overclock Cyber", "power_desc": "+16% Dano, +15% Cadência, -15% Recarga e choque elétrico em cadeia."},
	"anime_saiyan": {"name": "SAIYAN ULTRA", "rarity": "ÉPICA", "cost": 1220, "effect": "electric", "color": "#facc15", "emissive": "#38bdf8", "tex": "res://assets/textures/weapon-skins/anime_saiyan.jpg", "glb": "", "family": "", "dmg_mult": 1.22, "rate_mult": 1.14, "reload_mult": 0.85, "mag_bonus": 5, "speed_bonus": 0.08, "lifesteal": 3, "points_bonus": 12, "armor_mult": 1.12, "head_mult": 1.10, "power_name": "Instinto Relâmpago", "power_desc": "+22% Dano, +14% Cadência, aura dourada de plasma e choque elétrico."},
	"nightmare_candy": {"name": "T12 NIGHTMARE CANDY", "rarity": "ÉPICA", "cost": 1100, "effect": "poison", "color": "#ff7a18", "emissive": "#a855f7", "tex": "res://assets/textures/weapon-skins/nightmare_candy.png", "glb": "res://assets/models/weapon-skins/T12_Nightmare_Candy.glb", "family": "t12", "dmg_mult": 1.18, "rate_mult": 1.10, "reload_mult": 0.90, "mag_bonus": 2, "speed_bonus": 0.04, "lifesteal": 3, "points_bonus": 0, "armor_mult": 1.0, "head_mult": 1.0, "power_name": "Toxina Pesadelo", "power_desc": "+18% Dano, +10% Cadência, veneno corrosivo e +3 HP por abate."},
	"sandsea": {"name": "T12 SANDSEA", "rarity": "ÉPICA", "cost": 1050, "effect": "piercing", "color": "#eab308", "emissive": "#ca8a04", "tex": "res://assets/textures/weapon-skins/sandsea.png", "glb": "res://assets/models/weapon-skins/T12_Sandsea.glb", "family": "t12", "dmg_mult": 1.18, "rate_mult": 1.05, "reload_mult": 0.90, "mag_bonus": 4, "speed_bonus": 0.04, "lifesteal": 0, "points_bonus": 10, "armor_mult": 1.28, "head_mult": 1.0, "power_name": "Munição Perfurante", "power_desc": "+18% Dano e +28% Dano extra contra Blindados, Tanques e Boss."},
	"butterfly": {"name": "M338 BUTTERFLY", "rarity": "ÉPICA", "cost": 1150, "effect": "electric", "color": "#c084fc", "emissive": "#9333ea", "tex": "res://assets/textures/weapon-skins/butterfly.png", "glb": "res://assets/models/weapon-skins/M338_Butterfly.glb", "family": "m338", "dmg_mult": 1.20, "rate_mult": 1.12, "reload_mult": 0.88, "mag_bonus": 3, "speed_bonus": 0.07, "lifesteal": 0, "points_bonus": 10, "armor_mult": 1.0, "head_mult": 1.10, "power_name": "Arco Arcano", "power_desc": "+20% Dano, +12% Cadência, +10% Headshot e raio elétrico em área."},
	"stars_stripes": {"name": "M338 STARS & STRIPES", "rarity": "ÉPICA", "cost": 1080, "effect": "piercing", "color": "#ef4444", "emissive": "#1d4ed8", "tex": "res://assets/textures/weapon-skins/stars_stripes.png", "glb": "res://assets/models/weapon-skins/M338_StarsStripes.glb", "family": "m338", "dmg_mult": 1.20, "rate_mult": 1.08, "reload_mult": 0.85, "mag_bonus": 4, "speed_bonus": 0.0, "lifesteal": 0, "points_bonus": 10, "armor_mult": 1.32, "head_mult": 1.08, "power_name": "Calibre Pesado", "power_desc": "+20% Dano, -15% Recarga e +32% Dano perfurante em Blindados/Boss."},
	"toxic": {"name": "TOXIC", "rarity": "ÉPICA", "cost": 980, "effect": "poison", "color": "#73ff3a", "emissive": "#42ff16", "tex": "res://assets/textures/weapon-skins/toxic_viper.jpg", "glb": "", "family": "", "dmg_mult": 1.18, "rate_mult": 1.08, "reload_mult": 0.90, "mag_bonus": 3, "speed_bonus": 0.03, "lifesteal": 0, "points_bonus": 5, "armor_mult": 1.10, "head_mult": 1.0, "power_name": "Ácido Bio-Viper", "power_desc": "+18% Dano e aplica ácido venenoso que corrói zumbis por 4.5s."},
	"neon": {"name": "NEON OVERDRIVE", "rarity": "LENDÁRIA", "cost": 1320, "effect": "electric", "color": "#ec4899", "emissive": "#f43f5e", "tex": "res://assets/textures/weapon-skins/neon_overdrive.jpg", "glb": "", "family": "", "dmg_mult": 1.22, "rate_mult": 1.16, "reload_mult": 0.84, "mag_bonus": 5, "speed_bonus": 0.10, "lifesteal": 4, "points_bonus": 15, "armor_mult": 1.0, "head_mult": 1.10, "power_name": "Sobrecarga Neon", "power_desc": "+22% Dano, +16% Cadência, +10% Velocidade, raio elétrico e +4 HP/abate."},
	"magma": {"name": "T12 MAGMA", "rarity": "LENDÁRIA", "cost": 1250, "effect": "burn_boom", "color": "#ff3b14", "emissive": "#ff2200", "tex": "res://assets/textures/weapon-skins/magma.png", "glb": "res://assets/models/weapon-skins/T12_Magma.glb", "family": "t12", "dmg_mult": 1.26, "rate_mult": 1.08, "reload_mult": 0.88, "mag_bonus": 4, "speed_bonus": 0.04, "lifesteal": 0, "points_bonus": 15, "armor_mult": 1.15, "head_mult": 1.05, "power_name": "Erupção Magmática", "power_desc": "+26% Dano, incendeia inimigos e explode zumbis ao abater em área!"},
	"angel": {"name": "M338 ANGEL", "rarity": "LENDÁRIA", "cost": 1350, "effect": "electric", "color": "#f8fafc", "emissive": "#38bdf8", "tex": "res://assets/textures/weapon-skins/angel.png", "glb": "res://assets/models/weapon-skins/M338_Angel.glb", "family": "m338", "dmg_mult": 1.24, "rate_mult": 1.10, "reload_mult": 0.85, "mag_bonus": 4, "speed_bonus": 0.06, "lifesteal": 6, "points_bonus": 15, "armor_mult": 1.0, "head_mult": 1.15, "power_name": "Juízo Celestial", "power_desc": "+24% Dano, +15% Crítico Headshot, raio em cadeia e cura +6 HP por abate."},
	"emerald_graffiti": {"name": "X50 EMERALD GRAFFITI", "rarity": "LENDÁRIA", "cost": 1450, "effect": "poison", "color": "#10b981", "emissive": "#059669", "tex": "res://assets/textures/weapon-skins/emerald_graffiti.png", "glb": "res://assets/models/weapon-skins/X50_Emerald_Graffiti.glb", "family": "x50", "dmg_mult": 1.25, "rate_mult": 1.10, "reload_mult": 0.85, "mag_bonus": 8, "speed_bonus": 0.05, "lifesteal": 4, "points_bonus": 15, "armor_mult": 1.12, "head_mult": 1.0, "power_name": "Praga Esmeralda", "power_desc": "+25% Dano, +8 Balas no pente, veneno letal e +4 HP por abate."},
	"hallow_night": {"name": "X50 HALLOW NIGHT", "rarity": "LENDÁRIA", "cost": 1500, "effect": "burn_boom", "color": "#f59e0b", "emissive": "#d97706", "tex": "res://assets/textures/weapon-skins/hallow_night.png", "glb": "res://assets/models/weapon-skins/X50_Hallow_Night.glb", "family": "x50", "dmg_mult": 1.26, "rate_mult": 1.12, "reload_mult": 0.86, "mag_bonus": 6, "speed_bonus": 0.05, "lifesteal": 4, "points_bonus": 15, "armor_mult": 1.10, "head_mult": 1.12, "power_name": "Chama Espectral", "power_desc": "+26% Dano, explosão flamejante ao abater e +4 HP drenados."},
	"dragon": {"name": "DRAGÃO RUBI", "rarity": "LENDÁRIA", "cost": 1550, "effect": "fire", "color": "#dc2626", "emissive": "#f59e0b", "tex": "res://assets/textures/weapon-skins/dragon_ruby.jpg", "glb": "", "family": "", "dmg_mult": 1.28, "rate_mult": 1.08, "reload_mult": 0.84, "mag_bonus": 5, "speed_bonus": 0.06, "lifesteal": 3, "points_bonus": 20, "armor_mult": 1.22, "head_mult": 1.25, "power_name": "Sopro do Dragão", "power_desc": "+28% Dano, +25% Headshot, +22% vs Boss e munição flamejante."},
	"gold": {"name": "GOLD IMPERIAL", "rarity": "LENDÁRIA", "cost": 1400, "effect": "vampire", "color": "#f5c542", "emissive": "#ffb400", "tex": "res://assets/textures/weapon-skins/gold_imperial.jpg", "glb": "", "family": "", "dmg_mult": 1.25, "rate_mult": 1.10, "reload_mult": 0.82, "mag_bonus": 6, "speed_bonus": 0.06, "lifesteal": 5, "points_bonus": 35, "armor_mult": 1.15, "head_mult": 1.15, "power_name": "Toque de Midas", "power_desc": "+25% Dano, +$35 extras + +2 Moedas no abate e +5 HP por eliminação!"},
	"anime_shinobi": {"name": "SHINOBI KURAMA", "rarity": "LENDÁRIA", "cost": 1580, "effect": "burn_boom", "color": "#ff6a00", "emissive": "#ff4500", "tex": "res://assets/textures/weapon-skins/anime_shinobi.jpg", "glb": "", "family": "", "dmg_mult": 1.28, "rate_mult": 1.14, "reload_mult": 0.82, "mag_bonus": 6, "speed_bonus": 0.10, "lifesteal": 5, "points_bonus": 20, "armor_mult": 1.18, "head_mult": 1.15, "power_name": "Chakra Nove Caudas", "power_desc": "+28% Dano, +14% Cadência, +10% Velocidade e explosão flamejante Shinobi!"},
	"anime_pirate": {"name": "GEAR V PIRATE", "rarity": "LENDÁRIA", "cost": 1620, "effect": "electric", "color": "#ef4444", "emissive": "#facc15", "tex": "res://assets/textures/weapon-skins/anime_pirate.jpg", "glb": "", "family": "", "dmg_mult": 1.28, "rate_mult": 1.12, "reload_mult": 0.82, "mag_bonus": 6, "speed_bonus": 0.09, "lifesteal": 6, "points_bonus": 25, "armor_mult": 1.20, "head_mult": 1.16, "power_name": "Haki do Rei", "power_desc": "+28% Dano, raio dourado em cadeia, +$25 extras e +6 HP por abate!"},
	"black_hole": {"name": "X50 BLACK HOLE", "rarity": "MÍTICA", "cost": 1850, "effect": "black_hole", "color": "#f97316", "emissive": "#ea580c", "tex": "res://assets/textures/weapon-skins/black_hole.png", "glb": "res://assets/models/weapon-skins/X50_Black_Hole.glb", "family": "x50", "dmg_mult": 1.35, "rate_mult": 1.15, "reload_mult": 0.78, "mag_bonus": 10, "speed_bonus": 0.10, "lifesteal": 7, "points_bonus": 25, "armor_mult": 1.35, "head_mult": 1.20, "power_name": "Singularidade Mítica", "power_desc": "+35% Dano, +15% Cadência, -22% Recarga, drena +7 HP e cria pulso gravitacional elétrico!"},
}

const CRATE_TIER_LABELS := {
	"INCOMUM": "Verde (Incomum)",
	"RARA": "Azul (Rara)",
	"ÉPICA": "Roxo (Épica)",
	"LENDÁRIA": "Dourado (Lendária)",
	"MÍTICA": "Vermelho (Mítica)",
}

const SKIN_CRATES := [
	{
		"id": "anime",
		"name": "Caixa de Anime",
		"is_new": true,
		"cost": 90,
		"body_color": Color("#d8dee9"),
		"accent_color": Color("#f43f5e"),
		"items": [
			{"skin": "urban", "weapon": "p90", "weight": 26.0},
			{"skin": "desert", "weapon": "mp5", "weight": 24.0},
			{"skin": "anime_slayer", "weapon": "ak47", "weight": 18.0},
			{"skin": "paper_kite", "weapon": "burstRifle", "weight": 11.0},
			{"skin": "anime_saiyan", "weapon": "rifle", "weight": 11.5},
			{"skin": "anime_shinobi", "weapon": "ak47", "weight": 4.2},
			{"skin": "anime_pirate", "weapon": "scar_h", "weight": 4.0},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
	{
		"id": "viridiana",
		"name": "Caixa Viridiana",
		"is_new": false,
		"cost": 100,
		"body_color": Color("#1d5e3a"),
		"accent_color": Color("#4ade80"),
		"items": [
			{"skin": "desert", "weapon": "shotgun", "weight": 31.0},
			{"skin": "urban", "weapon": "ump", "weight": 29.0},
			{"skin": "glacier", "weapon": "rifle", "weight": 13.0},
			{"skin": "tesla", "weapon": "vector", "weight": 11.0},
			{"skin": "toxic", "weapon": "ak47", "weight": 10.5},
			{"skin": "emerald_graffiti", "weapon": "lmg", "weight": 4.2},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
	{
		"id": "nebula",
		"name": "Caixa de Nebula",
		"is_new": false,
		"cost": 120,
		"body_color": Color("#2e184f"),
		"accent_color": Color("#a855f7"),
		"items": [
			{"skin": "urban", "weapon": "pistol", "weight": 30.0},
			{"skin": "desert", "weapon": "deagle", "weight": 30.0},
			{"skin": "tesla", "weapon": "mp5", "weight": 13.0},
			{"skin": "ocean", "weapon": "autoShotgun", "weight": 11.0},
			{"skin": "nightmare_candy", "weapon": "tacticalShotgun", "weight": 6.0},
			{"skin": "butterfly", "weapon": "burstRifle", "weight": 4.5},
			{"skin": "hallow_night", "weapon": "lmg", "weight": 4.2},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
	{
		"id": "finish_line",
		"name": "Linha de Chegada",
		"is_new": false,
		"cost": 110,
		"body_color": Color("#1e242d"),
		"accent_color": Color("#e2e8f0"),
		"items": [
			{"skin": "urban", "weapon": "mp5", "weight": 30.0},
			{"skin": "desert", "weapon": "rifle", "weight": 30.0},
			{"skin": "blood", "weapon": "deagle", "weight": 13.0},
			{"skin": "paper_kite", "weapon": "burstRifle", "weight": 11.0},
			{"skin": "stars_stripes", "weapon": "burstRifle", "weight": 10.5},
			{"skin": "gold", "weapon": "revolver", "weight": 4.2},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
	{
		"id": "apex",
		"name": "Caixa Apex",
		"is_new": false,
		"cost": 135,
		"body_color": Color("#1b1726"),
		"accent_color": Color("#c084fc"),
		"items": [
			{"skin": "desert", "weapon": "ak47", "weight": 30.0},
			{"skin": "urban", "weapon": "aug", "weight": 30.0},
			{"skin": "inferno", "weapon": "ak47", "weight": 13.0},
			{"skin": "glacier", "weapon": "awp", "weight": 11.0},
			{"skin": "sandsea", "weapon": "scar", "weight": 10.5},
			{"skin": "magma", "weapon": "tacticalShotgun", "weight": 2.4},
			{"skin": "emerald_graffiti", "weapon": "lmg", "weight": 1.8},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
	{
		"id": "lionheart",
		"name": "Coração de Leão",
		"is_new": false,
		"cost": 150,
		"body_color": Color("#2a1619"),
		"accent_color": Color("#ef4444"),
		"items": [
			{"skin": "desert", "weapon": "rifle", "weight": 29.0},
			{"skin": "urban", "weapon": "p90", "weight": 29.0},
			{"skin": "blood", "weapon": "shotgun", "weight": 14.0},
			{"skin": "inferno", "weapon": "famas", "weight": 12.0},
			{"skin": "stars_stripes", "weapon": "burstRifle", "weight": 5.5},
			{"skin": "sandsea", "weapon": "scar", "weight": 5.0},
			{"skin": "gold", "weapon": "revolver", "weight": 1.5},
			{"skin": "magma", "weapon": "tacticalShotgun", "weight": 1.4},
			{"skin": "angel", "weapon": "awp", "weight": 1.3},
			{"skin": "black_hole", "weapon": "energy", "weight": 1.3},
		],
	},
]

const PERKS := {
	"juggernog": {"name": "JUGGERNOG", "cost": 2500, "color": Color("#d91e2a"), "desc": "+150 Vida Máxima", "pos": Vector3(-46, 0, -10), "zone": "west"},
	"speedCola": {"name": "SPEED COLA", "cost": 3000, "color": Color("#27c957"), "desc": "Recarga 2x mais rápida", "pos": Vector3(46, 0, -10), "zone": "east"},
	"doubleTap": {"name": "DOUBLE TAP II", "cost": 2000, "color": Color("#f59e0b"), "desc": "+35% Cadência e Dano", "pos": Vector3(46, 0, 22), "zone": "east"},
	"staminUp": {"name": "STAMIN-UP", "cost": 2000, "color": Color("#facc15"), "desc": "+25% Velocidade", "pos": Vector3(-16, 0, 28), "zone": "courtyard"},
}

const DOORS := [
	{"id": "west", "name": "GALPÃO DE ARMAS (OESTE)", "cost": 750, "pos": Vector3(-24, 2.1, 4), "size": Vector3(1.2, 4.2, 9.5), "zone": "west"},
	{"id": "east", "name": "LABORATÓRIO 935 (LESTE)", "cost": 1000, "pos": Vector3(24, 2.1, 4), "size": Vector3(1.2, 4.2, 9.5), "zone": "east"},
	{"id": "north", "name": "PASSARELA / CATWALK (NORTE)", "cost": 1250, "pos": Vector3(0, 2.1, -16), "size": Vector3(11.0, 4.2, 1.2), "zone": "north"},
]

const WALL_BUYS := [
	{"id": "wb_rifle", "weapon": "rifle", "cost": 1200, "ammo_cost": 600, "pos": Vector3(-23.1, 1.75, 14.0), "rot_y": PI * 0.5, "zone": "courtyard"},
	{"id": "wb_shotgun", "weapon": "shotgun", "cost": 1000, "ammo_cost": 500, "pos": Vector3(23.1, 1.75, 14.0), "rot_y": -PI * 0.5, "zone": "courtyard"},
	{"id": "wb_mp5", "weapon": "mp5", "cost": 1000, "ammo_cost": 500, "pos": Vector3(-38.0, 1.75, 43.6), "rot_y": PI, "zone": "west"},
	{"id": "wb_ak47", "weapon": "ak47", "cost": 1500, "ammo_cost": 750, "pos": Vector3(38.0, 1.75, 43.6), "rot_y": PI, "zone": "east"},
	{"id": "wb_awp", "weapon": "awp", "cost": 2500, "ammo_cost": 1250, "pos": Vector3(0.0, 1.75, -63.6), "rot_y": 0.0, "zone": "north"},
]

static var ZOMBIES := {
	"normal": {"name": "Infectado", "hp": 150.0, "speed": 1.9, "damage": 25.0, "scale": 1.0, "anim": "walk", "tint": Color("#d6ded0")},
}

# Exact Call of Duty: Black Ops II early-round zombie totals (Rounds 1..9 for 1..4 players)
const BO2_EARLY_ROUNDS := {
	1: [6, 8, 13, 18, 24, 27, 28, 28, 29],
	2: [7, 9, 15, 21, 27, 31, 32, 33, 34],
	3: [9, 10, 18, 25, 32, 38, 40, 43, 45],
	4: [10, 12, 21, 29, 37, 45, 49, 52, 56],
}

const MYSTERY_BOX_POS := Vector3(-42.0, 0.5, 8.0)
const PAP_POS := Vector3(0.0, 1.1, -5.0)
const ARMORY_POS := Vector3(0.0, 0.55, 22.0)

static var MAPS := {
	"hospital": {
		"id": "hospital",
		"name": "HOSPITAL ABANDONADO — ALA 935",
		"subtitle": "Complexo hospitalar compacto (76x64m): recepção central, alas oeste/leste conectadas ao anel do necrotério.",
		"scene": "res://scenes/world_hospital.tscn",
		"spawn_pos": Vector3(0.0, 0.2, 20.0),
		"spawn_yaw": 0.0,
		"doors": [
			{"id": "west", "name": "ALA DE INTERNAÇÃO (OESTE)", "cost": 750, "pos": Vector3(-16.0, 1.9, 10.0), "size": Vector3(1.0, 3.8, 6.0), "zone": "west"},
			{"id": "east", "name": "ALA CIRÚRGICA (LESTE)", "cost": 1000, "pos": Vector3(16.0, 1.9, 10.0), "size": Vector3(1.0, 3.8, 6.0), "zone": "east"},
			{"id": "north", "name": "ANEL DO NECROTÉRIO (NORTE)", "cost": 1250, "pos": Vector3(0.0, 1.9, 2.0), "size": Vector3(7.0, 3.8, 1.0), "zone": "north"},
		],
		"wall_buys": [
			{"id": "hosp_wb_mp5", "weapon": "mp5", "cost": 1000, "ammo_cost": 500, "pos": Vector3(-15.475, 1.55, 21.0), "rot_y": PI * 0.5, "zone": "start"},
			{"id": "hosp_wb_shotgun", "weapon": "shotgun", "cost": 1000, "ammo_cost": 500, "pos": Vector3(15.475, 1.55, 21.0), "rot_y": -PI * 0.5, "zone": "start"},
			{"id": "hosp_wb_rifle", "weapon": "rifle", "cost": 1200, "ammo_cost": 600, "pos": Vector3(-27.0, 1.55, 33.375), "rot_y": PI, "zone": "west"},
			{"id": "hosp_wb_ak47", "weapon": "ak47", "cost": 1500, "ammo_cost": 750, "pos": Vector3(27.0, 1.55, 33.375), "rot_y": PI, "zone": "east"},
			{"id": "hosp_wb_awp", "weapon": "awp", "cost": 2500, "ammo_cost": 1250, "pos": Vector3(0.0, 1.55, -29.375), "rot_y": 0.0, "zone": "north"},
		],
		"perks": {
			"juggernog": {"name": "JUGGERNOG", "cost": 2500, "color": Color("#d91e2a"), "desc": "+150 Vida Máxima", "pos": Vector3(-34.5, 0.0, -4.0), "zone": "west"},
			"speedCola": {"name": "SPEED COLA", "cost": 3000, "color": Color("#27c957"), "desc": "Recarga 2x mais rápida", "pos": Vector3(34.5, 0.0, -4.0), "zone": "east"},
			"doubleTap": {"name": "DOUBLE TAP II", "cost": 2000, "color": Color("#f59e0b"), "desc": "+35% Cadência e Dano", "pos": Vector3(24.0, 0.0, 29.0), "zone": "east"},
			"staminUp": {"name": "STAMIN-UP", "cost": 2000, "color": Color("#facc15"), "desc": "+25% Velocidade", "pos": Vector3(-12.0, 0.0, 29.0), "zone": "start"},
		},
		"mystery_box_pos": Vector3(-24.0, 0.5, 29.0),
		"pap_pos": Vector3(0.0, 1.1, -24.5),
		"armory_pos": Vector3(12.5, 0.55, 5.5),
		"windows": [
			{"zone": "start", "pos": Vector3(-8.0, 0.0, 34.0), "rot_y": PI, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "start", "pos": Vector3(8.0, 0.0, 34.0), "rot_y": PI, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "west", "pos": Vector3(-38.0, 0.0, 2.0), "rot_y": PI * 0.5, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "west", "pos": Vector3(-38.0, 0.0, 22.0), "rot_y": PI * 0.5, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "east", "pos": Vector3(38.0, 0.0, 2.0), "rot_y": -PI * 0.5, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "east", "pos": Vector3(38.0, 0.0, 22.0), "rot_y": -PI * 0.5, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "north", "pos": Vector3(-18.0, 0.0, -30.0), "rot_y": 0.0, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "north", "pos": Vector3(18.0, 0.0, -30.0), "rot_y": 0.0, "depth": 1.20, "alcove": true, "wall_h": 5.20},
			{"zone": "north", "pos": Vector3(38.0, 0.0, -20.0), "rot_y": -PI * 0.5, "depth": 1.20, "alcove": true, "wall_h": 5.20},
		],
		"zombie_spawns": {
			"start": [Vector3(-8.0, 0.2, 34.0), Vector3(8.0, 0.2, 34.0)],
			"west": [Vector3(-38.0, 0.2, 2.0), Vector3(-38.0, 0.2, 22.0)],
			"east": [Vector3(38.0, 0.2, 2.0), Vector3(38.0, 0.2, 22.0)],
			"north": [Vector3(-18.0, 0.2, -30.0), Vector3(18.0, 0.2, -30.0), Vector3(38.0, 0.2, -20.0)],
		},
	},
	"escola": {
		"id": "escola",
		"name": "ESCOLA ABANDONADA — BLOCO 205",
		"subtitle": "Campus escolar amplo (78x56m): pátio central, Sala 103 oeste, Biblioteca leste e Ginásio Norte em circuito contínuo.",
		"scene": "res://scenes/world_escola.tscn",
		"spawn_pos": Vector3(0.0, 0.2, 11.0),
		"spawn_yaw": 0.0,
		"doors": [
			{"id": "west", "name": "SALA DE AULA 103 (OESTE)", "cost": 750, "pos": Vector3(-13.0, 1.9, 11.0), "size": Vector3(0.6, 3.8, 5.0), "zone": "west"},
			{"id": "east", "name": "BIBLIOTECA ESCOLAR (LESTE)", "cost": 1000, "pos": Vector3(13.0, 1.9, 11.0), "size": Vector3(0.6, 3.8, 5.0), "zone": "east"},
			{"id": "north", "name": "GINÁSIO & AUDITÓRIO (NORTE)", "cost": 1500, "pos": Vector3(0.0, 1.9, 0.0), "size": Vector3(5.0, 3.8, 0.6), "zone": "north"},
		],
		"wall_buys": [
			{"id": "esc_wb_mp5", "weapon": "mp5", "cost": 1000, "ammo_cost": 500, "pos": Vector3(-7.5, 1.55, 0.325), "rot_y": 0.0, "zone": "start"},
			{"id": "esc_wb_shotgun", "weapon": "shotgun", "cost": 1000, "ammo_cost": 500, "pos": Vector3(7.5, 1.55, 0.325), "rot_y": 0.0, "zone": "start"},
			{"id": "esc_wb_rifle", "weapon": "rifle", "cost": 1200, "ammo_cost": 600, "pos": Vector3(-26.0, 1.55, 21.575), "rot_y": PI, "zone": "west"},
			{"id": "esc_wb_ak47", "weapon": "ak47", "cost": 1500, "ammo_cost": 750, "pos": Vector3(26.0, 1.55, 21.575), "rot_y": PI, "zone": "east"},
			{"id": "esc_wb_awp", "weapon": "awp", "cost": 2500, "ammo_cost": 1250, "pos": Vector3(0.0, 1.55, -33.575), "rot_y": 0.0, "zone": "north"},
		],
		"perks": {
			"juggernog": {"name": "JUGGERNOG", "cost": 2500, "color": Color("#d91e2a"), "desc": "+150 Vida Máxima", "pos": Vector3(-35.5, 0.0, 19.0), "zone": "west"},
			"speedCola": {"name": "SPEED COLA", "cost": 3000, "color": Color("#27c957"), "desc": "Recarga 2x mais rápida", "pos": Vector3(35.5, 0.0, 19.0), "zone": "east"},
			"doubleTap": {"name": "DOUBLE TAP II", "cost": 2000, "color": Color("#f59e0b"), "desc": "+35% Cadência e Dano", "pos": Vector3(34.0, 0.0, -30.5), "zone": "north"},
			"staminUp": {"name": "STAMIN-UP", "cost": 2000, "color": Color("#facc15"), "desc": "+25% Velocidade", "pos": Vector3(9.5, 0.0, 4.5), "zone": "start"},
		},
		"mystery_box_pos": Vector3(-9.5, 0.5, 4.5),
		"pap_pos": Vector3(0.0, 1.1, -26.0),
		"armory_pos": Vector3(35.5, 0.55, 7.5),
		"windows": [
			{"zone": "start", "pos": Vector3(-8.0, 0.0, 22.0), "rot_y": PI, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "start", "pos": Vector3(0.0, 0.0, 22.0), "rot_y": PI, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "start", "pos": Vector3(8.0, 0.0, 22.0), "rot_y": PI, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "west", "pos": Vector3(-39.0, 0.0, 1.0), "rot_y": PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "west", "pos": Vector3(-39.0, 0.0, 14.0), "rot_y": PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "east", "pos": Vector3(39.0, 0.0, 1.0), "rot_y": -PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "east", "pos": Vector3(39.0, 0.0, 14.0), "rot_y": -PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.00},
			{"zone": "north", "pos": Vector3(-20.0, 0.0, -34.0), "rot_y": 0.0, "depth": 0.80, "alcove": true, "wall_h": 5.60},
			{"zone": "north", "pos": Vector3(20.0, 0.0, -34.0), "rot_y": 0.0, "depth": 0.80, "alcove": true, "wall_h": 5.60},
		],
		"zombie_spawns": {
			"start": [Vector3(-8.0, 0.2, 22.0), Vector3(0.0, 0.2, 22.0), Vector3(8.0, 0.2, 22.0)],
			"west": [Vector3(-39.0, 0.2, 1.0), Vector3(-39.0, 0.2, 14.0)],
			"east": [Vector3(39.0, 0.2, 1.0), Vector3(39.0, 0.2, 14.0)],
			"north": [Vector3(-20.0, 0.2, -34.0), Vector3(20.0, 0.2, -34.0)],
		},
	},
	"tacos": {
		"id": "tacos",
		"name": "DUSKLINE — DEPOT 9 (PÁTIO FERROVIÁRIO)",
		"subtitle": "Pátio ferroviário industrial ao pôr do sol (58x79m): Galpão Principal, Mezanino, Anexo Leste, Vagões, 8 Barris Explosivos e Torreta Sentinela.",
		"scene": "res://scenes/world_tacos.tscn",
		"open_map": true,
		"spawn_pos": Vector3(0.0, 0.2, 6.0),
		"spawn_yaw": 0.0,
		"doors": [],
		"wall_buys": [
			{"id": "d9_wb_mp5", "weapon": "mp5", "cost": 1000, "ammo_cost": 500, "pos": Vector3(-11.975, 1.55, 6.4), "rot_y": PI * 0.5, "zone": "start"},
			{"id": "d9_wb_shotgun", "weapon": "shotgun", "cost": 1000, "ammo_cost": 500, "pos": Vector3(11.975, 1.55, 1.8), "rot_y": -PI * 0.5, "zone": "start"},
			{"id": "d9_wb_rifle", "weapon": "rifle", "cost": 1200, "ammo_cost": 600, "pos": Vector3(0.0, 1.55, 13.975), "rot_y": PI, "zone": "start"},
			{"id": "d9_wb_ak47", "weapon": "ak47", "cost": 1500, "ammo_cost": 750, "pos": Vector3(17.175, 1.55, -7.3), "rot_y": -PI * 0.5, "zone": "start"},
			{"id": "d9_wb_awp", "weapon": "awp", "cost": 2500, "ammo_cost": 1250, "pos": Vector3(-13.425, 1.55, -24.9), "rot_y": PI * 0.5, "zone": "start"},
		],
		"perks": {
			"juggernog": {"name": "JUGGERNOG", "cost": 2500, "color": Color("#d91e2a"), "desc": "+150 Vida Máxima", "pos": Vector3(-10.2, 0.0, 12.2), "zone": "start"},
			"speedCola": {"name": "SPEED COLA", "cost": 3000, "color": Color("#27c957"), "desc": "Recarga 2x mais rápida", "pos": Vector3(10.2, 0.0, -16.4), "zone": "start"},
			"doubleTap": {"name": "DOUBLE TAP II", "cost": 2000, "color": Color("#f59e0b"), "desc": "+35% Cadência e Dano", "pos": Vector3(15.2, 0.0, -3.2), "zone": "start"},
			"staminUp": {"name": "STAMIN-UP", "cost": 2000, "color": Color("#facc15"), "desc": "+25% Velocidade", "pos": Vector3(-1.0, 0.0, -34.0), "zone": "start"},
		},
		"mystery_box_pos": Vector3(2.8, 0.5, 11.8),
		"pap_pos": Vector3(0.0, 1.1, -51.5),
		"armory_pos": Vector3(-7.6, 0.55, 12.2),
		"windows": [
			{"zone": "start", "pos": Vector3(-12.2, 0.0, -8.6), "rot_y": PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(-12.2, 0.0, -2.6), "rot_y": PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(-12.2, 0.0, 3.4), "rot_y": PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(-12.2, 0.0, 9.4), "rot_y": PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(12.2, 0.0, 4.8), "rot_y": -PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(12.2, 0.0, 10.6), "rot_y": -PI * 0.5, "depth": 0.40, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(-14.2, 1.20, -57.675), "rot_y": 0.0, "depth": 0.35, "alcove": false, "wall_h": 4.20},
			{"zone": "start", "pos": Vector3(5.6, 1.20, -57.675), "rot_y": 0.0, "depth": 0.35, "alcove": false, "wall_h": 4.20},
		],
		"zombie_spawns": {
			"start": [
				Vector3(-12.2, 0.2, -8.6), Vector3(-12.2, 0.2, -2.6),
				Vector3(-12.2, 0.2, 3.4), Vector3(-12.2, 0.2, 9.4),
				Vector3(12.2, 0.2, 4.8), Vector3(12.2, 0.2, 10.6),
				Vector3(-14.2, 1.40, -57.675), Vector3(5.6, 1.40, -57.675),
			],
		},
	},
	"metro": {
		"id": "metro",
		"name": "ESTAÇÃO METRÔ PSX — LINHA 04",
		"subtitle": "Estação subterrânea expandida (64x92m) — 100% aberta desde o início, plataformas amplas, trilhos e vagão transitável.",
		"scene": "res://scenes/world_metro.tscn",
		"open_map": true,
		"spawn_pos": Vector3(20.0, 0.2, 2.0),
		"spawn_yaw": PI * 0.5,
		"doors": [],
		"wall_buys": [
			{"id": "met_wb_mp5", "weapon": "mp5", "cost": 1000, "ammo_cost": 500, "pos": Vector3(31.575, 1.55, 2.0), "rot_y": -PI * 0.5, "zone": "start"},
			{"id": "met_wb_shotgun", "weapon": "shotgun", "cost": 1000, "ammo_cost": 500, "pos": Vector3(31.575, 1.55, 10.0), "rot_y": -PI * 0.5, "zone": "start"},
			{"id": "met_wb_rifle", "weapon": "rifle", "cost": 1200, "ammo_cost": 600, "pos": Vector3(-31.575, 1.55, 2.0), "rot_y": PI * 0.5, "zone": "start"},
			{"id": "met_wb_ak47", "weapon": "ak47", "cost": 1500, "ammo_cost": 750, "pos": Vector3(0.0, 1.55, -43.575), "rot_y": 0.0, "zone": "start"},
			{"id": "met_wb_awp", "weapon": "awp", "cost": 2500, "ammo_cost": 1250, "pos": Vector3(0.0, 1.55, 47.575), "rot_y": PI, "zone": "start"},
		],
		"perks": {
			"juggernog": {"name": "JUGGERNOG", "cost": 2500, "color": Color("#d91e2a"), "desc": "+150 Vida Máxima", "pos": Vector3(-28.0, 0.0, -10.0), "zone": "start"},
			"speedCola": {"name": "SPEED COLA", "cost": 3000, "color": Color("#27c957"), "desc": "Recarga 2x mais rápida", "pos": Vector3(-28.0, 0.0, 16.0), "zone": "start"},
			"doubleTap": {"name": "DOUBLE TAP II", "cost": 2000, "color": Color("#f59e0b"), "desc": "+35% Cadência e Dano", "pos": Vector3(0.0, 0.0, 42.0), "zone": "start"},
			"staminUp": {"name": "STAMIN-UP", "cost": 2000, "color": Color("#facc15"), "desc": "+25% Velocidade", "pos": Vector3(28.0, 0.0, -10.0), "zone": "start"},
		},
		"mystery_box_pos": Vector3(22.0, 0.5, 18.0),
		"pap_pos": Vector3(0.0, 1.1, -36.5),
		"armory_pos": Vector3(28.0, 0.55, 26.0),
		"windows": [
			{"zone": "start", "pos": Vector3(32.0, 0.0, -18.0), "rot_y": -PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(32.0, 0.0, 22.0), "rot_y": -PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(-32.0, 0.0, -18.0), "rot_y": PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(-32.0, 0.0, 22.0), "rot_y": PI * 0.5, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(-18.0, 0.0, -44.0), "rot_y": 0.0, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(18.0, 0.0, -44.0), "rot_y": 0.0, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(-18.0, 0.0, 48.0), "rot_y": PI, "depth": 0.80, "alcove": true, "wall_h": 5.80},
			{"zone": "start", "pos": Vector3(18.0, 0.0, 48.0), "rot_y": PI, "depth": 0.80, "alcove": true, "wall_h": 5.80},
		],
		"zombie_spawns": {
			"start": [
				Vector3(32.0, 0.2, -18.0), Vector3(32.0, 0.2, 22.0),
				Vector3(-32.0, 0.2, -18.0), Vector3(-32.0, 0.2, 22.0),
				Vector3(-18.0, 0.2, -44.0), Vector3(18.0, 0.2, -44.0),
				Vector3(-18.0, 0.2, 48.0), Vector3(18.0, 0.2, 48.0),
			],
		},
	},
}

var selected_map_id: String = "hospital"

# Persistent Profile Data (Menu Coins 🪙 are strictly separated from in-match Money $)
var save_data := {
	"coins": 150,
	"best_round": 0,
	"level": 1,
	"xp": 0,
	"total_kills": 0,
	"total_headshots": 0,
	"equipped_skin": "standard",
	"equipped_weapon": "pistol",
	"menu_showcase_weapon": "pistol",
	"owned_skins": {"standard": true},
	"skin_by_weapon": {},
	"inventory_items": [],
	"next_serial": 1001,
	"account": {"token": "", "user": {}},
	"progression": {},
	"sensitivity": 0.0022,
	"fov": 78.0,
	"master_volume": 0.85,
	"sfx_muted": false,
	"invert_y": false,
	"render_scale": 0.85,
	"graphics_quality": 1,
	"show_fps": true,
	"motion_blur": true,
	"fx_aa": true,
	"fx_glow": true,
	"fx_shake": true,
	"fx_particles": true,
	"sdk_mutator": "standard",
	"sdk_enabled_mods": {},
}

# Match state (resets every run, starting with Pistol + $500)
var match_points: int = START_POINTS
var match_round: int = 1
var match_kills: int = 0
var match_headshots: int = 0

func _ready() -> void:
	load_save()

func _exit_tree() -> void:
	flush_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush_save()

func load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file:
			var parsed = JSON.parse_string(file.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				for k in parsed.keys():
					if save_data.has(k):
						save_data[k] = parsed[k]
	if OS.has_feature("web"):
		# Web default: maximum FPS with all heavy post-processing/effects disabled
		save_data["render_scale"] = 0.65
		save_data["graphics_quality"] = 0
		save_data["motion_blur"] = false
		save_data["fx_aa"] = false
		save_data["fx_glow"] = false
		save_data["fx_shake"] = false
		save_data["fx_particles"] = false
		var raw_ls = JavaScriptBridge.eval("window.localStorage ? (localStorage.getItem('cody_zombies_prefs') || '') : ''")
		if typeof(raw_ls) == TYPE_STRING and str(raw_ls) != "":
			var ls_parsed = JSON.parse_string(str(raw_ls))
			if typeof(ls_parsed) == TYPE_DICTIONARY:
				for k in ls_parsed.keys():
					if save_data.has(k):
						save_data[k] = ls_parsed[k]
	if typeof(save_data["owned_skins"]) != TYPE_DICTIONARY:
		save_data["owned_skins"] = {"standard": true}
	save_data["owned_skins"]["standard"] = true
	if typeof(save_data["skin_by_weapon"]) != TYPE_DICTIONARY:
		save_data["skin_by_weapon"] = {}
	if typeof(save_data["inventory_items"]) != TYPE_ARRAY:
		save_data["inventory_items"] = []
	else:
		var clean_inv: Array = []
		for raw_it in save_data["inventory_items"]:
			if typeof(raw_it) == TYPE_DICTIONARY and str(raw_it.get("uid", "")) != "" and WEAPON_SKINS.has(str(raw_it.get("skin_id", ""))):
				var flt := float(raw_it.get("float_val", 0.25))
				var qi := quality_from_float(flt)
				raw_it["quality"] = str(qi[0])
				raw_it["qcode"] = str(qi[1])
				clean_inv.append(raw_it)
		save_data["inventory_items"] = clean_inv
	if typeof(save_data["account"]) != TYPE_DICTIONARY:
		save_data["account"] = {"token": "", "user": {}}
	if typeof(save_data["progression"]) != TYPE_DICTIONARY:
		save_data["progression"] = {}
	save_data["sensitivity"] = clampf(float(save_data.get("sensitivity", 0.0022)), 0.0005, 0.01)
	save_data["fov"] = clampf(float(save_data.get("fov", 78.0)), 60.0, 105.0)
	save_data["master_volume"] = clampf(float(save_data.get("master_volume", 0.85)), 0.0, 1.0)
	save_data["sfx_muted"] = bool(save_data.get("sfx_muted", false))
	save_data["invert_y"] = bool(save_data.get("invert_y", false))
	save_data["render_scale"] = clampf(float(save_data.get("render_scale", 0.75)), 0.50, 1.0)
	save_data["graphics_quality"] = clampi(int(save_data.get("graphics_quality", 1)), 0, 2)
	if OS.has_feature("web"):
		save_data["graphics_quality"] = 0
		save_data["render_scale"] = clampf(float(save_data.get("render_scale", 0.85)), 0.72, 1.0)
	save_data["show_fps"] = bool(save_data.get("show_fps", true))
	save_data["coins"] = clampi(int(save_data.get("coins", 150)), 0, 50_000_000)
	save_data["xp"] = maxi(0, int(save_data.get("xp", 0)))
	save_data["best_round"] = clampi(int(save_data.get("best_round", 0)), 0, 9999)
	save_data["total_kills"] = maxi(0, int(save_data.get("total_kills", 0)))
	save_data["total_headshots"] = maxi(0, int(save_data.get("total_headshots", 0)))
	save_data["crates_opened"] = maxi(0, int(save_data.get("crates_opened", 0)))
	if typeof(save_data.get("sdk_enabled_mods")) != TYPE_DICTIONARY:
		save_data["sdk_enabled_mods"] = {}
	if not WEAPON_SKINS.has(str(save_data.get("equipped_skin", "standard"))):
		save_data["equipped_skin"] = "standard"
	if not WEAPONS.has(str(save_data.get("equipped_weapon", "pistol"))):
		save_data["equipped_weapon"] = "pistol"
	if not WEAPONS.has(str(save_data.get("menu_showcase_weapon", ""))):
		save_data["menu_showcase_weapon"] = str(save_data["equipped_weapon"])
	# Strictly derive owned_skins from actual inventory_items (players must win skins in Crates/Market/Pass)
	var inv: Array = save_data["inventory_items"]
	var strict_owned := {"standard": true}
	for it in inv:
		if typeof(it) == TYPE_DICTIONARY:
			var sid := str(it.get("skin_id", ""))
			if sid != "" and WEAPON_SKINS.has(sid):
				strict_owned[sid] = true
	save_data["owned_skins"] = strict_owned
	if not bool(strict_owned.get(str(save_data["equipped_skin"]), false)):
		save_data["equipped_skin"] = "standard"
	var by_w: Dictionary = save_data["skin_by_weapon"]
	for wk in by_w.keys():
		if not bool(strict_owned.get(str(by_w[wk]), false)):
			by_w[wk] = "standard"

func _default_weapon_for_skin(sid: String) -> String:
	if sid == "dragon":
		return "awp"
	for c in SKIN_CRATES:
		for it in c["items"]:
			if str(it["skin"]) == sid:
				return str(it["weapon"])
	var fam := str(WEAPON_SKINS.get(sid, {}).get("family", ""))
	if fam == "t12":
		return "autoShotgun"
	if fam == "m338":
		return "burstRifle"
	if fam == "x50":
		return "energy"
	return "rifle"

static func quality_from_float(fval: float) -> Array:
	if fval < 0.07:
		return ["Nova de Fábrica", "FN", Color("#22C55E")]
	if fval < 0.15:
		return ["Pouco Usada", "MW", Color("#84CC16")]
	if fval < 0.38:
		return ["Testada em Campo", "FT", Color("#EAB308")]
	if fval < 0.45:
		return ["Bem Desgastada", "WW", Color("#F97316")]
	return ["Veterana de Guerra", "BS", Color("#EF4444")]

func add_inventory_item(skin_id: String, weapon_id: String, forced_serial: int = 0, forced_float: float = -1.0, should_save: bool = true) -> Dictionary:
	if not WEAPON_SKINS.has(skin_id) or skin_id == "standard":
		return {}
	var serial := forced_serial if forced_serial > 0 else int(save_data["next_serial"])
	if forced_serial <= 0:
		save_data["next_serial"] = serial + 1
	var fval := forced_float if forced_float >= 0.0 else randf_range(0.015, 0.88)
	var qinfo := quality_from_float(fval)
	var uid := "itm_%d_%d" % [serial, randi() % 100000]
	var entry := {
		"uid": uid,
		"skin_id": skin_id,
		"weapon_id": weapon_id if WEAPONS.has(weapon_id) else _default_weapon_for_skin(skin_id),
		"serial": serial,
		"float_val": snappedf(fval, 0.000001),
		"quality": str(qinfo[0]),
		"qcode": str(qinfo[1]),
	}
	(save_data["inventory_items"] as Array).append(entry)
	save_data["owned_skins"][skin_id] = true
	if should_save:
		write_save()
	return entry

func find_inventory_item(uid: String) -> Dictionary:
	for it in save_data["inventory_items"]:
		if str(it.get("uid", "")) == uid:
			return it
	return {}

func remove_inventory_item(uid: String, should_save: bool = true) -> Dictionary:
	var inv: Array = save_data["inventory_items"]
	for i in inv.size():
		if typeof(inv[i]) == TYPE_DICTIONARY and str(inv[i].get("uid", "")) == uid:
			var removed: Dictionary = inv[i]
			var sid := str(removed["skin_id"])
			inv.remove_at(i)
			# Recompute ownership of sid
			var still_has := false
			for rem in inv:
				if typeof(rem) == TYPE_DICTIONARY and str(rem.get("skin_id", "")) == sid:
					still_has = true
					break
			if not still_has:
				save_data["owned_skins"].erase(sid)
				if str(save_data["equipped_skin"]) == sid:
					save_data["equipped_skin"] = "standard"
				var by_w: Dictionary = save_data["skin_by_weapon"]
				for wk in by_w.keys():
					if str(by_w[wk]) == sid:
						by_w[wk] = "standard"
			if should_save:
				write_save()
			else:
				_save_dirty = true
			return removed
	return {}

var _save_dirty: bool = false

func write_save() -> void:
	_save_dirty = false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_data, "\t"))
	if OS.has_feature("web"):
		var prefs := {
			"sensitivity": save_data.get("sensitivity", 0.0022),
			"fov": save_data.get("fov", 78.0),
			"render_scale": save_data.get("render_scale", 0.65),
			"graphics_quality": save_data.get("graphics_quality", 0),
			"show_fps": save_data.get("show_fps", true),
			"motion_blur": save_data.get("motion_blur", false),
			"fx_aa": save_data.get("fx_aa", false),
			"fx_glow": save_data.get("fx_glow", false),
			"fx_shake": save_data.get("fx_shake", false),
			"fx_particles": save_data.get("fx_particles", false),
			"master_volume": save_data.get("master_volume", 0.85),
			"sfx_muted": save_data.get("sfx_muted", false),
			"invert_y": save_data.get("invert_y", false),
		}
		var b64 := Marshalls.utf8_to_base64(JSON.stringify(prefs))
		JavaScriptBridge.eval("try{localStorage.setItem('cody_zombies_prefs',atob('%s'))}catch(e){}" % b64)

func flush_save() -> void:
	if _save_dirty:
		write_save()

func reset_match() -> void:
	match_points = START_POINTS
	match_round = 1
	match_kills = 0
	match_headshots = 0

func add_xp_and_coins(xp_amount: int, coin_amount: int) -> void:
	save_data["coins"] = int(save_data["coins"]) + coin_amount
	save_data["xp"] = int(save_data["xp"]) + xp_amount
	var target: int = 100 + int(save_data["level"]) * 50
	while int(save_data["xp"]) >= target and int(save_data["level"]) < 200:
		save_data["xp"] -= target
		save_data["level"] = int(save_data["level"]) + 1
		save_data["coins"] += 50
		target = 100 + int(save_data["level"]) * 50
	_save_dirty = true

static func get_zombies_for_round(round_num: int, player_count: int = 1) -> int:
	var pc := clampi(player_count, 1, 4)
	var r := maxi(1, round_num)
	if r <= 9:
		return int(BO2_EARLY_ROUNDS[pc][r - 1])
	var player_factor := 0.5 if pc == 1 else float(pc - 1)
	return 24 + int(floor(player_factor * 0.18 * float(r * r)))

static func get_bo2_zombie_hp(round_num: int) -> float:
	var r := maxi(1, round_num)
	if r <= 9:
		return float(150 + (r - 1) * 100)
	return float(int(950.0 * pow(1.1, float(r - 9))))

func wave_zombie_count(wave_num: int, player_count: int = 1) -> int:
	return get_zombies_for_round(wave_num, player_count)

func wave_zombie_hp(_base_hp: float, wave_num: int) -> float:
	return get_bo2_zombie_hp(wave_num)

func format_round(wave_num: int) -> String:
	var r := maxi(1, wave_num)
	var romans := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
	return romans[r] if r <= 10 else str(r)

func get_equipped_weapon() -> String:
	var wid := str(save_data.get("equipped_weapon", "pistol"))
	return wid if WEAPONS.has(wid) else "pistol"

func set_equipped_loadout(weapon_id: String, skin_id: String = "", should_save: bool = true) -> bool:
	var wid := weapon_id if WEAPONS.has(weapon_id) else "pistol"
	var sid := skin_id if skin_id != "" else get_weapon_skin_id(wid)
	if not WEAPON_SKINS.has(sid):
		sid = "standard"
	if sid != "standard" and not bool(save_data["owned_skins"].get(sid, false)):
		return false
	save_data["skin_by_weapon"][wid] = sid
	save_data["equipped_weapon"] = wid
	save_data["menu_showcase_weapon"] = wid
	if should_save:
		write_save()
	else:
		_save_dirty = true
	return true

func get_weapon_skin_id(weapon_id: String) -> String:
	var by_wep: Dictionary = save_data["skin_by_weapon"]
	var owned: Dictionary = save_data["owned_skins"]
	if by_wep.has(weapon_id):
		var sid := str(by_wep[weapon_id])
		if WEAPON_SKINS.has(sid) and bool(owned.get(sid, false)):
			return sid
	var global_id := str(save_data["equipped_skin"])
	if WEAPON_SKINS.has(global_id) and bool(owned.get(global_id, false)):
		return global_id
	return "standard"

func get_weapon_skin(weapon_id: String) -> Dictionary:
	return WEAPON_SKINS[get_weapon_skin_id(weapon_id)]

static func get_skin_bonuses(skin_id: String) -> Dictionary:
	return WEAPON_SKINS.get(skin_id, WEAPON_SKINS["standard"])

static func get_skin_bonus_badges(skin_id: String) -> String:
	var sk := get_skin_bonuses(skin_id)
	var parts: Array[String] = []
	var dp := int(round((float(sk.get("dmg_mult", 1.0)) - 1.0) * 100.0))
	if dp > 0:
		parts.append("+%d%% Dano" % dp)
	var rp := int(round((float(sk.get("rate_mult", 1.0)) - 1.0) * 100.0))
	if rp > 0:
		parts.append("+%d%% Cad." % rp)
	var rlp := int(round((1.0 - float(sk.get("reload_mult", 1.0))) * 100.0))
	if rlp > 0:
		parts.append("-%d%% Rec." % rlp)
	var mb := int(sk.get("mag_bonus", 0))
	if mb > 0:
		parts.append("+%d Pente" % mb)
	var ls := int(sk.get("lifesteal", 0))
	if ls > 0:
		parts.append("+%d HP/Abate" % ls)
	var pb := int(sk.get("points_bonus", 0))
	if pb > 0:
		parts.append("+$%d/Abate" % pb)
	var eff := str(sk.get("effect", "normal"))
	if eff == "fire":
		parts.append("Fogo")
	elif eff == "burn_boom":
		parts.append("Explosão")
	elif eff == "electric":
		parts.append("Raio")
	elif eff == "freeze":
		parts.append("Gelo")
	elif eff == "poison":
		parts.append("Veneno")
	elif eff == "piercing":
		parts.append("Perfurante")
	elif eff == "black_hole":
		parts.append("Singularidade")
	elif eff == "vampire":
		parts.append("Vampírica")
	return " • ".join(parts) if not parts.is_empty() else "Base Padrão"

const TRADE_UP_TIER_ORDER := {"INCOMUM": 1, "RARA": 2, "ÉPICA": 3, "LENDÁRIA": 4, "MÍTICA": 5}
const TRADE_UP_TIER_NAMES := {1: "INCOMUM", 2: "RARA", 3: "ÉPICA", 4: "LENDÁRIA", 5: "MÍTICA"}

func get_trade_up_preview() -> Dictionary:
	var inv: Array = save_data["inventory_items"]
	if inv.size() < 3:
		return {"ok": false, "error": "Precisa de pelo menos 3 skins no inventário para Melhorar Troca."}
	var buckets := {1: [], 2: [], 3: [], 4: []}
	for it in inv:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var sid := str(it.get("skin_id", ""))
		var r := str(WEAPON_SKINS.get(sid, {}).get("rarity", "COMUM"))
		var tier := int(TRADE_UP_TIER_ORDER.get(r, 0))
		if tier >= 1 and tier <= 4:
			(buckets[tier] as Array).append(it)
	for tier in [1, 2, 3, 4]:
		var arr: Array = buckets[tier]
		if arr.size() >= 3:
			arr.sort_custom(func(a, b): return float(a.get("float_val", 0.5)) > float(b.get("float_val", 0.5)))
			var pick := [arr[0], arr[1], arr[2]]
			var target_tier: int = tier + 1
			return {
				"ok": true,
				"pick": pick,
				"source_rarity": str(TRADE_UP_TIER_NAMES[tier]),
				"target_rarity": str(TRADE_UP_TIER_NAMES[target_tier]),
				"target_tier": target_tier,
			}
	return {"ok": false, "error": "Precisa de 3 skins da mesma raridade (Incomum até Lendária) para fazer Trade-Up."}

func do_trade_up() -> Dictionary:
	var preview := get_trade_up_preview()
	if not bool(preview.get("ok", false)):
		return preview
	var pick: Array = preview["pick"]
	var target_name := str(preview["target_rarity"])
	var pool: Array[String] = []
	for sid in WEAPON_SKINS.keys():
		if str(WEAPON_SKINS[sid]["rarity"]) == target_name:
			pool.append(sid)
	if pool.is_empty():
		pool = ["black_hole"]
	for item in pick:
		remove_inventory_item(str(item["uid"]), false)
	var chosen_sid: String = pool[randi() % pool.size()]
	var chosen_wid := _default_weapon_for_skin(chosen_sid)
	var granted := add_inventory_item(chosen_sid, chosen_wid, 0, randf_range(0.015, 0.20), true)
	return {"ok": true, "item": granted, "rarity": target_name}

func get_crate_by_id(crate_id: String) -> Dictionary:
	for c in SKIN_CRATES:
		if str(c["id"]) == crate_id:
			return c
	return SKIN_CRATES[0]

func get_crate_item_chances(crate_id: String) -> Array[Dictionary]:
	var c := get_crate_by_id(crate_id)
	var items: Array = c["items"]
	var total := 0.0
	for it in items:
		total += float(it["weight"])
	total = maxf(0.001, total)
	var out: Array[Dictionary] = []
	for it in items:
		var sid := str(it["skin"])
		var sk: Dictionary = WEAPON_SKINS.get(sid, WEAPON_SKINS["standard"])
		var wid := str(it["weapon"])
		var w: Dictionary = WEAPONS.get(wid, WEAPONS["pistol"])
		out.append({
			"skin_id": sid,
			"skin": sk,
			"weapon_id": wid,
			"weapon": w,
			"rarity": str(sk["rarity"]),
			"weight": float(it["weight"]),
			"pct": (float(it["weight"]) / total) * 100.0,
		})
	return out

func get_crate_rarity_summary(crate_id: String) -> Array[Dictionary]:
	var entries := get_crate_item_chances(crate_id)
	var buckets := {"INCOMUM": 0.0, "RARA": 0.0, "ÉPICA": 0.0, "LENDÁRIA": 0.0, "MÍTICA": 0.0}
	for e in entries:
		var r := str(e["rarity"])
		buckets[r] = float(buckets.get(r, 0.0)) + float(e["pct"])
	var out: Array[Dictionary] = []
	for r in ["INCOMUM", "RARA", "ÉPICA", "LENDÁRIA", "MÍTICA"]:
		if float(buckets[r]) > 0.0:
			out.append({
				"rarity": r,
				"label": str(CRATE_TIER_LABELS.get(r, r)),
				"color": RARITY_COLORS.get(r, Color.WHITE),
				"pct": float(buckets[r]),
			})
	return out

func roll_crate(crate_id: String, count: int = 1) -> Dictionary:
	if count <= 0:
		return {"ok": false, "cost": 0, "error": "Quantidade inválida."}
	var c := get_crate_by_id(crate_id)
	var unit_cost := int(c["cost"])
	var total_cost := unit_cost * count if count == 1 else int(round(float(unit_cost * count) * 0.90))
	if int(save_data["coins"]) < total_cost:
		return {"ok": false, "cost": total_cost}
	save_data["coins"] = int(save_data["coins"]) - total_cost

	var entries := get_crate_item_chances(crate_id)
	var total_w := 0.0
	for e in entries:
		total_w += float(e["weight"])

	var results: Array[Dictionary] = []
	var owned: Dictionary = save_data["owned_skins"]
	for i in count:
		var roll := randf() * total_w
		var acc := 0.0
		var chosen: Dictionary = entries[0]
		for e in entries:
			acc += float(e["weight"])
			if roll <= acc:
				chosen = e
				break
		var sid := str(chosen["skin_id"])
		var is_dup := bool(owned.get(sid, false))
		var inv_entry := add_inventory_item(sid, str(chosen["weapon_id"]), 0, -1.0, false)
		var item_res := chosen.duplicate()
		item_res["is_duplicate"] = is_dup
		item_res["refund"] = 0
		item_res["serial"] = int(inv_entry.get("serial", 1))
		item_res["float_val"] = float(inv_entry.get("float_val", 0.15))
		results.append(item_res)

	write_save()
	return {"ok": true, "cost": total_cost, "crate": c, "results": results, "winner": results[results.size() - 1], "entries": entries}
