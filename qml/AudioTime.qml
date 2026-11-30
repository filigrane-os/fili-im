// Time arithmetic of the inline audio player (qml/AudioClip.qml), apart so it is tested headless.
import QtQml

QtObject {
    // 0:07, 1:05, 1:02:03
    function clock(ms) {
        const s = Math.max(0, Math.floor((ms || 0) / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + sec : m + ":" + sec;
    }
    // The position (ms) under x on a track of `width`, clamped to the clip
    function seekTo(x, width, duration) {
        if (!(width > 0) || !(duration > 0)) return 0;
        return Math.round(Math.max(0, Math.min(1, x / width)) * duration);
    }
}
