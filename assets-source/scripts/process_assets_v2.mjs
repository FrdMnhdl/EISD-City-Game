import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BRAIN_DIR =
  "C:/Users/Farid Munadhil/.gemini/antigravity/brain/3855b340-dfd8-4e01-a2a0-035ccff59ce4";

const YOUNG_PLAYER_RAW = path.join(BRAIN_DIR, "player_young_sheet_raw_1796229074320.jpg");
const STRUCTURES_RAW = path.join(BRAIN_DIR, "underground_structures_raw_1796229048022.jpg");
const PORTRAITS_RAW = path.join(BRAIN_DIR, "portraits_raw_seamless_1796224394650.jpg");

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

function decodeRGBA(filePath, targetW = null, targetH = null, flags = "neighbor") {
  const { w: srcW, h: srcH } = probeImage(filePath);
  const w = targetW || srcW;
  const h = targetH || srcH;
  const args = ["-v", "error", "-i", filePath];
  if (targetW && targetH) args.push("-vf", `scale=${w}:${h}:flags=${flags}`);
  args.push("-f", "rawvideo", "-pix_fmt", "rgba", "pipe:1");
  const data = execFileSync("ffmpeg", args, { maxBuffer: 64 * 1024 * 1024 });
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

function cloneImage(img) {
  return { w: img.w, h: img.h, data: new Uint8Array(img.data) };
}

function isChromaGreen(r, g, b) {
  const maxRB = Math.max(r, b);
  return (g >= 145 && g - maxRB >= 45) || (g >= 105 && g - r >= 40 && g - b >= 40 && r < 140 && b < 140);
}

function isNearGreenSpill(r, g, b) {
  const maxRB = Math.max(r, b);
  return g >= 85 && g - maxRB >= 24 && r < 150 && b < 150;
}

function removeGreenScreen(img) {
  const { w, h, data } = img;
  const mask = new Uint8Array(w * h);
  for (let i = 0; i < w * h; i++) {
    const p = i * 4;
    if (isChromaGreen(data[p], data[p + 1], data[p + 2])) mask[i] = 1;
  }
  const fringe = new Uint8Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      if (mask[idx]) continue;
      let touchesBg = false;
      for (let dy = -1; dy <= 1 && !touchesBg; dy++) {
        for (let dx = -1; dx <= 1 && !touchesBg; dx++) {
          const nx = x + dx, ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && mask[ny * w + nx]) touchesBg = true;
        }
      }
      if (touchesBg) {
        const p = idx * 4;
        if (isNearGreenSpill(data[p], data[p + 1], data[p + 2])) fringe[idx] = 1;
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
      const idx = y * w + x;
      const p = idx * 4;
      if (data[p + 3] === 0) continue;
      let touchesTrans = false;
      for (let dy = -1; dy <= 1 && !touchesTrans; dy++) {
        for (let dx = -1; dx <= 1 && !touchesTrans; dx++) {
          const nx = x + dx, ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h && data[(ny * w + nx) * 4 + 3] === 0) touchesTrans = true;
        }
      }
      if (touchesTrans && data[p + 1] > Math.max(data[p], data[p + 2]) + 10) {
        data[p + 1] = Math.min(data[p + 1], Math.round((data[p] + data[p + 2]) * 0.52));
      }
    }
  }
  return img;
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

function flipHorizontal(img) {
  const out = createImage(img.w, img.h);
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      const sp = (y * img.w + (img.w - 1 - x)) * 4;
      const dp = (y * img.w + x) * 4;
      out.data[dp] = img.data[sp];
      out.data[dp + 1] = img.data[sp + 1];
      out.data[dp + 2] = img.data[sp + 2];
      out.data[dp + 3] = img.data[sp + 3];
    }
  }
  return out;
}

function findOccupiedBands(img, axis, minRunPx = 12, gapMergePx = 4) {
  const len = axis === "y" ? img.h : img.w;
  const cross = axis === "y" ? img.w : img.h;
  const occ = new Uint8Array(len);
  for (let i = 0; i < len; i++) {
    let count = 0;
    for (let j = 0; j < cross; j++) {
      const idx = axis === "y" ? i * img.w + j : j * img.w + i;
      if (img.data[idx * 4 + 3] > 20) count++;
    }
    if (count >= 3) occ[i] = 1;
  }
  const rawBands = [];
  let start = -1;
  for (let i = 0; i < len; i++) {
    if (occ[i] && start === -1) start = i;
    else if (!occ[i] && start !== -1) {
      rawBands.push([start, i - 1]);
      start = -1;
    }
  }
  if (start !== -1) rawBands.push([start, len - 1]);
  const merged = [];
  for (const b of rawBands) {
    if (merged.length > 0 && b[0] - merged[merged.length - 1][1] <= gapMergePx) {
      merged[merged.length - 1][1] = b[1];
    } else merged.push([...b]);
  }
  return merged.filter(([a, b]) => b - a + 1 >= minRunPx);
}

