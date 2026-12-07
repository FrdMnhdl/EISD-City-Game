import React, { useEffect, useMemo, useRef, useState } from "react";
import { useNavigate } from "react-router-dom";
import { generateSessionId, sanitizePlayerName } from "../services/leaderboardService";
import {
  loadActiveSession,
  loadAudioSettings,
  saveActiveSession,
  saveAudioSettings,
} from "../services/sessionStore";
import type { AudioSettings, CharacterGender } from "../types/game";
import {
  enterLandscapeFullscreen,
  isLandscapeViewport,
  isMobileLandscapeFullscreenReady,
  isMobileTouchDevice,
} from "../utils/mobileViewport";

interface RainDrop {
  x: number;
  y: number;
  len: number;
  speed: number;
  alpha: number;
  tint: string;
}

interface HoverCar {
  x: number;
  yRatio: number;
  speed: number;
  dir: 1 | -1;
  len: number;
  color: string;
}

export const MainMenuPage: React.FC = () => {
  const navigate = useNavigate();
  const prevSession = loadActiveSession();
  const [nameInput, setNameInput] = useState(prevSession?.playerName ?? "");
  const [gender, setGender] = useState<CharacterGender>(prevSession?.characterGender ?? "male");
  const [errorMsg, setErrorMsg] = useState("");
  const [showHowTo, setShowHowTo] = useState(false);
  const [showAudio, setShowAudio] = useState(false);
  const [showLandscapeGate, setShowLandscapeGate] = useState(false);
  const [switchingLandscape, setSwitchingLandscape] = useState(false);
  const [landscapeHint, setLandscapeHint] = useState("");
  const isMobile = useMemo(() => isMobileTouchDevice(), []);
  const [landscapeReady, setLandscapeReady] = useState(() => isMobileLandscapeFullscreenReady());
  const [audioSettings, setAudioSettings] = useState<AudioSettings>(loadAudioSettings);
  const [musicEnabled, setMusicEnabled] = useState(true);
  const bgmRef = useRef<HTMLAudioElement | null>(null);
  const musicEnabledRef = useRef(true);
  const cityCanvasRef = useRef<HTMLCanvasElement | null>(null);

  useEffect(() => {
    musicEnabledRef.current = musicEnabled;
  }, [musicEnabled]);

  useEffect(() => {
    if (!isMobile) return;
    const syncViewport = () => {
      setLandscapeReady(isMobileLandscapeFullscreenReady());
    };
    syncViewport();
    window.addEventListener("resize", syncViewport);
    window.addEventListener("orientationchange", syncViewport);
    document.addEventListener("fullscreenchange", syncViewport);
    document.addEventListener("webkitfullscreenchange", syncViewport);
    return () => {
      window.removeEventListener("resize", syncViewport);
      window.removeEventListener("orientationchange", syncViewport);
      document.removeEventListener("fullscreenchange", syncViewport);
      document.removeEventListener("webkitfullscreenchange", syncViewport);
    };
  }, [isMobile]);

  // Default Menu BGM ON: auto-plays immediately if browser permits, or unlocks instantly on first click/tap/key!
  useEffect(() => {
    const audio = new Audio("/audio/bgm_main_menu.ogg");
    audio.loop = true;
    audio.volume = audioSettings.musicVolume * audioSettings.musicVolume * 0.72;
    bgmRef.current = audio;

    const tryStart = () => {
      if (!musicEnabledRef.current || !bgmRef.current) return;
      if (audioSettings.musicVolume <= 0.01) return;
      if (!bgmRef.current.paused) return;
      bgmRef.current.play().catch(() => {
        // Browser autoplay policy waiting for first interaction
      });
    };

    tryStart();

    const unlockOnGesture = () => {
      tryStart();
    };
    window.addEventListener("pointerdown", unlockOnGesture, { passive: true });
    window.addEventListener("keydown", unlockOnGesture, { passive: true });

    return () => {
      window.removeEventListener("pointerdown", unlockOnGesture);
      window.removeEventListener("keydown", unlockOnGesture);
      audio.pause();
      audio.src = "";
      bgmRef.current = null;
    };
  }, []);

  useEffect(() => {
    saveAudioSettings(audioSettings);
    if (bgmRef.current) {
      bgmRef.current.volume = audioSettings.musicVolume * audioSettings.musicVolume * 0.72;
      if (audioSettings.musicVolume <= 0.01) {
        bgmRef.current.pause();
      } else if (musicEnabled && bgmRef.current.paused) {
        bgmRef.current.play().catch(() => {});
      }
    }
  }, [audioSettings, musicEnabled]);

  // Living Animated Cyberpunk Skyline Canvas: Searchlights + Flying Hover-Cars + Neon Rain + Distant Lightning
  useEffect(() => {
    const canvas = cityCanvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    let animId = 0;
    let time = 0;
    let flashAlpha = 0;
    let nextFlash = 4.5;
    const drops: RainDrop[] = [];
    const cars: HoverCar[] = [];

    const resize = () => {
      canvas.width = window.innerWidth;
      canvas.height = window.innerHeight;
    };
    resize();
    window.addEventListener("resize", resize);

    for (let i = 0; i < 95; i++) {
      drops.push({
        x: Math.random() * canvas.width,
        y: Math.random() * canvas.height,
        len: 14 + Math.random() * 22,
        speed: 8 + Math.random() * 10,
        alpha: 0.14 + Math.random() * 0.26,
        tint: i % 5 === 0 ? "255, 68, 150" : "0, 240, 200",
      });
    }

    const carPalette = ["#00f0c8", "#ff3385", "#ffb347", "#4ad8ff"];
    for (let i = 0; i < 14; i++) {
      const dir: 1 | -1 = i % 2 === 0 ? 1 : -1;
      cars.push({
        x: Math.random() * canvas.width,
        yRatio: 0.22 + (i % 7) * 0.075 + Math.random() * 0.03,
        speed: (1.4 + Math.random() * 2.8) * dir,
        dir,
        len: 26 + Math.random() * 44,
        color: carPalette[i % carPalette.length],
      });
    }

    const tick = () => {
      time += 0.016;
      const w = canvas.width;
      const h = canvas.height;
      ctx.clearRect(0, 0, w, h);

      // 1) Distant atmospheric neon storm flash
      nextFlash -= 0.016;
      if (nextFlash <= 0) {
        flashAlpha = 0.12;
        nextFlash = 5.5 + Math.random() * 6.0;
      }
      if (flashAlpha > 0.002) {
        ctx.fillStyle = `rgba(0, 240, 215, ${flashAlpha})`;
        ctx.fillRect(0, 0, w, h * 0.55);
        flashAlpha *= 0.88;
      }

      // 2) Sweeping skyscraper searchlight beams across the night sky
      const beams = [
        { originX: w * 0.62, angle: -0.45 + Math.sin(time * 0.42) * 0.34, color: "0, 240, 200" },
        { originX: w * 0.84, angle: -0.22 + Math.cos(time * 0.35 + 1.2) * 0.38, color: "255, 46, 136" },
      ];
      for (const b of beams) {
        ctx.save();
        ctx.translate(b.originX, h * 0.92);
        ctx.rotate(b.angle);
        const grad = ctx.createLinearGradient(0, 0, 0, -h * 1.15);
        grad.addColorStop(0, `rgba(${b.color}, 0.16)`);
        grad.addColorStop(1, `rgba(${b.color}, 0)`);
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.moveTo(-10, 0);
        ctx.lineTo(-95, -h * 1.15);
        ctx.lineTo(95, -h * 1.15);
        ctx.lineTo(10, 0);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      }

      // 3) Flying cyberpunk hover-cars with glowing light trails across skyline
      for (const c of cars) {
        const cy = h * c.yRatio;
        const grad = ctx.createLinearGradient(c.x, cy, c.x - c.dir * c.len, cy);
        grad.addColorStop(0, c.color);
        grad.addColorStop(1, "rgba(0,0,0,0)");
        ctx.strokeStyle = grad;
        ctx.lineWidth = 2.4;
        ctx.beginPath();
        ctx.moveTo(c.x, cy);
        ctx.lineTo(c.x - c.dir * c.len, cy);
        ctx.stroke();

        ctx.fillStyle = "#ffffff";
        ctx.fillRect(c.x - 1.5, cy - 1.5, 3, 3);

        c.x += c.speed;
        if (c.dir === 1 && c.x - c.len > w + 40) {
          c.x = -40;
          c.yRatio = 0.2 + Math.random() * 0.52;
        } else if (c.dir === -1 && c.x + c.len < -40) {
          c.x = w + 40;
          c.yRatio = 0.2 + Math.random() * 0.52;
        }
      }

      // 4) Diagonal neon rain streaks
      ctx.lineWidth = 1.4;
      for (const d of drops) {
        ctx.strokeStyle = `rgba(${d.tint}, ${d.alpha})`;
        ctx.beginPath();
        ctx.moveTo(d.x, d.y);
        ctx.lineTo(d.x - d.len * 0.24, d.y + d.len);
        ctx.stroke();

        d.x -= d.speed * 0.24;
        d.y += d.speed;
        if (d.y > h + 24) {
          d.y = -24;
          d.x = Math.random() * (w + 180);
        }
      }

      animId = requestAnimationFrame(tick);
    };
    animId = requestAnimationFrame(tick);

    return () => {
      cancelAnimationFrame(animId);
      window.removeEventListener("resize", resize);
    };
  }, []);

  const toggleMenuMusic = () => {
    if (!bgmRef.current) return;
    if (musicEnabled) {
      bgmRef.current.pause();
      setMusicEnabled(false);
    } else {
      setMusicEnabled(true);
      bgmRef.current.play().catch(() => {});
    }
  };

  const launchGame = (cleanName: string) => {
    if (bgmRef.current) {
      bgmRef.current.pause();
    }
    const sessionId = generateSessionId();
    saveActiveSession({ playerName: cleanName, sessionId, characterGender: gender });
    navigate("/play");
  };

  const handleEnterLandscape = async (proceedToPlay: boolean) => {
    setSwitchingLandscape(true);
    setLandscapeHint("");
    const res = await enterLandscapeFullscreen();
    window.setTimeout(() => {
      const readyNow = isMobileLandscapeFullscreenReady();
      setLandscapeReady(readyNow);
      setSwitchingLandscape(false);
      if (proceedToPlay) {
        const clean = sanitizePlayerName(nameInput);
        if (clean.length < 2) {
          setShowLandscapeGate(false);
          setErrorMsg("Masukkan nama peserta minimal 2 karakter (maksimal 20 karakter).");
          return;
        }
        if (readyNow || isLandscapeViewport() || res.fullscreen) {
          setShowLandscapeGate(false);
          launchGame(clean);
        } else {
          setLandscapeHint("Jika layar belum berputar otomatis, aktifkan rotasi layar lalu miringkan ponsel.");
        }
      } else if (!isLandscapeViewport()) {
        setLandscapeHint("Jika layar belum berputar otomatis, aktifkan rotasi layar lalu miringkan ponsel.");
      }
    }, 150);
  };

  const handleStart = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = sanitizePlayerName(nameInput);
    if (clean.length < 2) {
      setErrorMsg("Masukkan nama peserta minimal 2 karakter (maksimal 20 karakter).");
      return;
    }
    setErrorMsg("");
    if (isMobile && !isMobileLandscapeFullscreenReady()) {
      setShowLandscapeGate(true);
      return;
    }
    launchGame(clean);
  };

  return (
    <div className="title-screen">
      {/* Dual-Layer Continuously Moving Cyberpunk City Skyline Background */}
      <div className="title-parallax-sky" aria-hidden="true" />
      <div className="title-parallax-mid" aria-hidden="true" />
      <canvas ref={cityCanvasRef} className="title-rain-canvas" aria-hidden="true" />
      <div className="title-scrim" aria-hidden="true" />
      <div className="title-scanlines" aria-hidden="true" />

      <header className="title-topbar title-topbar-right">
        <button type="button" className="music-toggle-chip" onClick={toggleMenuMusic}>
          {musicEnabled ? "MUSIK: NYALA" : "MUSIK: MATI"}
        </button>
      </header>

      <div className="title-layout">
        <section className="title-command-col">
          <div className="brand-lockup">
            <div className="brand-accent-bar" />
            <h1 className="brand-title">
              <span>CODE IN</span>
              <span className="brand-title-accent">CONTEXT</span>
            </h1>
            <p className="brand-subtitle">EISD CITY : SYSTEM RECOVERY</p>
          </div>

          <form onSubmit={handleStart} className="mission-form">
            <div className="field-block">
              <div className="field-header">
                <span className="field-tag">01 // PILIH KARAKTER</span>
                <span className="field-meta">{gender === "male" ? "COWOK" : "CEWEK"}</span>
              </div>

              <div className="agent-picker" role="radiogroup" aria-label="Pilih Karakter">
                <button
                  type="button"
                  role="radio"
                  aria-checked={gender === "male"}
                  className={`agent-option agent-male ${gender === "male" ? "is-selected" : ""}`}
                  onClick={() => setGender("male")}
                >
                  <div className="agent-portrait-box">
                    <img
                      src={
                        gender === "male"
                          ? "/assets/portraits/portrait_male_determined.png"
                          : "/assets/portraits/portrait_male_neutral.png"
                      }
                      alt="Agen Cowok"
                      className="agent-portrait-img"
                    />
                  </div>
                  <div className="agent-copy">
                    <strong>AGEN COWOK</strong>
                    <span>Jaket Siber Sian</span>
                  </div>
                </button>

                <button
                  type="button"
                  role="radio"
                  aria-checked={gender === "female"}
                  className={`agent-option agent-female ${gender === "female" ? "is-selected" : ""}`}
                  onClick={() => setGender("female")}
                >
                  <div className="agent-portrait-box">
                    <img
                      src={
                        gender === "female"
                          ? "/assets/portraits/portrait_female_determined.png"
                          : "/assets/portraits/portrait_female_neutral.png"
                      }
                      alt="Agen Cewek"
                      className="agent-portrait-img"
                    />
                  </div>
                  <div className="agent-copy">
                    <strong>AGEN CEWEK</strong>
                    <span>Jaket Siber Magenta</span>
                  </div>
                </button>
              </div>
            </div>

            <div className="field-block">
              <div className="field-header">
                <label htmlFor="player-name-input" className="field-tag">
                  02 // NAMA PESERTA
                </label>
                <span className="field-meta">{nameInput.trim().length} / 20</span>
              </div>
              <input
                id="player-name-input"
                type="text"
                maxLength={20}
                value={nameInput}
                onChange={(e) => {
                  setNameInput(e.target.value);
                  if (errorMsg) setErrorMsg("");
                }}
                placeholder="Masukkan nama peserta..."
                className="tactical-input"
                autoComplete="off"
              />
              {errorMsg && <p className="field-error">{errorMsg}</p>}
            </div>

            {isMobile && !landscapeReady && (
              <button
                type="button"
                className="landscape-switch-btn"
                disabled={switchingLandscape}
                onClick={() => handleEnterLandscape(false)}
              >
                {switchingLandscape ? "MENGATUR LAYAR..." : "BERALIH KE MODE LANDSCAPE"}
              </button>
            )}

            <button type="submit" className="launch-btn">
              <span className="launch-btn-text">MULAI GAME</span>
              <span className="launch-btn-arrow">&gt;&gt;</span>
            </button>
          </form>

          <nav className="title-nav-strip" aria-label="Menu Tambahan">
            <button type="button" className="nav-strip-btn" onClick={() => setShowHowTo(true)}>
              Cara Bermain
            </button>
            <span className="nav-sep">/</span>
            <button type="button" className="nav-strip-btn" onClick={() => navigate("/leaderboard")}>
              Papan Peringkat
            </button>
            <span className="nav-sep">/</span>
            <button type="button" className="nav-strip-btn" onClick={() => setShowAudio(true)}>
              Audio
            </button>
          </nav>
        </section>
      </div>

      {showHowTo && (
        <div className="modal-backdrop" onClick={() => setShowHowTo(false)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <h2 className="modal-title">Cara Bermain</h2>
            <ul className="guide-list">
              <li>
                <strong>Kontrol Desktop:</strong> <code>A</code> / <code>Panah Kiri</code> (Kiri),{" "}
                <code>D</code> / <code>Panah Kanan</code> (Kanan), <code>Spasi</code> / <code>W</code> /{" "}
                <code>Panah Atas</code> (Lompat), <code>Esc</code> (Jeda).
              </li>
              <li>
                <strong>Kontrol Mobile:</strong> Gunakan tombol sentuh Kiri, Kanan, dan Lompat pada mode lanskap.
              </li>
              <li>
                <strong>Tiga Area Petualangan:</strong> Kabur dari Corrupted Hound di <em>Neon District</em>,
                lewati koridor laser &amp; lift server di <em>Data Underground</em>, lalu taklukkan{" "}
                <em>System Guardian</em> di <em>System Core</em>.
              </li>
              <li>
                <strong>Kuis Interaktif (9 Soal):</strong> Jawaban benar memberikan <strong>+100 poin</strong> dan
                langsung memulihkan sistem kota. Jawaban salah mengurangi <strong>-50 poin</strong> (skor minimum 0)
                dan dapat dicoba kembali selama waktu tersisa.
              </li>
            </ul>
            <div className="visual-legend" aria-label="Panduan Warna Objek">
              <div className="legend-item">
                <span className="legend-bar legend-safe" />
                <span><strong>Garis Sian:</strong> Pijakan aman (bisa diinjak)</span>
              </div>
              <div className="legend-item">
                <span className="legend-bar legend-fragile" />
                <span><strong>Lempengan Retak:</strong> Pijakan rapuh (cepat runtuh)</span>
              </div>
              <div className="legend-item">
                <span className="legend-bar legend-danger" />
                <span><strong>Percikan / Laser Merah:</strong> Bahaya (jangan disentuh)</span>
              </div>
              <div className="legend-item">
                <span className="legend-bar legend-goal" />
                <span><strong>Panah Hijau ▼:</strong> Terminal / tujuan misi</span>
              </div>
            </div>
            <button type="button" className="btn-primary" onClick={() => setShowHowTo(false)}>
              Mengerti
            </button>
          </div>
        </div>
      )}

      {showLandscapeGate && (
        <div className="modal-backdrop" onClick={() => setShowLandscapeGate(false)}>
          <div className="modal-card landscape-gate-card" onClick={(e) => e.stopPropagation()}>
            <h2 className="modal-title">Mode Lanskap &amp; Layar Penuh</h2>
            <p className="modal-desc">
              Untuk bermain di HP dengan tombol kontrol yang nyaman, silakan masuk ke mode{" "}
              <strong>Landscape</strong> dan <strong>Layar Penuh</strong> terlebih dahulu.
            </p>
            {landscapeHint && <p className="field-error">{landscapeHint}</p>}
            <div className="modal-footer-row">
              <button
                type="button"
                className="btn-secondary"
                onClick={() => setShowLandscapeGate(false)}
              >
                Batal
              </button>
              <button
                type="button"
                className="btn-primary landscape-cta-btn"
                disabled={switchingLandscape}
                onClick={() => handleEnterLandscape(true)}
              >
                {switchingLandscape ? "MEMPROSES..." : "BERALIH KE MODE LANDSCAPE"}
              </button>
            </div>
          </div>
        </div>
      )}

      {showAudio && (
        <div className="modal-backdrop" onClick={() => setShowAudio(false)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <h2 className="modal-title">Pengaturan Audio</h2>
            <div className="slider-group">
              <label htmlFor="music-slider">
                Volume Musik: <strong>{Math.round(audioSettings.musicVolume * 100)}%</strong>
              </label>
              <input
                id="music-slider"
                type="range"
                min={0}
                max={1}
                step={0.05}
                value={audioSettings.musicVolume}
                onChange={(e) =>
                  setAudioSettings((prev) => ({ ...prev, musicVolume: parseFloat(e.target.value) }))
                }
              />
            </div>

            <div className="slider-group">
              <label htmlFor="sfx-slider">
                Volume Efek Suara: <strong>{Math.round(audioSettings.sfxVolume * 100)}%</strong>
              </label>
              <input
                id="sfx-slider"
                type="range"
                min={0}
                max={1}
                step={0.05}
                value={audioSettings.sfxVolume}
                onChange={(e) =>
                  setAudioSettings((prev) => ({ ...prev, sfxVolume: parseFloat(e.target.value) }))
                }
              />
            </div>

            <div className="modal-footer-row">
              <button type="button" className="btn-secondary" onClick={toggleMenuMusic}>
                {musicEnabled ? "Matikan Musik Menu" : "Nyalakan Musik Menu"}
              </button>
              <button type="button" className="btn-primary" onClick={() => setShowAudio(false)}>
                Simpan &amp; Tutup
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
