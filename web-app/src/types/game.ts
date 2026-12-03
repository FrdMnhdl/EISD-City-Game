export interface GameResultRecord {
  session_id: string;
  player_name: string;
  total_score: number;
  correct_answers: number;
  wrong_answers: number;
  first_try_correct: number;
  total_questions: number;
  completed_areas: string[];
  duration_seconds: number;
  completion_status: "completed" | "incomplete";
  created_at?: string;
}

export interface RankedLeaderboardEntry extends GameResultRecord {
  rank: number;
}

export interface AudioSettings {
  musicVolume: number;
  sfxVolume: number;
}

export type CharacterGender = "male" | "female";

export interface PlayerSessionConfig {
  playerName: string;
  sessionId: string;
  characterGender: CharacterGender;
}