function tightBBox(img, rx0 = 0, ry0 = 0, rw = img.w, rh = img.h) {
  let minX = rx0 + rw, minY = ry0 + rh, maxX = rx0 - 1, maxY = ry0 - 1;
  for (let y = ry0; y < ry0 + rh; y++) {
    for (let x = rx0; x < rx0 + rw; x++) {
      if (img.data[(y * img.w + x) * 4 + 3] > 20) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX) return null;
  return { x: minX, y: minY, w: maxX - minX + 1, h: maxY - minY + 1 };
}

function scaleNearest(src, dstW, dstH) {
  const out = createImage(dstW, dstH);
  for (let y = 0; y < dstH; y++) {
    const sy = Math.min(src.h - 1, Math.floor(((y + 0.5) * src.h) / dstH));
    for (let x = 0; x < dstW; x++) {
      const sx = Math.min(src.w - 1, Math.floor(((x + 0.5) * src.w) / dstW));
      const sp = (sy * src.w + sx) * 4;
      const dp = (y * dstW + x) * 4;
      out.data[dp] = src.data[sp];
      out.data[dp + 1] = src.data[sp + 1];
      out.data[dp + 2] = src.data[sp + 2];
      out.data[dp + 3] = src.data[sp + 3];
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
        const af = sa / 255, ia = 1 - af;
        dst.data[dp] = Math.round(src.data[sp] * af + dst.data[dp] * ia);
        dst.data[dp + 1] = Math.round(src.data[sp + 1] * af + dst.data[dp + 1] * ia);
        dst.data[dp + 2] = Math.round(src.data[sp + 2] * af + dst.data[dp + 2] * ia);
        dst.data[dp + 3] = Math.min(255, Math.round(sa + dst.data[dp + 3] * ia));
      }
    }
  }
}

function normalizeFrameToBox(spriteImg, frameW, frameH, uniformScale, bottomPad = 1) {
  const sw = Math.max(1, Math.round(spriteImg.w * uniformScale));
  const sh = Math.max(1, Math.round(spriteImg.h * uniformScale));
  const resized = scaleNearest(spriteImg, sw, sh);
  const frame = createImage(frameW, frameH);
  const ox = Math.floor((frameW - sw) / 2);
  const oy = frameH - bottomPad - sh;
  blit(frame, resized, ox, oy);
  return frame;
}

function packHorizontalStrip(frames) {
  const fw = frames[0].w, fh = frames[0].h;
  const sheet = createImage(fw * frames.length, fh);
  frames.forEach((f, idx) => blit(sheet, f, idx * fw, 0));
  return sheet;
}

// =========================================================================
// PIXEL ART DRAWING PRIMITIVES FOR COLOSSAL FRONT-FACING TITAN BOSS PARTS
// =========================================================================
function makePixelCanvas(w, h) {
  const img = createImage(w, h);
  const setPx = (x, y, col) => {
    const ix = Math.round(x), iy = Math.round(y);
    if (ix < 0 || ix >= w || iy < 0 || iy >= h) return;
    const p = (iy * w + ix) * 4;
    const a = col[3] ?? 255;
    if (a === 255 || img.data[p + 3] === 0) {
      img.data[p] = col[0]; img.data[p + 1] = col[1]; img.data[p + 2] = col[2]; img.data[p + 3] = a;
    } else {
      const af = a / 255, ia = 1 - af;
      img.data[p] = Math.round(col[0] * af + img.data[p] * ia);
      img.data[p + 1] = Math.round(col[1] * af + img.data[p + 1] * ia);
      img.data[p + 2] = Math.round(col[2] * af + img.data[p + 2] * ia);
      img.data[p + 3] = Math.min(255, Math.round(a + img.data[p + 3] * ia));
    }
  };
  const fillRect = (x0, y0, rw, rh, col) => {
    for (let y = Math.floor(y0); y < Math.floor(y0 + rh); y++)
      for (let x = Math.floor(x0); x < Math.floor(x0 + rw); x++) setPx(x, y, col);
  };
  const fillPoly = (pts, col) => {
    let minY = h, maxY = 0;
    for (const [, py] of pts) {
      if (py < minY) minY = py;
      if (py > maxY) maxY = py;
    }
    for (let y = Math.max(0, Math.floor(minY)); y <= Math.min(h - 1, Math.ceil(maxY)); y++) {
      const xs = [];
      for (let i = 0; i < pts.length; i++) {
        const [x1, y1] = pts[i];
        const [x2, y2] = pts[(i + 1) % pts.length];
        if ((y1 <= y && y2 > y) || (y2 <= y && y1 > y)) {
          xs.push(x1 + ((y - y1) * (x2 - x1)) / (y2 - y1));
        }
      }
      xs.sort((a, b) => a - b);
      for (let k = 0; k < xs.length; k += 2) {
        const xa = Math.max(0, Math.floor(xs[k]));
        const xb = Math.min(w - 1, Math.ceil(xs[k + 1]));
        for (let x = xa; x <= xb; x++) setPx(x, y, col);
      }
    }
  };
  const fillCircle = (cx, cy, r, col) => {
    for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++) {
      for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++) {
        const dx = x - cx, dy = y - cy;
        if (dx * dx + dy * dy <= r * r) setPx(x, y, col);
      }
    }
  };
  const outlineDark = (outlineCol = [10, 12, 16, 255]) => {
    const snap = new Uint8Array(img.data);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        if (snap[(y * w + x) * 4 + 3] > 20) continue;
        let adj = false;
        for (let dy = -1; dy <= 1 && !adj; dy++) {
          for (let dx = -1; dx <= 1 && !adj; dx++) {
            if (Math.abs(dx) + Math.abs(dy) !== 1) continue;
            const nx = x + dx, ny = y + dy;
            if (nx >= 0 && nx < w && ny >= 0 && ny < h && snap[(ny * w + nx) * 4 + 3] > 20) adj = true;
          }
        }
        if (adj) setPx(x, y, outlineCol);
      }
    }
  };
  const mirrorRightFromLeft = () => {
    const mid = Math.floor(w / 2);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < mid; x++) {
        const rx = w - 1 - x;
        const sp = (y * w + x) * 4;
        const dp = (y * w + rx) * 4;
        img.data[dp] = img.data[sp];
        img.data[dp + 1] = img.data[sp + 1];
        img.data[dp + 2] = img.data[sp + 2];
        img.data[dp + 3] = img.data[sp + 3];
      }
    }
  };
  const addPixelRivetsAndPanelLines = (step = 18) => {
    for (let y = 6; y < h - 6; y += step) {
      for (let x = 6; x < w - 6; x += step) {
        const p = (y * w + x) * 4;
        if (img.data[p + 3] === 255 && img.data[p] > 30 && img.data[p] < 130) {
          setPx(x, y, [Math.min(255, img.data[p] + 24), Math.min(255, img.data[p + 1] + 24), Math.min(255, img.data[p + 2] + 22), 255]);
          setPx(x + 1, y + 1, [Math.max(0, img.data[p] - 28), Math.max(0, img.data[p + 1] - 28), Math.max(0, img.data[p + 2] - 28), 255]);
        }
      }
    }
  };
  return { img, setPx, fillRect, fillPoly, fillCircle, outlineDark, mirrorRightFromLeft, addPixelRivetsAndPanelLines };
}

