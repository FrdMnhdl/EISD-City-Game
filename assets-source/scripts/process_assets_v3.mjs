import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const SPRITE_OUT = [
  path.join(ROOT, "assets-source/sprites"),
  path.join(ROOT, "godot-game/assets/sprites"),
];
const PORTRAIT_OUT = [
  path.join(ROOT, "assets-source/portraits"),
  path.join(ROOT, "godot-game/assets/portraits"),
  path.join(ROOT, "web-app/public/assets/portraits"),
];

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

function saveToDirs(img, dirs, filename) {
  for (const d of dirs) encodePNG(img, path.join(d, filename));
}

function createImage(w, h, fill = [0, 0, 0, 0]) {
  const data = new Uint8Array(w * h * 4);
  if (fill[0] || fill[1] || fill[2] || fill[3]) {
    for (let i = 0; i < data.length; i += 4) {
      data[i] = fill[0]; data[i + 1] = fill[1]; data[i + 2] = fill[2]; data[i + 3] = fill[3];
    }
  }
  return { w, h, data };
}

function cloneImage(img) {
  return { w: img.w, h: img.h, data: new Uint8Array(img.data) };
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
      out.data[dp] = img.data[sp]; out.data[dp + 1] = img.data[sp + 1];
      out.data[dp + 2] = img.data[sp + 2]; out.data[dp + 3] = img.data[sp + 3];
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
      out.data[dp] = img.data[sp]; out.data[dp + 1] = img.data[sp + 1];
      out.data[dp + 2] = img.data[sp + 2]; out.data[dp + 3] = img.data[sp + 3];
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
        dst.data[dp] = src.data[sp]; dst.data[dp + 1] = src.data[sp + 1];
        dst.data[dp + 2] = src.data[sp + 2]; dst.data[dp + 3] = sa;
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

function makeCanvas(w, h) {
  const img = createImage(w, h);
  const px = (x, y, col) => {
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
  const rect = (x0, y0, rw, rh, col) => {
    for (let y = Math.floor(y0); y < Math.floor(y0 + rh); y++)
      for (let x = Math.floor(x0); x < Math.floor(x0 + rw); x++) px(x, y, col);
  };
  const circle = (cx, cy, r, col) => {
    for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++)
      for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++)
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r) px(x, y, col);
  };
  const ellipse = (cx, cy, rx, ry, col) => {
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++)
      for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
        const dx = (x - cx) / rx, dy = (y - cy) / ry;
        if (dx * dx + dy * dy <= 1.0) px(x, y, col);
      }
  };
  const poly = (pts, col) => {
    let minY = h, maxY = 0;
    for (const [, py] of pts) { if (py < minY) minY = py; if (py > maxY) maxY = py; }
    for (let y = Math.max(0, Math.floor(minY)); y <= Math.min(h - 1, Math.ceil(maxY)); y++) {
      const xs = [];
      for (let i = 0; i < pts.length; i++) {
        const [x1, y1] = pts[i], [x2, y2] = pts[(i + 1) % pts.length];
        if ((y1 <= y && y2 > y) || (y2 <= y && y1 > y)) xs.push(x1 + ((y - y1) * (x2 - x1)) / (y2 - y1));
      }
      xs.sort((a, b) => a - b);
      for (let k = 0; k < xs.length; k += 2)
        for (let x = Math.max(0, Math.floor(xs[k])); x <= Math.min(w - 1, Math.ceil(xs[k + 1])); x++) px(x, y, col);
    }
  };
  const capsule = (x1, y1, x2, y2, r, col) => {
    const dx = x2 - x1, dy = y2 - y1;
    const steps = Math.max(1, Math.ceil(Math.hypot(dx, dy) * 1.5));
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      circle(x1 + dx * t, y1 + dy * t, r, col);
    }
  };
  const outline = (col = [10, 13, 22, 255]) => {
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
        if (adj) px(x, y, col);
      }
    }
  };
  const mirrorRight = () => {
    const mid = Math.floor(w / 2);
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < mid; x++) {
        const sp = (y * w + x) * 4, dp = (y * w + (w - 1 - x)) * 4;
        img.data[dp] = img.data[sp]; img.data[dp + 1] = img.data[sp + 1];
        img.data[dp + 2] = img.data[sp + 2]; img.data[dp + 3] = img.data[sp + 3];
      }
    }
  };
  return { img, px, rect, circle, ellipse, poly, capsule, outline, mirrorRight };
}

