import fs from "fs";
import path from "path";
import zlib from "zlib";

const ROOT = process.cwd();
const OUT_DIRS = [
  path.join(ROOT, "assets-source", "sprites"),
  path.join(ROOT, "godot-game", "assets", "sprites"),
];

for (const d of OUT_DIRS) {
  fs.mkdirSync(d, { recursive: true });
}

class PixelCanvas {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    this.buf = Buffer.alloc(w * h * 4, 0);
  }
  set(x, y, r, g, b, a = 255) {
    x = Math.floor(x);
    y = Math.floor(y);
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const i = (y * this.w + x) * 4;
    if (a === 255 || this.buf[i + 3] === 0) {
      this.buf[i] = r;
      this.buf[i + 1] = g;
      this.buf[i + 2] = b;
      this.buf[i + 3] = a;
    } else {
      const sa = a / 255;
      const da = this.buf[i + 3] / 255;
      const oa = sa + da * (1 - sa);
      if (oa > 0) {
        this.buf[i] = Math.round((r * sa + this.buf[i] * da * (1 - sa)) / oa);
        this.buf[i + 1] = Math.round((g * sa + this.buf[i + 1] * da * (1 - sa)) / oa);
        this.buf[i + 2] = Math.round((b * sa + this.buf[i + 2] * da * (1 - sa)) / oa);
        this.buf[i + 3] = Math.round(oa * 255);
      }
    }
  }
  rect(x, y, w, h, col) {
    for (let yy = Math.floor(y); yy < Math.floor(y + h); yy++) {
      for (let xx = Math.floor(x); xx < Math.floor(x + w); xx++) {
        this.set(xx, yy, col[0], col[1], col[2], col[3] ?? 255);
      }
    }
  }
  rectOutline(x, y, w, h, col) {
    this.rect(x, y, w, 1, col);
    this.rect(x, y + h - 1, w, 1, col);
    this.rect(x, y, 1, h, col);
    this.rect(x + w - 1, y, 1, h, col);
  }
  circle(cx, cy, r, col) {
    const r2 = r * r;
    for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++) {
      for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++) {
        const dx = x - cx;
        const dy = y - cy;
        if (dx * dx + dy * dy <= r2) {
          this.set(x, y, col[0], col[1], col[2], col[3] ?? 255);
        }
      }
    }
  }
  ellipse(cx, cy, rx, ry, col) {
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) {
      for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
        const nx = (x - cx) / rx;
        const ny = (y - cy) / ry;
        if (nx * nx + ny * ny <= 1.0) {
          this.set(x, y, col[0], col[1], col[2], col[3] ?? 255);
        }
      }
    }
  }
  line(x0, y0, x1, y1, thickness, col) {
    const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
    for (let s = 0; s <= steps; s++) {
      const t = s / steps;
      const x = x0 + (x1 - x0) * t;
      const y = y0 + (y1 - y0) * t;
      this.circle(x, y, thickness * 0.5, col);
    }
  }
  poly(pts, col) {
    let minY = Infinity, maxY = -Infinity;
    for (const p of pts) {
      if (p[1] < minY) minY = p[1];
      if (p[1] > maxY) maxY = p[1];
    }
    for (let y = Math.floor(minY); y <= Math.ceil(maxY); y++) {
      const xs = [];
      for (let i = 0; i < pts.length; i++) {
        const a = pts[i];
        const b = pts[(i + 1) % pts.length];
        if ((a[1] <= y && b[1] > y) || (b[1] <= y && a[1] > y)) {
          xs.push(a[0] + ((y - a[1]) / (b[1] - a[1])) * (b[0] - a[0]));
        }
      }
      xs.sort((u, v) => u - v);
      for (let k = 0; k + 1 < xs.length; k += 2) {
        for (let x = Math.floor(xs[k]); x <= Math.ceil(xs[k + 1]); x++) {
          this.set(x, y, col[0], col[1], col[2], col[3] ?? 255);
        }
      }
    }
  }
  mirrorFromLeft() {
    for (let y = 0; y < this.h; y++) {
      for (let x = 0; x < Math.floor(this.w / 2); x++) {
        const si = (y * this.w + x) * 4;
        const di = (y * this.w + (this.w - 1 - x)) * 4;
        this.buf[di] = this.buf[si];
        this.buf[di + 1] = this.buf[si + 1];
        this.buf[di + 2] = this.buf[si + 2];
        this.buf[di + 3] = this.buf[si + 3];
      }
    }
  }
  toPNG() {
    const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
    const ihdr = Buffer.alloc(13);
    ihdr.writeUInt32BE(this.w, 0);
    ihdr.writeUInt32BE(this.h, 4);
    ihdr[8] = 8;
    ihdr[9] = 6;
    ihdr[10] = 0;
    ihdr[11] = 0;
    ihdr[12] = 0;

    const raw = Buffer.alloc(this.h * (1 + this.w * 4));
    for (let y = 0; y < this.h; y++) {
      const rowOff = y * (1 + this.w * 4);
      raw[rowOff] = 0;
      this.buf.copy(raw, rowOff + 1, y * this.w * 4, (y + 1) * this.w * 4);
    }
    const idat = zlib.deflateSync(raw, { level: 9 });

    const chunk = (type, data) => {
      const len = Buffer.alloc(4);
      len.writeUInt32BE(data.length, 0);
      const t = Buffer.from(type, "ascii");
      const crc = crc32(Buffer.concat([t, data]));
      const cbuf = Buffer.alloc(4);
      cbuf.writeUInt32BE(crc >>> 0, 0);
      return Buffer.concat([len, t, data, cbuf]);
    };

    return Buffer.concat([
      sig,
      chunk("IHDR", ihdr),
      chunk("IDAT", idat),
      chunk("IEND", Buffer.alloc(0)),
    ]);
  }
}

