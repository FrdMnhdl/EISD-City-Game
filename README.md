# CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

Pengalaman seminar interaktif berbentuk game **2D Side-Scrolling Cyberpunk Action-Adventure Platformer** dengan kuis interaktif berbahasa Indonesia. Dibangun menggunakan **Godot 4.7.2** (GDScript, Compatibility Renderer / WebGL 2.0, Single-Threaded HTML5 Web Export), **React 18 + Vite + TypeScript**, dan **Supabase**.

---

## Struktur Direktori

```text
GAME SERTIFIKASI/
├── godot-game/          # Proyek game Godot 4.7.2 (gameplay, 3 area, boss, 9 soal JSON, tes headless)
├── web-app/             # Aplikasi browser React + Vite + TypeScript (Menu Utama, Host Game, Hasil, Papan Peringkat)
├── supabase/            # Migrasi SQL tabel game_results & Edge Function submit-score
├── assets-source/       # Artwork mentah, sprite sheet ternormalisasi, audio sumber, manifest & skrip normalisasi
├── documentation/       # GDD, Art Direction, Asset Inventory, Quiz Guide, Audio Inventory, Deployment Guide
└── README.md
```

---

## Prasyarat

- **Godot 4.7.2** (dengan Export Templates `4.7.2.stable` — Web single-threaded).
- **Node.js 22+ / 24+** dan **npm**.
- **Supabase Project** (opsional; tanpa kredensial cloud, aplikasi otomatis menggunakan papan peringkat fallback lokal yang ditandai jelas di UI).

---

## Perintah Menjalankan dari Root `GAME SERTIFIKASI`

### 1. Import, Tes Headless, dan Export HTML5 Godot 4.7.2
Sesuaikan path `GODOT_BIN` dengan lokasi `Godot_v4.7.2-stable_win64_console.exe` pada mesin kamu:

```powershell
$GODOT_BIN = "$env:LOCALAPPDATA\Godot472\Godot_v4.7.2-stable_win64_console.exe"

# 1) Import resource Godot
& $GODOT_BIN --headless --path godot-game --import

# 2) Verifikasi kompilasi semua skrip & audio bus
& $GODOT_BIN --headless --path godot-game --script "../.agents/skills/godot-gdscript/assets/check_scripts_compile.gd"
& $GODOT_BIN --headless --path godot-game --script "../.agents/skills/godot-audio/assets/check_audio_buses.gd"

# 3) Jalankan tes penerimaan otomatis Godot
& $GODOT_BIN --headless --path godot-game --script res://tests/test_vertical_slice.gd
& $GODOT_BIN --headless --path godot-game --script res://tests/test_full_game.gd

# 4) Export HTML5 single-threaded ke web-app/public/game/
New-Item -ItemType Directory -Force -Path "web-app\public\game" | Out-Null
& $GODOT_BIN --headless --path godot-game --export-release "Web" "../web-app/public/game/index.html"
```

### 2. Menjalankan Aplikasi Web (React + Vite)

```powershell
# Instalasi dependensi web-app
npm install --prefix web-app

# Jalankan server lokal development (http://127.0.0.1:5173)
npm run dev --prefix web-app

# Atau build & pratinjau produksi (http://127.0.0.1:4173)
npm run build --prefix web-app
npm run preview --prefix web-app
```

### 3. Konfigurasi Supabase (Opsional — Papan Peringkat Bersama)
1. Salin `web-app/.env.example` menjadi `web-app/.env` lalu isi `VITE_SUPABASE_URL` dan `VITE_SUPABASE_ANON_KEY` (jangan pernah memasukkan Service Role Key ke `.env` frontend).
2. Jalankan migrasi `supabase/migrations/202612020001_create_game_results.sql` pada database Supabase.
3. Deploy Edge Function `supabase/functions/submit-score/index.ts`.

---

## Kontrol Permainan (Spesifikasi Resmi)

- **Desktop**: `A` / `Panah Kiri` (Kiri), `D` / `Panah Kanan` (Kanan), `Spasi` / `W` / `Panah Atas` (Lompat), `Esc` (Jeda).
- **Mobile**: Mode lanskap dengan tombol sentuh Kiri, Kanan, Lompat, dan Jeda.
- Saat kejar-kejaran di **Neon District**, karakter berlari otomatis dan selama panel kuis terbuka tidak ada rintangan lompatan sehingga peserta fokus menjawab soal.

## Dokumentasi Lengkap
- [Game Design Document](documentation/GDD.md)
- [Art Direction & Pixel-Art Bible](documentation/ART_DIRECTION.md)
- [Asset Inventory](documentation/ASSET_INVENTORY.md)
- [Audio Inventory & Lisensi](documentation/AUDIO_INVENTORY.md)
- [Panduan 9 Soal Resmi](documentation/QUIZ_GUIDE.md)
- [Panduan Deployment](documentation/DEPLOYMENT_GUIDE.md)
