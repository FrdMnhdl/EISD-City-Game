# Game Design Document (GDD)
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

- **Engine**: Godot 4.7.2 (GDScript, Compatibility Renderer / WebGL 2.0, single-threaded HTML5 Web export)
- **Web Host**: React 18 + Vite + TypeScript + React Router + Supabase
- **Genre**: Cinematic 2D Side-Scrolling Action-Adventure Platformer with Interactive Quiz
- **Visual Style**: High-detail Cyberpunk Pixel Art (640×360 virtual camera pixel space scaled 2× onto 1280×720 crisp HUD viewport)
- **Player-Facing Language**: 100% Bahasa Indonesia
- **Target Duration**: 7–10 menit (maksimal 10 menit per sesi)
- **Mode**: Individual, nama karakter dinamis dari input peserta di Main Menu

---

## 1. Design Pillars

1. **Gameplay First**: Pemain merasakan eksplorasi kota hujan cyberpunk, kejar-kejaran tegang, koridor laser, elevator darurat, dan pertarungan bos mekanis raksasa — bukan sekadar formulir kuis web.
2. **Quiz Changes the World**: Setiap dari 9 jawaban benar memicu perubahan langsung di dunia game (gerbang keamanan terbuka, jaringan tampilan kota aktif, akses bawah tanah terbuka, lapisan laser nonaktif, elevator stabil, jalur daya pulih, lapisan pertahanan bos hancur).
3. **Beginner-Friendly**: Kontrol hanya 3 aksi (Kiri, Kanan, Lompat) + Pause (`Esc`). Tidak ada platforming sulit atau refleks ekstrem; kuis fokus tanpa rintangan lompatan saat panel kuis aktif.
4. **Visual Coherence**: Seluruh sprite, potret dialog, latar parallax, tileset, bos, dan UI mengikuti satu Art Bible cyberpunk pixel-art.
5. **Short Cinematic Adventure**: Intro sinematik singkat → Area 1 (Neon District) → Area 2 (Data Underground) → Area 3 (System Core & System Guardian Boss) → Ending sinematik 10 detik → Layar Hasil & Papan Peringkat.

---

## 2. Controls (Strict Specification)

| Aksi | Desktop | Mobile (Landscape) |
|---|---|---|
| Gerak Kiri | `A` / `Panah Kiri` | Tombol Sentuh Kiri |
| Gerak Kanan | `D` / `Panah Kanan` | Tombol Sentuh Kanan |
| Lompat | `Spasi` / `W` / `Panah Atas` | Tombol Sentuh Lompat |
| Jeda (Pause) | `Esc` | Tombol Sentuh Jeda |

**Dilarang / Tidak diimplementasikan**: Slide, Crouch, Dash, Roll, Attack, Shooting, Double Jump, Inventory, Collectible.

---

## 3. Progression & Three Areas

### Area 1 — Neon District (~2 menit, Soal 1–3)
- **Opening Cinematic**: Kota EISD dilanda gangguan listrik, panggilan holografik Profesor menyebut nama pemain secara dinamis, Corrupted Hound muncul dari belakang.
- **Mekanik Utama (Chase)**: Lari otomatis ke kanan (`player` berada di ~30% lebar layar), latar 3 lapis parallax bergulir mulus tanpa reset patah, `chase_distance` real-time (`0..100`, 100 aman, 0 tertangkap) langsung menggerakkan posisi fisik Corrupted Hound di layar.
- **Timer Kuis**: 20 detik per soal. Saat kuis aktif: karakter tetap berlari, latar tetap bergulir, Hound terus mendekat, tidak ada rintangan lompat.
- **Benar (+100)**: Timer berhenti, Hound mundur, animasi kabur, elemen kota pulih (Gerbang Keamanan 1 → Jaringan Tampilan Kota → Akses Diagnostik Bawah Tanah).
- **Salah (-50)**: Opsi ditandai merah, Hound maju mendekat secara nyata, timer tetap berjalan, bisa mencoba lagi tanpa petunjuk.
- **Timeout**: Hound menangkap pemain, animasi tertangkap, kembali ke checkpoint kuis saat ini dengan skor tetap terjaga.

