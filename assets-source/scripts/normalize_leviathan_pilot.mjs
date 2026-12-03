import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const RAW_DIR = path.join(ROOT, "assets-source/pilot/leviathan/raw");
const OUT_DIR = path.join(ROOT, "assets-source/pilot/leviathan");
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";

const STATES = ["idle", "attack", "hurt", "defeated"];
const FRAME_SIZE = 256;
const TARGET_MAX_DIM = 236;
const BASELINE_Y = 248;

function ensureDir(filePath) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
}

function probeImage(filePath) {
  const out = execFileSync(
    "ffprobe",
    [
      "-v",
      "error",
      "-select_streams",
      "v:0",
      "-show_entries",
      "stream=width,height",
      "-of",
      "csv=s=x:p=0",
      filePath,
    ],
    { encoding: "utf8" }
  ).trim();
  const [w, h] = out.split("x").map(Number);
  return { w, h };
}

function decodeRGBA(filePath, targetW = null, targetH = null, flags = "neighbor") {
  const { w: srcW, h: srcH } = probeImage(filePath);
  const w = targetW || srcW;
  const h = targetH || srcH;
  const args = ["-v", "error", "-i", filePath];
  if (targetW && targetH) {
    args.push("-vf", `scale=${w}:${h}:flags=${flags}`);
  }
  args.push("-f", "rawvideo", "-pix_fmt", "rgba", "pipe:1");
  const data = execFileSync("ffmpeg", args, { maxBuffer: 64 * 1024 * 1024 });
  return { w, h, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) };
}

function encodePNG(img, outPath) {
  ensureDir(outPath);
  execFileSync(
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
      "-frames:v",
      "1",
      outPath,
    ],
    { input: Buffer.from(img.data) }
  );
}

function resizeRGBA(img, dstW, dstH, flags = "area") {
  const args = [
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
  ];
  const data = execFileSync("ffmpeg", args, {
    input: Buffer.from(img.data),
    maxBuffer: 64 * 1024 * 1024,
  });
  return { w: dstW, h: dstH, data: new Uint8Array(data.buffer, data.byteOffset, data.byteLength) };
}

function createImage(w, h, fill = [0, 0, 0, 0]) {
  const data = new Uint8Array(w * h * 4);
  if (fill[0] || fill[1] || fill[2] || fill[3]) {
    for (let i = 0; i < data.length; i += 4) {
      data[i] = fill[0];
      data[i + 1] = fill[1];
      data[i + 2] = fill[2];
      data[i + 3] = fill[3];
    }
  }
  return { w, h, data };
}

function cropImage(img, x0, y0, cw, ch) {
  const out = createImage(cw, ch);
  for (let y = 0; y < ch; y++) {
    const sy = y0 + y;
    if (sy < 0 || sy >= img.h) continue;
    for (let x = 0; x < cw; x++) {
      const sx = x0 + x;
      if (sx < 0 || sx >= img.w) continue;
      const sp = (sy * img.w + sx) * 4;
      const dp = (y * cw + x) * 4;
      out.data[dp] = img.data[sp];
      out.data[dp + 1] = img.data[sp + 1];
      out.data[dp + 2] = img.data[sp + 2];
      out.data[dp + 3] = img.data[sp + 3];
    }
  }
  return out;
}

function blit(dst, src, dx, dy) {
  for (let y = 0; y < src.h; y++) {
    const ty = dy + y;
    if (ty < 0 || ty >= dst.h) continue;
    for (let x = 0; x < src.w; x++) {
      const tx = dx + x;
      if (tx < 0 || tx >= dst.w) continue;
      const sp = (y * src.w + x) * 4;
      const sa = src.data[sp + 3];
      if (sa === 0) continue;
      const dp = (ty * dst.w + tx) * 4;
      if (sa === 255 || dst.data[dp + 3] === 0) {
        dst.data[dp] = src.data[sp];
        dst.data[dp + 1] = src.data[sp + 1];
        dst.data[dp + 2] = src.data[sp + 2];
        dst.data[dp + 3] = sa;
      } else {
        const af = sa / 255;
        const ia = 1 - af;
        dst.data[dp] = Math.round(src.data[sp] * af + dst.data[dp] * ia);
        dst.data[dp + 1] = Math.round(src.data[sp + 1] * af + dst.data[dp + 1] * ia);
        dst.data[dp + 2] = Math.round(src.data[sp + 2] * af + dst.data[dp + 2] * ia);
        dst.data[dp + 3] = Math.min(255, Math.round(sa + dst.data[dp + 3] * ia));
      }
    }
  }
}