// =========================================================================
// 1. ULTRA-FLUID 8-FRAME YOUNG RUNNER SPRITE GENERATOR (COWOK & CEWEK!)
// True biomechanical leg/arm swing cycles with unmistakable stride clarity!
// =========================================================================
function drawRunnerFrame(gender, pose) {
  // 64 x 64 frame, feet grounded at y = 62
  const c = makeCanvas(64, 64);
  const isF = gender === "female";

  const P = {
    ink: [10, 14, 24, 255],
    skin: [236, 184, 148, 255],
    skinShad: [194, 134, 102, 255],
    hairDark: isF ? [34, 22, 48, 255] : [20, 26, 38, 255],
    hairHi: isF ? [74, 48, 98, 255] : [52, 64, 86, 255],
    jacketDark: isF ? [42, 28, 66, 255] : [22, 34, 56, 255],
    jacketMid: isF ? [68, 46, 102, 255] : [36, 54, 86, 255],
    jacketHi: isF ? [102, 72, 144, 255] : [60, 86, 128, 255],
    accent: isF ? [255, 62, 152, 255] : [0, 240, 200, 255],
    accent2: [0, 240, 200, 255],
    pantsBack: [24, 29, 42, 255],
    pantsFront: [42, 50, 68, 255],
    pantsHi: [66, 78, 102, 255],
    shoeBack: [26, 34, 48, 255],
    shoeFront: [232, 244, 255, 255],
    sole: isF ? [255, 62, 152, 255] : [0, 240, 200, 255],
    shirt: [18, 24, 38, 255],
  };

  const {
    hipX = 32, hipY = 42, lean = 0,
    bThigh = 0, bShin = 0,
    fThigh = 0, fShin = 0,
    bUpperArm = 0, bForeArm = 0,
    fUpperArm = 0, fForeArm = 0,
    headBob = 0, hairBounce = 0, hurt = false,
  } = pose;

  const deg = (a) => (a * Math.PI) / 180;
  const joint = (x, y, len, angleDeg) => [x + Math.sin(deg(angleDeg)) * len, y + Math.cos(deg(angleDeg)) * len];

  // Torso endpoints
  const shX = hipX + Math.sin(deg(lean)) * 14;
  const shY = hipY - Math.cos(deg(lean)) * 14;
  const headX = shX + Math.sin(deg(lean * 0.6)) * 6;
  const headY = shY - 8 + headBob;

  // Back leg
  const [bKneeX, bKneeY] = joint(hipX - 1, hipY, 10.5, bThigh);
  const [bFootX, bFootY] = joint(bKneeX, bKneeY, 10.5, bThigh + bShin);
  // Front leg
  const [fKneeX, fKneeY] = joint(hipX + 1, hipY, 10.5, fThigh);
  const [fFootX, fFootY] = joint(fKneeX, fKneeY, 10.5, fThigh + fShin);

  // Back arm
  const [bElbX, bElbY] = joint(shX + 1, shY + 2, 7.5, bUpperArm);
  const [bHandX, bHandY] = joint(bElbX, bElbY, 7.0, bUpperArm + bForeArm);
  // Front arm
  const [fElbX, fElbY] = joint(shX - 1, shY + 2, 7.5, fUpperArm);
  const [fHandX, fHandY] = joint(fElbX, fElbY, 7.0, fUpperArm + fForeArm);

  // 1. Back arm (darker shaded behind torso)
  c.capsule(shX + 1, shY + 2, bElbX, bElbY, 2.3, P.jacketDark);
  c.capsule(bElbX, bElbY, bHandX, bHandY, 2.0, P.jacketDark);
  c.circle(bHandX, bHandY, 2.0, P.skinShad);

  // 2. Back leg + shoe (distinct darker shade so leg crossover is crystal clear!)
  c.capsule(hipX - 1, hipY, bKneeX, bKneeY, 2.9, P.pantsBack);
  c.capsule(bKneeX, bKneeY, bFootX, bFootY, 2.4, P.pantsBack);
  c.capsule(bFootX - 1, bFootY, bFootX + 4, bFootY + 0.5, 2.2, P.shoeBack);
  c.rect(bFootX - 2, bFootY + 1.5, 7, 1.5, P.accent2);

  // 3. Female dynamic flowing ponytail behind head!
  if (isF) {
    const ptX = headX - 6;
    const ptY = headY - 2 + hairBounce * 0.4;
    c.capsule(ptX, ptY, ptX - 6, ptY + 4 + hairBounce, 3.2, P.hairDark);
    c.capsule(ptX - 5, ptY + 4 + hairBounce, ptX - 10, ptY + 7 + hairBounce * 1.3, 2.2, P.hairHi);
    c.circle(ptX + 1, ptY, 1.8, P.accent); // glowing cyber hair tie
  }

  // 4. Torso (sleek cyberpunk hoodie/tech jacket)
  c.capsule(hipX, hipY - 1, shX, shY + 1, isF ? 4.4 : 4.9, P.jacketMid);
  c.capsule(hipX + 1.5, hipY - 1, shX + 1.5, shY + 1, 2.4, P.jacketHi);
  // Glowing neon front zipper & collar trim
  c.capsule(hipX + 2.8, hipY - 2, shX + 2.8, shY + 1, 0.9, P.accent);
  // Hood collar at back of neck
  c.circle(shX - 3.5, shY - 1, 3.0, P.jacketDark);
  c.circle(shX - 3.0, shY - 1.5, 1.5, P.accent2);

  // 5. Front leg + bright high-contrast sneaker (makes every stride pop!)
  c.capsule(hipX + 1, hipY, fKneeX, fKneeY, 3.1, P.pantsFront);
  c.capsule(hipX + 2, hipY, fKneeX + 0.8, fKneeY, 1.2, P.pantsHi);
  c.capsule(fKneeX, fKneeY, fFootX, fFootY, 2.5, P.pantsFront);
  c.capsule(fFootX - 1, fFootY, fFootX + 4.5, fFootY + 0.5, 2.3, P.shoeFront);
  c.rect(fFootX - 2, fFootY + 1.5, 7.5, 2.0, P.sole);

  // 6. Head + youthful face + hair
  c.circle(headX, headY, 5.8, P.skin);
  c.circle(headX - 1.5, headY + 1.5, 3.5, P.skinShad);
  c.circle(headX + 0.8, headY - 0.5, 4.6, P.skin);
  // Crisp eye facing right
  c.rect(headX + 2, headY - 1, 2, 2, P.ink);
  c.px(headX + 3, headY - 1, [255, 255, 255, 255]);
  // Cyan comms earpiece
  c.rect(headX - 2, headY + 0.5, 2.5, 2, P.accent2);
  // Youthful spiky / tousled hair
  c.poly([
    [headX - 6, headY - 1], [headX - 7, headY - 5], [headX - 3, headY - 8],
    [headX + 1, headY - 9], [headX + 5, headY - 7], [headX + 7, headY - 4],
    [headX + 3, headY - 3], [headX - 2, headY - 2],
  ], P.hairDark);
  c.poly([
    [headX - 3, headY - 7], [headX + 1, headY - 8], [headX + 4, headY - 6], [headX, headY - 5],
  ], P.hairHi);
  if (isF) {
    // Front swept side bangs + glowing cyber hairpin
    c.capsule(headX - 3, headY - 2, headX - 3, headY + 4, 1.8, P.hairDark);
    c.rect(headX + 1, headY - 5, 3, 1.5, P.accent);
  }

  // 7. Front arm (clearly swings opposite the front leg!)
  c.capsule(shX - 1, shY + 2, fElbX, fElbY, 2.5, P.jacketMid);
  c.capsule(fElbX, fElbY, fHandX, fHandY, 2.1, P.jacketHi);
  // Glowing cyan cuff stripe on sleeve!
  c.circle(fHandX - Math.sin(deg(fUpperArm + fForeArm)) * 1.8, fHandY - Math.cos(deg(fUpperArm + fForeArm)) * 1.8, 1.6, P.accent);
  c.circle(fHandX, fHandY, 2.1, P.skin);

  if (hurt) {
    c.rect(headX + 1, headY - 1, 3, 1, P.ink); // wincing eye
  }
  c.outline(P.ink);
  return c.img;
}