// Color palette matching uploaded colossal front-facing mecha Titan photo!
const T = {
  ink: [11, 12, 16, 255],
  voidDark: [20, 21, 24, 255],
  oliveDeep: [38, 43, 39, 255],
  oliveMid: [58, 66, 56, 255],
  oliveHi: [84, 93, 78, 255],
  bronzeDeep: [56, 48, 48, 255],
  bronzeMid: [82, 70, 70, 255],
  bronzeHi: [114, 98, 96, 255],
  slateDark: [34, 38, 46, 255],
  slateMid: [60, 66, 76, 255],
  slateHi: [92, 100, 112, 255],
  redDark: [120, 16, 24, 255],
  redGlow: [235, 32, 48, 255],
  redBright: [255, 110, 120, 255],
  orangeDeep: [175, 58, 12, 255],
  orangeMid: [242, 124, 18, 255],
  goldBright: [255, 206, 62, 255],
  coreWhite: [255, 248, 198, 255],
};

function buildTitanTorso() {
  // 460 x 260 colossal symmetrical shoulders + armored chest + abdomen!
  const c = makePixelCanvas(460, 260);
  // Draw LEFT half cleanly, then mirror symmetrically!
  // Upper collar & back reactor struts
  c.fillPoly([[150, 10], [230, 10], [230, 88], [130, 88]], T.voidDark);
  c.fillPoly([[162, 18], [228, 18], [228, 72], [148, 72]], T.slateDark);

  // Massive jagged outer shoulder pauldron (signature silhouette from photo!)
  c.fillPoly([[24, 48], [86, 12], [156, 16], [174, 82], [132, 152], [44, 138], [16, 94]], T.bronzeDeep);
  c.fillPoly([[36, 54], [90, 22], [146, 26], [160, 78], [124, 136], [52, 124], [28, 90]], T.bronzeMid);
  // Shoulder top highlight bevels
  c.fillPoly([[46, 50], [92, 26], [138, 30], [126, 46], [62, 62]], T.bronzeHi);
  // Shoulder armored inner emblem plate + dark intake recess
  c.fillPoly([[66, 66], [124, 54], [138, 98], [94, 118], [58, 98]], T.voidDark);
  c.fillPoly([[74, 72], [118, 62], [128, 94], [94, 108], [68, 94]], T.oliveDeep);
  c.fillPoly([[84, 78], [112, 72], [116, 90], [94, 98]], T.oliveHi);
  // Shoulder crimson hydraulic vents
  c.fillRect(142, 76, 8, 34, T.redDark);
  c.fillRect(144, 80, 4, 24, T.redGlow);

  // Upper armored collarbone & pectoral olive plates
  c.fillPoly([[138, 72], [230, 62], [230, 182], [142, 182], [118, 122]], T.oliveDeep);
  c.fillPoly([[148, 80], [228, 72], [228, 168], [152, 168], [130, 122]], T.oliveMid);
  c.fillPoly([[156, 84], [218, 78], [212, 98], [154, 106]], T.oliveHi);

  // Dark inner piston torso frame below chest
  c.fillPoly([[142, 174], [230, 174], [230, 254], [158, 254]], T.voidDark);
  // Segmented armored rib / abdomen plates
  for (let row = 0; row < 3; row++) {
    const ry = 184 + row * 22;
    c.fillPoly([[156 + row * 6, ry], [226, ry + 4], [226, ry + 16], [164 + row * 6, ry + 16]], T.bronzeDeep);
    c.fillPoly([[162 + row * 6, ry + 2], [224, ry + 6], [224, ry + 11], [166 + row * 6, ry + 11]], T.bronzeMid);
  }
  // Crimson side conduit trim
  c.fillRect(150, 178, 6, 56, T.redDark);
  c.fillRect(152, 184, 2, 44, T.redGlow);

  // Central dark socket ring for the spinning orange gear core (at cx=230, cy=136)
  c.fillCircle(230, 136, 54, T.ink);
  c.fillCircle(230, 136, 48, T.slateDark);
  c.fillCircle(230, 136, 42, T.voidDark);

  c.mirrorRightFromLeft();
  c.addPixelRivetsAndPanelLines(16);
  c.outlineDark(T.ink);
  return c.img;
}