function sampleCorners(img) {
  const { w, h, data } = img;
  const pts = [
    [2, 2],
    [w - 3, 2],
    [2, h - 3],
    [w - 3, h - 3],
  ];
  let r = 0;
  let g = 0;
  let b = 0;
  for (const [x, y] of pts) {
    const p = (y * w + x) * 4;
    r += data[p];
    g += data[p + 1];
    b += data[p + 2];
  }
  return [Math.round(r / 4), Math.round(g / 4), Math.round(b / 4)];
}

function isBorderChromaGreen(r, g, b) {
  return g >= 110 && g - r >= 50 && g - b >= 55 && r < 150 && b < 150;
}

function isInteriorChromaGreen(r, g, b) {
  return g >= 150 && g - r >= 75 && g - b >= 85 && r < 115 && b < 115;
}

function isOuterSpillFringe(r, g, b) {
  return g - r >= 30 && g - b >= 35 && b < 150;
}

function removeChromaGreenSafe(img) {
  const { w, h, data } = img;
  const mask = new Uint8Array(w * h);
  const queue = new Int32Array(w * h);
  let head = 0;
  let tail = 0;

  const tryPush = (x, y) => {
    const idx = y * w + x;
    if (mask[idx]) return;
    const p = idx * 4;
    if (isBorderChromaGreen(data[p], data[p + 1], data[p + 2])) {
      mask[idx] = 1;
      queue[tail++] = idx;
    }
  };

  for (let x = 0; x < w; x++) {
    tryPush(x, 0);
    tryPush(x, h - 1);
  }
  for (let y = 0; y < h; y++) {
    tryPush(0, y);
    tryPush(w - 1, y);
  }

  while (head < tail) {
    const cur = queue[head++];
    const cx = cur % w;
    const cy = (cur - cx) / w;
    if (cx > 0) tryPush(cx - 1, cy);
    if (cx + 1 < w) tryPush(cx + 1, cy);
    if (cy > 0) tryPush(cx, cy - 1);
    if (cy + 1 < h) tryPush(cx, cy + 1);
  }

  // Interior enclosed pure chroma-green pockets (never touches #00F0C8 cyan)
  for (let i = 0; i < w * h; i++) {
    if (mask[i]) continue;
    const p = i * 4;
    if (isInteriorChromaGreen(data[p], data[p + 1], data[p + 2])) {
      mask[i] = 1;
    }
  }

  // Peel 1px green-spill fringe touching transparent pixels
  const fringe = new Uint8Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      if (mask[idx]) continue;
      let touchesBg = false;
      for (let dy = -1; dy <= 1 && !touchesBg; dy++) {
        for (let dx = -1; dx <= 1 && !touchesBg; dx++) {
          const nx = x + dx;
          const ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && mask[ny * w + nx]) {
            touchesBg = true;
          }
        }
      }
      if (touchesBg) {
        const p = idx * 4;
        if (isOuterSpillFringe(data[p], data[p + 1], data[p + 2])) {
          fringe[idx] = 1;
        }
      }
    }
  }

  for (let i = 0; i < w * h; i++) {
    if (mask[i] || fringe[i]) {
      const p = i * 4;
      data[p] = 0;
      data[p + 1] = 0;
      data[p + 2] = 0;
      data[p + 3] = 0;
    }
  }

  // Despill remaining 1px silhouette edge pixels only when clearly greenish
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      const p = idx * 4;
      if (data[p + 3] === 0) continue;
      let touchesTrans = false;
      for (let dy = -1; dy <= 1 && !touchesTrans; dy++) {
        for (let dx = -1; dx <= 1 && !touchesTrans; dx++) {
          const nx = x + dx;
          const ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && data[(ny * w + nx) * 4 + 3] === 0) {
            touchesTrans = true;
          }
        }
      }
      if (touchesTrans) {
        const r = data[p];
        const g = data[p + 1];
        const b = data[p + 2];
        if (g > r + 15 && g > b + 15) {
          data[p + 1] = Math.max(r, b);
        }
      }
    }
  }
}

