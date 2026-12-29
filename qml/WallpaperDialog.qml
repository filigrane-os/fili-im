// The background of a conversation: a pattern, its colour and the colour behind it, with a preview. "Use as Default" gives it
// to every conversation without a background of its own.
import QtQuick
import Fili.Im
import Fili.UI

FiliDialog {
    id: dlg
    property var members: []
    property var choice: wallpapers.none
    title: Conversations.tr("Conversation Background")
    confirmLabel: Conversations.tr("Apply")
    cancelLabel: Conversations.tr("Cancel")
    cardWidth: 520
    function show(ids) {
        members = ids;
        choice = wallpapers.of(ids);
        open();
    }
    function change(part) { choice = Object.assign({}, choice, part); }
    onAccepted: wallpapers.set(members, choice)
    readonly property var names: ({
        plain: Conversations.tr("Plain"), dots: Conversations.tr("Dots"), grid: Conversations.tr("Grid"), stripes: Conversations.tr("Stripes"),
        zigzag: Conversations.tr("Zigzag"), waves: Conversations.tr("Waves"), scales: Conversations.tr("Scales"), hexagons: Conversations.tr("Hexagons"),
        diamonds: Conversations.tr("Diamonds"), circles: Conversations.tr("Circles"), crosses: Conversations.tr("Crosses"), hearts: Conversations.tr("Hearts")
    })
    actions: FiliButton {
        label: Conversations.tr("Use as Default")
        onClicked: { wallpapers.set([], dlg.choice); wallpapers.set(dlg.members, dlg.choice); dlg.close(); }
    }

    component Label: Text {
        font.family: FiliTheme.font
        font.pixelSize: FiliTheme.sizeList
        color: FiliTheme.textSecondary
    }
    // A row of colours: the one of the theme, a few that go together, any other as #rrggbb
    component Colours: Flow {
        id: row
        property string name
        property string value
        property var list: []
        signal chose(string color)
        width: parent.width
        spacing: FiliTheme.space2
        // The field shows the choice, unless it is being typed
        onValueChanged: if (!hex.hasFocus) hex.text = value
        Repeater {
            model: [""].concat(row.list)
            // As high as the field, so that the colours are centred on it
            Item {
                id: slot
                required property string modelData
                width: swatch.width
                height: hex.height
                Rectangle {
                    id: swatch
                    readonly property bool on: row.value.toLowerCase() === slot.modelData
                    width: slot.modelData === "" ? auto.implicitWidth + 2 * FiliTheme.space2 : 22
                    height: 22
                    radius: FiliTheme.radiusControl
                    color: slot.modelData === "" ? FiliTheme.background : slot.modelData
                    border.width: on ? 2 : FiliTheme.borderWidth
                    border.color: on ? FiliTheme.accentColor : FiliTheme.border
                    Text { id: auto; visible: slot.modelData === ""; anchors.centerIn: parent; text: Conversations.tr("Theme"); font.family: FiliTheme.font; font.pixelSize: FiliTheme.sizeSmall; color: FiliTheme.text }
                    anchors.verticalCenter: parent.verticalCenter
                    activeFocusOnTab: true
                    Keys.onSpacePressed: row.chose(slot.modelData)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: row.name + " " + (slot.modelData === "" ? Conversations.tr("Theme") : slot.modelData)
                    Accessible.checked: on
                    FocusRing {}
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { hex.blurField(); row.chose(slot.modelData); } }
                }
            }
        }
        FiliTextField {
            id: hex
            width: 92
            placeholder: "#rrggbb"
            error: text !== "" && !wallpapers.isColor(text)
            onTextEdited: if (text === "" || wallpapers.isColor(text)) row.chose(text)
            Component.onCompleted: text = row.value
        }
    }

    // What it looks like, with a message of each side
    Rectangle {
        width: parent.width
        height: 116
        color: "transparent"
        border.width: FiliTheme.borderWidth
        border.color: FiliTheme.border
        Wallpaper { anchors { fill: parent; margins: FiliTheme.borderWidth } choice: dlg.choice }
        component Sample: Rectangle {
            property alias text: sampleText.text
            width: Math.min(sampleText.implicitWidth, parent.width - 4 * FiliTheme.space4) + 2 * FiliTheme.space3
            height: sampleText.implicitHeight + 2 * FiliTheme.space2
            radius: FiliTheme.radiusWindow
            color: FiliTheme.surface
            border.width: FiliTheme.borderWidth
            border.color: FiliTheme.border
            Text { id: sampleText; anchors { fill: parent; leftMargin: FiliTheme.space3; rightMargin: FiliTheme.space3 } verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; font.family: FiliTheme.font; font.pixelSize: FiliTheme.size; color: FiliTheme.text }
        }
        Sample { x: FiliTheme.space4; y: FiliTheme.space3; text: Conversations.tr("Do you like this background?") }
        Sample { anchors { right: parent.right; bottom: parent.bottom; rightMargin: FiliTheme.space4; bottomMargin: FiliTheme.space3 } color: FiliTheme.surfaceActive; text: Conversations.tr("Yes, very much!") }
    }
    Label { text: Conversations.tr("Pattern") }
    Grid {
        id: grid
        columns: 6
        columnSpacing: FiliTheme.space2
        rowSpacing: FiliTheme.space2
        width: parent.width
        Repeater {
            model: wallpapers.patterns
            Column {
                id: cell
                required property var modelData
                readonly property bool on: dlg.choice.pattern === modelData.key
                width: (grid.width - 5 * grid.columnSpacing) / 6
                spacing: 2
                Rectangle {
                    width: parent.width
                    height: 44
                    color: "transparent"
                    border.width: cell.on ? 2 : FiliTheme.borderWidth
                    border.color: cell.on ? FiliTheme.accentColor : FiliTheme.border
                    Wallpaper { anchors { fill: parent; margins: parent.border.width } choice: ({ pattern: cell.modelData.key, bg: dlg.choice.bg, fg: dlg.choice.fg }) }
                    activeFocusOnTab: true
                    Keys.onSpacePressed: dlg.change({ pattern: cell.modelData.key })
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: dlg.names[cell.modelData.key]
                    Accessible.checked: cell.on
                    FocusRing {}
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dlg.change({ pattern: cell.modelData.key }) }
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: dlg.names[cell.modelData.key]
                    font.family: FiliTheme.font
                    font.pixelSize: FiliTheme.sizeSmall
                    color: cell.on ? FiliTheme.text : FiliTheme.textSecondary
                }
            }
        }
    }
    // How many shapes: the preview shows it, the samples of the grid stay as they are
    Row {
        visible: dlg.choice.pattern !== "plain"
        spacing: FiliTheme.space3
        Label { width: 100; height: density.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; text: Conversations.tr("Density") }
        Label { height: density.height; verticalAlignment: Text.AlignVCenter; text: Conversations.tr("Few") }
        FiliSlider {
            id: density
            width: 200
            steps: 6
            value: ((dlg.choice.density || 0) + 3) / 6
            Accessible.name: Conversations.tr("Density")
            onMoved: v => dlg.change({ density: Math.round(v * 6) - 3 })
        }
        Label { height: density.height; verticalAlignment: Text.AlignVCenter; text: Conversations.tr("Many") }
    }
    Label { text: Conversations.tr("Background colour") }
    Colours {
        name: Conversations.tr("Background colour")
        value: dlg.choice.bg
        list: ["#10151c", "#1f2a38", "#20332c", "#33222b", "#2e2640", "#e9e4d8", "#dce8ef", "#dfeadd", "#f3dfe0", "#ffffff"]
        onChose: c => dlg.change({ bg: c })
    }
    Label { visible: dlg.choice.pattern !== "plain"; text: Conversations.tr("Pattern colour") }
    Colours {
        visible: dlg.choice.pattern !== "plain"
        name: Conversations.tr("Pattern colour")
        value: dlg.choice.fg
        list: ["#3a4a5e", "#4f7a66", "#8a5566", "#6d5c9a", "#b08d4f", "#c7b99a", "#9db8c9", "#a3c09d", "#d8a5aa", "#ffffff"]
        onChose: c => dlg.change({ fg: c })
    }
}