function buildCharacterStrips(gender) {
  const prefix = gender === "female" ? "player_female" : "player_male";

  // 4-frame rhythmic breathing IDLE
  const idlePoses = [
    { hipY: 41.5, lean: 4, bThigh: -10, bShin: 6, fThigh: 12, fShin: -8, bUpperArm: 14, bForeArm: 22, fUpperArm: -12, fForeArm: 24, headBob: 0, hairBounce: 0 },
    { hipY: 42.3, lean: 5, bThigh: -11, bShin: 8, fThigh: 13, fShin: -10, bUpperArm: 16, bForeArm: 26, fUpperArm: -14, fForeArm: 28, headBob: 0.7, hairBounce: 0.6 },
    { hipY: 42.6, lean: 5, bThigh: -11, bShin: 9, fThigh: 13, fShin: -11, bUpperArm: 17, bForeArm: 28, fUpperArm: -15, fForeArm: 30, headBob: 1.0, hairBounce: 1.0 },
    { hipY: 42.0, lean: 4, bThigh: -10, bShin: 7, fThigh: 12, fShin: -9, bUpperArm: 15, bForeArm: 24, fUpperArm: -13, fForeArm: 26, headBob: 0.4, hairBounce: 0.4 },
  ];

  // 8-frame SILKY ATHLETIC SPRINT CYCLE (full opposite leg & arm swing!)
  const runPoses = [
    // 0: Front leg full reach forward, back leg extended rear push-off
    { hipY: 42.0, lean: 18, fThigh: 48, fShin: -16, bThigh: -46, bShin: -22, fUpperArm: -48, fForeArm: 65, bUpperArm: 46, bForeArm: 52, headBob: 0.5, hairBounce: -1.2 },
    // 1: Down contact (lowest hip, front knee absorbing impact)
    { hipY: 44.0, lean: 20, fThigh: 24, fShin: -24, bThigh: -32, bShin: -58, fUpperArm: -28, fForeArm: 72, bUpperArm: 28, bForeArm: 62, headBob: 1.8, hairBounce: 0.8 },
    // 2: Passing (front leg vertical push, back leg tucking forward)
    { hipY: 41.5, lean: 19, fThigh: -4, fShin: -14, bThigh: 10, bShin: -78, fUpperArm: 4, fForeArm: 75, bUpperArm: -6, bForeArm: 72, headBob: 0.0, hairBounce: 1.6 },
    // 3: High airborne drive (front leg pushing behind, back knee driving high forward!)
    { hipY: 39.2, lean: 17, fThigh: -34, fShin: -22, bThigh: 44, bShin: -54, fUpperArm: 36, fForeArm: 62, bUpperArm: -38, bForeArm: 68, headBob: -1.4, hairBounce: -0.6 },
    // 4: Opposite full reach (back leg reaching forward, front leg kicking rear!)
    { hipY: 42.0, lean: 18, fThigh: -46, fShin: -22, bThigh: 48, bShin: -16, fUpperArm: 46, fForeArm: 52, bUpperArm: -48, bForeArm: 65, headBob: 0.5, hairBounce: -1.2 },
    // 5: Opposite down contact
    { hipY: 44.0, lean: 20, fThigh: -32, fShin: -58, bThigh: 24, bShin: -24, fUpperArm: 28, fForeArm: 62, bUpperArm: -28, bForeArm: 72, headBob: 1.8, hairBounce: 0.8 },
    // 6: Opposite passing
    { hipY: 41.5, lean: 19, fThigh: 10, fShin: -78, bThigh: -4, bShin: -14, fUpperArm: -6, fForeArm: 72, bUpperArm: 4, bForeArm: 75, headBob: 0.0, hairBounce: 1.6 },
    // 7: Opposite airborne drive
    { hipY: 39.2, lean: 17, fThigh: 44, fShin: -54, bThigh: -34, bShin: -22, fUpperArm: -38, fForeArm: 68, bUpperArm: 36, bForeArm: 62, headBob: -1.4, hairBounce: -0.6 },
  ];

  // 3-frame JUMP (launch, rise, apex tuck)
  const jumpPoses = [
    { hipY: 45.0, lean: 22, fThigh: 38, fShin: -64, bThigh: 14, bShin: -52, fUpperArm: -32, fForeArm: 55, bUpperArm: 42, bForeArm: 45, headBob: 1.5, hairBounce: 2.0 },
    { hipY: 38.0, lean: 12, fThigh: 52, fShin: -72, bThigh: -22, bShin: -24, fUpperArm: 68, fForeArm: 35, bUpperArm: -38, bForeArm: 48, headBob: -1.0, hairBounce: 3.0 },
    { hipY: 37.0, lean: 10, fThigh: 46, fShin: -68, bThigh: -14, bShin: -44, fUpperArm: 54, fForeArm: 45, bUpperArm: -24, bForeArm: 55, headBob: -1.2, hairBounce: 2.2 },
  ];

  // 2-frame FALL
  const fallPoses = [
    { hipY: 38.5, lean: 8, fThigh: 24, fShin: -32, bThigh: -18, bShin: -48, fUpperArm: -74, fForeArm: 22, bUpperArm: 76, bForeArm: 18, headBob: -0.6, hairBounce: -2.8 },
    { hipY: 39.5, lean: 10, fThigh: 18, fShin: -24, bThigh: -12, bShin: -38, fUpperArm: -62, fForeArm: 28, bUpperArm: 66, bForeArm: 22, headBob: -0.2, hairBounce: -3.4 },
  ];

  // 2-frame HURT
  const hurtPoses = [
    { hipY: 42.0, lean: -22, fThigh: 24, fShin: -22, bThigh: -14, bShin: -34, fUpperArm: 54, fForeArm: 20, bUpperArm: -48, bForeArm: 24, headBob: 0, hairBounce: -2.0, hurt: true },
    { hipY: 43.2, lean: -18, fThigh: 18, fShin: -18, bThigh: -10, bShin: -26, fUpperArm: 44, fForeArm: 26, bUpperArm: -38, bForeArm: 30, headBob: 0.8, hairBounce: -1.0, hurt: true },
  ];

  const pack = (poses) => {
    const frames = poses.map((p) => drawRunnerFrame(gender, p));
    const strip = createImage(64 * frames.length, 64);
    frames.forEach((f, i) => blit(strip, f, i * 64, 0));
    return strip;
  };

  saveToDirs(pack(idlePoses), SPRITE_OUT, `${prefix}_idle.png`);
  saveToDirs(pack(runPoses), SPRITE_OUT, `${prefix}_run.png`);
  saveToDirs(pack(jumpPoses), SPRITE_OUT, `${prefix}_jump.png`);
  saveToDirs(pack(fallPoses), SPRITE_OUT, `${prefix}_fall.png`);
  saveToDirs(pack(hurtPoses), SPRITE_OUT, `${prefix}_hurt.png`);
}