const CRC_TABLE = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  CRC_TABLE[n] = c >>> 0;
}
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function saveSprite(name, canvas) {
  const png = canvas.toPNG();
  for (const d of OUT_DIRS) {
    fs.writeFileSync(path.join(d, name), png);
  }
  console.log(`Generated ${name} (${canvas.w}x${canvas.h})`);
}

// ---------------------------------------------------------------------------
// 1) DATA TRAIN LOCOMOTIVE (240x128) — Facing RIGHT, double-deck cyber freight train!
// ---------------------------------------------------------------------------
function buildTrainLocomotive() {
  const c = new PixelCanvas(240, 128);
  const dark = [15, 20, 30];
  const steelDark = [34, 44, 58];
  const steelMid = [56, 70, 88];
  const steelHi = [96, 118, 142];
  const orange = [214, 108, 36];
  const amber = [255, 178, 56];
  const crimson = [255, 42, 74];
  const cyan = [0, 238, 206];
  const glass = [24, 54, 72];

  // Roof bevel & warning beacons
  c.rect(12, 10, 186, 8, steelHi);
  c.rect(8, 16, 198, 6, steelMid);
  c.rect(34, 4, 16, 6, crimson);
  c.rect(38, 2, 8, 3, [255, 170, 185]);
  c.rect(164, 4, 16, 6, crimson);
  c.rect(168, 2, 8, 3, [255, 170, 185]);

  // Main double-deck armored hull
  c.rect(6, 22, 206, 78, steelDark);
  c.rectOutline(6, 22, 206, 78, dark);
  // Sloped nose front facing right
  c.poly([[204, 22], [228, 42], [234, 96], [204, 100]], steelMid);
  c.poly([[204, 22], [224, 40], [228, 92], [204, 96]], steelDark);
  // Heavy angled cowcatcher bumper on front
  c.poly([[214, 96], [239, 114], [239, 122], [210, 122]], steelHi);
  c.poly([[216, 100], [236, 116], [236, 120], [214, 120]], dark);
  for (let i = 0; i < 4; i++) {
    c.rect(218 + i * 5, 106 + i * 2, 3, 14 - i * 2, amber);
  }

  // Upper deck cab window & interior server bay
  c.rect(16, 28, 112, 30, [20, 28, 40]);
  c.rect(20, 31, 104, 4, amber); // ceiling cabin light strip (matches ref!)
  // Stacked server units inside upper deck
  for (let i = 0; i < 4; i++) {
    const sx = 22 + i * 25;
    c.rect(sx, 37, 20, 19, steelMid);
    c.rect(sx + 2, 39, 16, 15, dark);
    c.rect(sx + 4, 41, 4, 2, cyan);
    c.rect(sx + 10, 41, 4, 2, crimson);
    c.rect(sx + 4, 46, 10, 2, amber);
    c.rect(sx + 4, 50, 8, 2, cyan);
  }

  // Front driver cockpit visor (glowing red corrupted AI eye!)
  c.poly([[140, 28], [204, 28], [218, 44], [218, 56], [140, 56]], glass);
  c.rect(146, 36, 56, 4, [60, 140, 165]);
  c.rect(188, 40, 20, 8, crimson);
  c.rect(194, 42, 10, 4, [255, 220, 225]);

  // Mid structural orange safety stripe
  c.rect(6, 59, 224, 5, orange);
  c.rect(6, 64, 224, 2, dark);

  // Lower deck cargo bay with crates & server blades
  c.rect(16, 68, 174, 28, [18, 24, 34]);
  c.rect(20, 70, 166, 3, amber);
  // Cargo crates + server vending unit
  c.rect(24, 76, 24, 18, orange);
  c.rectOutline(24, 76, 24, 18, dark);
  c.rect(54, 80, 18, 14, steelHi);
  c.rect(76, 75, 22, 19, steelMid);
  c.rect(80, 78, 14, 4, cyan);
  c.rect(104, 76, 42, 18, steelDark);
  for (let k = 0; k < 5; k++) {
    c.rect(108 + k * 7, 79, 4, 12, k % 2 === 0 ? cyan : crimson);
  }
  c.rect(152, 77, 30, 17, orange);
  c.rect(156, 81, 22, 3, amber);

  // Blazing twin front headlights (crimson-amber glare!)
  c.rect(218, 70, 12, 10, crimson);
  c.rect(222, 72, 8, 6, [255, 240, 220]);
  c.rect(220, 84, 11, 7, amber);

  // Undercarriage & twin heavy steel bogie wheel trucks
  c.rect(8, 100, 208, 10, dark);
  for (const bx of [24, 134]) {
    c.rect(bx, 102, 68, 14, steelDark);
    c.rect(bx + 20, 104, 28, 10, steelMid);
    for (const wx of [bx + 12, bx + 54]) {
      c.circle(wx, 116, 11, dark);
      c.circle(wx, 116, 8, steelMid);
      c.circle(wx, 116, 4, steelHi);
      c.circle(wx, 116, 2, dark);
    }
  }
  saveSprite("data_train_loco.png", c);
}

