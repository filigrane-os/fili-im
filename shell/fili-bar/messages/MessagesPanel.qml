// fili-panel Messages: Conversations (fili-im) without its window. It opens on a conversation (the one of the clicked
// notification, else the newest unread one) with its last messages and the reply field; "back" gives the list of the
// last conversations. Reading here is a peek: nothing is marked read and no receipt is sent, until an answer (marked
// read on this computer) or "Mark as read". `fili-im` does the work through its daemon (`--json chats|messages`,
// `send`, `read`, `open`).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.bar
import qs.controls
import qs

ColumnLayout {
    id: view
    spacing: FiliTheme.space1
    readonly property string cmd: FiliTheme.tool("fili-im")
    property var chats: []
    property var accounts: []
    // Conversation asked for by the notification that opened the panel
    readonly property string arg: FiliPanel.arg ?? ""
    // The first listing picks the conversation to show, later ones leave the user where they are
    property bool picked: false
    readonly property var chat: chats.find(c => c.id === current) ?? null
    // Open conversation (0: the list), its last messages, and a notice (an error, or "Sent")
    property int current: 0
    property var lines: []
    property string notice: ""
    property bool failed: false
    readonly property var shown: {
        const unread = chats.filter(c => c.unread > 0);
        const rest = chats.filter(c => !(c.unread > 0));
        return unread.concat(rest).slice(0, 6);
    }

    // ───── Files of the messages ─────
    // What `fili-im media` answered, by message: kept while the panel is open, so a refresh asks for nothing again
    property var files: ({})
    property var queue: []
    // Message whose audio is playing (0: none)
    property var playing: 0
    function want(m, still, then) {
        const known = files[m.id];
        if (known && !known.failed) {
            if (then)
                act(m.id, then);
            return;
        }
        if (known && !then)
            return;
        const waiting = queue.find(q => q.id === m.id);
        if (waiting) {
            waiting.then = then || waiting.then;
            return;
        }
        queue.push({ id: m.id, still: still, then: then, retry: !!known });
        next();
    }
    function next() {
        if (fetcher.running || queue.length === 0)
            return;
        const q = queue[0];
        fetcher.command = [cmd, "--json", "media", String(q.id)].concat(q.still ? ["--still"] : []).concat(q.retry ? ["--retry"] : []);
        fetcher.running = true;
    }
    function act(id, what) {
        const path = files[id]?.path;
        if (!path)
            return;
        if (what === "play") {
            player.running = false;
            player.command = ["mpv", "--no-config", "--no-video", "--really-quiet", "--", path];
            playing = id;
            player.running = true;
        } else {
            Quickshell.execDetached(["xdg-open", path]);
            FiliPanel.close();
        }
    }
    function stopPlaying() {
        playing = 0;
        player.running = false;
    }
    // Detached: the command is still starting the window or talking to it when the panel closes
    function openWindow(message) {
        Quickshell.execDetached([cmd, "open", String(current)].concat(message ? ["--message", String(message)] : []));
        FiliPanel.close();
    }
    Process {
        id: fetcher
        stdout: StdioCollector { id: fetched }
        onExited: code => {
            const q = view.queue.shift();
            if (!q)
                return;
            let answer = { failed: true };
            if (code === 0) {
                try {
                    answer = JSON.parse(fetched.text);
                } catch (e) {
                }
            }
            view.files = Object.assign({}, view.files, { [q.id]: answer });
            if (answer.failed && q.then) {
                view.failed = true;
                view.notice = FiliI18n.tr("The file could not be downloaded");
            } else if (q.then) {
                view.act(q.id, q.then);
            }
            Qt.callLater(view.next);
        }
    }
    Process {
        id: player
        onExited: if (!running)
            view.playing = 0
    }

    component Attachment: Item {
        id: part
        required property var message
        readonly property var media: message.media
        readonly property string kind: media.kind
        readonly property bool picture: kind === "image" || kind === "sticker"
        readonly property bool video: kind === "video"
        readonly property bool sound: kind === "audio" || kind === "voice"
        readonly property var file: view.files[message.id] ?? null
        readonly property string shot: !file || file.failed ? "" : video ? file.path : (file.thumb || file.path)
        // Opened with the desktop from here: documents and pictures only; anything else goes through the window
        readonly property bool openable: /\.(pdf|txt|csv|md|odt|ods|odp|docx?|xlsx?|pptx?|zip|png|jpe?g|webp|gif|mp3|m4a|ogg|mp4)$/i.test(media.name ?? "")

        function size(n) {
            if (!n)
                return "";
            return n < 1024 ? n + " B" : n < 1048576 ? Math.round(n / 1024) + " KB" : (n / 1048576).toFixed(1) + " MB";
        }
        function url(path) {
            return "file://" + path.split("/").map(encodeURIComponent).join("/");
        }
        function clock(s) {
            return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
        }
        // Fetched when the conversation is shown: pictures, the still of a video, short voice messages (their length)
        Component.onCompleted: {
            if (video)
                view.want(message, true);
            else if ((picture && (media.size || 0) < 15000000) || (kind === "voice" && (media.size || 0) < 2000000))
                view.want(message, false);
        }

        implicitWidth: kind === "sticker" ? 96 : 220
        implicitHeight: picture || video ? frame.height : row.implicitHeight

        Rectangle {
            id: frame
            objectName: "messages-picture"
            visible: part.picture || part.video
            width: part.width
            height: part.kind === "sticker" ? 96 : 140
            radius: FiliTheme.radiusControl
            color: part.kind === "sticker" ? "transparent" : FiliTheme.nuit
            activeFocusOnTab: visible
            Accessible.name: part.video ? FiliI18n.tr("Video") : FiliI18n.tr("Photo")
            Keys.onReturnPressed: view.openWindow(part.message.id)
            Keys.onSpacePressed: view.openWindow(part.message.id)
            FocusRing {}
            Image {
                id: image
                anchors.fill: parent
                source: frame.visible && part.shot ? part.url(part.shot) : ""
                sourceSize.width: 440
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            // Until the picture is there, or when it cannot be: its kind in words
            Text {
                anchors.centerIn: parent
                visible: image.status !== Image.Ready && !part.video
                text: part.kind === "sticker" ? FiliI18n.tr("Sticker") : FiliI18n.tr("Photo")
                color: FiliTheme.ardoise
                font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
            }
            Rectangle {
                anchors.centerIn: parent
                visible: part.video
                width: 40
                height: 40
                radius: 20
                color: FiliTheme.nuit
                Text {
                    anchors.centerIn: parent
                    text: "\uf04b"
                    color: FiliTheme.brume
                    font { family: FiliTheme.font; pixelSize: FiliTheme.size }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: view.openWindow(part.message.id)
            }
        }
        PanelButton {
            id: row
            objectName: part.sound ? "messages-play" : "messages-file"
            visible: !part.picture && !part.video
            width: part.width
            readonly property bool on: view.playing === part.message.id
            glyph: part.sound ? (on ? "\uf04d" : "\uf04b") : "\uf15b"
            label: part.sound ? (on ? FiliI18n.tr("Stop") : part.kind === "voice" ? FiliI18n.tr("Voice message") : part.media.name || FiliI18n.tr("Audio"))
                : part.media.name || FiliI18n.tr("Document")
            detail: part.sound && part.file?.seconds !== undefined ? part.clock(part.file.seconds) : part.size(part.media.size)
            onClicked: {
                if (part.sound && on)
                    view.stopPlaying();
                else if (part.sound)
                    view.want(part.message, false, "play");
                else if (part.openable)
                    view.want(part.message, false, "open");
                else
                    view.openWindow(part.message.id);
            }
        }
    }

    // An icon button of the reply row: its name for the screen reader and the tooltip
    component Tool: PanelButton {
        property string name: ""
        Layout.fillWidth: false
        Layout.preferredWidth: 34
        Layout.alignment: Qt.AlignBottom
        label: ""
        opacity: enabled ? 1 : 0.4
        Accessible.name: name
    }

    function refresh() {
        listing.running = true;
        states.running = true;
        if (current)
            peek(current);
    }
    onArgChanged: if (Number(arg) > 0)
        show(Number(arg))
    function show(id) {
        if (id !== current) {
            lines = [];
            notice = "";
        }
        picked = true;
        peek(id);
    }
    function back() {
        current = 0;
        lines = [];
        notice = "";
    }
    function time(m) {
        const d = new Date(m.timestamp);
        return Qt.formatDateTime(d, d.toDateString() === new Date().toDateString() ? "hh:mm" : "dd/MM hh:mm");
    }
    function peek(id) {
        current = id;
        history.command = [cmd, "--json", "messages", String(id), "--limit", "40"];
        history.running = true;
    }
    function who(m) {
        return m.from_me ? FiliI18n.tr("You") : (m.sender_name || m.sender || "?");
    }
    function snippet(m) {
        if (!m)
            return "";
        if (m.deleted)
            return FiliI18n.tr("Message deleted");
        return m.text && m.text.plain ? m.text.plain.replace(/\s+/g, " ") : (m.media ? "[" + m.kind + "]" : "");
    }
    function stateWord(a) {
        const words = { connected: FiliI18n.tr("connected"), connecting: FiliI18n.tr("connecting"), needs_pairing: FiliI18n.tr("needs pairing"),
                        logged_out: FiliI18n.tr("signed out"), banned: FiliI18n.tr("blocked"), phone_offline: FiliI18n.tr("phone offline"), error: FiliI18n.tr("error") };
        return words[a.state] || a.state;
    }
    function send(text) {
        const t = text.trim();
        if (t === "" || !current || sender.running)
            return false;
        notice = "";
        failed = false;
        sender.chat = current;
        sender.command = [cmd, "send", "--", String(current), t];
        sender.running = true;
        return true;
    }
    function markRead() {
        reader.command = [cmd, "read", String(current), "--receipt"];
        reader.running = true;
    }

    Process {
        id: listing
        command: [view.cmd, "--json", "chats", "--limit", "20"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    view.chats = JSON.parse(text);
                } catch (e) {
                    return;
                }
                if (view.picked)
                    return;
                view.picked = true;
                const unread = view.chats.filter(c => c.unread > 0).sort((a, b) => b.last_ts - a.last_ts);
                if (unread.length > 0)
                    view.show(unread[0].id);
            }
        }
    }
    Process {
        id: states
        command: [view.cmd, "--json", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    view.accounts = JSON.parse(text).accounts || [];
                } catch (e) {
                }
            }
        }
    }
    Process {
        id: history
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    view.lines = JSON.parse(text);
                } catch (e) {
                }
            }
        }
    }
    Process {
        id: sender
        property int chat: 0
        stderr: StdioCollector { id: sendError }
        onExited: code => {
            view.failed = code !== 0;
            view.notice = code !== 0 ? (sendError.text.trim().replace(/^fili-im: /, "") || FiliI18n.tr("error")) : FiliI18n.tr("Sent");
            // Answered: read on this computer (the receipts follow the policy of the window, not this panel)
            if (code === 0) {
                reader.command = [view.cmd, "read", String(sender.chat)];
                reader.running = true;
            }
        }
    }
    Process {
        id: reader
        onExited: view.refresh()
    }
    // `fili-im voice` records until it reads a line: "send", or anything else to drop the recording. Closing the panel
    // kills it, and the microphone with it
    Process {
        id: recorder
        property int seconds: 0
        stdinEnabled: true
        stderr: StdioCollector { id: voiceError }
        function start() {
            if (running || !view.current)
                return;
            seconds = 0;
            view.notice = "";
            command = [view.cmd, "voice", String(view.current)];
            running = true;
        }
        function stop(what) {
            if (running)
                write(what + "\n");
        }
        onExited: code => {
            view.failed = code !== 0;
            if (code !== 0)
                view.notice = voiceError.text.trim().replace(/^fili-im: /, "") || FiliI18n.tr("error");
            view.refresh();
        }
    }
    Timer { interval: 1000; repeat: true; running: recorder.running; onTriggered: recorder.seconds++ }
    Component.onCompleted: {
        if (Number(arg) > 0)
            show(Number(arg));
        refresh();
    }
    // The daemon changes the alert files whenever something arrives: the panel follows them while it is open
    BarWatched { id: watch; path: BarState.alerts + "/messages.count"; onContentChanged: view.refresh() }

    // ───── One conversation ─────
    ColumnLayout {
        visible: view.current !== 0
        Layout.fillWidth: true
        spacing: FiliTheme.space2
        RowLayout {
            Layout.fillWidth: true
            spacing: FiliTheme.space2
            PanelButton {
                Layout.fillWidth: false
                Layout.preferredWidth: 40
                objectName: "messages-back"
                glyph: "\uf053"
                label: ""
                Accessible.name: FiliI18n.tr("All conversations")
                onClicked: view.back()
            }
            Text {
                Layout.fillWidth: true
                text: view.chat ? view.chat.title : FiliI18n.tr("Conversations")
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: FiliTheme.voile
                font { family: FiliTheme.font; pixelSize: FiliTheme.size; weight: FiliTheme.weightAccent }
            }
            PanelButton {
                Layout.fillWidth: false
                Layout.preferredWidth: 80
                objectName: "messages-open"
                label: FiliI18n.tr("Open")
                onClicked: {
                    Quickshell.execDetached([view.cmd, "open", String(view.current)]);
                    FiliPanel.close();
                }
            }
        }
        Flickable {
            id: scroll
            Layout.fillWidth: true
            implicitHeight: Math.min(320, thread.implicitHeight)
            contentHeight: thread.implicitHeight
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // The newest message is the one to see
            onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
            onHeightChanged: contentY = Math.max(0, contentHeight - height)
            // Shown when the thread is taller than the view: drag it, or click the track to go there
            Item {
                id: bar
                objectName: "messages-scrollbar"
                parent: scroll   // fixed over the view, not scrolled with the content
                anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
                width: FiliTheme.space2
                visible: scroll.contentHeight > scroll.height
                readonly property real thumb: Math.max(24, height * scroll.height / Math.max(1, scroll.contentHeight))
                Rectangle {
                    anchors.right: parent.right
                    width: grip.containsMouse || grip.pressed ? parent.width : parent.width / 2
                    height: bar.thumb
                    y: (bar.height - bar.thumb) * scroll.contentY / Math.max(1, scroll.contentHeight - scroll.height)
                    radius: width / 2
                    color: FiliTheme.ardoise
                }
                MouseArea {
                    id: grip
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    function go(at) {
                        const share = (at - bar.thumb / 2) / Math.max(1, bar.height - bar.thumb);
                        scroll.contentY = Math.max(0, Math.min(1, share)) * (scroll.contentHeight - scroll.height);
                    }
                    onPressed: mouse => go(mouse.y)
                    onPositionChanged: mouse => {
                        if (pressed)
                            go(mouse.y);
                    }
                }
            }
            ColumnLayout {
                id: thread
                width: scroll.width - bar.width - FiliTheme.space1
                spacing: FiliTheme.space1
                Repeater {
                    model: view.lines
                    Rectangle {
                        id: bubble
                        required property var modelData
                        readonly property bool mine: modelData.from_me
                        readonly property string author: !mine && view.chat?.kind !== "direct" ? view.who(modelData) : ""
                        readonly property real room: thread.width * 0.85 - 2 * FiliTheme.space2
                        Layout.alignment: mine ? Qt.AlignRight : Qt.AlignLeft
                        implicitWidth: Math.min(room, Math.max(said.visible ? said.implicitWidth : 0, when.implicitWidth, name.visible ? name.implicitWidth : 0, attached.active ? attached.item.implicitWidth : 0)) + 2 * FiliTheme.space2
                        implicitHeight: inner.implicitHeight + 2 * FiliTheme.space1
                        radius: FiliTheme.radiusControl
                        color: mine ? FiliTheme.nuit4 : FiliTheme.nuit3
                        Column {
                            id: inner
                            x: FiliTheme.space2
                            y: FiliTheme.space1
                            width: parent.width - 2 * FiliTheme.space2
                            Text {
                                id: name
                                visible: bubble.author !== ""
                                width: parent.width
                                text: bubble.author
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                color: FiliTheme.sable
                                font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
                            }
                            Loader {
                                id: attached
                                width: parent.width
                                active: !!bubble.modelData.media && !bubble.modelData.deleted
                                visible: active
                                sourceComponent: Attachment { message: bubble.modelData }
                            }
                            Text {
                                id: said
                                width: parent.width
                                visible: text !== ""
                                text: bubble.modelData.deleted ? FiliI18n.tr("Message deleted")
                                    : bubble.modelData.text?.plain || (bubble.modelData.media || bubble.modelData.kind === "text" ? "" : "[" + bubble.modelData.kind + "]")
                                wrapMode: Text.Wrap
                                maximumLineCount: 12
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                color: FiliTheme.brume
                                font { family: FiliTheme.font; pixelSize: FiliTheme.size }
                            }
                            Text {
                                id: when
                                anchors.right: parent.right
                                text: view.time(bubble.modelData)
                                color: FiliTheme.ardoise
                                font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
                            }
                        }
                    }
                }
            }
        }
        // [attach] [field, with the microphone inside] [send], as in the window: write, or speak. Enter makes a new line, Ctrl+Enter sends
        RowLayout {
            Layout.fillWidth: true
            spacing: FiliTheme.space1
            visible: !recorder.running
            Tool {
                objectName: "messages-attach"
                glyph: "\uf0c6"
                name: FiliI18n.tr("Send files…")
                // The file chooser belongs to the window: a panel closes as soon as another surface takes the focus
                onClicked: {
                    Quickshell.execDetached([view.cmd, "open", String(view.current), "--pick"]);
                    FiliPanel.close();
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.min(100, Math.max(30, reply.contentHeight + 2 * FiliTheme.space1))
                radius: FiliTheme.radiusControl
                color: FiliTheme.nuit
                border { width: 1; color: reply.activeFocus ? FiliTheme.voile : FiliTheme.nuit3 }
                Tool {
                    id: mic
                    objectName: "messages-voice"
                    anchors { right: parent.right; rightMargin: 1; bottom: parent.bottom; bottomMargin: 1 }
                    height: 28
                    width: 34
                    z: 1
                    glyph: "\uf130"
                    name: FiliI18n.tr("Record a voice message")
                    onClicked: recorder.start()
                }
                Flickable {
                    id: typing
                    anchors { fill: parent; leftMargin: FiliTheme.space2; rightMargin: mic.width + FiliTheme.space1; topMargin: FiliTheme.space1; bottomMargin: FiliTheme.space1 }
                    contentWidth: width
                    contentHeight: reply.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: reply
                        objectName: "messages-reply"
                        width: typing.width
                        height: Math.max(contentHeight, typing.height)
                        verticalAlignment: TextEdit.AlignVCenter
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        activeFocusOnTab: true
                        color: FiliTheme.brume
                        selectionColor: FiliTheme.nuit4
                        selectedTextColor: FiliTheme.brume
                        font { family: FiliTheme.font; pixelSize: FiliTheme.size }
                        onCursorRectangleChanged: {
                            const r = cursorRectangle;
                            if (typing.contentY > r.y)
                                typing.contentY = r.y;
                            else if (typing.contentY + typing.height < r.y + r.height)
                                typing.contentY = r.y + r.height - typing.height;
                        }
                        // Kept until the daemon took the message: a failure gives it back
                        property string sentText: ""
                        function submit() {
                            if (view.send(text))
                                sentText = text;
                        }
                        Keys.onPressed: e => {
                            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) {
                                submit();
                                e.accepted = true;
                            } else if (e.key === Qt.Key_Tab) {
                                nextItemInFocusChain(true).forceActiveFocus();
                                e.accepted = true;
                            }
                        }
                        // ←/→ at the ends of the field stay here (they would change panel)
                        Keys.onLeftPressed: e => e.accepted = cursorPosition === 0
                        Keys.onRightPressed: e => e.accepted = cursorPosition === length
                        Connections {
                            target: sender
                            function onExited(code) {
                                if (code === 0 && reply.text === reply.sentText)
                                    reply.text = "";
                            }
                        }
                        Connections {
                            target: view
                            function onCurrentChanged() {
                                reply.text = "";
                                recorder.stop("");
                                view.stopPlaying();
                                if (view.current)
                                    Qt.callLater(() => reply.forceActiveFocus());
                            }
                        }
                        Component.onCompleted: if (view.current)
                            Qt.callLater(() => reply.forceActiveFocus())
                        Text {
                            visible: !reply.text
                            anchors.verticalCenter: parent.verticalCenter
                            text: FiliI18n.tr("Reply…")
                            color: FiliTheme.ardoise
                            font: reply.font
                        }
                    }
                }
            }
            Tool {
                objectName: "messages-send"
                glyph: "\uf1d8"
                name: FiliI18n.tr("Send") + " (Ctrl+Enter)"
                enabled: reply.text.trim() !== ""
                onClicked: reply.submit()
            }
        }
        // While recording: the time, cancel and send
        RowLayout {
            Layout.fillWidth: true
            spacing: FiliTheme.space1
            visible: recorder.running
            Text {
                Layout.fillWidth: true
                text: "\u25cf " + Math.floor(recorder.seconds / 60) + ":" + String(recorder.seconds % 60).padStart(2, "0") + "   " + FiliI18n.tr("Recording…")
                elide: Text.ElideRight
                color: FiliTheme.brume
                font { family: FiliTheme.font; pixelSize: FiliTheme.size }
            }
            Tool {
                objectName: "messages-voice-cancel"
                glyph: "\uf00d"
                name: FiliI18n.tr("Cancel")
                onClicked: recorder.stop("")
            }
            Tool {
                objectName: "messages-voice-send"
                glyph: "\uf1d8"
                name: FiliI18n.tr("Send")
                onClicked: recorder.stop("send")
            }
        }
        PanelButton {
            visible: (view.chat?.unread ?? 0) > 0
            label: FiliI18n.tr("Mark as read")
            onClicked: view.markRead()
        }
    }

    // ───── The last conversations ─────
    Text {
        visible: view.current === 0
        text: FiliI18n.tr("Conversations")
        color: FiliTheme.voile
        font { family: FiliTheme.font; pixelSize: FiliTheme.size; weight: FiliTheme.weightAccent }
    }
    Text {
        visible: view.current === 0 && view.shown.length === 0
        Layout.fillWidth: true
        text: view.accounts.length === 0 ? FiliI18n.tr("No account yet") : FiliI18n.tr("No conversation")
        color: FiliTheme.ardoise
        font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
    }
    Repeater {
        model: view.current === 0 ? view.shown : []
        Rectangle {
            id: row
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: 40
            radius: FiliTheme.radiusControl
            color: rowArea.containsMouse ? FiliTheme.nuit3 : "transparent"
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData.title
            Keys.onReturnPressed: view.show(modelData.id)
            Keys.onEnterPressed: view.show(modelData.id)
            Keys.onSpacePressed: view.show(modelData.id)
            FocusRing {}
            Text {
                anchors { left: parent.left; leftMargin: FiliTheme.space2; right: badge.left; rightMargin: FiliTheme.space2; top: parent.top; topMargin: 4 }
                text: row.modelData.title
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: FiliTheme.brume
                font { family: FiliTheme.font; pixelSize: FiliTheme.size; weight: row.modelData.unread > 0 ? FiliTheme.weightAccent : Font.Normal }
            }
            Text {
                anchors { left: parent.left; leftMargin: FiliTheme.space2; right: badge.left; rightMargin: FiliTheme.space2; bottom: parent.bottom; bottomMargin: 4 }
                text: view.snippet(row.modelData.last)
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: FiliTheme.ardoise
                font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
            }
            Text {
                id: badge
                anchors { right: parent.right; rightMargin: FiliTheme.space2; verticalCenter: parent.verticalCenter }
                text: row.modelData.unread > 0 ? String(row.modelData.unread) : ""
                color: FiliTheme.sable
                font { family: FiliTheme.font; pixelSize: FiliTheme.sizeList; weight: FiliTheme.weightAccent }
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: view.show(row.modelData.id)
            }
        }
    }
    Text {
        visible: view.notice !== ""
        Layout.fillWidth: true
        Layout.leftMargin: FiliTheme.space2
        text: view.notice
        wrapMode: Text.Wrap
        color: view.failed ? FiliTheme.cendre : FiliTheme.ardoise
        font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
    }
    PanelSection { visible: view.current === 0 && view.accounts.length > 0; text: FiliI18n.tr("ACCOUNTS") }
    Repeater {
        model: view.current === 0 ? view.accounts : []
        Text {
            required property var modelData
            Layout.fillWidth: true
            Layout.leftMargin: FiliTheme.space2
            text: (modelData.self_name || modelData.name) + " · " + view.stateWord(modelData)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            color: modelData.state === "connected" ? FiliTheme.ardoise : FiliTheme.sable
            font { family: FiliTheme.font; pixelSize: FiliTheme.sizeSmall }
        }
    }
    PanelButton {
        Layout.topMargin: FiliTheme.space1
        visible: view.current === 0
        objectName: "open-app"
        glyph: "\uf08e"
        label: FiliI18n.tr("Open Conversations")
        dim: true
        onClicked: {
            FiliPanel.close();
            FiliTheme.run("fili-im");
        }
    }
}
