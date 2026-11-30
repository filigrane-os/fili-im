// A received or sent voice message / audio file played in its bubble: play button, progress (click or drag to seek),
// time. Streamed by the daemon (`media.stream`), the saved copy when it cannot be. The player is only created on the
// first play (a conversation holds many voice messages); one clip plays at a time, and Quick Look stops it.
import QtQuick
import QtMultimedia
import Fili.Im
import Fili.UI

Item {
    id: a
    property int message: 0
    property string label: ""          // the line above the progress (file name, or "Voice message")
    property string info: ""           // shown while nothing is loaded (type, format, size)
    // idle → resolving (address asked) → ready (player has a source) / error
    property string phase: "idle"
    property string error: ""
    readonly property var player: loader.item
    readonly property bool playing: player !== null && player.playbackState === MediaPlayer.PlayingState
    readonly property real position: player ? player.position : 0
    readonly property real duration: player ? player.duration : 0
    readonly property bool waiting: phase === "resolving" || (player !== null && (player.mediaStatus === MediaPlayer.LoadingMedia || player.mediaStatus === MediaPlayer.StalledMedia || player.mediaStatus === MediaPlayer.BufferingMedia))

    implicitHeight: 44
    Accessible.role: Accessible.Button
    Accessible.name: (playing ? Conversations.tr("Pause") : Conversations.tr("Play")) + " " + label

    AudioTime { id: time }
    PlayerSource { id: playerSource }

    function toggle() {
        if (phase === "idle" || phase === "error") { start(); return; }
        if (!player) return;
        if (playing) player.pause();
        else { win.inlineAudio(message); player.play(); }
    }
    function pause() { if (player) player.pause(); }
    function start() {
        if (message <= 0) return;
        phase = "resolving";
        error = "";
        const id = message;
        win.inlineAudio(id);
        win.rpc("media.stream", { message: id }, r => { if (id === a.message) a.playSource(r.path ? playerSource.url(r.path) : r.url); }, () => a.fetchThenPlay());
    }
    function playSource(address) {
        if (!address) { phase = "error"; return; }
        loader.active = true;
        player.source = address;
        phase = "ready";
        player.play();
    }
    // Cannot be streamed (no address, expired link, unreadable stream): the saved copy is played
    function fetchThenPlay() {
        const id = message;
        phase = "resolving";
        win.rpc("media.fetch", { message: id, retry: true }, r => { if (id === a.message) a.playSource(playerSource.url(r.path)); },
                e => { if (id === a.message) { a.phase = "error"; a.error = (e && e.message) || Conversations.tr("The file could not be downloaded"); } });
    }
    function seek(x, width) {
        if (!player || duration <= 0) return;
        player.position = time.seekTo(x, width, duration);
    }
    onMessageChanged: { if (player) { player.stop(); player.source = ""; } phase = "idle"; }

    // Another clip started, or Quick Look opened: this one pauses
    Connections {
        target: win
        function onInlineAudioStarted(id) { if (id !== a.message) a.pause(); }
        function onStopInline() { a.pause(); }
    }

    Loader {
        id: loader
        active: false
        sourceComponent: MediaPlayer {
            id: mp
            // Follows the default output of the system (a fixed AudioOutput keeps the one it found when it was created)
            audioOutput: AudioOutput { device: mp.outputs.defaultAudioOutput }
            onErrorOccurred: (e, text) => {
                if (String(source).indexOf("http") === 0) { a.fetchThenPlay(); return; }
                a.phase = "error"; a.error = text;
            }
            // At the end it goes back to the start, ready to play again
            onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) { stop(); position = 0; }
            readonly property MediaDevices outputs: MediaDevices { }
        }
    }

    // Play / pause (a spinner while the address or the data is awaited)
    Rectangle {
        id: button
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: 32
        height: 32
        radius: 16
        color: buttonArea.pressed ? Qt.darker(FiliTheme.accentColor, 1.15) : FiliTheme.accentColor
        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: a.playing ? 0 : 1
            visible: !a.waiting
            text: a.playing ? "❚❚" : "▶"
            font.pixelSize: a.playing ? 11 : 13
            color: FiliTheme.background
        }
        FiliSpinner { anchors.centerIn: parent; size: 22; onDark: !FiliTheme.light; visible: a.waiting }
        MouseArea { id: buttonArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: a.toggle() }
    }
    Item {
        anchors { left: button.right; leftMargin: FiliTheme.space2; right: parent.right; top: parent.top; bottom: parent.bottom }
        Text {
            id: title
            anchors { left: parent.left; right: clock.left; rightMargin: FiliTheme.space2; top: parent.top; topMargin: 4 }
            text: a.phase === "error" ? Conversations.tr("Cannot be played") + (a.error !== "" ? " (" + a.error + ")" : "") : a.label
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.sizeList
            color: a.phase === "error" ? FiliTheme.danger : FiliTheme.text
        }
        Text {
            id: clock
            anchors { right: parent.right; baseline: title.baseline }
            text: a.duration > 0 ? (a.position > 0 || a.playing ? time.clock(a.position) + " / " : "") + time.clock(a.duration) : ""
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.sizeSmall
            font.features: { "tnum": 1 }
            color: FiliTheme.muted
        }
        // Before the first play: what the file is; then the progress
        Text {
            visible: a.duration <= 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 4 }
            text: a.phase === "resolving" ? Conversations.tr("Loading…") : a.info
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font.family: FiliTheme.font
            font.pixelSize: FiliTheme.sizeSmall
            color: FiliTheme.muted
        }
        Rectangle {
            id: track
            visible: a.duration > 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 10 }
            height: 4
            radius: 2
            color: FiliTheme.alpha(FiliTheme.text, 0.18)
            Rectangle {
                width: a.duration > 0 ? parent.width * Math.min(1, a.position / a.duration) : 0
                height: parent.height
                radius: 2
                color: FiliTheme.accentColor
            }
            MouseArea {
                anchors { fill: parent; topMargin: -8; bottomMargin: -8 }
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => a.seek(mouse.x, width)
                onPositionChanged: mouse => { if (pressed) a.seek(mouse.x, width); }
            }
        }
    }
}
