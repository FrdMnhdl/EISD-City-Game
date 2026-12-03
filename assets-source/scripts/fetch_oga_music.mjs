import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const ROOT = process.cwd();
const SRC_DIR = path.join(ROOT, "assets-source/audio/music");
const GODOT_DIR = path.join(ROOT, "godot-game/assets/audio/music");
const WEB_DIR = path.join(ROOT, "web-app/public/audio");
fs.mkdirSync(SRC_DIR, { recursive: true });
fs.mkdirSync(GODOT_DIR, { recursive: true });
fs.mkdirSync(WEB_DIR, { recursive: true });

// Curated searches on OpenGameArt (Music = tid 12, CC0 = tid 4, CC-BY 4.0 = tid 17981, CC-BY 3.0 = tid 2)
const QUERIES = [
  { slot: "bgm_main_menu", role: "Main Menu — Futuristic Ambient", keys: "sci fi ambient space", targetMinSec: 40 },
  { slot: "bgm_neon_chase", role: "Neon District — Energetic Cyberpunk Chase", keys: "cyberpunk synthwave action", targetMinSec: 45 },
  { slot: "bgm_data_underground", role: "Data Underground — Dark Industrial Suspense", keys: "dark industrial suspense", targetMinSec: 45 },
  { slot: "bgm_system_core", role: "System Core — Dramatic Electronic Atmosphere", keys: "dramatic electronic sci fi", targetMinSec: 45 },
  { slot: "bgm_boss_battle", role: "Boss Battle — Epic Dark Orchestral Electronic", keys: "boss battle electronic epic", targetMinSec: 45 },
  { slot: "bgm_ending", role: "Ending — Emotional Victory Theme", keys: "victory theme uplifting", targetMinSec: 15 },
];

async function fetchText(url) {
  const res = await fetch(url, {
    headers: { "User-Agent": "EISD-GameDev-AssetTool/1.0 (+https://opengameart.org)" },
  });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
  return res.text();
}

async function fetchBinary(url, destPath) {
  const res = await fetch(url, {
    headers: { "User-Agent": "EISD-GameDev-AssetTool/1.0 (+https://opengameart.org)" },
  });
  if (!res.ok) throw new Error(`HTTP ${res.status} downloading ${url}`);
  const buf = Buffer.from(await res.arrayBuffer());
  fs.writeFileSync(destPath, buf);
}

function probeDuration(filePath) {
  try {
    const out = execFileSync(
      "ffprobe",
      ["-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", filePath],
      { encoding: "utf8" }
    ).trim();
    return parseFloat(out) || 0;
  } catch {
    return 0;
  }
}

function transcodeToOgg(inPath, outPath, isEnding) {
  // Loudness normalize to -18 LUFS / -1.5 dBTP (mobile & desktop web game standard per audio-design skill)
  const af = isEnding
    ? "loudnorm=I=-18:TP=-1.5:LRA=11,afade=t=in:st=0:d=0.4"
    : "loudnorm=I=-18:TP=-1.5:LRA=11";
  execFileSync("ffmpeg", [
    "-y",
    "-v",
    "error",
    "-i",
    inPath,
    "-vn",
    "-ac",
    "2",
    "-ar",
    "44100",
    "-af",
    af,
    "-c:a",
    "libvorbis",
    "-q:a",
    "4",
    outPath,
  ]);
}

async function searchOgaContentLinks(keys) {
  const url =
    "https://opengameart.org/art-search-advanced?keys=" +
    encodeURIComponent(keys) +
    "&field_art_type_tid[]=12&field_art_licenses_tid[]=4&field_art_licenses_tid[]=17981&field_art_licenses_tid[]=2&sort_by=count&sort_order=DESC";
  const html = await fetchText(url);
  const regex = /href="(\/content\/[a-z0-9-]+)"/gi;
  const seen = new Set();
  const links = [];
  let m;
  while ((m = regex.exec(html)) !== null) {
    const slug = m[1];
    if (!seen.has(slug)) {
      seen.add(slug);
      links.push("https://opengameart.org" + slug);
    }
    if (links.length >= 12) break;
  }
  return links;
}