### Area 2 — Data Underground (~2 menit 30 detik, Soal 4–6)
Eksplorasi 2D side-scrolling penuh (kontrol Kiri/Kanan/Lompat):
1. **Laser Corridor (Soal 4)**: 4 tipe laser nyata (horizontal, lantai, bergantian, bergerak), masing-masing punya fase Peringatan → Aktif (kolisi nyata) → Pemulihan dengan celah aman jelas. Saat kuis terbuka, interaksi bahaya berhenti total. Jawaban benar mengaktifkan koneksi alat diagnostik dan mematikan lapisan laser keamanan.
2. **Failing Server Elevator (Soal 5)**: Pemain masuk lift industri yang turun dengan lampu peringatan, guncangan mekanis, percikan kabel, dan serpihan jatuh. Jawaban benar menstabilkan lift dan membuka rute aman; jawaban salah mengurangi 50 poin dan menjatuhkan lift satu segmen terkendali (tetap bisa dilanjutkan).
3. **Power Routing (Soal 6)**: Terminal pusat dengan 3 saluran daya (power conduits) visual. Jawaban benar mengaktifkan saluran daya yang benar, menstabilkan pencahayaan fasilitas, dan membuka pintu baja menuju System Core; jawaban salah memicu lonjakan daya singkat dan tetap bisa dicoba ulang.

### Area 3 — System Core & Boss Battle (~3 menit, Soal 7–9)
- **Boss**: **SYSTEM GUARDIAN** — raksasa mekanis sibernetik bertubuh penuh (kepala, torso lapis baja, lengan raksasa, kaki mekanis, inti energi terekspos, kabel terhubung ke reaktor arena).
- **Model Pertarungan**: Tidak ada tombol serang. Bos punya 3 lapisan pertahanan yang masing-masing dihancurkan oleh Soal 7, 8, dan 9 melalui terminal diagnostik aktif yang ditunjukkan oleh panah objektif.
- **3 Pola Serangan Terbaca (dengan Telegraph jelas & kolisi nyata)**:
  1. *Core Laser*: Pengisian energi inti + garis peringatan arah sinar → tembakan laser → pemulihan.
  2. *Ground Shockwave*: Bos mengangkat lengan + tanda bahaya lantai → hantaman tanah → gelombang kejut menyusuri lantai (pemain melompat menghindar).
  3. *Energy Slam*: Pengumpulan energi + zona target ditandai di lantai → hantaman + ledakan + guncangan kamera (pemain bergeser menghindar).
- **Jawaban Salah (-50)**: Opsi merah; setelah umpan balik singkat kuis, bos melancarkan 1 serangan terbaca lalu terminal siap dicoba kembali.
- **Jawaban Benar (+100)**: Lapisan pertahanan bos pecah, animasi kerusakan + efek partikel, bos melemah. Soal 9 menghancurkan pelindung inti dan mengalahkan System Guardian.

### Ending Cinematic (Tepat 10 Detik)
- `0–2 dtk`: System Guardian mati / padam.
- `2–4 dtk`: Energi pemulihan inti menyebar ke seluruh ruang reaktor.
- `4–6 dtk`: Lampu dan neon Kota EISD kembali menyala terang.
- `6–8 dtk`: Pemain dan Profesor tampil dalam adegan kemenangan.
- `8–10 dtk`: Panorama kota pulih dengan judul **PEMULIHAN SISTEM BERHASIL** → kirim skor ke React/Supabase → buka Layar Hasil.

---

## 4. Scoring & Leaderboard Rules

- **Benar**: `+100` poin.
- **Salah**: `-50` poin (total skor minimum `0`, maksimum `900`).
- **Anti Double-Click**: Input dikunci singkat (`0.45 dtk`) saat umpan balik salah tampil; tidak ada penalti ganda dari satu klik.
- **Tanpa Petunjuk**: Saat salah, hanya tampil warna merah + `"Jawaban salah! -50 poin."` — tanpa hint atau bocoran jawaban benar.
- **Peringkat**: Diurutkan berdasarkan `total_score DESC`, tie-breaker `first_try_correct DESC`, peringkat bersama (shared rank) bila keduanya sama. Waktu penyelesaian **tidak** menjadi penentu peringkat.
