import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";
const SPRITES_SRC_DIR = path.join(ROOT, "assets-source/sprites");
const GODOT_SPRITES_DIR = path.join(ROOT, "godot-game/assets/sprites");
const PORTRAITS_SRC_DIR = path.join(ROOT, "assets-source/portraits");
const GODOT_PORTRAITS_DIR = path.join(ROOT, "godot-game/assets/portraits");
const WEB_PORTRAITS_DIR = path.join(ROOT, "web-app/public/assets/portraits");

function ensureDir(p) {
  fs.mkdirSync(path.dirname(p), { recursive: true });
}

function findLatestArtifact(prefix) {
  if (!fs.existsSync(BRAIN_DIR)) return null;
  const matches = fs
    .readdirSync(BRAIN_DIR)
    .filter((f) => f.startsWith(prefix) && /\.(jpg|jpeg|png)$/i.test(f))
    .map((f) => ({
      name: f,
      full: path.join(BRAIN_DIR, f),
      mtime: fs.statSync(path.join(BRAIN_DIR, f)).mtimeMs,
    }))
    .sort((a, b) => b.mtime - a.mtime);
  return matches.length > 0 ? matches[0].full : null;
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

function decodeRGBA(filePath) {
  const { w, h } = probeImage(filePath);
  const data = execFileSync(
    "ffmpeg",
    ["-v", "error", "-i", filePath, "-f", "rawvideo", "-pix_fmt", "rgba", "pipe:1"],
    { maxBuffer: 64 * 1024 * 1024 }
  );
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

function resizeRGBA(img, dstW, dstH, flags = "lanczos") {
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

/**
 * Smooth chroma key removal preserving antialiased dark outlines and glowing cyan/magenta edges.
 */
function removeChromaGreenSmooth(img) {
  const { w, h, data } = img;
  const mask = new Uint8Array(w * h);
  const queue = new Int32Array(w * h);
  let head = 0;
  let tail = 0;

  const isBorderGreen = (r, g, b) =>
    g >= 95 && g - r >= 38 && g - b >= 42 && r < 165 && b < 165;
  const isInnerGreen = (r, g, b) =>
    g >= 145 && g - r >= 70 && g - b >= 75 && r < 120 && b < 120;

  const tryPush = (x, y) => {
    const idx = y * w + x;
    if (mask[idx]) return;
    const p = idx * 4;
    if (isBorderGreen(data[p], data[p + 1], data[p + 2])) {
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

  for (let i = 0; i < w * h; i++) {
    if (!mask[i] && isInnerGreen(data[i * 4], data[i * 4 + 1], data[i * 4 + 2])) {
      mask[i] = 1;
    }
  }

  // Clear background pixels completely
  for (let i = 0; i < w * h; i++) {
    if (mask[i]) {
      const p = i * 4;
      data[p] = data[p + 1] = data[p + 2] = data[p + 3] = 0;
    }
  }

  // Soft despill + smooth alpha feather within 2px of cleared background
  const isNearBg = new Uint8Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      if (mask[idx]) continue;
      let dist = 99;
      for (let dy = -2; dy <= 2; dy++) {
        for (let dx = -2; dx <= 2; dx++) {
          const nx = x + dx;
          const ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && mask[ny * w + nx]) {
            dist = Math.min(dist, Math.max(Math.abs(dx), Math.abs(dy)));
          }
        }
      }
      if (dist <= 2) isNearBg[idx] = dist;
    }
  }

  for (let i = 0; i < w * h; i++) {
    if (!isNearBg[i]) continue;
    const p = i * 4;
    const r = data[p];
    const g = data[p + 1];
    const b = data[p + 2];
    const maxRB = Math.max(r, b);
    const greenExcess = g - maxRB;
    if (greenExcess > 6) {
      data[p + 1] = maxRB;
      if (isNearBg[i] === 1 && greenExcess >= 20) {
        // Taper semi-transparent anti-aliased edge
        const nextAlpha = Math.max(0, Math.min(255, Math.round(255 - (greenExcess - 18) * 3.8)));
        data[p + 3] = nextAlpha;
        if (nextAlpha === 0) {
          data[p] = data[p + 1] = data[p + 2] = 0;
        }
      }
    }
  }
  return img;
}

function getOpaqueBBox(img, alphaThreshold = 28) {
  let minX = img.w;
  let minY = img.h;
  let maxX = -1;
  let maxY = -1;
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      if (img.data[(y * img.w + x) * 4 + 3] > alphaThreshold) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) return null;
  return {
    x: minX,
    y: minY,
    w: maxX - minX + 1,
    h: maxY - minY + 1,
  };
}

function extractGridCells(sheetPath, cols, rows) {
  const sheet = decodeRGBA(sheetPath);
  const cellW = Math.floor(sheet.w / cols);
  const cellH = Math.floor(sheet.h / rows);
  const cells = [];
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      const x0 = c * cellW;
      const y0 = r * cellH;
      const cw = c === cols - 1 ? sheet.w - x0 : cellW;
      const ch = r === rows - 1 ? sheet.h - y0 : cellH;
      const cell = cropImage(sheet, x0, y0, cw, ch);
      removeChromaGreenSmooth(cell);
      const bbox = getOpaqueBBox(cell);
      if (bbox) {
        cells.push(cropImage(cell, bbox.x, bbox.y, bbox.w, bbox.h));
      } else {
        cells.push(cell);
      }
    }
  }
  return cells;
}

