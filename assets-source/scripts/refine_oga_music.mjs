import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const ROOT = process.cwd();
const SRC_DIR = path.join(ROOT, "assets-source/audio/music");
const GODOT_DIR = path.join(ROOT, "godot-game/assets/audio/music");
const WEB_DIR = path.join(ROOT, "web-app/public/audio");
const INV_PATH = path.join(ROOT, "assets-source/audio/music_inventory.json");

const existing = JSON.parse(fs.readFileSync(INV_PATH, "utf8"));
const kept = existing.tracks.filter((t) =>
  ["bgm_neon_chase", "bgm_data_underground", "bgm_boss_battle"].includes(t.slot)
);
const usedPages = new Set(kept.map((t) => t.source_url));

const REPLACE_SLOTS = [
  {
    slot: "bgm_main_menu",
    role: "Main Menu — Futuristic Ambient",
    queries: ["cyberpunk ambient", "futuristic ambient", "space ambient", "sci-fi menu"],
    goodWords: /ambient|space|sci-fi|cyber|neon|future|synth|menu|orbit|digital|dream|chill|electronic/i,
    badWords: /tiki|boss|horror|halloween|medieval|pirate|christmas|8-bit|battle/i,
    minSec: 45,
  },
  {
    slot: "bgm_system_core",
    role: "System Core — Dramatic Electronic Atmosphere",
    queries: ["cyberpunk", "sci-fi electronic", "synthwave dark", "electronic tension"],
    goodWords: /cyber|synth|sci-fi|electronic|dark|reactor|core|machine|tech|neon|industrial|mission|stealth/i,
    badWords: /tiki|medieval|happy|village|town|farm|christmas|fantasy/i,
    minSec: 50,
  },
  {
    slot: "bgm_ending",
    role: "Ending — Emotional Victory Theme",
    queries: ["victory", "credits theme", "uplifting", "triumph"],
    goodWords: /victory|win|triumph|ending|credit|hope|hero|sunrise|dawn|celebrat|uplift|success/i,
    badWords: /boss|battle|horror|dark|evil|sad|death|tiki/i,
    minSec: 12,
  },
];

async function fetchText(url) {
  const res = await fetch(url, { headers: { "User-Agent": "EISD-GameDev-AssetTool/1.0" } });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.text();
}

async function fetchBinary(url, destPath) {
  const res = await fetch(url, { headers: { "User-Agent": "EISD-GameDev-AssetTool/1.0" } });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  fs.writeFileSync(destPath, Buffer.from(await res.arrayBuffer()));
}

function probeDuration(filePath) {
  try {
    return parseFloat(
      execFileSync(
        "ffprobe",
        ["-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", filePath],
        { encoding: "utf8" }
      ).trim()
    ) || 0;
  } catch {
    return 0;
  }
}

function transcodeToOgg(inPath, outPath, isEnding) {
  const af = isEnding
    ? "loudnorm=I=-18:TP=-1.5:LRA=11,afade=t=in:st=0:d=0.4"
    : "loudnorm=I=-18:TP=-1.5:LRA=11";
  execFileSync("ffmpeg", [
    "-y", "-v", "error", "-i", inPath, "-vn", "-ac", "2", "-ar", "44100",
    "-af", af, "-c:a", "libvorbis", "-q:a", "4", outPath,
  ]);
}

async function searchLinks(keys) {
  const url =
    "https://opengameart.org/art-search-advanced?keys=" +
    encodeURIComponent(keys) +
    "&field_art_type_tid[]=12&field_art_licenses_tid[]=4&field_art_licenses_tid[]=17981&field_art_licenses_tid[]=2&sort_by=count&sort_order=DESC";
  const html = await fetchText(url);
  const regex = /href="(\/content\/[a-z0-9-]+)"/gi;
  const out = [];
  let m;
  while ((m = regex.exec(html)) !== null) {
    const full = "https://opengameart.org" + m[1];
    if (!out.includes(full)) out.push(full);
    if (out.length >= 16) break;
  }
  return out;
}