// =========================================================================
// 2. EXPRESSIVE DIALOGUE PORTRAITS (4 MOODS EACH FOR MALE, FEMALE, ELDERLY PROF, BOSS!)
// Consistent 160x160 high-detail cyberpunk hologram framing!
// =========================================================================
function drawHologramPortraitBase(accentCol = [0, 240, 200]) {
  const c = makeCanvas(160, 160);
  c.rect(0, 0, 160, 160, [9, 16, 30, 255]);
  // Soft top-left radial glow + horizontal cyber scanlines
  for (let y = 0; y < 160; y++) {
    const scan = y % 3 === 0 ? 12 : 0;
    for (let x = 0; x < 160; x++) {
      const dist = Math.hypot(x - 36, y - 34) / 145;
      const gBoost = Math.max(0, 1 - dist) * 0.24;
      const r = Math.min(255, Math.round(9 + accentCol[0] * gBoost + scan * 0.35));
      const g = Math.min(255, Math.round(16 + accentCol[1] * gBoost + scan * 0.75));
      const b = Math.min(255, Math.round(30 + accentCol[2] * gBoost + scan));
      c.px(x, y, [r, g, b, 255]);
    }
  }
  return c;
}

function drawYoungHeroPortrait(gender, mood) {
  const isF = gender === "female";
  const accent = isF ? [255, 62, 152, 255] : [0, 240, 200, 255];
  const accent2 = [0, 240, 200, 255];
  const c = drawHologramPortraitBase(isF ? [230, 60, 150] : [0, 220, 195]);

  const ink = [11, 15, 26, 255];
  const skin = isF ? [242, 196, 164, 255] : [234, 182, 146, 255];
  const skinShad = isF ? [204, 148, 118, 255] : [192, 134, 100, 255];
  const skinHi = [252, 218, 192, 255];
  const hairDark = isF ? [34, 22, 50, 255] : [20, 26, 40, 255];
  const hairMid = isF ? [56, 36, 82, 255] : [36, 46, 68, 255];
  const hairHi = isF ? [92, 62, 132, 255] : [64, 82, 112, 255];
  const coatDark = isF ? [36, 24, 58, 255] : [18, 30, 50, 255];
  const coatMid = isF ? [58, 38, 90, 255] : [30, 48, 78, 255];
  const coatHi = isF ? [88, 60, 130, 255] : [50, 76, 116, 255];

  // Back hair ponytail for female
  if (isF) {
    c.ellipse(116, 66, 24, 34, hairDark);
    c.ellipse(118, 62, 14, 24, hairMid);
    c.ellipse(104, 48, 7, 7, accent);
  }

  // Shoulders & sleek young cyberpunk zip-hoodie
  c.poly([[12, 160], [26, 122], [58, 112], [104, 112], [138, 124], [150, 160]], coatDark);
  c.poly([[20, 160], [32, 126], [62, 118], [100, 118], [130, 128], [142, 160]], coatMid);
  // High cyber-hoodie collar
  c.poly([[42, 108], [62, 128], [100, 128], [118, 108], [124, 134], [38, 134]], coatHi);
  // Glowing neon collar trim & front stripe
  c.rect(42, 110, 4, 22, accent);
  c.rect(114, 110, 4, 22, accent);
  c.rect(78, 128, 4, 32, accent);
  c.rect(50, 134, 60, 3, accent2);
  // Inner dark shirt
  c.poly([[62, 118], [98, 118], [94, 160], [66, 160]], [16, 20, 32, 255]);

  // Neck
  c.rect(68, 96, 24, 26, skinShad);
  c.rect(71, 96, 16, 22, skin);

  // Youthful head shape
  c.ellipse(80, 68, isF ? 31 : 33, 37, ink);
  c.ellipse(80, 68, isF ? 29 : 31, 35, skin);
  c.ellipse(90, 74, 16, 24, skinShad);
  c.ellipse(74, 64, 20, 24, skin);
  c.ellipse(66, 56, 8, 10, skinHi);
  // Ear + glowing cyan comms earpiece
  c.ellipse(49, 72, 6, 9, skinShad);
  c.ellipse(49, 72, 4, 7, skin);
  c.rect(45, 70, 6, 9, accent2);
  c.capsule(48, 77, 60, 84, 1.8, accent2);

  // Youthful hairstyle (distinct Male spiky vs Female cyber-bob + bangs!)
  if (isF) {
    c.ellipse(80, 42, 34, 22, hairDark);
    c.poly([[46, 44], [52, 24], [82, 18], [112, 28], [114, 76], [104, 76], [102, 46], [62, 46], [54, 74], [44, 72]], hairDark);
    c.poly([[54, 34], [78, 22], [102, 30], [92, 42], [60, 42]], hairMid);
    c.poly([[62, 28], [84, 24], [94, 32], [72, 34]], hairHi);
    // Cute diagonal cyber bangs + neon hairpin
    c.poly([[54, 40], [74, 52], [86, 40], [96, 50], [106, 40]], hairMid);
    c.rect(92, 38, 12, 3, accent);
  } else {
    // Stylish spiky Gen-Z male hair
    c.poly([
      [46, 62], [44, 38], [54, 20], [70, 24], [82, 14], [96, 22],
      [112, 18], [116, 42], [114, 62], [106, 44], [88, 38], [64, 42], [54, 52],
    ], hairDark);
    c.poly([[56, 30], [82, 18], [104, 28], [90, 38], [62, 38]], hairMid);
    c.poly([[66, 24], [84, 20], [96, 26], [76, 30]], hairHi);
  }

  // Facial features driven by MOOD (neutral / determined / shocked / happy)!
  const eyeY = 68;
  // Eyes
  if (mood === "happy") {
    // Warm cheerful curved smiling eyes ^ ^
    c.capsule(60, eyeY + 1, 66, eyeY - 3, 2, ink);
    c.capsule(66, eyeY - 3, 72, eyeY + 1, 2, ink);
    c.capsule(88, eyeY + 1, 94, eyeY - 3, 2, ink);
    c.capsule(94, eyeY - 3, 100, eyeY + 1, 2, ink);
  } else {
    const eyeH = mood === "shocked" ? 6 : 4.5;
    c.ellipse(66, eyeY, 6, eyeH, [248, 252, 255, 255]);
    c.ellipse(94, eyeY, 6, eyeH, [248, 252, 255, 255]);
    const irisR = mood === "shocked" ? 2.5 : 3.5;
    c.circle(67, eyeY, irisR, [22, 32, 52, 255]);
    c.circle(95, eyeY, irisR, [22, 32, 52, 255]);
    c.px(65, eyeY - 2, [255, 255, 255, 255]);
    c.px(93, eyeY - 2, [255, 255, 255, 255]);
    // Upper eyelashes
    c.rect(59, eyeY - Math.ceil(eyeH) - 1, 14, 2, ink);
    c.rect(87, eyeY - Math.ceil(eyeH) - 1, 14, 2, ink);
  }

  // Eyebrows (change angle sharply by mood!)
  if (mood === "determined") {
    c.capsule(58, 56, 73, 60, 2, hairDark);
    c.capsule(102, 56, 87, 60, 2, hairDark);
  } else if (mood === "shocked") {
    c.capsule(58, 54, 72, 50, 2, hairDark);
    c.capsule(88, 50, 102, 54, 2, hairDark);
  } else if (mood === "happy") {
    c.capsule(58, 56, 72, 54, 1.8, hairDark);
    c.capsule(88, 54, 102, 56, 1.8, hairDark);
  } else {
    c.capsule(58, 57, 73, 56, 2, hairDark);
    c.capsule(87, 56, 102, 57, 2, hairDark);
  }

  // Nose
  c.capsule(80, 72, 82, 79, 1.2, skinShad);

  // Mouth (distinct facial expression per mood!)
  if (mood === "happy") {
    c.poly([[70, 86], [90, 86], [86, 94], [74, 94]], [248, 250, 255, 255]);
    c.capsule(70, 86, 80, 88, 1.2, ink);
    c.capsule(80, 88, 90, 86, 1.2, ink);
    c.capsule(73, 93, 87, 93, 1.2, [196, 98, 102, 255]);
  } else if (mood === "shocked") {
    c.ellipse(80, 90, 7, 6.5, [110, 32, 46, 255]);
    c.ellipse(80, 90, 5, 4.5, [180, 62, 78, 255]);
    c.rect(76, 85, 8, 2, [245, 248, 255, 255]);
  } else if (mood === "determined") {
    c.capsule(72, 89, 88, 88, 1.6, [146, 82, 68, 255]);
    c.rect(74, 88, 12, 1.5, ink);
  } else {
    c.capsule(72, 87, 80, 90, 1.5, [154, 92, 76, 255]);
    c.capsule(80, 90, 89, 87, 1.5, [154, 92, 76, 255]);
  }

  return c.img;
}

