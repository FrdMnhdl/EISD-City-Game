import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const SRC_DIR = path.join(ROOT, "assets-source/audio/sfx");
const GODOT_DIR = path.join(ROOT, "godot-game/assets/audio/sfx");
fs.mkdirSync(SRC_DIR, { recursive: true });
fs.mkdirSync(GODOT_DIR, { recursive: true });

const SR = 44100;

function writeWav(name, samples) {
  const numSamples = samples.length;
  const buf = Buffer.alloc(44 + numSamples * 2);
  buf.write("RIFF", 0);
  buf.writeUInt32LE(36 + numSamples * 2, 4);
  buf.write("WAVE", 8);
  buf.write("fmt ", 12);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20); // PCM
  buf.writeUInt16LE(1, 22); // Mono
  buf.writeUInt32LE(SR, 24);
  buf.writeUInt32LE(SR * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write("data", 36);
  buf.writeUInt32LE(numSamples * 2, 40);
  for (let i = 0; i < numSamples; i++) {
    const clamped = Math.max(-0.98, Math.min(0.98, samples[i]));
    buf.writeInt16LE(Math.round(clamped * 32767), 44 + i * 2);
  }
  fs.writeFileSync(path.join(SRC_DIR, `${name}.wav`), buf);
  fs.writeFileSync(path.join(GODOT_DIR, `${name}.wav`), buf);
}

function synth(durationSec, fn) {
  const n = Math.floor(SR * durationSec);
  const arr = new Float32Array(n);
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const p = t / durationSec;
    arr[i] = fn(t, p, i);
  }
  return arr;
}

let seed = 1337;
function rand() {
  seed = (seed * 16807) % 2147483647;
  return (seed / 2147483647) * 2 - 1;
}

// 1. Jump (crisp cybernetic upward sweep)
writeWav("sfx_jump", synth(0.18, (t, p) => {
  const f = 220 + p * 460;
  const env = Math.sin(p * Math.PI) * (1 - p * 0.4);
  return (Math.sin(2 * Math.PI * f * t) * 0.55 + Math.sin(4 * Math.PI * f * t) * 0.2) * env * 0.45;
}));

// 2. Land (subtle thud)
writeWav("sfx_land", synth(0.11, (t, p) => {
  const env = Math.pow(1 - p, 2.2);
  const f = 140 * (1 - p * 0.55);
  return (Math.sin(2 * Math.PI * f * t) * 0.7 + rand() * 0.25) * env * 0.35;
}));

// 3. UI Click (clean futuristic blip)
writeWav("sfx_ui_click", synth(0.06, (t, p) => {
  const env = Math.pow(1 - p, 1.8);
  return (Math.sin(2 * Math.PI * 1040 * t) * 0.6 + Math.sin(2 * Math.PI * 1560 * t) * 0.3) * env * 0.3;
}));

// 4. Quiz Open (hologram terminal chime)
writeWav("sfx_quiz_open", synth(0.32, (t, p) => {
  const f = p < 0.45 ? 523.25 : 783.99;
  const env = Math.sin(p * Math.PI) * 0.85;
  return (Math.sin(2 * Math.PI * f * t) * 0.65 + Math.sin(2 * Math.PI * f * 2 * t) * 0.18) * env * 0.38;
}));

// 5. Quiz Correct (triumphant 3-note cyan arpeggio)
writeWav("sfx_quiz_correct", synth(0.48, (t, p) => {
  const notes = [523.25, 659.25, 1046.5];
  const idx = Math.min(2, Math.floor(p * 3));
  const localP = (p * 3) - idx;
  const env = Math.pow(1 - localP * 0.7, 1.3) * (1 - p * 0.25);
  const f = notes[idx];
  return (Math.sin(2 * Math.PI * f * t) * 0.6 + Math.sin(2 * Math.PI * f * 1.5 * t) * 0.2) * env * 0.48;
}));

