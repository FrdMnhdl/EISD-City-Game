import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";
const SPRITES_SRC_DIR = path.join(ROOT, "assets-source/sprites");
const GODOT_SPRITES_DIR = path.join(ROOT, "godot-game/assets/sprites");
const AUDIO_SRC_DIR = path.join(ROOT, "assets-source/audio/music");
const GODOT_AUDIO_DIR = path.join(ROOT, "godot-game/assets/audio/music");
const INV_PATH = path.join(ROOT, "assets-source/audio/music_inventory.json");

function ensureDir(p) {
  fs.mkdirSync(path.dirname(p), { recursive: true });
}

function probeImage(filePath) {
  const out = execFileSync(
    "ffprobe",
    ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=s=x:p=0", filePath],
    { encoding: "utf8" }
  ).trim();
  const [w, h] = out.split("x").map(Number);
  return { w, h };
}

function decodeRGBA(filePath) {
  const { w, h } = probeImage(filePath);
  const data = execFileSync("ffmpeg", ["-v", "error", "-i", filePath, "-f", "rawvideo", "-pix_fmt", "rgba", "pipe:1"], {
    maxBuffer: 64 * 1024 * 1024,
  });
  return { w, h, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) };
}

function encodePNG(img, outPath) {
  ensureDir(outPath);
  execFileSync(
    "ffmpeg",
    ["-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", `${img.w}x${img.h}`, "-i", "pipe:0", "-frames:v", "1", outPath],
    { input: Buffer.from(img.data) }
  );
}

function resizeRGBA(img, dstW, dstH, flags = "lanczos") {
  const data = execFileSync(
    "ffmpeg",
    [
      "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba",
      "-s", `${img.w}x${img.h}`, "-i", "pipe:0",
      "-vf", `scale=${dstW}:${dstH}:flags=${flags}`,
      "-f", "rawvideo", "-pix_fmt", "rgba", "pipe:1",
    ],
    { input: Buffer.from(img.data), maxBuffer: 64 * 1024 * 1024 }
  );
  return { w: dstW, h: dstH, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) };
}

function cropImage(img, x0, y0, cw, ch) {
  const out = { w: cw, h: ch, data: new Uint8Array(cw * ch * 4) };
  for (let y = 0; y < ch; y++) {
    for (let x = 0; x < cw; x++) {
      const sp = ((y0 + y) * img.w + (x0 + x)) * 4;
      const dp = (y * cw + x) * 4;
      out.data[dp] = img.data[sp];
      out.data[dp + 1] = img.data[sp + 1];
      out.data[dp + 2] = img.data[sp + 2];
      out.data[dp + 3] = img.data[sp + 3];
    }
  }
  return out;
}

function removeChromaGreenSafe(img) {
  const { w, h, data } = img;
  const mask = new Uint8Array(w * h);
  const queue = new Int32Array(w * h);
  let head = 0;
  let tail = 0;
  const isBorderGreen = (r, g, b) => g >= 110 && g - r >= 48 && g - b >= 52 && r < 155 && b < 155;
  const isInnerGreen = (r, g, b) => g >= 150 && g - r >= 75 && g - b >= 85 && r < 115 && b < 115;
  const tryPush = (x, y) => {
    const idx = y * w + x;
    if (mask[idx]) return;
    const p = idx * 4;
    if (isBorderGreen(data[p], data[p + 1], data[p + 2])) {
      mask[idx] = 1;
      queue[tail++] = idx;
    }
  };
  for (let x = 0; x < w; x++) { tryPush(x, 0); tryPush(x, h - 1); }
  for (let y = 0; y < h; y++) { tryPush(0, y); tryPush(w - 1, y); }
  while (head < tail) {
    const cur = queue[head++];
    const cx = cur % w, cy = (cur - cx) / w;
    if (cx > 0) tryPush(cx - 1, cy);
    if (cx + 1 < w) tryPush(cx + 1, cy);
    if (cy > 0) tryPush(cx, cy - 1);
    if (cy + 1 < h) tryPush(cx, cy + 1);
  }
  for (let i = 0; i < w * h; i++) {
    if (!mask[i] && isInnerGreen(data[i * 4], data[i * 4 + 1], data[i * 4 + 2])) mask[i] = 1;
  }
  const fringe = new Uint8Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      if (mask[idx]) continue;
      let touches = false;
      for (let dy = -1; dy <= 1 && !touches; dy++) {
        for (let dx = -1; dx <= 1 && !touches; dx++) {
          const nx = x + dx, ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && mask[ny * w + nx]) touches = true;
        }
      }
      if (touches) {
        const p = idx * 4;
        if (data[p + 1] - data[p] >= 28 && data[p + 1] - data[p + 2] >= 32 && data[p + 2] < 155) {
          fringe[idx] = 1;
        }
      }
    }
  }
  for (let i = 0; i < w * h; i++) {
    if (mask[i] || fringe[i]) {
      const p = i * 4;
      data[p] = data[p + 1] = data[p + 2] = data[p + 3] = 0;
    }
  }
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const p = (y * w + x) * 4;
      if (data[p + 3] === 0) continue;
      let touches = false;
      for (let dy = -1; dy <= 1 && !touches; dy++) {
        for (let dx = -1; dx <= 1 && !touches; dx++) {
          const nx = x + dx, ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && data[(ny * w + nx) * 4 + 3] === 0) touches = true;
        }
      }
      if (touches) {
        const r = data[p], g = data[p + 1], b = data[p + 2];
        if (g > r + 15 && g > b + 15) data[p + 1] = Math.max(r, b);
      }
    }
  }
  return img;
}

