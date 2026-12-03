# CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

[![Play Live](https://img.shields.io/badge/Play%20Live-Vercel-00e5c3?style=for-the-badge&logo=vercel)](https://eisd-city-game.vercel.app)
[![Godot 4.7.2](https://img.shields.io/badge/Engine-Godot%204.7.2%20WebGL-478cbf?style=for-the-badge&logo=godotengine)](https://godotengine.org)
[![React + Vite](https://img.shields.io/badge/Frontend-React%2018%20%2B%20Vite-61dafb?style=for-the-badge&logo=react)](https://react.dev)
[![Supabase](https://img.shields.io/badge/Backend-Supabase-3ecf8e?style=for-the-badge&logo=supabase)](https://supabase.com)

> **Mainkan langsung di browser:** **[https://eisd-city-game.vercel.app](https://eisd-city-game.vercel.app)**

---

## Tentang Game Ini

**CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY** adalah game **2D Side-Scrolling Cyberpunk Action-Adventure Platformer** dengan **kuis interaktif berbahasa Indonesia**, yang dirancang khusus untuk pengalaman seminar interaktif **Code in Context**.

Dalam game ini, kamu berperan sebagai agen pemulihan sistem di kota futuristik **EISD City** yang sedang mengalami kegagalan jaringan akibat anomali sistem dan serangan AI liar. Dipandu oleh **Profesor Aria**, kamu harus berlari, melompati rintangan, menghindari jebakan, dan menjawab **9 soal kuis pemrograman & AI-assisted coding** secara langsung di dalam terminal dunia game untuk memulihkan kota.

Setiap jawaban benar **mengubah dunia game secara nyata** — membuka gerbang keamanan kota, mematikan koridor laser, menstabilkan lift server yang jatuh, hingga menghancurkan perisai bos raksasa.

---

## Alur Petualangan (3 Stage Utama)

### 1. Neon District — Kejar-Kejaran Kota Hujan (Soal 1–3)
- **Opening Sinematik:** Kota EISD mengalami pemadaman darurat dan bangunan runtuh; panggilan holografik Profesor Aria memanggil namamu secara dinamis.
- **Mekanik Utama:** Dikejar oleh **Corrupted Hound**, kamu berlari menembus jalanan kota dan jembatan holo yang bisa runtuh saat diinjak.
- **Konsekuensi Kuis:** Menjawab terminal dengan benar akan mengaktifkan kembali gerbang & jaringan tampilan kota serta menjauhkan Hound; jawaban salah membuat Hound semakin dekat.

### 2. Data Underground — Kereta Liar, Lift Jatuh & Data Leviathan (Soal 4–6)
- **Stage 1 (Koridor Rel & Laser):** Menghindari **Runaway Data Train** berkecepatan tinggi, rintangan kargo, dan 4 tipe laser keamanan sebelum menonaktifkan sistem laser di terminal.
- **Stage 2 (Lift Server Darurat):** Masuk ke kabin lift industri yang kabelnya putus dan terjun bebas — jawab soal dengan cepat untuk menstabilkan rem darurat lift sebelum menghantam dasar.
- **Stage 3 (Arena Data Leviathan):** Bertarung menghindari serangan kabel dan gelombang digital dari **Data Leviathan**, melompati platform di atas jurang, dan memulihkan jalur daya utama menuju System Core.

### 3. System Core — Pertarungan Bos System Guardian (Soal 7–9)
- **Pre-Boss Reactor Corridor:** Melewati koridor reaktor berplatform gerak dan gerbang laser menuju jembatan inti.
- **Boss Fight 3 Fase (`MK-I` → `OVERCLOCKED TITAN MK-II` → `APEX LEVIATHAN MK-III`):** Menghadapi bos mekanis raksasa dengan serangan bervariasi (*Core Laser*, *Ground Shockwave*, *Energy Slam*, *Crossfire Cannon Barrage*, dan *Apex Orbital Rain*).
- **Tanpa Tombol Serang:** Untuk melukai bos, bertahan hidup dari gelombang serangan sampai terminal override terbuka, lalu jawab soal kuis untuk menghancurkan 3 lapisan perisainya hingga **System Guardian** meledak dan Kota EISD kembali pulih!

---

## Sistem Skor & Papan Peringkat

- **Total Soal:** 9 soal resmi (3 soal per stage) dengan **batas waktu 20 detik** per soal.
- **Skema Skor Kecepatan (ala Kahoot/Quizizz):**
  - **Jawaban Benar:** `+50` hingga `+100` poin tergantung kecepatan menjawab (semakin cepat, semakin tinggi poinnya).
  - **Jawaban Salah:** `-50` poin (skor minimum `0`, maksimum `900`).
- **Papan Peringkat Bersama (Supabase):**
  - Diurutkan berdasarkan `total_score` tertinggi, dengan tie-breaker `first_try_correct` (jumlah soal yang dijawab benar pada percobaan pertama).
  - Validasi skor dan pencegahan duplikasi sesi (`session_id`) diproses secara aman di sisi server melalui **Supabase Edge Function (`submit-score`)**.

---

## Kontrol Permainan

| Aksi | Desktop | Mobile (Lanskap) |
|---|---|---|
| **Gerak Kiri** | `A` atau `Panah Kiri` | Tombol Sentuh Kiri |
| **Gerak Kanan** | `D` atau `Panah Kanan` | Tombol Sentuh Kanan |
| **Lompat** | `Spasi` / `W` / `Panah Atas` | Tombol Sentuh Lompat |
| **Jeda (Pause)** | `Esc` | Tombol Sentuh Jeda |

---

## Teknologi & Arsitektur Proyek

```text
EISD-City-Game/
├── godot-game/      # Proyek Godot 4.7.2 (GDScript, WebGL 2.0 single-threaded export, tes headless)
├── web-app/         # Frontend React 18 + Vite + TypeScript (Main Menu, Host Game, Result, Leaderboard)
├── supabase/        # Migrasi SQL tabel game_results (RLS) & Edge Function submit-score
├── assets-source/   # Sumber artwork pixel-art, audio musik/SFX, dan manifest
└── documentation/   # Game Design Document (GDD), Art Bible, Panduan Kuis, dan Panduan Deploy
```

---

## Menjalankan Secara Lokal (Untuk Developer)

```powershell
# 1. Salin environment variables Supabase
cp web-app/.env.example web-app/.env
# Isi VITE_SUPABASE_URL dan VITE_SUPABASE_ANON_KEY pada web-app/.env

# 2. Instal dependensi & jalankan dev server React + Godot WebGL
npm install --prefix web-app
npm run dev --prefix web-app
```

Untuk dokumentasi lengkap pengembangan dan arsitektur, lihat folder [`documentation/`](documentation/).
