// Supabase Edge Function: submit-score
// Server-side validation & deduplication by unique session_id
// Service Role Key stays strictly inside server environment variables.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function sanitizePlayerName(raw: unknown): string {
  if (typeof raw !== "string") return "";
  const cleaned = raw
    .trim()
    .replace(/[^a-zA-Z0-9 _.-]/g, "")
    .replace(/\s+/g, " ")
    .slice(0, 20)
    .trim();
  return cleaned;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Metode tidak didukung" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const body = await req.json();
    const session_id = typeof body.session_id === "string" ? body.session_id.trim() : "";
    const player_name = sanitizePlayerName(body.player_name);
    const total_score = Number(body.total_score);
    const correct_answers = Number(body.correct_answers);
    const wrong_answers = Number(body.wrong_answers);
    const first_try_correct = Number(body.first_try_correct);
    const total_questions = Number(body.total_questions ?? 9);
    const duration_seconds = Math.max(0, Math.round(Number(body.duration_seconds ?? 0)));
    const completion_status = body.completion_status === "incomplete" ? "incomplete" : "completed";
    const allowedAreas = new Set(["neon_district", "data_underground", "system_core"]);
    const completed_areas = Array.isArray(body.completed_areas)
      ? body.completed_areas.filter((a: unknown) => typeof a === "string" && allowedAreas.has(a))
      : [];

    if (session_id.length < 8 || session_id.length > 80) {
      return new Response(JSON.stringify({ error: "ID sesi tidak valid" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (player_name.length < 2 || player_name.length > 20) {
      return new Response(JSON.stringify({ error: "Nama peserta harus 2–20 karakter" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (
      !Number.isInteger(total_score) ||
      total_score < 0 ||
      total_score > 900 ||
      !Number.isInteger(correct_answers) ||
      correct_answers < 0 ||
      correct_answers > 9 ||
      !Number.isInteger(wrong_answers) ||
      wrong_answers < 0 ||
      !Number.isInteger(first_try_correct) ||
      first_try_correct < 0 ||
      first_try_correct > correct_answers ||
      total_questions !== 9 ||
      total_score > correct_answers * 100
    ) {
      return new Response(JSON.stringify({ error: "Validasi skor gagal" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(JSON.stringify({ error: "Konfigurasi server Supabase belum lengkap" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // Idempotent duplicate check by unique session_id
    const { data: existing } = await admin
      .from("game_results")
      .select("*")
      .eq("session_id", session_id)
      .maybeSingle();

    if (existing) {
      return new Response(
        JSON.stringify({ status: "duplicate_ignored", record: existing }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const { data, error } = await admin
      .from("game_results")
      .insert({
        session_id,
        player_name,
        total_score,
        correct_answers,
        wrong_answers,
        first_try_correct,
        total_questions,
        completed_areas,
        duration_seconds,
        completion_status,
      })
      .select()
      .single();

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ status: "saved", record: data }), {
      status: 201,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