// ---------------------------------------------------------------------------
// 2) DATA TRAIN CARGO CAR (180x112) — Moving server railcar / platform!
// ---------------------------------------------------------------------------
function buildTrainCar() {
  const c = new PixelCanvas(180, 112);
  const dark = [14, 19, 28];
  const steelDark = [34, 44, 58];
  const steelMid = [58, 72, 92];
  const steelHi = [98, 118, 144];
  const orange = [212, 106, 36];
  const amber = [255, 178, 56];
  const cyan = [0, 238, 206];
  const crimson = [255, 44, 76];

  // Top roof walkway (player can jump & stand cleanly on top!)
  c.rect(4, 6, 172, 6, steelHi);
  c.rect(4, 12, 172, 4, dark);
  // Main car body
  c.rect(6, 16, 168, 70, steelDark);
  c.rectOutline(6, 16, 168, 70, dark);
  // Upper & lower server bays
  c.rect(14, 22, 152, 26, [20, 26, 38]);
  c.rect(18, 24, 144, 3, amber);
  for (let i = 0; i < 5; i++) {
    const sx = 20 + i * 29;
    c.rect(sx, 29, 22, 17, steelMid);
    c.rect(sx + 3, 31, 16, 13, dark);
    c.rect(sx + 5, 33, 5, 2, i % 2 === 0 ? cyan : crimson);
    c.rect(sx + 5, 38, 10, 2, amber);
  }
  c.rect(6, 51, 168, 4, orange);
  c.rect(14, 58, 152, 24, [18, 24, 34]);
  c.rect(20, 62, 28, 18, orange);
  c.rect(54, 64, 32, 16, steelMid);
  c.rect(92, 61, 34, 19, steelDark);
  c.rect(96, 65, 26, 4, cyan);
  c.rect(132, 62, 26, 18, orange);
  // Undercarriage bogies
  c.rect(10, 86, 160, 8, dark);
  for (const bx of [20, 108]) {
    c.rect(bx, 88, 52, 12, steelDark);
    for (const wx of [bx + 10, bx + 42]) {
      c.circle(wx, 100, 10, dark);
      c.circle(wx, 100, 7, steelMid);
      c.circle(wx, 100, 3, steelHi);
    }
  }
  saveSprite("data_train_car.png", c);
}