async function inspectOgaPage(pageUrl) {
  const html = await fetchText(pageUrl);
  const titleMatch = html.match(/<title>([^<|]+)/i);
  const title = titleMatch ? titleMatch[1].trim() : pageUrl;
  const authorMatch = html.match(/class="username"[^>]*>([^<]+)</i);
  const author = authorMatch ? authorMatch[1].trim() : "OpenGameArt Contributor";

  let license = "Unknown";
  if (/creativecommons\.org\/publicdomain\/zero/i.test(html) || /CC0/i.test(html)) license = "CC0 1.0 (Public Domain)";
  else if (/licenses\/by\/4\.0/i.test(html) || /CC-BY 4\.0/i.test(html)) license = "CC-BY 4.0";
  else if (/licenses\/by\/3\.0/i.test(html) || /CC-BY 3\.0/i.test(html)) license = "CC-BY 3.0";

  // Extract direct audio file links (.ogg, .mp3, .wav)
  const fileRegex = /href="(https:\/\/opengameart\.org\/sites\/default\/files\/[^"]+\.(?:ogg|mp3|wav))"/gi;
  const files = [];
  let m;
  while ((m = fileRegex.exec(html)) !== null) {
    if (!files.includes(m[1])) files.push(m[1]);
  }
  return { pageUrl, title, author, license, files };
}

async function main() {
  const usedPages = new Set();
  const inventory = [];

  for (const q of QUERIES) {
    console.log(`\n==> Searching OpenGameArt for ${q.slot} (${q.keys})...`);
    let chosen = null;
    try {
      const links = await searchOgaContentLinks(q.keys);
      for (const link of links) {
        if (usedPages.has(link)) continue;
        const info = await inspectOgaPage(link);
        if (info.license === "Unknown" || info.files.length === 0) continue;

        // Try up to 2 audio files on the page
        for (const fileUrl of info.files.slice(0, 2)) {
          const ext = path.extname(new URL(fileUrl).pathname).toLowerCase() || ".mp3";
          const rawPath = path.join(SRC_DIR, `${q.slot}_source${ext}`);
          try {
            await fetchBinary(fileUrl, rawPath);
            const dur = probeDuration(rawPath);
            console.log(`   Checked "${info.title}" by ${info.author} (${info.license}) -> ${dur.toFixed(1)}s`);
            if (dur >= q.targetMinSec && dur <= 360) {
              const oggOut = path.join(GODOT_DIR, `${q.slot}.ogg`);
              transcodeToOgg(rawPath, oggOut, q.slot === "bgm_ending");
              if (q.slot === "bgm_main_menu") {
                fs.copyFileSync(oggOut, path.join(WEB_DIR, "bgm_main_menu.ogg"));
              }
              usedPages.add(link);
              chosen = {
                slot: q.slot,
                role: q.role,
                title: info.title,
                author: info.author,
                license: info.license,
                source_url: info.pageUrl,
                file_url: fileUrl,
                duration_seconds: Number(dur.toFixed(1)),
                godot_path: `godot-game/assets/audio/music/${q.slot}.ogg`,
              };
              break;
            }
          } catch (e) {
            console.log(`   Skip file error: ${e.message}`);
          }
        }
        if (chosen) break;
      }
    } catch (e) {
      console.error(`Search error for ${q.slot}: ${e.message}`);
    }
    if (chosen) {
      inventory.push(chosen);
      console.log(`   SELECTED: ${chosen.title} (${chosen.duration_seconds}s, ${chosen.license})`);
    } else {
      console.warn(`   WARNING: Could not find track for ${q.slot}`);
    }
  }

  fs.writeFileSync(
    path.join(ROOT, "assets-source/audio/music_inventory.json"),
    JSON.stringify({ fetched_at: new Date().toISOString(), tracks: inventory }, null, 2)
  );
  console.log(`\nDone! Selected ${inventory.length}/${QUERIES.length} licensed tracks.`);
}

main();
