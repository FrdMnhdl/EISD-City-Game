import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { GameResultRecord, RankedLeaderboardEntry } from "../types/game";

const SUPABASE_URL = (import.meta.env.VITE_SUPABASE_URL as string | undefined)?.trim() ?? "";
const SUPABASE_ANON_KEY = (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined)?.trim() ?? "";

const LOCAL_STORAGE_KEY = "eisd_city_local_leaderboard_v1";

let supabaseClient: SupabaseClient | null = null;

export function isSupabaseConfigured(): boolean {
  return Boolean(SUPABASE_URL && SUPABASE_ANON_KEY);
}

function getSupabase(): SupabaseClient | null {
  if (!isSupabaseConfigured()) return null;
  if (!supabaseClient) {
    supabaseClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  }
  return supabaseClient;
}

export function sanitizePlayerName(raw: string): string {
  const cleaned = raw
    .trim()
    .replace(/[^a-zA-Z0-9 _.-]/g, "")
    .replace(/\s+/g, " ")
    .slice(0, 20)
    .trim();
  return cleaned;
}

export function generateSessionId(): string {
  const randomPart =
    typeof crypto !== "undefined" && typeof crypto.randomUUID === "function"
      ? crypto.randomUUID()
      : `${Date.now()}-${Math.random().toString(36).slice(2, 12)}`;
  return `eisd-${randomPart}`;
}

/**
 * Ranking rules (Part 15):
 * 1. Sort by total_score DESC
 * 2. Tie-breaker: first_try_correct DESC
 * 3. Completion time is NEVER used as a tie-breaker
 * 4. Unresolved ties share the exact same rank number
 */
export function rankLeaderboardEntries(records: GameResultRecord[]): RankedLeaderboardEntry[] {
  const sorted = [...records].sort((a, b) => {
    if (b.total_score !== a.total_score) return b.total_score - a.total_score;
    if (b.first_try_correct !== a.first_try_correct) {
      return b.first_try_correct - a.first_try_correct;
    }
    return a.player_name.localeCompare(b.player_name, "id");
  });

  const ranked: RankedLeaderboardEntry[] = [];
  for (let i = 0; i < sorted.length; i++) {
    const cur = sorted[i];
    let rank = i + 1;
    if (i > 0) {
      const prev = ranked[i - 1];
      if (
        prev.total_score === cur.total_score &&
        prev.first_try_correct === cur.first_try_correct
      ) {
        rank = prev.rank;
      }
    }
    ranked.push({ ...cur, rank });
  }
  return ranked;
}

function readLocalRecords(): GameResultRecord[] {
  try {
    const raw = localStorage.getItem(LOCAL_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as GameResultRecord[]) : [];
  } catch {
    return [];
  }
}

function saveLocalRecord(record: GameResultRecord): GameResultRecord {
  const list = readLocalRecords();
  const exists = list.find((r) => r.session_id === record.session_id);
  if (exists) return exists;
  const enriched: GameResultRecord = {
    ...record,
    created_at: record.created_at ?? new Date().toISOString(),
  };
  list.push(enriched);
  localStorage.setItem(LOCAL_STORAGE_KEY, JSON.stringify(list));
  return enriched;
}

export async function submitGameResult(record: GameResultRecord): Promise<{
  mode: "supabase" | "local_fallback";
  saved: boolean;
  message: string;
}> {
  const safeRecord: GameResultRecord = {
    ...record,
    player_name: sanitizePlayerName(record.player_name) || "Peserta",
    total_score: Math.max(0, Math.min(900, Math.round(record.total_score))),
    correct_answers: Math.max(0, Math.min(9, Math.round(record.correct_answers))),
    wrong_answers: Math.max(0, Math.round(record.wrong_answers)),
    first_try_correct: Math.max(0, Math.min(9, Math.round(record.first_try_correct))),
    total_questions: 9,
  };

  // Always mirror locally so Result Screen & offline development remain reliable
  saveLocalRecord(safeRecord);

  const client = getSupabase();
  if (!client) {
    return {
      mode: "local_fallback",
      saved: true,
      message: "Tersimpan di papan peringkat lokal (Mode Pengembangan — Supabase belum dikonfigurasi).",
    };
  }

  try {
    // Submit through server-side Edge Function (service role key stays server-side)
    const { data, error } = await client.functions.invoke("submit-score", {
      body: safeRecord,
    });
    if (error) {
      throw error;
    }
    if (data?.error) {
      throw new Error(String(data.error));
    }
    return {
      mode: "supabase",
      saved: true,
      message: "Hasil berhasil disimpan ke papan peringkat bersama Supabase.",
    };
  } catch (err) {
    console.warn("Gagal mengirim ke Edge Function Supabase, menggunakan fallback lokal:", err);
    return {
      mode: "local_fallback",
      saved: true,
      message: "Koneksi Supabase sedang tidak tersedia; hasil tersimpan di papan peringkat lokal.",
    };
  }
}

export async function fetchLeaderboard(limit = 10): Promise<{
  mode: "supabase" | "local_fallback";
  entries: RankedLeaderboardEntry[];
}> {
  const client = getSupabase();
  if (!client) {
    const local = readLocalRecords();
    return {
      mode: "local_fallback",
      entries: rankLeaderboardEntries(local).slice(0, limit),
    };
  }

  try {
    const { data, error } = await client
      .from("game_results")
      .select(
        "session_id, player_name, total_score, correct_answers, wrong_answers, first_try_correct, total_questions, completed_areas, duration_seconds, completion_status, created_at"
      )
      .order("total_score", { ascending: false })
      .order("first_try_correct", { ascending: false })
      .limit(50);

    if (error || !data) {
      throw error ?? new Error("Data kosong");
    }

    return {
      mode: "supabase",
      entries: rankLeaderboardEntries(data as GameResultRecord[]).slice(0, limit),
    };
  } catch (err) {
    console.warn("Gagal memuat papan peringkat Supabase, beralih ke fallback lokal:", err);
    const local = readLocalRecords();
    return {
      mode: "local_fallback",
      entries: rankLeaderboardEntries(local).slice(0, limit),
    };
  }
}
