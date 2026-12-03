# Audio Asset Inventory & License Attribution
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

Seluruh musik latar (BGM) menggunakan trek terkomposisi berlisensi terbuka dari OpenGameArt.org yang dinormalisasi ke standar loudness game web/mobile (`-18 LUFS`, true peak `-1.5 dBTP`, stereo 44.1 kHz Ogg Vorbis) melalui `ffmpeg loudnorm`. Aturan audio Godot dikelola secara terpusat di [`godot-game/autoload/audio_manager.gd`](../godot-game/autoload/audio_manager.gd): hanya 1 BGM aktif pada satu waktu dengan crossfade halus, ducking otomatis saat kuis/dialog melalui bus `MusicDuck`, dan pause/resume tersinkronisasi.

## 1. Soundtrack (BGM)

| Slot | Peran | Judul Trek | Pencipta | Durasi | Lisensi | Sumber |
|---|---|---|---|---|---|---|
| `bgm_main_menu.ogg` | Main Menu — Futuristic Ambient | Crickets - General calm ambient music | MintyLad | 212,7 dtk | CC0 1.0 (Public Domain) | https://opengameart.org/content/crickets-general-calm-ambient-music |
| `bgm_neon_chase.ogg` | Neon District — Energetic Cyberpunk Chase | Eyeless (Retrowave) | OpenGameArt Contributor | 211,0 dtk | CC0 1.0 (Public Domain) | https://opengameart.org/content/eyeless-retrowave |
| `bgm_data_underground.ogg` | Data Underground — Dark Industrial Suspense | Dark Ambient Loop 13 | farcodev | 115,2 dtk | CC-BY 3.0 | https://opengameart.org/content/dark-ambient-loop-13 |
| `bgm_system_core.ogg` | System Core — Dramatic Electronic Atmosphere | Cyberpunk Moonlight Sonata | withthelove | 116,7 dtk | CC0 1.0 (Public Domain) | https://opengameart.org/content/cyberpunk-moonlight-sonata |
| `bgm_boss_battle.ogg` | Boss Battle — Epic Dark Orchestral Electronic | Space Boss Battle Theme (Orbital Colossus) | ninjabit | 151,4 dtk | CC-BY 3.0 | https://opengameart.org/content/space-boss-battle-theme |
| `bgm_ending.ogg` | Ending — Emotional Victory Theme | RPG Town/Travel or Credits Song | KumoKairo | 106,3 dtk | CC-BY 3.0 | https://opengameart.org/content/rpg-towntravel-or-credits-song |

## 2. Sound Effects (SFX — Project Original)

Seluruh 14 berkas efek suara (`godot-game/assets/audio/sfx/*.wav`, mono 44.1 kHz 16-bit PCM) dibuat khusus untuk proyek ini melalui skrip deterministik [`assets-source/scripts/generate_sfx.mjs`](../assets-source/scripts/generate_sfx.mjs) (Lisensi: Project Original / CC0):

- `sfx_jump.wav`, `sfx_land.wav` — Lompat & mendarat karakter.
- `sfx_ui_click.wav`, `sfx_quiz_open.wav`, `sfx_quiz_correct.wav`, `sfx_quiz_wrong.wav` — Umpan balik UI & kuis.
- `sfx_alarm.wav`, `sfx_laser_warn.wav`, `sfx_laser_fire.wav` — Peringatan darurat & koridor laser / Core Laser.
- `sfx_boss_slam.wav`, `sfx_boss_hit.wav`, `sfx_capture.wav` — Serangan & kehancuran lapisan perisai System Guardian + tangkapan Hound.
- `sfx_door_open.wav`, `sfx_power_up.wav` — Konsekuensi dunia game (gerbang/pintu terbuka & pemulihan daya).
