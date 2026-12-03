import React, { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { fetchLeaderboard } from "../services/leaderboardService";
import type { RankedLeaderboardEntry } from "../types/game";

export const LeaderboardPage: React.FC = () => {
  const navigate = useNavigate();
  const [loading, setLoading] = useState(true);
  const [mode, setMode] = useState<"supabase" | "local_fallback">("local_fallback");
  const [entries, setEntries] = useState<RankedLeaderboardEntry[]>([]);

  const loadData = async () => {
    setLoading(true);
    const res = await fetchLeaderboard(10);
    setMode(res.mode);
    setEntries(res.entries);
    setLoading(false);
  };

  useEffect(() => {
    loadData();
  }, []);

  const podium = entries.slice(0, 3);

  return (
    <div className="screen-shell menu-bg">
      <div className="bg-vignette" />
      <main className="leaderboard-card">
        <div className="lb-header">
          <div>
            <div className="eyebrow-chip">TOP 10 PESERTA</div>
            <h1 className="result-title">PAPAN PERINGKAT</h1>
          </div>
          <div className={`mode-pill ${mode === "supabase" ? "sync-live" : "sync-local"}`}>
            {mode === "supabase"
              ? "Papan Peringkat Bersama (Supabase)"
              : "Mode Lokal (Fallback Pengembangan)"}
          </div>
        </div>

        <p className="lb-rule-note">
          Peringkat ditentukan berdasarkan total skor tertinggi, dengan jumlah benar percobaan pertama sebagai penentu seri.
        </p>

        {loading ? (
          <div className="lb-empty">Memuat papan peringkat...</div>
        ) : entries.length === 0 ? (
          <div className="lb-empty">
            Belum ada hasil peserta yang tercatat. Jadilah yang pertama memulihkan EISD City!
          </div>
        ) : (
          <>
            <section className="podium-grid" aria-label="Podium 3 Besar">
              {podium.map((item, idx) => (
                <div key={item.session_id} className={`podium-card podium-pos-${idx + 1}`}>
                  <div className="podium-rank">#{item.rank}</div>
                  <div className="podium-name">{item.player_name}</div>
                  <div className="podium-score">{item.total_score} poin</div>
                  <div className="podium-meta">
                    Benar: {item.correct_answers}/9 • Pertama: {item.first_try_correct}
                  </div>
                </div>
              ))}
            </section>

            <div className="table-wrap">
              <table className="lb-table">
                <thead>
                  <tr>
                    <th>Peringkat</th>
                    <th>Nama Peserta</th>
                    <th>Total Skor</th>
                    <th>Jawaban Benar</th>
                    <th>Benar Pertama</th>
                  </tr>
                </thead>
                <tbody>
                  {entries.map((row) => (
                    <tr key={row.session_id}>
                      <td className="rank-cell">#{row.rank}</td>
                      <td className="name-cell">{row.player_name}</td>
                      <td className="score-cell">{row.total_score}</td>
                      <td>
                        {row.correct_answers} / {row.total_questions}
                      </td>
                      <td>{row.first_try_correct}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </>
        )}

        <div className="result-actions">
          <button type="button" className="btn-primary" onClick={() => navigate("/")}>
            Menu Utama
          </button>
          <button type="button" className="btn-secondary" onClick={loadData}>
            Muat Ulang
          </button>
        </div>
      </main>
    </div>
  );
};
