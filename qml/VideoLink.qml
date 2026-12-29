// A video page (YouTube, Instagram, TikTok, Vimeo… whatever yt-dlp knows) played in place: the stream is looked up when
// it starts, then read by the player; if it cannot be, mpv is offered. Used inline in a bubble and full size in Quick Look.
// With `message`, a received video instead: streamed by the daemon (`media.stream`), or saved first when it cannot be.
import QtQuick
import QtMultimedia
import Fili.Im
import Fili.UI

Item {
    id: v
    property string url: ""
    property int message: 0            // a received video (message id): played from the daemon, not looked up
    property string poster: ""         // picture shown until it plays
    property bool compact: false       // in a bubble: a button to open Quick Look
    property bool autoplay: false
    property string phase: "idle"      // idle | resolving | ready | error
    property string error: ""
    property int rid: 0
    // Where it starts (ms): Quick Look continues where the bubble stopped
    property int startAt: 0
    property bool resumed: false
    // Made by the first play, never before: a player opens the media backend and the audio devices, and a conversation may
    // show many videos
    readonly property var player: loader.item ? loader.item.player : null
    readonly property int position: player ? player.position : 0
    readonly property int duration: player ? player.duration : 0
    signal expand(int position)
    readonly property bool playing: player !== null && player.playbackState === MediaPlayer.PlayingState
    // Looking the stream up, or the player waiting for data: the loader shows, the play button does not
    readonly property bool waiting: phase === "resolving" || (phase === "ready" && player !== null && (player.mediaStatus === MediaPlayer.NoMedia || player.mediaStatus === MediaPlayer.LoadingMedia || player.mediaStatus === MediaPlayer.StalledMedia || player.mediaStatus === MediaPlayer.BufferingMedia))

    function start() {
        if (phase === "resolving") return;
        phase = "resolving";
        error = "";
        resumed = false;
        if (message > 0) {
            const id = message;
            win.rpc("media.stream", { message: id }, r => { if (id === v.message) v.playSource(r.path ? playerSource.url(r.path) : r.url); }, () => v.fetchThenPlay());
            return;
        }
        rid = Conversations.resolveVideo(url);
    }
    function playSource(address) {
        if (!address) { phase = "error"; return; }
        loader.active = true;
        player.source = address;
        phase = "ready";
        player.play();
    }
    // A received video that cannot be streamed (no address, expired link): the saved copy is played
    function fetchThenPlay() {
        const id = message;
        phase = "resolving";
        win.rpc("media.fetch", { message: id, retry: true }, r => { if (id === v.message) v.playSource(playerSource.url(r.path)); },
                e => { if (id === v.message) { v.phase = "error"; v.error = (e && e.message) || ""; } });
    }
    // "Play in mpv": the link, or the saved copy of a received video
    function playElsewhere() {
        if (message <= 0) { if (!Conversations.playLink(url)) Conversations.openUrl(url); return; }
        win.rpc("media.fetch", { message: message, retry: true }, r => { if (!Conversations.playLink(r.path)) Conversations.openUrl(playerSource.url(r.path)); });
    }
    PlayerSource { id: playerSource }
    function toggle() {
        if (phase === "idle" || phase === "error") start();
        else if (playing) player.pause(); else player.play();
    }
    function pause() { if (player) player.pause(); }
    function stop() { if (player) { player.stop(); player.source = ""; } phase = "idle"; }
    onUrlChanged: { stop(); if (autoplay && url !== "") start(); }
    onMessageChanged: stop()
    Component.onCompleted: if (autoplay && url !== "") start()
    // Full-size use (Quick Look): plays when it becomes visible, stops when it is closed
    onAutoplayChanged: { if (autoplay && url !== "" && phase === "idle") start(); else if (!autoplay && !compact) stop(); }

    Connections {
        target: Conversations
        function onVideoResolved(id, json) {
            if (id !== v.rid) return;
            let r = {};
            try { r = JSON.parse(json); } catch (e) { }
            if (r.stream) v.playSource(r.stream);
            else { v.phase = "error"; v.error = r.error || ""; }
        }
    }
    Rectangle { anchors.fill: parent; color: "black"; radius: v.compact ? FiliTheme.radiusControl : 0 }
    Image {
        anchors.fill: parent
        visible: v.poster !== "" && v.phase !== "ready"
        source: visible ? v.poster : ""
        fillMode: v.compact ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        asynchronous: true
    }
    Loader {
        id: loader
        anchors.fill: parent
        active: false
        visible: v.phase === "ready"
        sourceComponent: Item {
            property alias player: media
            MediaDevices { id: outputs }
            MediaPlayer {
                id: media
                videoOutput: out
                // Follows the default output of the system (a fixed AudioOutput keeps the one it found when it was created)
                audioOutput: AudioOutput { device: outputs.defaultAudioOutput }
                onErrorOccurred: (e, text) => {
                    if (v.message > 0 && String(media.source).indexOf("http") === 0) { v.fetchThenPlay(); return; }
                    v.phase = "error"; v.error = text;
                }
                onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && v.startAt > 0 && !v.resumed) { v.resumed = true; media.position = v.startAt; }
            }
            VideoOutput { id: out; anchors.fill: parent }
        }
    }

    // Play button, loading and failure
    Rectangle {
        visible: v.phase === "idle" || (v.phase === "ready" && !v.waiting && !v.playing && v.position === 0)
        anchors.centerIn: parent
        width: v.compact ? 44 : 64
        height: width
        radius: width / 2
        color: FiliTheme.alpha(FiliTheme.backgroundDeep, 0.65)
        Text { anchors.centerIn: parent; text: "▶"; font.pixelSize: parent.width * 0.4; color: FiliTheme.text }
    }
    // Looking the stream up, or the player waiting for data: an endless spinner
    FiliSpinner {
        anchors.centerIn: parent
        size: v.compact ? 80 : 140
        onDark: true
        backdrop: true
        visible: v.waiting
    }
    Column {
        visible: v.phase === "error"
        anchors.centerIn: parent
        spacing: FiliTheme.space2
        width: parent.width - 2 * FiliTheme.space3
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Conversations.tr("This video cannot be played here") + (v.error !== "" ? " (" + v.error + ")" : "")
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.sizeList
            color: "white"
            style: Text.Outline
            styleColor: "black"
        }
        FiliButton {
            anchors.horizontalCenter: parent.horizontalCenter
            label: Conversations.tr("Play in mpv")
            primary: true
            onClicked: v.playElsewhere()
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: v.phase !== "error"
        cursorShape: Qt.PointingHandCursor
        onClicked: v.toggle()
    }
    // Controls: progress while it plays; in a bubble, a button to open Quick Look
    Rectangle {
        visible: v.phase === "ready"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 24
        color: Qt.rgba(0, 0, 0, 0.45)
        Rectangle {
            id: bar
            anchors { left: parent.left; leftMargin: FiliTheme.space2; right: parent.right; rightMargin: FiliTheme.space2; verticalCenter: parent.verticalCenter }
            height: 3
            radius: 1.5
            color: Qt.rgba(1, 1, 1, 0.3)
            Rectangle { width: v.duration > 0 ? parent.width * v.position / v.duration : 0; height: parent.height; radius: 1.5; color: FiliTheme.accentColor }
            MouseArea {
                anchors { fill: parent; topMargin: -8; bottomMargin: -8 }
                onPressed: mouse => { if (v.player) v.player.position = Math.max(0, Math.min(1, mouse.x / width)) * v.duration; }
                onPositionChanged: mouse => { if (pressed && v.player) v.player.position = Math.max(0, Math.min(1, mouse.x / width)) * v.duration; }
            }
        }
    }
    FiliIconButton {
        visible: v.compact && (v.phase !== "idle" || v.message > 0)
        anchors { top: parent.top; right: parent.right; margins: FiliTheme.space1 }
        name: "maximize"
        tip: Conversations.tr("Open in Quick Look")
        onClicked: { const at = v.position; v.pause(); v.expand(at); }
    }
}