function buildTitanHead() {
  // 120 x 116 menacing angular V-helm with piercing crimson eyes!
  const c = makePixelCanvas(120, 116);
  // Crown crest & side horn flanges
  c.fillPoly([[28, 10], [60, 4], [60, 96], [26, 78], [18, 38]], T.bronzeDeep);
  c.fillPoly([[32, 16], [58, 10], [58, 86], [30, 72], [24, 40]], T.bronzeMid);
  c.fillPoly([[36, 20], [56, 14], [54, 34], [32, 36]], T.bronzeHi);
  // Central brow crest horn
  c.fillPoly([[46, 8], [60, 2], [60, 52], [44, 42]], T.slateMid);
  c.fillPoly([[50, 10], [60, 6], [60, 38], [50, 34]], T.slateHi);
  // Lower menacing jaw guard / mandible armor
  c.fillPoly([[34, 62], [60, 74], [60, 108], [46, 102], [32, 82]], T.oliveDeep);
  c.fillPoly([[40, 68], [58, 78], [58, 98], [48, 94], [38, 80]], T.oliveMid);
  // Dark shadowed eye visor socket
  c.fillPoly([[30, 44], [56, 52], [54, 68], [32, 62]], T.ink);
  // Piercing glowing crimson angular eye!
  c.fillPoly([[34, 48], [52, 54], [50, 63], [36, 59]], T.redDark);
  c.fillPoly([[36, 50], [50, 55], [48, 61], [38, 58]], T.redGlow);
  c.fillRect(42, 54, 5, 3, T.redBright);

  c.mirrorRightFromLeft();
  c.outlineDark(T.ink);
  return c.img;
}

function buildTitanCore() {
  // 96 x 96 concentric glowing orange-gold mechanical gear core (spins smoothly in Godot!)
  const c = makePixelCanvas(96, 96);
  const cx = 48, cy = 48;
  c.fillCircle(cx, cy, 44, T.ink);
  c.fillCircle(cx, cy, 40, T.orangeDeep);
  c.fillCircle(cx, cy, 35, T.orangeMid);
  // 16 outer mechanical gear teeth notches
  for (let i = 0; i < 16; i++) {
    const ang = (i / 16) * Math.PI * 2;
    const gx = cx + Math.cos(ang) * 32;
    const gy = cy + Math.sin(ang) * 32;
    c.fillCircle(gx, gy, 3.2, T.orangeDeep);
  }
  c.fillCircle(cx, cy, 27, T.goldBright);
  c.fillCircle(cx, cy, 21, T.orangeMid);
  // 8 inner turbine spokes
  for (let i = 0; i < 8; i++) {
    const ang = (i / 8) * Math.PI * 2;
    for (let r = 10; r <= 23; r += 2) {
      c.fillCircle(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r, 1.8, T.orangeDeep);
    }
  }
  c.fillCircle(cx, cy, 13, T.goldBright);
  c.fillCircle(cx, cy, 8, T.coreWhite);
  return c.img;
}