// ---------------------------------------------------------------------------
// 3) TOWERING SERVER RACK (72x196) — Grand Datacenter Pillar
// ---------------------------------------------------------------------------
function buildServerRack() {
  const c = new PixelCanvas(72, 196);
  const dark = [10, 14, 22];
  const frame = [30, 40, 56];
  const mid = [48, 62, 82];
  const hi = [82, 102, 128];
  const cyan = [0, 238, 206];
  const crimson = [255, 42, 74];
  const amber = [255, 174, 48];

  c.rect(6, 4, 60, 190, dark);
  c.rect(8, 6, 56, 186, frame);
  c.rect(8, 6, 56, 4, hi);
  c.rect(10, 12, 52, 176, dark);

  // 11 stacked server blade units with blinking LED rows
  for (let r = 0; r < 11; r++) {
    const ry = 16 + r * 15;
    c.rect(13, ry, 46, 12, mid);
    c.rect(15, ry + 2, 42, 8, [16, 22, 34]);
    // Vent slots
    for (let v = 0; v < 4; v++) {
      c.rect(18 + v * 5, ry + 4, 3, 4, frame);
    }
    // Status LEDs
    const ledCol = (r % 3 === 0) ? crimson : (r % 3 === 1 ? cyan : amber);
    c.rect(42, ry + 4, 4, 3, ledCol);
    c.rect(48, ry + 4, 6, 3, (r % 2 === 0) ? cyan : crimson);
  }
  c.rect(4, 188, 64, 8, hi);
  saveSprite("server_rack_tall.png", c);
}

// ---------------------------------------------------------------------------
// 4) DATA LEVIATHAN MONSTER BODY (260x220) — Matching Reference Image #3!
// ---------------------------------------------------------------------------
function buildLeviathanBody() {
  const c = new PixelCanvas(260, 220);
  const voidBlk = [10, 14, 22];
  const darkCh = [22, 30, 44];
  const midCh = [40, 56, 74];
  const hiCh = [76, 106, 128];
  const rimCyan = [0, 240, 212];
  const eyeRed = [255, 36, 68];
  const eyeHot = [255, 220, 225];
  const dataGlow = [70, 220, 255];

  // Build left half cleanly, then mirror for fierce symmetrical monster silhouette!
  // Writhing dark cable mane & tendrils behind shoulders
  for (let i = 0; i < 6; i++) {
    const sy = 56 + i * 22;
    c.line(82, sy, 22 + (i % 2) * 14, sy - 26 + i * 8, 9, voidBlk);
    c.line(82, sy, 22 + (i % 2) * 14, sy - 26 + i * 8, 4, darkCh);
    c.line(68, sy - 6, 34, sy - 16 + i * 5, 2, i % 2 === 0 ? rimCyan : eyeRed);
  }

  // Massive hunched muscular cable-armored torso & shoulders
  c.ellipse(130, 134, 74, 72, voidBlk);
  c.ellipse(130, 130, 68, 66, darkCh);
  c.ellipse(84, 104, 36, 34, voidBlk);
  c.ellipse(84, 102, 31, 29, midCh);
  c.ellipse(82, 96, 22, 16, hiCh);

  // Exposed corrupted digital server ribcage in chest
  for (let r = 0; r < 4; r++) {
    const ry = 122 + r * 16;
    c.poly([[88 + r * 4, ry], [128, ry + 6], [128, ry + 12], [84 + r * 4, ry + 7]], midCh);
    c.poly([[94 + r * 4, ry + 2], [126, ry + 7], [126, ry + 9], [92 + r * 4, ry + 4]], r % 2 === 0 ? rimCyan : dataGlow);
  }
  // Glowing corrupted digital spine/heart core
  c.ellipse(130, 146, 22, 28, [18, 40, 56]);
  c.ellipse(130, 146, 14, 19, rimCyan);
  c.ellipse(130, 146, 7, 10, [225, 255, 255]);

  // Towering demonic horned cyber-skull (center top)
  // Sweeping jagged horns curving upward (matches reference image #3!)
  c.poly([[102, 46], [76, 12], [86, 8], [108, 34], [116, 44]], voidBlk);
  c.poly([[103, 44], [81, 14], [86, 12], [108, 36]], hiCh);
  c.poly([[92, 54], [58, 34], [64, 28], [98, 44]], darkCh);
  c.poly([[92, 52], [65, 35], [68, 32], [96, 45]], rimCyan);

  // Cranium dome
  c.ellipse(130, 60, 34, 32, voidBlk);
  c.ellipse(130, 58, 29, 27, darkCh);
  c.ellipse(130, 48, 22, 14, midCh);
  c.ellipse(130, 43, 14, 6, hiCh);

  // Hollow roaring jaw & razor digital fangs!
  c.poly([[104, 68], [130, 64], [130, 108], [114, 102]], voidBlk);
  c.poly([[109, 74], [130, 72], [130, 100], [117, 94]], [35, 6, 16]);
  // Sharp jagged teeth top & bottom
  for (let t = 0; t < 4; t++) {
    const tx = 111 + t * 5;
    c.poly([[tx, 73], [tx + 4, 73], [tx + 2, 83]], [220, 236, 245]);
    c.poly([[tx + 1, 97], [tx + 4, 97], [tx + 2, 89]], [200, 222, 236]);
  }

  // Piercing glowing crimson eyes!
  c.poly([[106, 56], [122, 62], [118, 69], [105, 63]], eyeRed);
  c.rect(111, 60, 7, 4, eyeHot);

  // Floating fractured server data shards around shoulders
  c.rect(42, 42, 10, 6, rimCyan);
  c.rect(28, 72, 8, 12, midCh);
  c.rect(30, 74, 4, 4, eyeRed);
  c.rect(48, 152, 12, 8, dataGlow);

  c.mirrorFromLeft();
  saveSprite("leviathan_body.png", c);
}