function drawElderlyProfessorPortrait(mood) {
  // 100% UNMISTAKABLY ELDERLY PROFESSOR WITH FULL SNOW-WHITE HAIR, WHITE MUSTACHE, GLASSES & LAB COAT!
  const c = drawHologramPortraitBase([0, 210, 195]);
  const ink = [11, 15, 26, 255];
  const skin = [230, 180, 146, 255];
  const skinShad = [188, 134, 102, 255];
  const skinWrinkle = [156, 104, 78, 255];
  const whiteHi = [248, 251, 255, 255];
  const whiteMid = [212, 222, 236, 255];
  const whiteShad = [162, 176, 198, 255];
  const coatHi = [236, 243, 252, 255];
  const coatMid = [194, 208, 226, 255];
  const coatShad = [138, 154, 178, 255];
  const cyan = [0, 240, 200, 255];

  // White futuristic lab coat + dark cyber vest + glowing cyan lapel trim
  c.poly([[10, 160], [26, 120], [58, 112], [102, 112], [136, 122], [150, 160]], coatShad);
  c.poly([[18, 160], [32, 124], [60, 116], [100, 116], [130, 126], [142, 160]], coatMid);
  c.poly([[26, 160], [38, 128], [62, 120], [64, 160]], coatHi);
  c.poly([[134, 160], [122, 128], [98, 120], [96, 160]], coatHi);
  // Inner dark turtleneck + cyan tech trim
  c.poly([[60, 114], [100, 114], [92, 160], [68, 160]], [20, 28, 42, 255]);
  c.capsule(56, 116, 68, 158, 2, cyan);
  c.capsule(104, 116, 92, 158, 2, cyan);

  // Neck
  c.rect(68, 98, 24, 22, skinShad);
  c.rect(72, 98, 16, 20, skin);

  // Full thick swept-back SNOW-WHITE elder hair (behind ears too)
  c.ellipse(80, 44, 38, 28, ink);
  c.ellipse(80, 44, 36, 26, whiteMid);
  c.ellipse(76, 36, 28, 16, whiteHi);
  // Side white hair tufts above ears
  c.ellipse(48, 58, 8, 16, whiteMid);
  c.ellipse(112, 58, 8, 16, whiteMid);
  c.ellipse(47, 54, 4, 10, whiteHi);
  c.ellipse(113, 54, 4, 10, whiteHi);

  // Head + elder facial structure
  c.ellipse(80, 70, 31, 36, ink);
  c.ellipse(80, 70, 29, 34, skin);
  c.ellipse(91, 76, 14, 22, skinShad);
  c.ellipse(74, 66, 19, 24, skin);
  // Ears
  c.ellipse(49, 73, 5.5, 9, skinShad);
  c.ellipse(111, 73, 5.5, 9, skinShad);
  // Swept front white hairline (distinct senior professor coiffure!)
  c.poly([[48, 52], [54, 34], [78, 24], [104, 32], [112, 52], [104, 44], [84, 38], [60, 42]], whiteMid);
  c.poly([[58, 34], [80, 26], [100, 34], [84, 38], [64, 38]], whiteHi);
  c.capsule(60, 32, 94, 34, 1.5, whiteShad);

  // Elder forehead lines & smile/cheek lines
  c.rect(66, 48, 26, 1.5, skinWrinkle);
  c.rect(70, 52, 18, 1.2, skinWrinkle);
  c.capsule(60, 82, 57, 92, 1.2, skinWrinkle);
  c.capsule(100, 82, 103, 92, 1.2, skinWrinkle);

  // Bushy SNOW-WHITE Eyebrows (expressive per mood!)
  if (mood === "shocked") {
    c.capsule(56, 54, 72, 49, 3, whiteHi);
    c.capsule(88, 49, 104, 54, 3, whiteHi);
  } else if (mood === "worried") {
    c.capsule(56, 58, 72, 53, 3, whiteHi);
    c.capsule(88, 53, 104, 58, 3, whiteHi);
  } else if (mood === "happy") {
    c.capsule(56, 56, 72, 54, 2.8, whiteHi);
    c.capsule(88, 54, 104, 56, 2.8, whiteHi);
  } else {
    c.capsule(56, 57, 73, 56, 3, whiteHi);
    c.capsule(87, 56, 104, 57, 3, whiteHi);
  }

  // Eyes behind sleek futuristic glasses
  const eyeY = 69;
  if (mood === "happy") {
    c.capsule(60, eyeY + 1, 66, eyeY - 3, 2, ink);
    c.capsule(66, eyeY - 3, 72, eyeY + 1, 2, ink);
    c.capsule(88, eyeY + 1, 94, eyeY - 3, 2, ink);
    c.capsule(94, eyeY - 3, 100, eyeY + 1, 2, ink);
  } else {
    const eh = mood === "shocked" ? 5.5 : 4.2;
    c.ellipse(66, eyeY, 6, eh, [246, 250, 255, 255]);
    c.ellipse(94, eyeY, 6, eh, [246, 250, 255, 255]);
    c.circle(66, eyeY, mood === "shocked" ? 2.2 : 3.2, [28, 42, 64, 255]);
    c.circle(94, eyeY, mood === "shocked" ? 2.2 : 3.2, [28, 42, 64, 255]);
    c.px(65, eyeY - 1, [255, 255, 255, 255]);
    c.px(93, eyeY - 1, [255, 255, 255, 255]);
  }

  // Sleek cyan-tinted cyberpunk spectacles
  c.rect(54, 62, 22, 14, [120, 215, 235, 58]);
  c.rect(84, 62, 22, 14, [120, 215, 235, 58]);
  // Glasses rims
  for (const gx of [54, 84]) {
    c.rect(gx, 62, 22, 2, [58, 76, 98, 255]);
    c.rect(gx, 74, 22, 2, [58, 76, 98, 255]);
    c.rect(gx, 62, 2, 14, [58, 76, 98, 255]);
    c.rect(gx + 20, 62, 2, 14, [58, 76, 98, 255]);
    c.rect(gx + 3, 65, 5, 2, [235, 252, 255, 165]); // lens gleam
  }
  c.rect(76, 66, 8, 2, [58, 76, 98, 255]);

  // Nose
  c.capsule(80, 72, 80, 81, 2.0, skinShad);

  // Distinguished neat SNOW-WHITE MUSTACHE + trimmed white goatee (centered accurately on mouth!)
  c.poly([[64, 88], [74, 83], [86, 83], [96, 88], [92, 92], [80, 89], [68, 92]], whiteMid);
  c.poly([[67, 87], [75, 84], [85, 84], [93, 87], [80, 87]], whiteHi);
  c.poly([[71, 98], [89, 98], [84, 107], [76, 107]], whiteMid);
  c.poly([[74, 99], [86, 99], [82, 104], [78, 104]], whiteHi);

  // Mouth expression visible neatly below mustache
  if (mood === "shocked") {
    c.ellipse(80, 94, 7, 5, [110, 32, 46, 255]);
    c.ellipse(80, 94, 4.5, 3, [182, 66, 82, 255]);
  } else if (mood === "worried") {
    c.capsule(72, 95, 80, 92, 1.5, ink);
    c.capsule(80, 92, 88, 95, 1.5, ink);
  } else if (mood === "happy") {
    c.poly([[71, 91], [89, 91], [85, 97], [75, 97]], [250, 252, 255, 255]);
    c.capsule(71, 91, 80, 94, 1.3, ink);
    c.capsule(80, 94, 89, 91, 1.3, ink);
  } else {
    c.capsule(73, 93, 87, 93, 1.5, [136, 78, 66, 255]);
  }

  return c.img;
}