function trimOpaque(img, keepTop = false) {
  let minX = img.w, minY = img.h, maxX = -1, maxY = -1;
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      const a = img.data[(y * img.w + x) * 4 + 3];
      if (a > 24) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (keepTop) minY = 0;
  if (maxX < minX || maxY < minY) return img;
  return cropImage(img, minX, minY, maxX - minX + 1, maxY - minY + 1);
}

function sharpenAlpha(img, threshold = 110) {
  for (let i = 0; i < img.w * img.h; i++) {
    const p = i * 4;
    img.data[p + 3] = img.data[p + 3] >= threshold ? 255 : 0;
    if (img.data[p + 3] === 0) {
      img.data[p] = img.data[p + 1] = img.data[p + 2] = 0;
    }
  }
  return img;
}

function saveSpriteBoth(name, img) {
  encodePNG(img, path.join(SPRITES_SRC_DIR, name));
  encodePNG(img, path.join(GODOT_SPRITES_DIR, name));
  console.log(`Saved ${name} (${img.w}x${img.h})`);
}

function processSprites() {
  // 1) Elevator Cabin v2 -> struct_elevator.png (176 px wide, crisp height)
  const elevRaw = decodeRGBA(path.join(BRAIN_DIR, "cyberpunk_elevator_cabin_1796288454258.jpg"));
  removeChromaGreenSafe(elevRaw);
  const elevTrim = trimOpaque(elevRaw, true);
  const targetW = 168;
  const targetH = Math.round((elevTrim.h / elevTrim.w) * targetW);
  const elevNorm = sharpenAlpha(resizeRGBA(elevTrim, targetW, targetH, "area"), 100);
  saveSpriteBoth("struct_elevator.png", elevNorm);

  // Measure roof & floor edges for exact placement in level script
  const cx = Math.floor(elevNorm.w * 0.22);
  let roofTop = -1, floorBot = -1;
  for (let y = 0; y < elevNorm.h; y++) {
    const a = elevNorm.data[(y * elevNorm.w + cx) * 4 + 3];
    if (a > 200) {
      if (roofTop === -1) roofTop = y;
      floorBot = y;
    }
  }
  console.log(`Elevator frame measure at x=${cx}: roofTop=${roofTop}, floorBot=${floorBot}, total=${elevNorm.w}x${elevNorm.h}`);

  // 2) Boss VFX Sheet -> vfx_cyber_pillar.png + vfx_cyber_wave.png
  const vfxRaw = decodeRGBA(path.join(BRAIN_DIR, "cyber_boss_vfx_sheet_1796288457549.jpg"));
  const midX = Math.floor(vfxRaw.w * 0.46);
  const pillarCrop = cropImage(vfxRaw, 0, 0, midX, vfxRaw.h);
  removeChromaGreenSafe(pillarCrop);
  const pillarTrim = trimOpaque(pillarCrop, false);
  const pilH = 148;
  const pilW = Math.max(48, Math.round((pillarTrim.w / pillarTrim.h) * pilH));
  const pillarNorm = sharpenAlpha(resizeRGBA(pillarTrim, pilW, pilH, "area"), 95);
  saveSpriteBoth("vfx_cyber_pillar.png", pillarNorm);

  const waveCrop = cropImage(vfxRaw, midX, 0, vfxRaw.w - midX, vfxRaw.h);
  removeChromaGreenSafe(waveCrop);
  const waveTrim = trimOpaque(waveCrop, false);
  const waveW = 76;
  const waveH = Math.max(32, Math.round((waveTrim.h / waveTrim.w) * waveW));
  const waveNorm = sharpenAlpha(resizeRGBA(waveTrim, waveW, waveH, "area"), 95);
  saveSpriteBoth("vfx_cyber_wave.png", waveNorm);
}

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

