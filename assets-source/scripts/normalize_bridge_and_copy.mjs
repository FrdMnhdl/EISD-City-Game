import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";
const SPRITES_SRC_DIR = path.join(ROOT, "assets-source/sprites");
const GODOT_SPRITES_DIR = path.join(ROOT, "godot-game/assets/sprites");
const PILOT_DIR = path.join(ROOT, "assets-source/pilot/leviathan");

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

function resizeRGBA(img, dstW, dstH, flags = "area") {
  const data = execFileSync(
    "ffmpeg",
    [
      "-y",
      "-v",
      "error",
      "-f",
      "rawvideo",
      "-pix_fmt",
      "rgba",
      "-s",
      `${img.w}x${img.h}`,
      "-i",
      "pipe:0",
      "-vf",
      `scale=${dstW}:${dstH}:flags=${flags}`,
      "-f",
      "rawvideo",
      "-pix_fmt",
      "rgba",
      "pipe:1",
    ],
    { input: Buffer.from(img.data), maxBuffer: 64 * 1024 * 1024 }
  );
  return { w: dstW, h: dstH, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) };
}

function createImage(w, h) {
  return { w, h, data: new Uint8Array(w * h * 4) };
}

function cropImage(img, x0, y0, cw, ch) {
  const out = createImage(cw, ch);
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
  const isBorderGreen = (r, g, b) => g >= 110 && g - r >= 50 && g - b >= 55 && r < 150 && b < 150;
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
  for (let i = 0; i < w * h; i++) {
    if (mask[i]) {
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
}

function findBBox(img) {
  const { w, h, data } = img;
  let minX = w, minY = h, maxX = -1, maxY = -1;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      if (data[(y * w + x) * 4 + 3] > 20) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return { minX, minY, bw: maxX - minX + 1, bh: maxY - minY + 1 };
}

function hardAlpha(img, thresh = 140) {
  for (let i = 0; i < img.data.length; i += 4) {
    if (img.data[i + 3] >= thresh) img.data[i + 3] = 255;
    else img.data[i] = img.data[i + 1] = img.data[i + 2] = img.data[i + 3] = 0;
  }
}

function normalizeBridgeProp(rawName, outName, targetW, targetH) {
  const srcPath = path.join(BRAIN_DIR, rawName);
  const img = decodeRGBA(srcPath);
  removeChromaGreenSafe(img);
  const b = findBBox(img);
  const cropped = cropImage(img, b.minX, b.minY, b.bw, b.bh);
  const resized = resizeRGBA(cropped, targetW, targetH, "area");
  hardAlpha(resized, 130);
  encodePNG(resized, path.join(SPRITES_SRC_DIR, outName));
  encodePNG(resized, path.join(GODOT_SPRITES_DIR, outName));
  console.log(`Normalized ${outName}: ${resized.w}x${resized.h}`);
  return resized;
}

function main() {
  normalizeBridgeProp("bridge_slab_cracked_raw_1796242603501.jpg", "bridge_slab_cracked.png", 96, 36);
  normalizeBridgeProp("bridge_hover_platform_raw_1796242620923.jpg", "bridge_hover_platform.png", 96, 36);
  const holoActive = normalizeBridgeProp("bridge_holo_active_raw_1796242607159.jpg", "bridge_holo_active.png", 96, 32);

  // Derive offline holo emitter pylons (pylons intact, center walkway cleared, emitter LEDs crimson)
  const holoOff = { w: holoActive.w, h: holoActive.h, data: new Uint8Array(holoActive.data) };
  for (let y = 0; y < holoOff.h; y++) {
    for (let x = 0; x < holoOff.w; x++) {
      const p = (y * holoOff.w + x) * 4;
      if (x >= 20 && x <= holoOff.w - 21) {
        holoOff.data[p] = holoOff.data[p + 1] = holoOff.data[p + 2] = holoOff.data[p + 3] = 0;
      } else if (holoOff.data[p + 3] > 0) {
        const r = holoOff.data[p], g = holoOff.data[p + 1], b = holoOff.data[p + 2];
        if (g > 150 && b > 150 && r < 150) {
          holoOff.data[p] = 255;
          holoOff.data[p + 1] = 44;
          holoOff.data[p + 2] = 72;
        }
      }
    }
  }
  encodePNG(holoOff, path.join(SPRITES_SRC_DIR, "bridge_holo_offline.png"));
  encodePNG(holoOff, path.join(GODOT_SPRITES_DIR, "bridge_holo_offline.png"));
  console.log("Derived bridge_holo_offline.png: 96x32");

  // Derive crimson alert terminal from prop_terminal.png
  const term = decodeRGBA(path.join(GODOT_SPRITES_DIR, "prop_terminal.png"));
  for (let i = 0; i < term.data.length; i += 4) {
    if (term.data[i + 3] === 0) continue;
    const r = term.data[i], g = term.data[i + 1], b = term.data[i + 2];
    if (g > 130 && b > 120 && r < 140) {
      term.data[i] = Math.min(255, Math.round(g * 1.05));
      term.data[i + 1] = Math.round(r * 0.65);
      term.data[i + 2] = Math.round(b * 0.35);
    }
  }
  encodePNG(term, path.join(SPRITES_SRC_DIR, "prop_terminal_error.png"));
  encodePNG(term, path.join(GODOT_SPRITES_DIR, "prop_terminal_error.png"));
  console.log(`Derived prop_terminal_error.png: ${term.w}x${term.h}`);

  // Copy approved Data Leviathan 4-state pilot sprites into godot-game/assets/sprites/
  const leviathanFiles = [
    "leviathan_idle.png",
    "leviathan_attack.png",
    "leviathan_hurt.png",
    "leviathan_defeated.png",
    "leviathan_sheet_4x1.png",
  ];
  for (const fname of leviathanFiles) {
    fs.copyFileSync(path.join(PILOT_DIR, fname), path.join(GODOT_SPRITES_DIR, fname));
    fs.copyFileSync(path.join(PILOT_DIR, fname), path.join(SPRITES_SRC_DIR, fname));
    console.log(`Copied ${fname} -> godot-game/assets/sprites/${fname}`);
  }
}

main();

