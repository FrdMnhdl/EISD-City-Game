import { GoogleGenAI } from "@google/genai";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const RAW_DIR = path.join(ROOT, "assets-source/pilot/leviathan/raw");

const STYLE_ANCHOR = [
  "Crisp 2D cyberpunk pixel-art boss sprite for a dark neon side-scrolling action platformer game.",
  "16-bit/32-bit arcade boss style with clean pixel clusters, strong dark navy #0A0E18 1px outer silhouette outline, zero anti-aliased blur, zero photorealistic 3D rendering.",
  "Locked color palette: obsidian server metal #0A0E18 and #141D2B, steel cable highlights #3A4F6A and #6E87A8, glowing electric cyan #00F0C8 digital energy core, menacing crimson red #FF2848 eyes and error sparks.",
  "Framing and background: single centered full-body boss monster, front-facing / slight 3/4 view, generous empty margin around all edges so nothing is cropped, hovering cleanly on a completely flat, uniform, solid chroma-key bright green #00FF00 background with ZERO shadows, ZERO floor, ZERO background scenery, ZERO text, ZERO frames, ZERO grid, ZERO checkerboard."
].join(" ");

const PROMPTS = {
  idle: [
    STYLE_ANCHOR,
    'Subject: Colossal digital horror boss "Data Leviathan" formed from dark corrupted server-rack armor, jagged horned cyber-skull head with glowing crimson #FF2848 eyes and sharp metallic jaw, dark ribcage torso housing a glowing electric-cyan #00F0C8 unstable data core, two huge muscular clawed arms woven from heavy server cables, and writhing black cable tendrils behind its shoulders.',
    "Pose: Menacing idle hover stance facing forward, claws poised outward cleanly inside the frame."
  ].join(" "),

  attack: [
    STYLE_ANCHOR,
    "Keep the EXACT same Data Leviathan monster design, pixel-art style, proportions, color palette, and flat solid #00FF00 background from the reference image.",
    "Change ONLY the pose to an intense ATTACK pose: body leaning forward aggressively, horned jaw roaring wide open, crimson #FF2848 eyes flaring bright, both massive clawed cable hands raised high and crackling with electric cyan #00F0C8 and crimson #FF2848 digital lightning arcs ready to slam down, background cables whipping outward.",
    "Keep the entire monster and claws inside the frame with solid #00FF00 green margin around all sides."
  ].join(" "),

  hurt: [
    STYLE_ANCHOR,
    "Keep the EXACT same Data Leviathan monster design, pixel-art style, proportions, color palette, and flat solid #00FF00 background from the reference image.",
    "Change ONLY the pose to a HURT / HIT-RECOIL pose: jolting backward in pain, horned head thrown back with flickering unstable crimson eyes, bright electric-cyan #00F0C8 and white glitch fractures bursting across its server-metal chest core, clawed hands recoiling inward defensively, frayed cables snapping with sparks.",
    "Keep the entire monster and claws inside the frame with solid #00FF00 green margin around all sides."
  ].join(" "),

  defeated: [
    STYLE_ANCHOR,
    "Keep the EXACT same Data Leviathan monster design, pixel-art style, proportions, color palette, and flat solid #00FF00 background from the reference image.",
    "Change ONLY the pose to a DEFEATED / DISSOLVING pose: monster slumped low near the bottom of the center area, horned head bowed with extinguished dim eyes, cracked server-metal torso breaking apart and dissolving upward into floating electric-cyan #00F0C8 pixel shards, massive cable arms collapsed limply downward.",
    "Keep the entire sprite inside the frame with solid #00FF00 green margin around all sides."
  ].join(" ")
};

function parseArgs(argv) {
  const opts = {
    step: null,
    only: null,
    model: "gemini-nano-banana-2.1"
  };
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === "--step" && i + 1 < argv.length) opts.step = argv[++i];
    else if (arg === "--only" && i + 1 < argv.length) opts.only = argv[++i];
    else if (arg === "--model" && i + 1 < argv.length) opts.model = argv[++i];
  }
  return opts;
}

