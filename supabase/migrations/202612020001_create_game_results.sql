-- CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY
-- Database migration: shared participant results & leaderboard

CREATE TABLE IF NOT EXISTS public.game_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id TEXT NOT NULL UNIQUE,
  player_name TEXT NOT NULL CHECK (char_length(trim(player_name)) BETWEEN 2 AND 20),
  total_score INTEGER NOT NULL CHECK (total_score BETWEEN 0 AND 900),
  correct_answers INTEGER NOT NULL CHECK (correct_answers BETWEEN 0 AND 9),
  wrong_answers INTEGER NOT NULL CHECK (wrong_answers >= 0),
  first_try_correct INTEGER NOT NULL CHECK (first_try_correct BETWEEN 0 AND 9 AND first_try_correct <= correct_answers),
  total_questions INTEGER NOT NULL DEFAULT 9 CHECK (total_questions = 9),
  completed_areas TEXT[] NOT NULL DEFAULT '{}',
  duration_seconds INTEGER NOT NULL CHECK (duration_seconds >= 0),
  completion_status TEXT NOT NULL DEFAULT 'completed' CHECK (completion_status IN ('completed', 'incomplete')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Ranking index: score DESC, first_try_correct DESC (time is NOT a tie-breaker)
CREATE INDEX IF NOT EXISTS idx_game_results_leaderboard
  ON public.game_results (total_score DESC, first_try_correct DESC, created_at ASC);

ALTER TABLE public.game_results ENABLE ROW LEVEL SECURITY;

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT SELECT ON public.game_results TO anon, authenticated;
GRANT ALL PRIVILEGES ON public.game_results TO service_role;

-- Public read access for leaderboard display
DROP POLICY IF EXISTS "Public leaderboard read" ON public.game_results;
CREATE POLICY "Public leaderboard read"
  ON public.game_results
  FOR SELECT
  TO anon, authenticated
  USING (true);

-- Inserts are performed exclusively by the server-side submit-score Edge Function
-- using the Service Role Key (never exposed in browser code).