function renderCellTo128(cropped, uniformScale, bottomMargin = 1) {
  const dstW = Math.max(1, Math.round(cropped.w * uniformScale));
  const dstH = Math.max(1, Math.round(cropped.h * uniformScale));
  // Clamp if single extreme arm/leg reaches past 126px width
  const extraScale = dstW > 124 ? 124 / dstW : dstH > 124 ? 124 / dstH : 1.0;
  const finalW = Math.max(1, Math.round(dstW * extraScale));
  const finalH = Math.max(1, Math.round(dstH * extraScale));
  const scaled = resizeRGBA(cropped, finalW, finalH, "lanczos");

  const canvas = { w: 128, h: 128, data: new Uint8Array(128 * 128 * 4) };
  const ox = Math.floor((128 - finalW) / 2);
  const oy = Math.max(0, 128 - bottomMargin - finalH);
  for (let y = 0; y < finalH; y++) {
    for (let x = 0; x < finalW; x++) {
      const dx = ox + x;
      const dy = oy + y;
      if (dx < 0 || dx >= 128 || dy < 0 || dy >= 128) continue;
      const sp = (y * finalW + x) * 4;
      const dp = (dy * 128 + dx) * 4;
      canvas.data[dp] = scaled.data[sp];
      canvas.data[dp + 1] = scaled.data[sp + 1];
      canvas.data[dp + 2] = scaled.data[sp + 2];
      canvas.data[dp + 3] = scaled.data[sp + 3];
    }
  }
  return canvas;
}

function assembleStrip(frames128) {
  const w = frames128.length * 128;
  const h = 128;
  const out = { w, h, data: new Uint8Array(w * h * 4) };
  for (let f = 0; f < frames128.length; f++) {
    const src = frames128[f];
    const xBase = f * 128;
    for (let y = 0; y < 128; y++) {
      for (let x = 0; x < 128; x++) {
        const sp = (y * 128 + x) * 4;
        const dp = (y * w + (xBase + x)) * 4;
        out.data[dp] = src.data[sp];
        out.data[dp + 1] = src.data[sp + 1];
        out.data[dp + 2] = src.data[sp + 2];
        out.data[dp + 3] = src.data[sp + 3];
      }
    }
  }
  return out;
}

function saveSpriteBoth(name, img) {
  encodePNG(img, path.join(SPRITES_SRC_DIR, name));
  encodePNG(img, path.join(GODOT_SPRITES_DIR, name));
  console.log(`Saved sprite ${name} (${img.w}x${img.h})`);
}

function savePortraitAll(name, img) {
  encodePNG(img, path.join(PORTRAITS_SRC_DIR, name));
  encodePNG(img, path.join(GODOT_PORTRAITS_DIR, name));
  encodePNG(img, path.join(WEB_PORTRAITS_DIR, name));
  console.log(`Saved portrait ${name} (${img.w}x${img.h})`);
}