async function inspectPage(pageUrl) {
  const html = await fetchText(pageUrl);
  const titleMatch = html.match(/<title>([^<|]+)/i);
  const title = titleMatch ? titleMatch[1].trim() : pageUrl;
  const authorMatch = html.match(/class="username"[^>]*>([^<]+)</i);
  const author = authorMatch ? authorMatch[1].trim() : "OpenGameArt Contributor";
  let license = "Unknown";
  if (/creativecommons\.org\/publicdomain\/zero/i.test(html) || /CC0/i.test(html)) license = "CC0 1.0 (Public Domain)";
  else if (/licenses\/by\/4\.0/i.test(html) || /CC-BY 4\.0/i.test(html)) license = "CC-BY 4.0";
  else if (/licenses\/by\/3\.0/i.test(html) || /CC-BY 3\.0/i.test(html)) license = "CC-BY 3.0";

  const fileRegex = /href="(https:\/\/opengameart\.org\/sites\/default\/files\/[^"]+\.(?:ogg|mp3|wav))"/gi;
  const files = [];
  let m;
  while ((m = fileRegex.exec(html)) !== null) {
    if (!files.includes(m[1])) files.push(m[1]);
  }
  return { pageUrl, title, author, license, files };
}

async function main() {
  for (const cfg of REPLACE_SLOTS) {
    console.log(`\n==> Refining ${cfg.slot}...`);
    let chosen = null;
    for (const q of cfg.queries) {
      if (chosen) break;
      const links = await searchLinks(q);
      for (const link of links) {
        if (usedPages.has(link)) continue;
        try {
          const info = await inspectPage(link);
          if (info.license === "Unknown" || info.files.length === 0) continue;
          if (cfg.badWords.test(info.title) || !cfg.goodWords.test(info.title)) continue;

          for (const fileUrl of info.files.slice(0, 2)) {
            const ext = path.extname(new URL(fileUrl).pathname).toLowerCase() || ".mp3";
            const rawPath = path.join(SRC_DIR, `${cfg.slot}_source${ext}`);
            await fetchBinary(fileUrl, rawPath);
            const dur = probeDuration(rawPath);
            console.log(`   Candidate "${info.title}" by ${info.author} (${info.license}) -> ${dur.toFixed(1)}s`);
            if (dur >= cfg.minSec && dur <= 360) {
              const oggOut = path.join(GODOT_DIR, `${cfg.slot}.ogg`);
              transcodeToOgg(rawPath, oggOut, cfg.slot === "bgm_ending");
              if (cfg.slot === "bgm_main_menu") {
                fs.copyFileSync(oggOut, path.join(WEB_DIR, "bgm_main_menu.ogg"));
              }
              usedPages.add(link);
              chosen = {
                slot: cfg.slot,
                role: cfg.role,
                title: info.title,
                author: info.author,
                license: info.license,
                source_url: info.pageUrl,
                file_url: fileUrl,
                duration_seconds: Number(dur.toFixed(1)),
                godot_path: `godot-game/assets/audio/music/${cfg.slot}.ogg`,
              };
              break;
            }
          }
        } catch {
          // continue
        }
        if (chosen) break;
      }
    }
    if (chosen) {
      kept.push(chosen);
      console.log(`   APPROVED: ${chosen.title} (${chosen.duration_seconds}s, ${chosen.license})`);
    } else {
      console.warn(`   NOT FOUND for ${cfg.slot}`);
    }
  }

  const order = ["bgm_main_menu", "bgm_neon_chase", "bgm_data_underground", "bgm_system_core", "bgm_boss_battle", "bgm_ending"];
  kept.sort((a, b) => order.indexOf(a.slot) - order.indexOf(b.slot));
  fs.writeFileSync(INV_PATH, JSON.stringify({ fetched_at: new Date().toISOString(), tracks: kept }, null, 2));
  console.log(`\nFinal curated licensed tracks: ${kept.length}/6`);
  console.table(kept.map((t) => ({ slot: t.slot, title: t.title, author: t.author, sec: t.duration_seconds, license: t.license })));
}

main();