// 6. Quiz Wrong (firm low cybernetic error buzz)
writeWav("sfx_quiz_wrong", synth(0.34, (t, p) => {
  const f = p < 0.5 ? 210 : 155;
  const env = (1 - p * 0.65);
  const sq = Math.tanh(Math.sin(2 * Math.PI * f * t) * 2.5);
  return sq * env * 0.34;
}));

// 7. Alarm (short industrial emergency pulse)
writeWav("sfx_alarm", synth(0.45, (t, p) => {
  const mod = 0.5 + 0.5 * Math.sin(2 * Math.PI * 6 * t);
  const f = 540 + mod * 240;
  const env = Math.sin(p * Math.PI);
  return Math.tanh(Math.sin(2 * Math.PI * f * t) * 1.8) * env * 0.32;
}));

// 8. Laser Warning (charging rising whine)
writeWav("sfx_laser_warn", synth(0.55, (t, p) => {
  const f = 320 + p * 680;
  const pulse = 0.6 + 0.4 * Math.sin(2 * Math.PI * 14 * t);
  return Math.sin(2 * Math.PI * f * t) * pulse * Math.sin(p * Math.PI) * 0.28;
}));

// 9. Laser Fire (heavy energetic beam zap)
writeWav("sfx_laser_fire", synth(0.45, (t, p) => {
  const f = 820 * Math.pow(0.28, p);
  const env = Math.pow(1 - p, 1.1);
  return (Math.tanh(Math.sin(2 * Math.PI * f * t) * 3.0) * 0.55 + rand() * 0.3) * env * 0.4;
}));

// 10. Boss Slam (deep industrial sub-impact + metallic crunch)
writeWav("sfx_boss_slam", synth(0.6, (t, p) => {
  const f = 115 * Math.pow(0.3, p);
  const env = Math.pow(1 - p, 1.7);
  return (Math.sin(2 * Math.PI * f * t) * 0.8 + rand() * 0.42 * Math.pow(1 - p, 2.5)) * env * 0.6;
}));

// 11. Boss Hit / Shield Shatter (dramatic electric crack + power down)
writeWav("sfx_boss_hit", synth(0.65, (t, p) => {
  const f1 = 680 * Math.pow(0.25, p);
  const f2 = 240 + Math.sin(t * 95) * 80;
  const env = Math.pow(1 - p, 1.2);
  return (Math.sin(2 * Math.PI * f1 * t) * 0.45 + Math.tanh(Math.sin(2 * Math.PI * f2 * t) * 2.2) * 0.3 + rand() * 0.3) * env * 0.52;
}));

// 12. Door Open (hydraulic pneumatic slide)
writeWav("sfx_door_open", synth(0.52, (t, p) => {
  const f = 140 + p * 90;
  const env = Math.sin(p * Math.PI);
  return (Math.sin(2 * Math.PI * f * t) * 0.35 + rand() * 0.25) * env * 0.36;
}));

// 13. Capture / Hurt (sharp cybernetic glitch impact)
writeWav("sfx_capture", synth(0.42, (t, p) => {
  const f = 300 * Math.pow(0.32, p);
  const env = Math.pow(1 - p, 1.4);
  return (Math.tanh(Math.sin(2 * Math.PI * f * t) * 3.2) * 0.6 + rand() * 0.35) * env * 0.45;
}));

// 14. Power Up / System Recovery (luminous rising chord)
writeWav("sfx_power_up", synth(0.75, (t, p) => {
  const env = Math.sin(p * Math.PI);
  const c =
    Math.sin(2 * Math.PI * (261.63 * (1 + p * 0.5)) * t) * 0.35 +
    Math.sin(2 * Math.PI * (329.63 * (1 + p * 0.5)) * t) * 0.3 +
    Math.sin(2 * Math.PI * (392.0 * (1 + p * 0.5)) * t) * 0.25 +
    Math.sin(2 * Math.PI * (523.25 * (1 + p * 0.5)) * t) * 0.2;
  return c * env * 0.45;
}));

console.log("Generated 14 crisp WAV SFX files into assets-source/audio/sfx and godot-game/assets/audio/sfx.");