function buildTitanHand() {
  // 104 x 96 massive armored mechanical fist (front-facing grip/slam hand matching photo!)
  const c = makePixelCanvas(104, 96);
  // Wrist cuff & forearm collar
  c.fillPoly([[10, 14], [90, 10], [96, 82], [14, 86]], T.oliveDeep);
  c.fillPoly([[16, 18], [84, 16], [88, 76], [20, 80]], T.oliveMid);
  c.fillPoly([[18, 18], [82, 16], [82, 28], [20, 30]], T.oliveHi);
  // 4 giant segmented armored fingers curled horizontally across fist
  for (let f = 0; f < 4; f++) {
    const fy = 22 + f * 16;
    c.fillRect(28, fy, 58, 13, T.ink);
    c.fillRect(30, fy + 2, 54, 9, T.bronzeMid);
    c.fillRect(32, fy + 2, 50, 3, T.bronzeHi);
    // Knuckle joints
    c.fillRect(48, fy + 1, 3, 11, T.ink);
    c.fillRect(68, fy + 1, 3, 11, T.ink);
  }
  // Crimson energy accent strip along outer knuckle guard
  c.fillRect(14, 24, 8, 50, T.redDark);
  c.fillRect(16, 28, 4, 42, T.redGlow);
  c.addPixelRivetsAndPanelLines(14);
  c.outlineDark(T.ink);
  return c.img;
}

function buildTitanCannon() {
  // 132 x 92 twin-barrel heavy armored forearm cannon pod (matching photo left & right!)
  const c = makePixelCanvas(132, 92);
  // Heavy angled bronze-steel outer cannon housing
  c.fillPoly([[8, 30], [46, 8], [122, 18], [126, 78], [22, 86], [6, 60]], T.bronzeDeep);
  c.fillPoly([[14, 34], [48, 14], [116, 24], [118, 72], [26, 78], [12, 58]], T.bronzeMid);
  c.fillPoly([[24, 30], [52, 16], [110, 24], [104, 36], [28, 40]], T.bronzeHi);
  // Vent grill slits on top
  for (let i = 0; i < 4; i++) {
    c.fillRect(42 + i * 14, 22, 8, 6, T.voidDark);
  }
  // Twin giant circular forward cannon barrels!
  for (const [bx, by] of [[38, 60], [78, 64]]) {
    c.fillCircle(bx, by, 21, T.ink);
    c.fillCircle(bx, by, 18, T.slateMid);
    c.fillCircle(bx, by, 15, T.slateHi);
    c.fillCircle(bx, by, 12, T.voidDark);
    c.fillCircle(bx, by, 7, T.redDark);
    c.fillCircle(bx, by, 4, T.redGlow);
  }
  c.addPixelRivetsAndPanelLines(16);
  c.outlineDark(T.ink);
  return c.img;
}

function buildTitanBossPortrait() {
  // 160x160 chest-up dialogue portrait matching dark cyber-navy scanline hologram backdrop!
  const p = createImage(160, 160, [11, 19, 36, 255]);
  // Horizontal hologram scanlines matching player & professor portraits
  for (let y = 0; y < 160; y++) {
    if (y % 3 === 0) {
      for (let x = 0; x < 160; x++) {
        const idx = (y * 160 + x) * 4;
        p.data[idx] = 16; p.data[idx + 1] = 34; p.data[idx + 2] = 56; p.data[idx + 3] = 255;
      }
    }
  }
  const torso = buildTitanTorso();
  const head = buildTitanHead();
  const core = buildTitanCore();
  const scaledTorso = scaleNearest(torso, 230, 130);
  const scaledHead = scaleNearest(head, 92, 90);
  const scaledCore = scaleNearest(core, 44, 44);
  blit(p, scaledTorso, -35, 76);
  blit(p, scaledCore, 58, 120);
  blit(p, scaledHead, 34, 14);
  return p;
}