function findAlphaBBox(img) {
  const { w, h, data } = img;
  let minX = w;
  let minY = h;
  let maxX = -1;
  let maxY = -1;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const a = data[(y * w + x) * 4 + 3];
      if (a > 20) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) {
    throw new Error("Empty image after chroma keying");
  }
  return {
    minX,
    minY,
    maxX,
    maxY,
    bw: maxX - minX + 1,
    bh: maxY - minY + 1,
  };
}

function hardAlphaThreshold(img, threshold = 140) {
  const d = img.data;
  for (let i = 0; i < d.length; i += 4) {
    if (d[i + 3] >= threshold) {
      d[i + 3] = 255;
    } else {
      d[i] = 0;
      d[i + 1] = 0;
      d[i + 2] = 0;
      d[i + 3] = 0;
    }
  }
}

function drawCheckerRect(dst, x0, y0, rw, rh, cell = 12) {
  const c1 = [27, 32, 44, 255]; // #1B202C
  const c2 = [40, 48, 66, 255]; // #283042
  for (let y = 0; y < rh; y++) {
    for (let x = 0; x < rw; x++) {
      const col = ((Math.floor(x / cell) + Math.floor(y / cell)) & 1) === 0 ? c1 : c2;
      const p = ((y0 + y) * dst.w + (x0 + x)) * 4;
      dst.data[p] = col[0];
      dst.data[p + 1] = col[1];
      dst.data[p + 2] = col[2];
      dst.data[p + 3] = col[3];
    }
  }
}

function drawHLine(dst, x0, y, len, col) {
  if (y < 0 || y >= dst.h) return;
  for (let x = x0; x < x0 + len; x++) {
    if (x < 0 || x >= dst.w) continue;
    const p = (y * dst.w + x) * 4;
    dst.data[p] = col[0];
    dst.data[p + 1] = col[1];
    dst.data[p + 2] = col[2];
    dst.data[p + 3] = col[3];
  }
}

function runQA(state, frame) {
  const { w, h, data } = frame;
  if (w !== FRAME_SIZE || h !== FRAME_SIZE || w % 4 !== 0 || h % 4 !== 0) {
    throw new Error(`QA FAIL (${state}): unexpected size ${w}x${h}`);
  }
  const corners = [
    data[3],
    data[(w - 1) * 4 + 3],
    data[(h - 1) * w * 4 + 3],
    data[((h - 1) * w + (w - 1)) * 4 + 3],
  ];
  if (corners.some((a) => a !== 0)) {
    throw new Error(`QA FAIL (${state}): corner pixel not transparent: ${JSON.stringify(corners)}`);
  }

  let transparentCount = 0;
  let greenLeftovers = 0;
  let minX = w;
  let minY = h;
  let maxX = -1;
  let maxY = -1;

  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const p = (y * w + x) * 4;
      const a = data[p + 3];
      if (a === 0) {
        transparentCount++;
        continue;
      }
      const r = data[p];
      const g = data[p + 1];
      const b = data[p + 2];
      if (g > 180 && g - r > 80 && g - b > 80) {
        greenLeftovers++;
      }
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }

  const transRatio = transparentCount / (w * h);
  if (transRatio < 0.15 || transRatio > 0.88) {
    throw new Error(`QA FAIL (${state}): transparent ratio ${(transRatio * 100).toFixed(1)}% out of [15%, 88%]`);
  }
  if (greenLeftovers > 0) {
    throw new Error(`QA FAIL (${state}): found ${greenLeftovers} pure chroma-green leftover pixels`);
  }

  return {
    state,
    size: `${w}x${h}`,
    alphaPct: Number((transRatio * 100).toFixed(1)),
    bbox: `${maxX - minX + 1}x${maxY - minY + 1}`,
    bottomY: maxY + 1,
  };
}

