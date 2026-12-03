import React, { useMemo } from "react";
import { useNavigate } from "react-router-dom";
import { generateSessionId } from "../services/leaderboardService";
import { loadActiveSession, loadLastResult, saveActiveSession } from "../services/sessionStore";

export const ResultPage: React.FC = () => {
  const navigate = useNavigate();
  const saved = useMemo(() => loadLastResult(), []);

  if (!saved) {
    return (
      <div className="screen-shell restored-bg">
        <div className="bg-vignette" />
        <main className="result-card">
          <h1 className="result-title">Belum Ada Hasil Sesi</h1>
          <p className="result-sub">Mulai permainan terlebih dahulu untuk memulihkan EISD City.</p>
          <div className="result-actions">
            <button type="button" className="btn-primary" onClick={() => navigate("/")}>
              Menu Utama
            </button>
            <button type="button" className="btn-secondary" onClick={() => navigate("/leaderboard")}>
              Papan Peringkat
            </button>
          </div>
        </main>
      </div>
    );
  }

  const { result, submissionMessage, mode } = saved;

  const handlePlayAgain = () => {
    const prev = loadActiveSession();
    saveActiveSession({
      playerName: result.player_name,
      sessionId: generateSessionId(),
      characterGender: prev?.characterGender === "female" ? "female" : "male",
    });
    navigate("/play");
  };

  return (
    <div className="screen-shell restored-bg">
      <div className="bg-vignette" />
      <main className="result-card">
        <div className="eyebrow-chip success-chip">PEMULIHAN SISTEM BERHASIL</div>
        <h1 className="result-title">{result.player_name}</h1>
        <p className="result-sub">
          Status:{" "}
          <strong>
            {result.completion_status === "completed" ? "EISD City Pulih" : "Belum Selesai"}
          </strong>
        </p>

        <div className="score-hero">
          <span className="score-hero-label">SKOR AKHIR</span>
          <span className="score-hero-value">
            {result.total_score} <small>/ 900</small>
          </span>
        </div>

        <div className="stats-grid">
          <div className="stat-tile">
            <span>Jawaban Benar</span>
            <strong className="text-green">
              {result.correct_answers} / {result.total_questions}
            </strong>
          </div>
          <div className="stat-tile">
            <span>Jawaban Salah</span>
            <strong className="text-red">{result.wrong_answers}</strong>
          </div>
          <div className="stat-tile">
            <span>Benar Pertama</span>
            <strong className="text-cyan">{result.first_try_correct}</strong>
          </div>
        </div>

        <div className={`sync-badge ${mode === "supabase" ? "sync-live" : "sync-local"}`}>
          {submissionMessage}
        </div>

        <div className="result-actions">
          <button type="button" className="btn-primary" onClick={() => navigate("/leaderboard")}>
            Papan Peringkat
          </button>
          <button type="button" className="btn-secondary" onClick={handlePlayAgain}>
            Main Lagi
          </button>
          <button type="button" className="btn-secondary" onClick={() => navigate("/")}>
            Menu Utama
          </button>
        </div>
      </main>
    </div>
  );
};