// =========================================================================
// 3. CRYSTAL-CLEAR HIGH-CONTRAST COLOSSAL TITAN BOSS PARTS (CLEAR ARMS & ANATOMY!)
// =========================================================================
const T = {
  ink: [8, 10, 14, 255],
  voidDark: [18, 20, 26, 255],
  torsoDeep: [26, 30, 38, 255],
  torsoMid: [40, 46, 56, 255],
  torsoHi: [60, 68, 82, 255],
  armorDeep: [56, 62, 54, 255],
  armorMid: [86, 94, 82, 255],
  armorHi: [128, 138, 120, 255],
  steelLight: [152, 166, 184, 255],
  bronzeDeep: [74, 58, 54, 255],
  bronzeMid: [112, 88, 80, 255],
  bronzeHi: [158, 128, 116, 255],
  redDark: [130, 14, 24, 255],
  redGlow: [248, 34, 52, 255],
  redBright: [255, 130, 142, 255],
  orangeDeep: [185, 62, 10, 255],
  orangeMid: [246, 130, 20, 255],
  gold: [255, 214, 70, 255],
  whiteCore: [255, 250, 210, 255],
};

function buildClearTitanTorso() {
  // 420 x 240 darker recessed colossal torso so BRIGHT articulated arms & orange core pop unmistakably!
  const c = makeCanvas(420, 240);
  // Collar & reactor frame
  c.poly([[140, 14], [210, 14], [210, 80], [116, 80]], T.voidDark);
  // Layered dark armored shoulder pauldrons with crisp steel rim highlights
  c.poly([[28, 46], [84, 14], [148, 20], [164, 80], [128, 142], [44, 128], [20, 88]], T.torsoDeep);
  c.poly([[38, 52], [88, 24], [140, 28], [152, 78], [120, 128], [52, 118], [32, 86]], T.torsoMid);
  c.poly([[48, 46], [90, 26], [134, 32], [122, 46], [62, 58]], T.torsoHi);
  // Glowing shoulder socket ring (shows clearly where the mechanical arms attach!)
  c.circle(92, 92, 26, T.ink);
  c.circle(92, 92, 21, T.armorDeep);
  c.circle(92, 92, 14, T.voidDark);
  c.circle(92, 92, 8, T.redDark);

  // Chest hull framing central spinning reactor core
  c.poly([[128, 72], [210, 62], [210, 178], [134, 178], [114, 122]], T.torsoDeep);
  c.poly([[138, 80], [208, 72], [208, 166], [144, 166], [126, 122]], T.armorDeep);
  c.poly([[146, 84], [204, 78], [198, 96], [146, 104]], T.armorMid);
  // Abdomen ribbed steel plates
  c.poly([[136, 172], [210, 172], [210, 236], [152, 236]], T.voidDark);
  for (let row = 0; row < 3; row++) {
    const ry = 180 + row * 18;
    c.poly([[148 + row * 5, ry], [206, ry + 3], [206, ry + 13], [154 + row * 5, ry + 13]], T.torsoMid);
    c.rect(154 + row * 5, ry + 2, 48 - row * 5, 3, T.torsoHi);
  }
  // Core socket at cx=210, cy=130
  c.circle(210, 130, 52, T.ink);
  c.circle(210, 130, 46, T.torsoHi);
  c.circle(210, 130, 40, T.voidDark);

  c.mirrorRight();
  c.outline(T.ink);
  return c.img;
}