// =========================================================================
// PIXEL-EDIT PROFESSOR PORTRAIT: ELDERLY WHITE HAIR + WHITE MUSTACHE + LAB COAT
// =========================================================================
function makeElderlyWhiteHairedProfessor(srcPort) {
  const out = cloneImage(srcPort);
  const { w, h, data } = out;

  // Read original image for clean neighbor check (preserve 1px dark outer contour cleanly!)
  const orig = srcPort.data;
  const isHairPixel = (x, y) => {
    if (x < 34 || x > 130 || y < 8 || y > 76) return false;
    const p = (y * w + x) * 4;
    const r = orig[p], g = orig[p + 1], b = orig[p + 2];
    const isSkin = r > b + 18 && r > 96;
    const isGlasses = y >= 62 && y <= 84 && x >= 44 && x <= 116;
    if (isSkin || isGlasses) return false;
    // Detect cyan scanline background strictly (teal-greenish cyan glow where g > r + 18 and b > g - 4)
    const isTealBg = g > r + 16 && b > r + 26 && r < 26;
    if (isTealBg) return false;
    const dx = (x - 82) / 44.0;
    const dy = (y - 42) / 34.0;
    const inHead = dx * dx + dy * dy <= 1.02;
    const aboveFace = y < 48 || (y < 70 && (x < 55 || x > 101));
    return inHead && aboveFace;
  };

  // 1. Transform ALL hair pixels (including dark crown strands, preserving only the outermost 1px silhouette outline) to FULL PURE SILVER-WHITE hair!
  for (let y = 1; y < 78; y++) {
    for (let x = 26; x < 138; x++) {
      const p = (y * w + x) * 4;
      const r = orig[p], g = orig[p + 1], b = orig[p + 2];
      const isSkin = r > b + 16 && r > 90;
      const isGlasses = y >= 62 && y <= 84 && x >= 42 && x <= 116;
      // Teal background scanlines have b significantly > r AND g > r+8 while x is outside hair silhouette
      const isTealBg = (b - r >= 16 && g - r >= 10 && r < 42) || (r < 22 && g >= 24 && b >= 38);
      if (isSkin || isGlasses || isTealBg) continue;

      const dx = (x - 80) / 50.0;
      const dy = (y - 38) / 38.0;
      const inCrown = dx * dx + dy * dy <= 1.12 && (y < 46 || (y < 70 && (x < 54 || x > 100)));
      if (!inCrown) continue;

      // Preserve ONLY 1px outer border touching the teal background or warm skin
      let touchesBorder = false;
      for (let dy2 = -1; dy2 <= 1 && !touchesBorder; dy2++) {
        for (let dx2 = -1; dx2 <= 1 && !touchesBorder; dx2++) {
          const nx = x + dx2, ny = y + dy2;
          if (nx < 0 || nx >= w || ny < 0 || ny >= h) continue;
          const np = (ny * w + nx) * 4;
          const nr = orig[np], ng = orig[np + 1], nb = orig[np + 2];
          if ((nb - nr >= 16 && ng - nr >= 10 && nr < 42) || (nr > nb + 22 && nr > 110)) {
            touchesBorder = true;
          }
        }
      }
      const lum = 0.299 * r + 0.587 * g + 0.114 * b;
      if (touchesBorder && lum < 30) continue; // Keep crisp dark outline

      // Map ALL interior hair pixels into full snowy silver-white (#C6D3E6 .. #FAFDFE)
      const t = Math.min(1, Math.max(0, (lum - 8) / 95));
      const strand = 0.5 + 0.5 * Math.sin(y * 0.42 + x * 0.14);
      const val = Math.min(1, t * 0.65 + strand * 0.35);
      data[p] = Math.round(188 + val * 64);
      data[p + 1] = Math.round(196 + val * 58);
      data[p + 2] = Math.round(212 + val * 43);
    }
  }

  // 2. Brighten eyebrows above glasses to silver-white
  for (let y = 55; y <= 63; y++) {
    for (let x = 46; x <= 102; x++) {
      const p = (y * w + x) * 4;
      const r = orig[p], g = orig[p + 1], b = orig[p + 2];
      const lum = 0.299 * r + 0.587 * g + 0.114 * b;
      const isSkin = r > b + 24 && r > 115;
      if (!isSkin && lum < 82 && lum > 14) {
        data[p] = 225; data[p + 1] = 233; data[p + 2] = 245;
      }
    }
  }

  // 3. Crisp white futuristic lab coat (preserving dark outlines and glowing cyan lapel trim!)
  for (let y = 114; y < 160; y++) {
    for (let x = 18; x < 144; x++) {
      const p = (y * w + x) * 4;
      const r = orig[p], g = orig[p + 1], b = orig[p + 2];
      const isCyanTrim = g > 135 && b > 135 && g - r > 42;
      const isBg = b > r + 18 && r < 40 && (x < 36 || x > 128);
      const isOutline = r < 24 && g < 28 && b < 38;
      const isSkin = r > b + 22 && r > 105;
      if (!isCyanTrim && !isBg && !isOutline && !isSkin && r >= 26 && r < 120 && b < 135) {
        data[p] = Math.min(244, Math.round(r * 2.35 + 68));
        data[p + 1] = Math.min(248, Math.round(g * 2.28 + 70));
        data[p + 2] = Math.min(254, Math.round(b * 2.18 + 74));
      }
    }
  }
  return out;
}

