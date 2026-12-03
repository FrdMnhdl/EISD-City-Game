export function isMobileTouchDevice(): boolean {
  if (typeof window === "undefined") return false;
  const ua = navigator.userAgent || "";
  const isMobileUA = /Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini/i.test(ua);
  const isIPadOS = navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1;
  const hasCoarsePointer =
    typeof window.matchMedia === "function" &&
    window.matchMedia("(pointer: coarse)").matches &&
    (navigator.maxTouchPoints > 0 || "ontouchstart" in window);
  return isMobileUA || isIPadOS || hasCoarsePointer;
}

export function isFullscreenActive(): boolean {
  if (typeof document === "undefined") return false;
  const doc = document as Document & {
    webkitFullscreenElement?: Element | null;
    mozFullScreenElement?: Element | null;
    msFullscreenElement?: Element | null;
  };
  return Boolean(
    doc.fullscreenElement ||
      doc.webkitFullscreenElement ||
      doc.mozFullScreenElement ||
      doc.msFullscreenElement
  );
}

export function isLandscapeViewport(): boolean {
  if (typeof window === "undefined") return true;
  return window.innerWidth > window.innerHeight;
}

export function isIOSPhone(): boolean {
  if (typeof navigator === "undefined") return false;
  return /iPhone|iPod/i.test(navigator.userAgent || "");
}

export function isFullscreenSupported(): boolean {
  if (typeof document === "undefined") return false;
  const el = document.documentElement as HTMLElement & {
    webkitRequestFullscreen?: () => Promise<void> | void;
    mozRequestFullScreen?: () => Promise<void> | void;
    msRequestFullscreen?: () => Promise<void> | void;
  };
  return Boolean(
    el.requestFullscreen ||
      el.webkitRequestFullscreen ||
      el.mozRequestFullScreen ||
      el.msRequestFullscreen
  );
}

export function isMobileLandscapeFullscreenReady(): boolean {
  if (!isMobileTouchDevice()) return true;
  if (!isLandscapeViewport()) return false;
  // iPhone Safari does not support Document Fullscreen API on HTML elements, so landscape alone suffices there.
  if (isIOSPhone() || !isFullscreenSupported()) return true;
  return isFullscreenActive();
}

export async function enterLandscapeFullscreen(): Promise<{
  fullscreen: boolean;
  lockedLandscape: boolean;
}> {
  let fullscreen = isFullscreenActive();
  let lockedLandscape = isLandscapeViewport();

  if (typeof document !== "undefined" && !fullscreen) {
    const el = document.documentElement as HTMLElement & {
      webkitRequestFullscreen?: () => Promise<void> | void;
      mozRequestFullScreen?: () => Promise<void> | void;
      msRequestFullscreen?: () => Promise<void> | void;
    };
    try {
      if (el.requestFullscreen) {
        await el.requestFullscreen({ navigationUI: "hide" } as FullscreenOptions);
        fullscreen = true;
      } else if (el.webkitRequestFullscreen) {
        await el.webkitRequestFullscreen();
        fullscreen = true;
      } else if (el.mozRequestFullScreen) {
        await el.mozRequestFullScreen();
        fullscreen = true;
      } else if (el.msRequestFullscreen) {
        await el.msRequestFullscreen();
        fullscreen = true;
      }
    } catch {
      fullscreen = isFullscreenActive();
    }
  }

  try {
    const orientation = screen.orientation as ScreenOrientation & {
      lock?: (orientation: "landscape" | "landscape-primary") => Promise<void>;
    };
    if (orientation && typeof orientation.lock === "function") {
      await orientation.lock("landscape");
      lockedLandscape = true;
    }
  } catch {
    lockedLandscape = isLandscapeViewport();
  }

  return { fullscreen, lockedLandscape };
}