// ---------------------------------------------------------------------------
// 5) DATA LEVIATHAN CLAWED HANDS (86x86 Left & Right)
// ---------------------------------------------------------------------------
function buildLeviathanClaws() {
  const c = new PixelCanvas(86, 86);
  const voidBlk = [10, 14, 22];
  const darkCh = [26, 36, 52];
  const midCh = [54, 74, 96];
  const hiCh = [94, 124, 148];
  const cyan = [0, 240, 212];
  const red = [255, 42, 74];

  // Armored cable-wrapped palm
  c.ellipse(42, 34, 24, 22, voidBlk);
  c.ellipse(42, 34, 20, 18, darkCh);
  c.ellipse(42, 30, 15, 11, midCh);
  c.rect(32, 24, 20, 4, cyan);
  c.circle(42, 36, 6, red);
  c.circle(42, 36, 3, [255, 225, 230]);

  // 4 razor-sharp curved metallic claws reaching downward!
  const fingers = [
    [22, 40, 12, 78],
    [34, 46, 28, 84],
    [48, 46, 50, 84],
    [60, 40, 70, 76],
  ];
  for (const [x0, y0, x1, y1] of fingers) {
    c.line(x0, y0, x1, y1, 9, voidBlk);
    c.line(x0, y0, x1, y1, 5, midCh);
    c.line(x0, y0, (x0 + x1) * 0.5, (y0 + y1) * 0.5, 3, hiCh);
    c.line((x0 + x1) * 0.5, (y0 + y1) * 0.5, x1, y1, 2, cyan);
  }
  saveSprite("leviathan_claw_l.png", c);

  const cr = new PixelCanvas(86, 86);
  for (let y = 0; y < 86; y++) {
    for (let x = 0; x < 86; x++) {
      const si = (y * 86 + x) * 4;
      const di = (y * 86 + (85 - x)) * 4;
      cr.buf[di] = c.buf[si];
      cr.buf[di + 1] = c.buf[si + 1];
      cr.buf[di + 2] = c.buf[si + 2];
      cr.buf[di + 3] = c.buf[si + 3];
    }
  }
  saveSprite("leviathan_claw_r.png", cr);
}

buildTrainLocomotive();
buildTrainCar();
buildServerRack();
buildLeviathanBody();
buildLeviathanClaws();
console.log("All V5 Data Underground sprites generated successfully!");