function loadApiKey() {
  let key = (process.env.GEMINI_API_KEY || "").trim();
  if (!key && process.platform === "win32") {
    try {
      key = execFileSync(
        "powershell",
        ["-NoProfile", "-Command", "[Environment]::GetEnvironmentVariable('GEMINI_API_KEY','User')"],
        { encoding: "utf8" }
      ).trim();
    } catch {
      key = "";
    }
  }
  if (!key) {
    console.error("GEMINI_API_KEY is not set in process or User env");
    process.exit(1);
  }
  return key;
}

function extractErrorInfo(err) {
  const status = err?.status ?? err?.statusCode ?? err?.response?.status ?? "unknown";
  const code = err?.code ?? err?.error?.code ?? "unknown";
  const message = err?.message ?? String(err);
  return { status, code, message };
}

async function generateState(ai, model, state, seedBuffer = null) {
  const prompt = PROMPTS[state];
  if (!prompt) {
    throw new Error(`Unknown state: ${state}`);
  }

  const seedMime =
    seedBuffer && seedBuffer[0] === 0x89 && seedBuffer[1] === 0x50
      ? "image/png"
      : "image/jpeg";

  const input =
    state === "idle"
      ? prompt
      : [
          { type: "text", text: prompt },
          {
            type: "image",
            mime_type: seedMime,
            data: seedBuffer.toString("base64")
          }
        ];

  console.log(`Generating state '${state}' using model '${model}'...`);
  const interaction = await ai.interactions.create({
    model,
    input,
    response_format: {
      type: "image",
      aspect_ratio: "1:1",
      image_size: "1K"
    }
  });

  const generatedImage = interaction?.output_image;
  if (!generatedImage || !generatedImage.data) {
    const keys = interaction ? Object.keys(interaction) : [];
    const outputSummary = Array.isArray(interaction?.outputs)
      ? interaction.outputs.map((o) => ({
          type: o?.type,
          text: typeof o?.text === "string" ? o.text.slice(0, 200) : undefined
        }))
      : undefined;
    console.error(
      `Missing output_image for '${state}'. Interaction keys=${JSON.stringify(keys)}, outputs=${JSON.stringify(outputSummary)}`
    );
    process.exit(1);
  }

  fs.mkdirSync(RAW_DIR, { recursive: true });
  const outPath = path.join(RAW_DIR, `leviathan_${state}_raw.png`);
  const buffer = Buffer.from(generatedImage.data, "base64");
  fs.writeFileSync(outPath, buffer);
  console.log(`Saved ${outPath} (${buffer.length} bytes, mime=${generatedImage.mime_type || "image/png"})`);
  return outPath;
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  let states = [];
  if (opts.only) {
    if (!PROMPTS[opts.only]) {
      console.error(`Invalid --only state '${opts.only}'. Expected idle|attack|hurt|defeated.`);
      process.exit(1);
    }
    states = [opts.only];
  } else if (opts.step === "seed") {
    states = ["idle"];
  } else if (opts.step === "states") {
    states = ["attack", "hurt", "defeated"];
  } else {
    console.error("Specify --step seed, --step states, or --only <state>");
    process.exit(1);
  }

  const apiKey = loadApiKey();
  const ai = new GoogleGenAI({ apiKey });

  let seedBuffer = null;
  if (states.some((s) => s !== "idle")) {
    const seedPath = path.join(RAW_DIR, "leviathan_idle_raw.png");
    if (!fs.existsSync(seedPath)) {
      console.error(`Seed image missing: ${seedPath}. Run --step seed first.`);
      process.exit(1);
    }
    seedBuffer = fs.readFileSync(seedPath);
  }

  try {
    for (const state of states) {
      await generateState(ai, opts.model, state, seedBuffer);
    }
  } catch (err) {
    const info = extractErrorInfo(err);
    console.error(
      `Gemini API error: status=${info.status}, code=${info.code}, message=${info.message}`
    );
    process.exit(1);
  }
}

await main();
