// What became of a message of mine: one check = sent, two = delivered, two in the accent colour = read. Hidden for
// anything else (a message of someone else, pending, failed, deleted).
import QtQuick
import Fili.Im
import Fili.UI

Item {
    id: ticks
    property var message: null
    readonly property string state_: message && message.from_me && !message.deleted ? message.state : ""
    readonly property string word: state_ === "sent" ? Conversations.tr("Message sent")
        : state_ === "delivered" ? Conversations.tr("Delivered")
        : state_ === "read" ? Conversations.tr("Read") : ""
    readonly property bool twice: state_ === "delivered" || state_ === "read"
    visible: word !== ""
    width: !visible ? 0 : twice ? 16 : 12
    height: 12
    Accessible.role: Accessible.StaticText
    Accessible.name: word
    Repeater {
        model: ticks.visible ? (ticks.twice ? 2 : 1) : 0
        FiliIcon { required property int index; x: index * 4; name: "check"; size: 12; color: ticks.state_ === "read" ? FiliTheme.accentColor : FiliTheme.muted }
    }
    HoverHandler { onHoveredChanged: hovered ? tooltip.show(ticks, { text: ticks.word }) : tooltip.hide(ticks) }
}