function buildClearTitanHead() {
  // 124 x 116 high-contrast bright metallic V-helm + fierce glowing crimson visor eyes!
  const c = makeCanvas(124, 116);
  c.poly([[26, 14], [62, 6], [62, 94], [26, 76], [16, 38]], T.bronzeDeep);
  c.poly([[32, 20], [60, 12], [60, 84], [32, 70], [22, 40]], T.bronzeMid);
  c.poly([[36, 22], [58, 16], [56, 36], [30, 38]], T.bronzeHi);
  // Central bright silver crest ridge
  c.poly([[48, 8], [62, 2], [62, 54], [46, 44]], T.torsoHi);
  c.poly([[53, 10], [62, 6], [62, 40], [53, 36]], T.steelLight);
  // Armored chin mandible
  c.poly([[34, 62], [62, 76], [62, 108], [46, 102], [32, 82]], T.armorMid);
  c.poly([[40, 68], [60, 80], [60, 98], [48, 94], [38, 80]], T.armorHi);
  // Fierce glowing crimson triangular eyes
  c.poly([[28, 44], [58, 52], [56, 68], [30, 62]], T.ink);
  c.poly([[33, 48], [54, 54], [52, 63], [35, 59]], T.redDark);
  c.poly([[36, 50], [52, 55], [50, 61], [38, 58]], T.redGlow);
  c.rect(42, 54, 6, 3, T.redBright);
  c.mirrorRight();
  c.outline(T.ink);
  return c.img;
}

function buildClearTitanHand() {
  // 98 x 92 UNMISTAKABLE bright metallic mecha fist with glowing orange knuckle energy & thumb!
  const c = makeCanvas(98, 92);
  // Armored wrist cuff
  c.rect(14, 6, 68, 22, T.bronzeDeep);
  c.rect(18, 10, 60, 14, T.bronzeMid);
  c.rect(20, 10, 56, 4, T.bronzeHi);
  // Glowing orange knuckle ridge
  c.rect(12, 26, 74, 12, T.orangeDeep);
  c.rect(14, 28, 70, 8, T.orangeMid);
  c.rect(18, 30, 62, 4, T.gold);
  // 4 unmistakable vertical thick armored fingers pointing downward ready to smash!
  for (let f = 0; f < 4; f++) {
    const fx = 14 + f * 17;
    c.rect(fx, 38, 14, 44, T.ink);
    c.rect(fx + 2, 40, 10, 38, T.armorMid);
    c.rect(fx + 3, 40, 8, 12, T.steelLight);
    c.rect(fx + 2, 56, 10, 3, T.ink); // knuckle crease
    c.rect(fx + 2, 68, 10, 3, T.ink);
    c.rect(fx + 3, 72, 8, 6, T.bronzeHi); // armored fingertips
  }
  // Distinct articulated mechanical thumb on inner right side!
  c.poly([[78, 34], [94, 46], [92, 68], [76, 62]], T.bronzeMid);
  c.poly([[80, 38], [90, 48], [88, 60], [78, 56]], T.bronzeHi);
  c.outline(T.ink);
  return c.img;
}

