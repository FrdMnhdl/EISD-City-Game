import React, { useEffect, useMemo, useRef, useState } from "react";
import { useNavigate } from "react-router-dom";
import { submitGameResult } from "../services/leaderboardService";
import { loadActiveSession, loadAudioSettings, saveLastResult } from "../services/sessionStore";
import type { GameResultRecord } from "../types/game";
import {
  enterLandscapeFullscreen,
  isMobileLandscapeFullscreenReady,
  isMobileTouchDevice,
} from "../utils/mobileViewport";

export const PlayPage: React.FC = () => {
  const navigate = useNavigate();
  const iframeRef = useRef<HTMLIFrameElement | null>(null);
  const completedRef = useRef(false);

  const session = useMemo(() => loadActiveSession(), []);
  const audio = useMemo(() => loadAudioSettings(), []);

  const [godotReady, setGodotReady] = useState(false);
  const [statusText, setStatusText] = useState("Memuat EISD City...");
  const isMobile = useMemo(() => isMobileTouchDevice(), []);
  const [needsLandscapeGate, setNeedsLandscapeGate] = useState(() => !isMobileLandscapeFullscreenReady());
  const [switchingLandscape, setSwitchingLandscape] = useState(false);

  useEffect(() => {
    if (!session) {
      navigate("/", { replace: true });
      return;
    }

    const checkOrientationAndFullscreen = () => {
      setNeedsLandscapeGate(!isMobileLandscapeFullscreenReady());
    };
    checkOrientationAndFullscreen();
    window.addEventListener("resize", checkOrientationAndFullscreen);
    window.addEventListener("orientationchange", checkOrientationAndFullscreen);
    document.addEventListener("fullscreenchange", checkOrientationAndFullscreen);
    document.addEventListener("webkitfullscreenchange", checkOrientationAndFullscreen);

    const handleBridgeMessage = async (ev: MessageEvent) => {
      const msg = ev.data;
      if (!msg || typeof msg !== "object" || msg.source !== "eisd_godot") return;

      switch (msg.type) {
        case "GODOT_READY":
          setGodotReady(true);
          if (iframeRef.current?.contentWindow) {
            iframeRef.current.contentWindow.postMessage(
              {
                source: "eisd_host",
                type: "SET_PLAYER_CONFIG",
                payload: {
                  playerName: session.playerName,
                  characterGender: session.characterGender,
                  sessionId: session.sessionId,
                },
              },
              "*"
            );
            iframeRef.current.contentWindow.postMessage(
              {
                source: "eisd_host",
                type: "SET_AUDIO",
                payload: audio,
              },
              "*"
            );
          }
          break;

        case "AREA_CHANGED":
          if (msg.payload?.area_title) {
            setStatusText(`Area aktif: ${String(msg.payload.area_title)}`);
          }
          break;

        case "REQUEST_MAIN_MENU":
          navigate("/", { replace: true });
          break;

        case "GAME_COMPLETED": {
          if (completedRef.current) return;
          completedRef.current = true;
          const payload = msg.payload as GameResultRecord;
          const normalized: GameResultRecord = {
            session_id: payload.session_id || session.sessionId,
            player_name: payload.player_name || session.playerName,
            total_score: Number(payload.total_score ?? 0),
            correct_answers: Number(payload.correct_answers ?? 0),
            wrong_answers: Number(payload.wrong_answers ?? 0),
            first_try_correct: Number(payload.first_try_correct ?? 0),
            total_questions: 9,
            completed_areas: Array.isArray(payload.completed_areas) ? payload.completed_areas : [],
            duration_seconds: Number(payload.duration_seconds ?? 0),
            completion_status: payload.completion_status === "incomplete" ? "incomplete" : "completed",
          };
          const res = await submitGameResult(normalized);
          saveLastResult(normalized, res.message, res.mode);
          navigate("/result", { replace: true });
          break;
        }
      }
    };

    window.addEventListener("message", handleBridgeMessage);
    return () => {
      window.removeEventListener("resize", checkOrientationAndFullscreen);
      window.removeEventListener("orientationchange", checkOrientationAndFullscreen);
      document.removeEventListener("fullscreenchange", checkOrientationAndFullscreen);
      document.removeEventListener("webkitfullscreenchange", checkOrientationAndFullscreen);
      window.removeEventListener("message", handleBridgeMessage);
    };
  }, [audio, isMobile, navigate, session]);

  if (!session) return null;

  const gameUrl = `/game/index.html?player=${encodeURIComponent(
    session.playerName
  )}&gender=${encodeURIComponent(session.characterGender)}&session=${encodeURIComponent(
    session.sessionId
  )}&music=${audio.musicVolume}&sfx=${audio.sfxVolume}&touch=${isMobile ? "1" : "0"}`;

  const handleSwitchToLandscape = async () => {
    setSwitchingLandscape(true);
    await enterLandscapeFullscreen();
    window.setTimeout(() => {
      setNeedsLandscapeGate(!isMobileLandscapeFullscreenReady());
      setSwitchingLandscape(false);
    }, 150);
  };

  return (
    <div className="play-viewport">
      <iframe
        ref={iframeRef}
        src={gameUrl}
        title="CODE IN CONTEXT — EISD CITY: SYSTEM RECOVERY"
        className="godot-frame"
        allow="autoplay; fullscreen"
        allowFullScreen
      />

      {!godotReady && (
        <div className="loading-overlay">
          <div className="loading-box">
            <div className="spinner-ring" />
            <h2>CODE IN CONTEXT</h2>
            <p>{statusText}</p>
            <span className="loading-sub">Agen: {session.playerName}</span>
          </div>
        </div>
      )}

      {needsLandscapeGate && (
        <div className="portrait-overlay">
          <div className="portrait-box">
            <h2>Beralih ke Mode Lanskap &amp; Layar Penuh</h2>
            <p>
              Tekan tombol di bawah agar game otomatis masuk ke tampilan lanskap dan layar penuh di ponsel kamu.
            </p>
            <button
              type="button"
              className="btn-primary landscape-cta-btn"
              disabled={switchingLandscape}
              onClick={handleSwitchToLandscape}
            >
              {switchingLandscape ? "MENGATUR LAYAR..." : "BERALIH KE MODE LANDSCAPE"}
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