async function fetchLeviathanMusic() {
  const inv = JSON.parse(fs.readFileSync(INV_PATH, "utf8"));
  const usedPages = new Set(inv.tracks.map((t) => t.source_url));
  const queries = ["industrial boss", "cyberpunk battle", "dark electronic boss", "action synth boss"];
  const goodWords = /boss|battle|cyber|industrial|synth|action|metal|dark|danger|chase|mech|electronic|techno/i;
  const badWords = /tiki|medieval|happy|village|town|farm|christmas|fantasy|calm|chill|ambient/i;

  for (const q of queries) {
    const searchUrl =
      "https://opengameart.org/art-search-advanced?keys=" +
      encodeURIComponent(q) +
      "&field_art_type_tid[]=12&field_art_licenses_tid[]=4&field_art_licenses_tid[]=17981&field_art_licenses_tid[]=2&sort_by=count&sort_order=DESC";
    const html = await fetchText(searchUrl);
    const regex = /href="(\/content\/[a-z0-9-]+)"/gi;
    const links = [];
    let m;
    while ((m = regex.exec(html)) !== null) {
      const full = "https://opengameart.org" + m[1];
      if (!links.includes(full) && !usedPages.has(full)) links.push(full);
      if (links.length >= 16) break;
    }

    for (const link of links) {
      try {
        const page = await fetchText(link);
        const titleMatch = page.match(/<title>([^<|]+)/i);
        const title = titleMatch ? titleMatch[1].trim() : link;
        if (badWords.test(title) || !goodWords.test(title)) continue;
        const authorMatch = page.match(/class="username"[^>]*>([^<]+)</i);
        const author = authorMatch ? authorMatch[1].trim() : "OpenGameArt Contributor";
        let license = "Unknown";
        if (/creativecommons\.org\/publicdomain\/zero/i.test(page) || /CC0/i.test(page)) license = "CC0 1.0 (Public Domain)";
        else if (/licenses\/by\/4\.0/i.test(page) || /CC-BY 4\.0/i.test(page)) license = "CC-BY 4.0";
        else if (/licenses\/by\/3\.0/i.test(page) || /CC-BY 3\.0/i.test(page)) license = "CC-BY 3.0";
        if (license === "Unknown") continue;

        const fileRegex = /href="(https:\/\/opengameart\.org\/sites\/default\/files\/[^"]+\.(?:ogg|mp3|wav))"/gi;
        const files = [];
        let fm;
        while ((fm = fileRegex.exec(page)) !== null) {
          if (!files.includes(fm[1])) files.push(fm[1]);
        }
        for (const fileUrl of files.slice(0, 2)) {
          const ext = path.extname(new URL(fileUrl).pathname).toLowerCase() || ".mp3";
          const rawPath = path.join(AUDIO_SRC_DIR, `bgm_leviathan_boss_source${ext}`);
          await fetchBinary(fileUrl, rawPath);
          const dur = probeDuration(rawPath);
          console.log(`Candidate Leviathan track: "${title}" (${license}, ${dur.toFixed(1)}s)`);
          if (dur >= 35 && dur <= 360) {
            const oggOut = path.join(GODOT_AUDIO_DIR, "bgm_leviathan_boss.ogg");
            execFileSync("ffmpeg", [
              "-y", "-v", "error", "-i", rawPath, "-vn", "-ac", "2", "-ar", "44100",
              "-af", "loudnorm=I=-18:TP=-1.5:LRA=11", "-c:a", "libvorbis", "-q:a", "4", oggOut,
            ]);
            const entry = {
              slot: "bgm_leviathan_boss",
              role: "Data Leviathan Boss — Aggressive Industrial Cyber Boss",
              title,
              author,
              license,
              source_url: link,
              file_url: fileUrl,
              duration_seconds: Number(dur.toFixed(1)),
              godot_path: "godot-game/assets/audio/music/bgm_leviathan_boss.ogg",
            };
            const filtered = inv.tracks.filter((t) => t.slot !== "bgm_leviathan_boss");
            filtered.push(entry);
            fs.writeFileSync(INV_PATH, JSON.stringify({ fetched_at: new Date().toISOString(), tracks: filtered }, null, 2));
            console.log(`APPROVED Leviathan BGM: ${title} (${dur.toFixed(1)}s, ${license})`);
            return;
          }
        }
      } catch {
        // continue
      }
    }
  }
  throw new Error("No suitable Leviathan boss track found on OpenGameArt.");
}

async function main() {
  processSprites();
  await fetchLeviathanMusic();
}

main();
