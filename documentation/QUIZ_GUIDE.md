# Panduan Kuis Resmi (Quiz Guide)
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

Sumber kebenaran tunggal data kuis: [`godot-game/data/quiz_questions.json`](../godot-game/data/quiz_questions.json).

## Aturan Penilaian
- Jumlah soal tepat **9 soal** (3 soal per area).
- Jawaban benar: **+100 poin**.
- Jawaban salah: **-50 poin** (total skor minimum **0**, maksimum **900**).
- Umpan balik salah: hanya status visual merah dan pesan singkat `"Jawaban salah! -50 poin."` — **tanpa petunjuk (hint)**, tanpa penjelasan Profesor, dan tanpa membocorkan jawaban benar.
- Umpan balik benar: status visual hijau dan pesan `"Jawaban benar! +100 poin."`, dilanjutkan konsekuensi nyata di dunia game.
- Perlindungan klik ganda: input terkunci 0,45 detik saat umpan balik ditampilkan agar satu klik tidak pernah terhitung dua kali.
- Tie-breaker papan peringkat: `first_try_correct` (jumlah soal yang dijawab benar pada percobaan pertama tanpa kesalahan/timeout sebelumnya). Waktu selesai **tidak** menjadi penentu peringkat.

## Pemetaan 9 Soal & Konsekuensi Dunia Game

| No | ID | Area | Kunci | Konsekuensi Gameplay |
|---|---|---|---|---|
| 1 | `neon_q01` | Neon District | B | Memulihkan gerbang keamanan kota pertama & menjauhkan Corrupted Hound |
| 2 | `neon_q02` | Neon District | D | Mengaktifkan antarmuka kendali kota & membuka rute berikutnya |
| 3 | `neon_q03` | Neon District | A | Membuka akses rute diagnostik menuju Data Underground |
| 4 | `under_q04` | Data Underground | B | Mengaktifkan koneksi alat diagnostik & menonaktifkan lapisan laser koridor |
| 5 | `under_q05` | Data Underground | C | Mengaktifkan mode diagnostik aman, menstabilkan lift server & membuka rute aman |
| 6 | `under_q06` | Data Underground | A | Memulihkan jalur daya pusat (conduit), menstabilkan cahaya & membuka pintu System Core |
| 7 | `core_q07` | System Core | D | Menghancurkan lapisan pertahanan ke-1 System Guardian |
| 8 | `core_q08` | System Core | B | Menghancurkan lapisan pertahanan ke-2 System Guardian |
| 9 | `core_q09` | System Core | C | Menghancurkan pelindung inti pusat, mengalahkan System Guardian & memicu Ending 10 detik |
