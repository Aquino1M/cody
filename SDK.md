# SDK Oficial de Campeonato (`ZombieSDK` v1.0.0 — API Level 1)

Crie armas, skins, zumbis, mutadores ou mapas completos sem modificar o núcleo do jogo (`user://mods/<seu_mod>/` ou `res://mods/<seu_mod>/`).

## 1. Estrutura Mínima (`mod.json`)
```json
{
  "id": "meu_mod_torneio",
  "name": "Meu Pacote Torneio",
  "version": "1.0.0",
  "author": "Seu Nome",
  "enabled": true,
  "pck": "assets.pck",
  "entry_script": "entry.gd",
  "weapons": {},
  "skins": {},
  "zombies": {},
  "mutators": {}
}
```
Veja o template completo em `res://mods/campeonato_starter/mod.json` (ativável no menu **🏆 SDK / MODS & CAMPEONATO**).

## 2. API GDScript (`ZombieSDK` Autoload)
Se usar `entry_script`, implemente `func _sdk_init(sdk)` para registrar ou escutar eventos:
- `sdk.register_weapon(id, spec)` / `sdk.register_skin(id, spec)`
- `sdk.register_zombie_type(id, spec)` / `sdk.register_mutator(id, cfg)`
- `sdk.register_map(map_cfg)` *(exige `>= 3 wall_buys`, `>= 2 doors`, `4 perks`, `zombie_spawns.start`)*
- Sinais: `match_started(map_id, seed, mutator_id)`, `round_started(round)`, `zombie_killed(type, wep, headshot, dmg)`, `match_ended(summary)`

## 3. Telemetria & Submissão Oficial
Ao final da partida (ou em **Exportar Submissão JSON** no menu SDK), o jogo gera `user://sdk_runs/champ_run_*.json` com `run_hash` SHA-256 (`sdk.verify_run_signature(dict)`) para validação em campeonatos de devs.

