# Asset Inventory & Provenance
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

Seluruh aset visual di bawah diproduksi secara kohesif mengikuti [`ART_DIRECTION.md`](./ART_DIRECTION.md), dinormalisasi deterministik via [`assets-source/scripts/process_assets.mjs`](../assets-source/scripts/process_assets.mjs), dan diverifikasi pada contact sheet [`assets-source/contact_sheet_qa.png`](../assets-source/contact_sheet_qa.png).

| Kategori | File | Dimensi | Frame | Alpha | Sumber & Lisensi | Status QA |
|---|---|---|---|---|---|---|
| Player | `godot-game/assets/sprites/player_idle.png` | 256×64 | 4×(64×64) | Ya (83.7%) | Original AI-assisted + normalisasi pixel (Project Original) | Lulus |
| Player | `godot-game/assets/sprites/player_run.png` | 384×64 | 6×(64×64) | Ya (84.2%) | Project Original | Lulus |
| Player | `godot-game/assets/sprites/player_jump.png` | 192×64 | 3×(64×64) | Ya (84.4%) | Project Original | Lulus |
| Player | `godot-game/assets/sprites/player_fall.png` | 64×64 | 1×(64×64) | Ya (83.0%) | Project Original | Lulus |
| Player | `godot-game/assets/sprites/player_hurt.png` | 128×64 | 2×(64×64) | Ya (83.1%) | Project Original | Lulus |
| Enemy | `godot-game/assets/sprites/hound_run.png` | 384×64 | 4×(96×64) | Ya (77.7%) | Project Original | Lulus |
| Enemy | `godot-game/assets/sprites/hound_lunge.png` | 384×64 | 4×(96×64) | Ya (75.3%) | Project Original | Lulus |
| Boss | `godot-game/assets/sprites/boss_idle.png` | 240×240 | 1 | Ya (63.7%) | Project Original (facing left) | Lulus |
| Boss | `godot-game/assets/sprites/boss_charge.png` | 240×240 | 1 | Ya (65.3%) | Project Original (facing left) | Lulus |
| Boss | `godot-game/assets/sprites/boss_slam.png` | 240×240 | 1 | Ya (64.3%) | Project Original (facing left) | Lulus |
| Boss | `godot-game/assets/sprites/boss_damaged.png` | 240×240 | 1 | Ya (65.3%) | Project Original (facing left) | Lulus |
| Portrait | `godot-game/assets/portraits/portrait_player.png` | 160×160 | 1 | Solid hologram | Project Original | Lulus |
| Portrait | `godot-game/assets/portraits/portrait_professor.png` | 160×160 | 1 | Solid hologram | Project Original | Lulus |
| Portrait | `godot-game/assets/portraits/portrait_boss.png` | 160×160 | 1 | Solid hologram | Project Original | Lulus |
| Props | `godot-game/assets/sprites/prop_terminal.png` | 64×96 | 1 | Ya | Project Original | Lulus |
| Props | `godot-game/assets/sprites/prop_laser_gate.png` | 64×96 | 1 | Ya | Project Original | Lulus |
| Props | `godot-game/assets/sprites/prop_conduit.png` | 64×96 | 1 | Ya | Project Original | Lulus |
| Props | `godot-game/assets/sprites/prop_blast_door.png` | 64×96 | 1 | Ya | Project Original | Lulus |
| Environment | `godot-game/assets/environments/neon_bg_sky.png` | 640×360 | Seamless | Solid | Project Original | Lulus |
| Environment | `godot-game/assets/environments/neon_bg_mid.png` | 640×360 | Seamless | Ya (32.1% langit) | Project Original | Lulus |
| Environment | `godot-game/assets/environments/underground_bg.png` | 640×360 | Seamless | Solid | Project Original | Lulus |
| Environment | `godot-game/assets/environments/core_bg_arena.png` | 640×360 | Arena | Solid | Project Original | Lulus |
| Cinematics | `godot-game/assets/environments/menu_bg_eisd_city.png` | 1280×720 | Vista | Solid | Project Original | Lulus |
| Cinematics | `godot-game/assets/environments/ending_eisd_restored.png` | 1280×720 | Vista | Solid | Project Original | Lulus |
| Tilesets | `godot-game/assets/tiles/{neon,underground,core}_tileset.png` | 256×128 | 32×32 grid | Ya | Project Original | Lulus |