// =========================================================================
// MAIN PIPELINE
// =========================================================================
function main() {
  console.log("==> 1. Processing YOUNG Hero Sprite Sheet...");
  fs.copyFileSync(YOUNG_PLAYER_RAW, path.join(ROOT, "assets-source/raw/player_young_raw.jpg"));
  const pRaw = removeGreenScreen(decodeRGBA(YOUNG_PLAYER_RAW));
  const pRows = findOccupiedBands(pRaw, "y", 24, 8);
  const extractRow = (img, rowBand) => {
    const band = cropImage(img, 0, rowBand[0], img.w, rowBand[1] - rowBand[0] + 1);
    const cols = findOccupiedBands(band, "x", 18, 8);
    return cols.map(([x0, x1]) => {
      const bb = tightBBox(band, x0, 0, x1 - x0 + 1, band.h);
      return bb ? cropImage(band, bb.x, bb.y, bb.w, bb.h) : null;
    }).filter(Boolean);
  };
  const idleRaw = extractRow(pRaw, pRows[0]);
  const runRawAll = extractRow(pRaw, pRows[1]);
  // Row 2 has 7 frames: index 0 is step-start, indices 1..6 form a crisp 6-frame continuous sprint loop!
  const runRaw = runRawAll.length >= 7 ? runRawAll.slice(1, 7) : runRawAll;
  const jumpRowRaw = extractRow(pRaw, pRows[2]);
  console.log(`Young Hero frames: idle=${idleRaw.length}, run=${runRaw.length}, jumpRow=${jumpRowRaw.length}`);

  const refH = Math.max(...idleRaw.map((s) => s.h));
  const pScale = 48.0 / refH;
  const idleStrip = packHorizontalStrip(idleRaw.map((s) => normalizeFrameToBox(s, 64, 64, pScale, 1)));
  const runStrip = packHorizontalStrip(runRaw.map((s) => normalizeFrameToBox(s, 64, 64, pScale, 1)));
  const jumpStrip = packHorizontalStrip(
    [jumpRowRaw[0], jumpRowRaw[1], jumpRowRaw[2]].map((s) => normalizeFrameToBox(s, 64, 64, pScale, 2))
  );
  const fallStrip = packHorizontalStrip([normalizeFrameToBox(jumpRowRaw[3], 64, 64, pScale, 2)]);
  const hurtStrip = packHorizontalStrip([
    normalizeFrameToBox(jumpRowRaw[jumpRowRaw.length - 1], 64, 64, pScale, 1),
    normalizeFrameToBox(jumpRowRaw[jumpRowRaw.length - 1], 64, 64, pScale, 2),
  ]);

  for (const [fn, img] of [
    ["player_idle.png", idleStrip],
    ["player_run.png", runStrip],
    ["player_jump.png", jumpStrip],
    ["player_fall.png", fallStrip],
    ["player_hurt.png", hurtStrip],
  ]) {
    encodePNG(img, path.join(ROOT, "assets-source/sprites", fn));
    encodePNG(img, path.join(ROOT, "godot-game/assets/sprites", fn));
  }

  console.log("==> 2. Processing Industrial Structures (Server Elevator, Security Gate, Vault Blast Door)...");
  fs.copyFileSync(STRUCTURES_RAW, path.join(ROOT, "assets-source/raw/underground_structures_raw.jpg"));
  const sRaw = removeGreenScreen(decodeRGBA(STRUCTURES_RAW));
  const sCols = findOccupiedBands(sRaw, "x", 60, 14);
  console.log(`Structures detected: ${sCols.length}`);

  const extractStruct = (idx) => {
    const [x0, x1] = sCols[idx];
    const bb = tightBBox(sRaw, x0, 0, x1 - x0 + 1, sRaw.h);
    return cropImage(sRaw, bb.x, bb.y, bb.w, bb.h);
  };

  // A. Industrial Server Freight Elevator Cage (scaled crisply to 192 x 192 with cables extending up)
  const elevRaw = extractStruct(0);
  const elevScale = Math.min(184 / elevRaw.w, 184 / elevRaw.h);
  const elevSprite = normalizeFrameToBox(elevRaw, 196, 192, elevScale, 0);
  encodePNG(elevSprite, path.join(ROOT, "assets-source/sprites/struct_elevator.png"));
  encodePNG(elevSprite, path.join(ROOT, "godot-game/assets/sprites/struct_elevator.png"));

  // B. Cyber Security Forcefield Gate Archway (Locked Red + Unlocked Open Cyan!)
  const gateRaw = extractStruct(1);
  const gateScale = Math.min(116 / gateRaw.w, 134 / gateRaw.h);
  const gateLocked = normalizeFrameToBox(gateRaw, 124, 138, gateScale, 0);
  encodePNG(gateLocked, path.join(ROOT, "assets-source/sprites/struct_security_gate_locked.png"));
  encodePNG(gateLocked, path.join(ROOT, "godot-game/assets/sprites/struct_security_gate_locked.png"));

  // Create Open/Unlocked Security Gate: completely clear interior archway & turn emitters emerald-cyan!
  const gateOpen = cloneImage(gateLocked);
  for (let y = 30; y < 134; y++) {
    for (let x = 24; x < 100; x++) {
      const p = (y * gateOpen.w + x) * 4;
      gateOpen.data[p] = gateOpen.data[p + 1] = gateOpen.data[p + 2] = gateOpen.data[p + 3] = 0;
    }
  }
  for (let y = 20; y < 134; y++) {
    for (let x = 14; x < 110; x++) {
      const p = (y * gateOpen.w + x) * 4;
      const r = gateOpen.data[p], g = gateOpen.data[p + 1], b = gateOpen.data[p + 2], a = gateOpen.data[p + 3];
      if (a > 0 && r > 125 && r - g > 30) {
        gateOpen.data[p] = 16;
        gateOpen.data[p + 1] = 242;
        gateOpen.data[p + 2] = 202;
      }
    }
  }
  encodePNG(gateOpen, path.join(ROOT, "assets-source/sprites/struct_security_gate_open.png"));
  encodePNG(gateOpen, path.join(ROOT, "godot-game/assets/sprites/struct_security_gate_open.png"));

  // C. Armored Vault Blast Door (Split cleanly into Left Leaf + Right Leaf for smooth hydraulic opening!)
  const vaultRaw = extractStruct(2);
  const vaultScale = Math.min(126 / vaultRaw.w, 128 / vaultRaw.h);
  const vaultFull = normalizeFrameToBox(vaultRaw, 132, 132, vaultScale, 0);
  const vaultLeft = cropImage(vaultFull, 0, 0, 66, 132);
  const vaultRight = cropImage(vaultFull, 66, 0, 66, 132);
  encodePNG(vaultFull, path.join(ROOT, "assets-source/sprites/struct_vault_door.png"));
  encodePNG(vaultFull, path.join(ROOT, "godot-game/assets/sprites/struct_vault_door.png"));
  encodePNG(vaultLeft, path.join(ROOT, "assets-source/sprites/struct_vault_left.png"));
  encodePNG(vaultLeft, path.join(ROOT, "godot-game/assets/sprites/struct_vault_left.png"));
  encodePNG(vaultRight, path.join(ROOT, "assets-source/sprites/struct_vault_right.png"));
  encodePNG(vaultRight, path.join(ROOT, "godot-game/assets/sprites/struct_vault_right.png"));

  console.log("==> 3. Updating Portraits (Elderly White-Haired Professor + Colossal Titan Boss)...");
  // Re-extract clean original professor portrait from PORTRAITS_RAW so edits never compound!
  const portRawAll = decodeRGBA(PORTRAITS_RAW);
  const thirdW = Math.floor(portRawAll.w / 3);
  const sqSz = Math.min(thirdW, portRawAll.h);
  const profCx = Math.floor(1.5 * thirdW);
  const profSq = cropImage(
    portRawAll,
    Math.max(0, Math.min(portRawAll.w - sqSz, profCx - Math.floor(sqSz / 2))),
    Math.max(0, Math.floor((portRawAll.h - sqSz) * 0.25)),
    sqSz,
    sqSz
  );
  const profOrig160 = scaleNearest(profSq, 160, 160);
  const profElder = makeElderlyWhiteHairedProfessor(profOrig160);
  encodePNG(profElder, path.join(ROOT, "assets-source/portraits/portrait_professor.png"));
  encodePNG(profElder, path.join(ROOT, "godot-game/assets/portraits/portrait_professor.png"));

  const titanPortrait = buildTitanBossPortrait();
  encodePNG(titanPortrait, path.join(ROOT, "assets-source/portraits/portrait_boss.png"));
  encodePNG(titanPortrait, path.join(ROOT, "godot-game/assets/portraits/portrait_boss.png"));

  console.log("==> 4. Building Modular Colossal Front-Facing Titan Boss Sprites...");
  const titanTorso = buildTitanTorso();
  const titanHead = buildTitanHead();
  const titanCore = buildTitanCore();
  const titanHandL = buildTitanHand();
  const titanHandR = flipHorizontal(titanHandL);
  const titanCannonL = buildTitanCannon();
  const titanCannonR = flipHorizontal(titanCannonL);

  for (const [fn, img] of [
    ["boss_titan_torso.png", titanTorso],
    ["boss_titan_head.png", titanHead],
    ["boss_titan_core.png", titanCore],
    ["boss_titan_hand_l.png", titanHandL],
    ["boss_titan_hand_r.png", titanHandR],
    ["boss_titan_cannon_l.png", titanCannonL],
    ["boss_titan_cannon_r.png", titanCannonR],
  ]) {
    encodePNG(img, path.join(ROOT, "assets-source/sprites", fn));
    encodePNG(img, path.join(ROOT, "godot-game/assets/sprites", fn));
  }

  console.log("==> 5. Rendering Revised QA Contact Sheet...");
  const qa = createImage(1120, 740, [26, 30, 42, 255]);
  for (let y = 0; y < qa.h; y++) {
    for (let x = 0; x < qa.w; x++) {
      const dark = ((x >> 3) + (y >> 3)) % 2 === 0;
      const c = dark ? 28 : 42;
      const p = (y * qa.w + x) * 4;
      qa.data[p] = c; qa.data[p + 1] = c + 4; qa.data[p + 2] = c + 12; qa.data[p + 3] = 255;
    }
  }
  const playerPort = decodeRGBA(path.join(ROOT, "assets-source/portraits/portrait_player.png"));
  blit(qa, idleStrip, 16, 16);
  blit(qa, runStrip, 16, 86);
  blit(qa, playerPort, 430, 16);
  blit(qa, profElder, 602, 16);
  blit(qa, titanPortrait, 774, 16);
  blit(qa, elevSprite, 16, 180);
  blit(qa, gateLocked, 224, 210);
  blit(qa, gateOpen, 360, 210);
  blit(qa, vaultFull, 496, 214);
  // Assembled Colossal Titan preview at bottom!
  blit(qa, titanTorso, 330, 440);
  blit(qa, titanCore, 512, 528);
  blit(qa, titanHead, 500, 396);
  blit(qa, titanCannonL, 270, 560);
  blit(qa, titanCannonR, 718, 560);
  blit(qa, titanHandL, 386, 566);
  blit(qa, titanHandR, 630, 566);
  encodePNG(qa, path.join(ROOT, "assets-source/contact_sheet_v2_qa.png"));
  console.log("==> Revised asset pipeline complete!");
}

main();
