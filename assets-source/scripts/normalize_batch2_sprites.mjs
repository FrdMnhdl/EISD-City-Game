import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";
const SPRITES_SRC_DIR = path.join(ROOT, "assets-source/sprites");
const GODOT_SPRITES_DIR = path.join(ROOT, "godot-game/assets/sprites");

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
  const isInnerGreen = (r, g, b) => g >= 145 && g - r >= 70 && g - b >= 80 && r < 120 && b < 120;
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
  // Peel 1px outer spill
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
        if (data[p + 1] - data[p] >= 30 && data[p + 1] - data[p + 2] >= 35 && data[p + 2] < 150) {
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

function hardAlpha(img, thresh = 135) {
  for (let i = 0; i < img.data.length; i += 4) {
    if (img.data[i + 3] >= thresh) img.data[i + 3] = 255;
    else img.data[i] = img.data[i + 1] = img.data[i + 2] = img.data[i + 3] = 0;
  }
}

function processSingle(rawName, outName, targetW, targetH) {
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
}

function processDoorPair(rawName) {
  const srcPath = path.join(BRAIN_DIR, rawName);
  const img = decodeRGBA(srcPath);
  removeChromaGreenSafe(img);
  const halfW = Math.floor(img.w / 2);
  const halves = [
    { out: "elevator_door_left.png", slice: cropImage(img, 0, 0, halfW, img.h) },
    { out: "elevator_door_right.png", slice: cropImage(img, halfW, 0, img.w - halfW, img.h) },
  ];
  for (const h of halves) {
    const b = findBBox(h.slice);
    const cropped = cropImage(h.slice, b.minX, b.minY, b.bw, b.bh);
    const resized = resizeRGBA(cropped, 48, 108, "area");
    hardAlpha(resized, 130);
    encodePNG(resized, path.join(SPRITES_SRC_DIR, h.out));
    encodePNG(resized, path.join(GODOT_SPRITES_DIR, h.out));
    console.log(`Normalized ${h.out}: ${resized.w}x${resized.h}`);
  }
}

function main() {
  processSingle("data_train_loco_raw_final_1796284526396.jpg", "data_train_loco.png", 240, 128);
  processSingle("data_train_car_raw_1796284478502.jpg", "data_train_car.png", 220, 120);
  processSingle("prop_cargo_crate_raw_1796284479130.jpg", "prop_cargo_crate.png", 48, 36);
  processSingle("control_center_facade_raw_1796284481940.jpg", "control_center_facade.png", 320, 296);
  processSingle("collapse_building_raw_1796286366018.jpg", "collapse_building.png", 128, 248);
  processSingle("rubble_pile_raw_1796286367650.jpg", "rubble_pile.png", 176, 84);
  processDoorPair("elevator_door_panel_raw_1796284504883.jpg");
}

main();