function buildClearTitanCannon() {
  // 124 x 86 bright-edged unmistakable twin-barrel shoulder/forearm blaster pod!
  const c = makeCanvas(124, 86);
  c.poly([[8, 28], [44, 8], [116, 16], [120, 74], [22, 82], [6, 58]], T.bronzeDeep);
  c.poly([[14, 32], [46, 14], [110, 22], [112, 68], [26, 74], [12, 56]], T.bronzeMid);
  c.poly([[22, 26], [48, 16], [104, 24], [98, 34], [26, 36]], T.bronzeHi);
  // Glowing warning strip
  c.rect(36, 22, 52, 5, T.orangeMid);
  // Twin huge bright-rimmed cannon barrels
  for (const [bx, by] of [[38, 56], [78, 60]]) {
    c.circle(bx, by, 20, T.ink);
    c.circle(bx, by, 17, T.steelLight);
    c.circle(bx, by, 13, T.voidDark);
    c.circle(bx, by, 8, T.redDark);
    c.circle(bx, by, 5, T.redGlow);
    c.circle(bx - 2, by - 2, 2, T.redBright);
  }
  c.outline(T.ink);
  return c.img;
}

function buildBossPortrait(mood) {
  const c = drawHologramPortraitBase(mood === "angry" ? [255, 45, 65] : [220, 85, 35]);
  const head = buildClearTitanHead();
  // Resize/position head prominently in center-upper frame
  blit(c.img, head, 18, 22);
  if (mood === "angry") {
    // Blazing flared crimson eyes
    c.rect(50, 72, 22, 6, [255, 110, 120, 230]);
    c.rect(88, 72, 22, 6, [255, 110, 120, 230]);
  }
  return c.img;
}

// =========================================================================
// 4. 2.5D DOORWAY PASS-THROUGH SPLIT (BACK ARCH + FRONT RIGHT PILLAR!)
// =========================================================================
function splitOpenGateForDepthPassThrough() {
  const openGatePath = path.join(ROOT, "assets-source/sprites/struct_security_gate_open.png");
  if (!fs.existsSync(openGatePath)) return;
  const full = decodeRGBA(openGatePath);
  const back = cloneImage(full);
  const frontRight = createImage(full.w, full.h);
  // Right pillar sits at x >= 94 -> render IN FRONT of player (z_index = 9) while back sits at z_index = 2!
  const splitX = 94;
  for (let y = 26; y < full.h; y++) {
    for (let x = splitX; x < full.w; x++) {
      const p = (y * full.w + x) * 4;
      frontRight.data[p] = full.data[p];
      frontRight.data[p + 1] = full.data[p + 1];
      frontRight.data[p + 2] = full.data[p + 2];
      frontRight.data[p + 3] = full.data[p + 3];
      back.data[p] = back.data[p + 1] = back.data[p + 2] = back.data[p + 3] = 0;
    }
  }
  saveToDirs(back, SPRITE_OUT, "struct_security_gate_open_back.png");
  saveToDirs(frontRight, SPRITE_OUT, "struct_security_gate_open_front.png");
}

function main() {
  console.log("==> 1. Building smooth 8-frame Male & Female Young Runners...");
  buildCharacterStrips("male");
  buildCharacterStrips("female");

  console.log("==> 2. Building 4-mood Expressive Portraits (Male, Female, Elderly White-Haired Professor, Boss)...");
  for (const mood of ["neutral", "determined", "shocked", "happy"]) {
    saveToDirs(drawYoungHeroPortrait("male", mood), PORTRAIT_OUT, `portrait_male_${mood}.png`);
    saveToDirs(drawYoungHeroPortrait("female", mood), PORTRAIT_OUT, `portrait_female_${mood}.png`);
  }
  // Keep default portrait_player.png synced to male neutral for backwards compatibility
  saveToDirs(drawYoungHeroPortrait("male", "neutral"), PORTRAIT_OUT, "portrait_player.png");

  for (const mood of ["neutral", "worried", "shocked", "happy"]) {
    saveToDirs(drawElderlyProfessorPortrait(mood), PORTRAIT_OUT, `portrait_professor_${mood}.png`);
  }
  saveToDirs(drawElderlyProfessorPortrait("neutral"), PORTRAIT_OUT, "portrait_professor.png");

  saveToDirs(buildBossPortrait("neutral"), PORTRAIT_OUT, "portrait_boss.png");
  saveToDirs(buildBossPortrait("angry"), PORTRAIT_OUT, "portrait_boss_angry.png");

  console.log("==> 3. Building High-Contrast Articulated Titan Boss Parts...");
  const torso = buildClearTitanTorso();
  const head = buildClearTitanHead();
  const handL = buildClearTitanHand();
  const handR = flipHorizontal(handL);
  const cannonL = buildClearTitanCannon();
  const cannonR = flipHorizontal(cannonL);
  saveToDirs(torso, SPRITE_OUT, "boss_titan_torso.png");
  saveToDirs(head, SPRITE_OUT, "boss_titan_head.png");
  saveToDirs(handL, SPRITE_OUT, "boss_titan_hand_l.png");
  saveToDirs(handR, SPRITE_OUT, "boss_titan_hand_r.png");
  saveToDirs(cannonL, SPRITE_OUT, "boss_titan_cannon_l.png");
  saveToDirs(cannonR, SPRITE_OUT, "boss_titan_cannon_r.png");

  console.log("==> 4. Splitting Open Security Gate for 2.5D Doorway Pass-Through...");
  splitOpenGateForDepthPassThrough();

  console.log("==> All V3 visual assets generated cleanly!");
}

main();
