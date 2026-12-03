import type { AudioSettings, GameResultRecord, PlayerSessionConfig } from "../types/game";

const AUDIO_KEY = "eisd_city_audio_settings_v1";
const SESSION_KEY = "eisd_city_active_session_v1";
const LAST_RESULT_KEY = "eisd_city_last_result_v1";

export function loadAudioSettings(): AudioSettings {
  try {
    const raw = localStorage.getItem(AUDIO_KEY);
    if (!raw) return { musicVolume: 0.75, sfxVolume: 0.85 };
    const p = JSON.parse(raw);
    return {
      musicVolume: typeof p.musicVolume === "number" ? Math.min(1, Math.max(0, p.musicVolume)) : 0.75,
      sfxVolume: typeof p.sfxVolume === "number" ? Math.min(1, Math.max(0, p.sfxVolume)) : 0.85,
    };
  } catch {
    return { musicVolume: 0.75, sfxVolume: 0.85 };
  }
}

export function saveAudioSettings(settings: AudioSettings): void {
  localStorage.setItem(AUDIO_KEY, JSON.stringify(settings));
}

export function saveActiveSession(cfg: PlayerSessionConfig): void {
  sessionStorage.setItem(SESSION_KEY, JSON.stringify(cfg));
}

export function loadActiveSession(): PlayerSessionConfig | null {
  try {
    const raw = sessionStorage.getItem(SESSION_KEY);
    if (!raw) return null;
    const p = JSON.parse(raw) as Partial<PlayerSessionConfig>;
    if (!p.playerName || !p.sessionId) return null;
    return {
      playerName: p.playerName,
      sessionId: p.sessionId,
      characterGender: p.characterGender === "female" ? "female" : "male",
    };
  } catch {
    return null;
  }
}

export function saveLastResult(result: GameResultRecord, submissionMessage: string, mode: "supabase" | "local_fallback"): void {
  sessionStorage.setItem(
    LAST_RESULT_KEY,
    JSON.stringify({ result, submissionMessage, mode })
  );
}

export function loadLastResult(): {
  result: GameResultRecord;
  submissionMessage: string;
  mode: "supabase" | "local_fallback";
} | null {
  try {
    const raw = sessionStorage.getItem(LAST_RESULT_KEY);
    if (!raw) return null;
    return JSON.parse(raw);
  } catch {
    return null;
  }
}
