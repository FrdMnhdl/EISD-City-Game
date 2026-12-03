# Deployment & Integration Guide
## CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY

## 1. Prasyarat
- **Godot 4.7.2** (dengan Export Templates `4.7.2.stable` — Web single-threaded).
- **Node.js 22+ / 24+** dan **npm**.
- **Supabase Project** (opsional untuk mode cloud; aplikasi menyediakan fallback lokal yang ditandai jelas bila kredensial belum diatur).

## 2. Export Godot ke HTML5 (Single-Threaded WebGL 2.0)
Jalankan dari root `GAME SERTIFIKASI`:
```powershell
New-Item -ItemType Directory -Force -Path "web-app\public\game" | Out-Null
& "<PATH_TO_GODOT_4_7_2_CONSOLE>" --headless --path "godot-game" --import
& "<PATH_TO_GODOT_4_7_2_CONSOLE>" --headless --path "godot-game" --export-release "Web" "../web-app/public/game/index.html"
```
Karena `variant/thread_support=false`, hasil export **tidak memerlukan** header `COOP/COEP` (`SharedArrayBuffer`) dan berjalan di static hosting HTTPS standar (Vercel, Netlify, Cloudflare Pages, GitHub Pages).

## 3. Konfigurasi Supabase
1. Jalankan migrasi SQL pada `supabase/migrations/202612020001_create_game_results.sql` di Supabase SQL Editor atau via `supabase db push`.
2. Deploy Edge Function `supabase/functions/submit-score/index.ts` via `supabase functions deploy submit-score`.
   - Service Role Key hanya dipakai di lingkungan Edge Function (server-side) dan **tidak pernah** diekspos ke browser.
3. Buat file `web-app/.env` dari `web-app/.env.example`:
   ```env
   VITE_SUPABASE_URL=https://<project-ref>.supabase.co
   VITE_SUPABASE_ANON_KEY=<public-anon-key>
   ```

## 4. Menjalankan Secara Lokal & Build Produksi
```powershell
cd web-app
npm install
npm run dev       # Server lokal development
npm run build     # Build produksi ke web-app/dist/
npm run preview   # Pratinjau build produksi
```

## 5. Deploy Publik (HTTPS)
Deploy direktori `web-app/` ke Vercel / Netlify / Cloudflare Pages dengan:
- Build command: `npm run build`
- Output directory: `dist`
- SPA fallback rewrite (`/* -> /index.html`, kecuali `/game/*` yang melayani berkas statis Godot).
- Konfigurasi environment variables `VITE_SUPABASE_URL` dan `VITE_SUPABASE_ANON_KEY`.
