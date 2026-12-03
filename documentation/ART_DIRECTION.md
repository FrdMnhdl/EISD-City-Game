# Art Direction & Pixel-Art Bible
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

Dokumen ini menjadi kontrak visual tunggal untuk seluruh sprite, potret, tileset, latar parallax, bos, efek visual, dan UI game.

---

## 1. Technical Frame

- **Render Engine**: Godot 4.7.2 — Compatibility Renderer (WebGL 2.0)
- **Texture Filtering**: `Nearest` (`default_texture_filter = 0`), tanpa mipmap pada pixel art, `snap_2d_transforms_to_pixel = true`
- **Virtual World Space**: `640 × 360` pixel (Kamera 2D zoom `2.0 × 2.0` pada viewport `1280 × 720`), sehingga setiap pixel seni tampil tajam 2×2 pada HD 720p dan 3×3 pada 1080p, sementara teks UI Bahasa Indonesia tetap tajam di 1280×720.
- **Tile Size**: `32 × 32` px (dunia 2D)
- **Perspective**: Ortografis 2D side-scrolling lurus (tanpa perspektif isometrik melenceng)
- **Facing Convention**: Karakter pemain dan Corrupted Hound menghadap **Kanan** secara default; System Guardian menghadap **Kiri** (ke arah pemain di sisi kiri arena).

---

## 2. Master Color Palette (Semantic Roles)

| Peran | Hex Utama | Hex Sorotan / Bayangan | Penggunaan |
|---|---|---|---|
| Outline Gelap | `#0A0E18` | `#121829` | Garis tepi 1 px semua sprite & elemen foreground |
| Langit & Bayangan Kota | `#08111E` | `#0F2130`, `#173742` | Atmosfer hujan emerald-slate (Area 1) |
| Struktur Industri | `#1A2234` | `#2B374E`, `#455470` | Baja, gedung, rak server, lantai besi |
| Aksen Utama / Pemulihan (Cyan-Emerald) | `#00F0C8` | `#6BFFEA`, `#009B8A` | Visor pemain, terminal aktif, daya pulih, jawaban benar |
| Aksen Neon Kota (Magenta) | `#FF2E88` | `#FF7AB6`, `#A81455` | Papan reklame kota, kontras visual Neon District |
| Peringatan (Amber) | `#FF9F1C` | `#FFD166`, `#B56300` | Lampu lift, garis peringatan serangan bos & laser |
| Bahaya / Korupsi (Crimson) | `#FF3355` | `#FF758F`, `#9E112B` | Mata Corrupted Hound, laser aktif, inti bos, jawaban salah |
| Kulit & Kostum Tokoh | `#E8B89A` | `#C28868`, `#26324A` | Wajah & jaket teknisi pemain + jas lab Profesor |

---

## 3. Character & Boss Specifications

### Player (Teknisi Lapangan EISD)
- **Dimensi Frame**: `64 × 64` px (tinggi karakter efektif ~46 px, kaki tepat di baris bawah `y = 63`, anchor bottom-center).
- **Siluet**: Jaket teknis gelap berlengan ramping, garis bahu cyan bercahaya, celana utilitas abu tua, sepatu bot beraksen neon, headset/visor tipis cyan.
- **Animasi**: `idle` (4 frame), `run` (6 frame), `jump` (3 frame: naik/puncak/turun), `hurt` (2 frame).

### Corrupted Hound (Pemburu Mekanis Area 1)
- **Dimensi Frame**: `96 × 64` px (panjang penuh, 4 kaki mekanis baja tajam, kepala lapis baja dengan lensa mata merah menyala dan sirkuit korup merah di punggung).
- **Animasi**: `run` (4 frame gallop mekanis agresif), `lunge` (2 frame serangan tangkap).

### System Guardian (Bos Area 3)
- **Dimensi Sprite**: `240 × 240` px (tinggi efektif ~220 px — hampir 5× tinggi pemain!).
- **Anatomi Wajib**: Kepala mekanis berlapis pelindung + mata merah, torso berat dengan inti energi crimson terbuka di dada, dua lengan mekanis besar berlengan penjepit/penghantam, kaki penopang baja berat, kabel daya terhubung ke lantai & dinding reaktor.
- **State Animasi**: `idle` (bernapas mekanis + denyut inti), `charge` (inti membesar terang), `slam` (lengan mengangkat lalu menghantam lantai), `damaged` (percikan listrik + lapisan perisai retak), `defeated` (inti padam, tubuh merunduk berasap).

### Dialogue Portraits (Konsistensi Ketat)
- **Dimensi**: `160 × 160` px.
- **Framing**: Chest-up (dada hingga atas kepala), padding atas 12–16 px.
- **Lighting**: Cahaya utama cyan dari kiri-atas + rim tipis di sisi kanan.
- **Background**: Panel hologram gelap `#0B1324` dengan garis scanline halus identik di semua potret (`portrait_player`, `portrait_professor`, `portrait_boss`).

---

## 4. Environment & Parallax Scale

1. **Neon District (Area 1)**:
   - `neon_bg_sky.png` (`640×360`, parallax `0.15x`, seamless horizontal): Langit hujan badai teal-hijau gelap + siluet gedung pencakar langit jauh.
   - `neon_bg_mid.png` (`640×360`, parallax `0.45x`, seamless horizontal, alpha atas): Gedung cyberpunk tengah dengan papan neon magenta/cyan/amber, antena atap, jalur monorel kota.
   - `neon_bg_near.png` (`640×360`, parallax `0.75x`, seamless horizontal, alpha atas): Bangunan tepi jalan, etalase toko neon, pagar besi, kabel listrik rusak, tiang lampu.
   - `neon_tileset.png` (`256×128`, grid `32×32`): Jalan aspal basah reflektif, saluran drainase, trotoar baja, blok gerbang keamanan.
2. **Data Underground (Area 2)**:
   - `underground_bg_far.png` (`640×360`, parallax `0.2x`): Ruang rak server bawah tanah luas, kipas ventilasi raksasa, kedalaman biru-slate.
   - `underground_bg_mid.png` (`640×360`, parallax `0.5x`, alpha): Pipa daya, terowongan kabel, ruang kontrol kaca, pilar baja.
   - `underground_tileset.png` (`256×128`, grid `32×32`): Platform baja berpaku keling, lantai kisi industri, dinding rak server, saluran daya, pintu baja mekanis.
3. **System Core & Boss Arena (Area 3)**:
   - `core_bg_arena.png` (`640×360`, parallax `0.25x`): Ruang reaktor pusat raksasa, kolom reaktor energi tengah, turbin berputar di belakang, kabel gantung berat.
   - `core_tileset.png` (`256×128`, grid `32×32`): Lantai baja reaktor berkapasitas berat, rel konduktor energi, dinding penahan.

---

## 5. Quality Gates & Forbidden Shortcuts

- **Wajib**: Transparansi alpha asli (bukan kotak catur palsu), tanpa halo putih/hitam di tepi sprite, outline konsisten, kaki sejajar baseline antar-frame, sambungan kiri-kanan mulus (seamless) pada semua layer parallax.
- **Dilarang**: Kotak warna acak sebagai gedung, titik acak sebagai lampu, latar noise prosedural, dithering Bayer berlebihan, mata melayang abstrak sebagai bos, atau aset tidak senada.