function main() {
  const matted = [];
  for (const state of STATES) {
    const pngPath = path.join(RAW_DIR, `leviathan_${state}_raw.png`);
    const jpgPath = path.join(RAW_DIR, `leviathan_${state}_raw.jpg`);
    const rawPath = fs.existsSync(pngPath) ? pngPath : jpgPath;
    if (!fs.existsSync(rawPath)) {
      throw new Error(`Missing raw image: ${pngPath} or ${jpgPath}`);
    }
    const img = decodeRGBA(rawPath);
    const cornerAvg = sampleCorners(img);
    removeChromaGreenSafe(img);
    const bbox = findAlphaBBox(img);
    const cropped = cropImage(img, bbox.minX, bbox.minY, bbox.bw, bbox.bh);
    matted.push({ state, cornerAvg, bbox, cropped });
  }

  const maxBW = Math.max(...matted.map((m) => m.bbox.bw));
  const maxBH = Math.max(...matted.map((m) => m.bbox.bh));
  const sharedScale = Math.min(TARGET_MAX_DIM / maxBW, TARGET_MAX_DIM / maxBH);
  console.log(
    `Shared uniform scale=${sharedScale.toFixed(4)} across max raw bbox=${maxBW}x${maxBH}`
  );

  const frames = [];
  const sheet = createImage(FRAME_SIZE * STATES.length, FRAME_SIZE);
  const pad = 16;
  const contact = createImage(
    STATES.length * FRAME_SIZE + (STATES.length + 1) * pad,
    FRAME_SIZE + pad * 2,
    [13, 17, 26, 255]
  );

  const qaReports = [];
  matted.forEach((entry, idx) => {
    const rw = Math.max(1, Math.round(entry.bbox.bw * sharedScale));
    const rh = Math.max(1, Math.round(entry.bbox.bh * sharedScale));
    const resized = resizeRGBA(entry.cropped, rw, rh, "area");
    hardAlphaThreshold(resized, 140);

    const frame = createImage(FRAME_SIZE, FRAME_SIZE);
    const dx = Math.round((FRAME_SIZE - rw) / 2);
    const dy = BASELINE_Y - rh;
    blit(frame, resized, dx, dy);

    const qa = runQA(entry.state, frame);
    qaReports.push({
      ...qa,
      cornerAvg: entry.cornerAvg,
      rawBBox: `${entry.bbox.bw}x${entry.bbox.bh}`,
    });

    const outPath = path.join(OUT_DIR, `leviathan_${entry.state}.png`);
    encodePNG(frame, outPath);
    blit(sheet, frame, idx * FRAME_SIZE, 0);

    const px = pad + idx * (FRAME_SIZE + pad);
    const py = pad;
    drawCheckerRect(contact, px, py, FRAME_SIZE, FRAME_SIZE, 12);
    drawHLine(contact, px, py + BASELINE_Y, FRAME_SIZE, [0, 240, 200, 140]);
    blit(contact, frame, px, py);

    frames.push(frame);
  });

  const sheetPath = path.join(OUT_DIR, "leviathan_sheet_4x1.png");
  encodePNG(sheet, sheetPath);

  const contactPath = path.join(OUT_DIR, "leviathan_pilot_contact_sheet.png");
  encodePNG(contact, contactPath);
  if (fs.existsSync(BRAIN_DIR)) {
    encodePNG(contact, path.join(BRAIN_DIR, "leviathan_pilot_contact_sheet.png"));
  }

  console.log("\n=== DATA LEVIATHAN PILOT QA REPORT ===");
  for (const r of qaReports) {
    console.log(
      `[${r.state.toUpperCase()}] size=${r.size}, alpha=${r.alphaPct}%, bbox=${r.bbox}, bottomY=${r.bottomY} (baseline=${BASELINE_Y}), rawBBox=${r.rawBBox}, bgCornerRGB=${JSON.stringify(r.cornerAvg)}`
    );
  }
  console.log(`Sheet saved: ${sheetPath} (${sheet.w}x${sheet.h})`);
  console.log(`Contact sheet saved: ${contactPath} (${contact.w}x${contact.h})`);
}

main();