function processCharacterSprites4x4(gender, sheetPath) {
  const cells = extractGridCells(sheetPath, 4, 4);
  // Row 0: 0..3 = idle (4 frames with blink)
  // Row 1-2: 4..11 = run (8 fluid frames)
  // Row 3: 12 = jump launch, 13 = jump apex, 14 = fall, 15 = hurt
  const idleH = cells[0].h;
  const uniformScale = 110 / idleH;

  const idleFrames = cells.slice(0, 4).map((c) => renderCellTo128(c, uniformScale, 1));
  const runFrames = cells.slice(4, 12).map((c) => renderCellTo128(c, uniformScale, 1));
  const jumpFrames = [cells[12], cells[13]].map((c) => renderCellTo128(c, uniformScale, 4));
  const fall128 = renderCellTo128(cells[14], uniformScale, 4);
  const hurt128 = renderCellTo128(cells[15], uniformScale, 1);

  const idleStrip = assembleStrip(idleFrames);
  const runStrip = assembleStrip(runFrames);
  const jumpStrip = assembleStrip(jumpFrames);

  saveSpriteBoth(`player_${gender}_idle.png`, idleStrip);
  saveSpriteBoth(`player_${gender}_run.png`, runStrip);
  saveSpriteBoth(`player_${gender}_jump.png`, jumpStrip);
  saveSpriteBoth(`player_${gender}_fall.png`, fall128);
  saveSpriteBoth(`player_${gender}_hurt.png`, hurt128);

  if (gender === "male") {
    saveSpriteBoth("player_idle.png", idleStrip);
    saveSpriteBoth("player_run.png", runStrip);
    saveSpriteBoth("player_jump.png", jumpStrip);
    saveSpriteBoth("player_fall.png", fall128);
    saveSpriteBoth("player_hurt.png", hurt128);
  }
}

function processPortraitGrid(sheetPath, namesGrid) {
  const sheet = decodeRGBA(sheetPath);
  const halfW = Math.floor(sheet.w / 2);
  const halfH = Math.floor(sheet.h / 2);
  // Inset slightly inside each quadrant to strip any thin divider seam, then square-crop center
  const padX = Math.max(8, Math.round(halfW * 0.03));
  const padY = Math.max(8, Math.round(halfH * 0.03));

  for (let r = 0; r < 2; r++) {
    for (let c = 0; c < 2; c++) {
      const idx = r * 2 + c;
      const outName = namesGrid[idx];
      if (!outName) continue;
      const qx0 = c * halfW + padX;
      const qy0 = r * halfH + padY;
      const qw = (c === 1 ? sheet.w - halfW : halfW) - padX * 2;
      const qh = (r === 1 ? sheet.h - halfH : halfH) - padY * 2;
      const side = Math.min(qw, qh);
      const sx = qx0 + Math.floor((qw - side) / 2);
      const sy = qy0 + Math.floor((qh - side) / 2);
      const cropped = cropImage(sheet, sx, sy, side, side);
      const out256 = resizeRGBA(cropped, 256, 256, "lanczos");
      savePortraitAll(outName, out256);
    }
  }
}

function main() {
  const maleSheet = findLatestArtifact("chibi_sprite_male_sheet_");
  if (maleSheet) {
    processCharacterSprites4x4("male", maleSheet);
  } else {
    console.log("Skipping male sprites (missing raw sheet)");
  }

  const femaleSheet = findLatestArtifact("chibi_sprite_female_sheet_");
  if (femaleSheet) {
    processCharacterSprites4x4("female", femaleSheet);
  } else {
    console.log("Skipping female sprites (missing raw sheet)");
  }

  const malePortraits = findLatestArtifact("hd_portrait_male_sheet_");
  if (malePortraits) {
    processPortraitGrid(malePortraits, [
      "portrait_male_neutral.png",
      "portrait_male_happy.png",
      "portrait_male_shocked.png",
      "portrait_male_determined.png",
    ]);
    const neutralPng = decodeRGBA(path.join(PORTRAITS_SRC_DIR, "portrait_male_neutral.png"));
    savePortraitAll("portrait_player.png", neutralPng);
  } else {
    console.log("Skipping male portraits (missing raw sheet)");
  }

  const femalePortraits = findLatestArtifact("hd_portrait_female_sheet_");
  if (femalePortraits) {
    processPortraitGrid(femalePortraits, [
      "portrait_female_neutral.png",
      "portrait_female_happy.png",
      "portrait_female_shocked.png",
      "portrait_female_determined.png",
    ]);
  } else {
    console.log("Skipping female portraits (missing raw sheet)");
  }

  const profPortraits = findLatestArtifact("hd_portrait_professor_sheet_");
  if (profPortraits) {
    processPortraitGrid(profPortraits, [
      "portrait_professor_neutral.png",
      "portrait_professor_happy.png",
      "portrait_professor_shocked.png",
      "portrait_professor_worried.png",
    ]);
    const neutralProf = decodeRGBA(path.join(PORTRAITS_SRC_DIR, "portrait_professor_neutral.png"));
    savePortraitAll("portrait_professor.png", neutralProf);
  } else {
    console.log("Skipping professor portraits (missing raw sheet)");
  }
}

main();
