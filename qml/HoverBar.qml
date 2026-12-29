// A bar shown while the pointer is over its message (`over`, the HoverHandler of the message) or over the bar itself, which
// reaches out of the message. `allowed` false: never shown.
// `shown` is set by the handlers, not bound to them: when the bar appears under the pointer, the mouse area of its button
// makes Qt deliver the hover at once, at the cursor position rounded to whole pixels. At the edge of the message that point
// is on the bar but out of the message: `over` changes while `visible` is still being written, a binding loop if `visible`
// is bound to it.
import QtQuick

Rectangle {
    id: bar
    required property HoverHandler over
    property bool allowed: true
    property bool shown: false
    visible: shown && allowed
    function follow() { shown = over.hovered || own.hovered; }
    HoverHandler { id: own; onHoveredChanged: bar.follow() }
    Connections { target: bar.over; function onHoveredChanged() { bar.follow(); } }
    Component.onCompleted: follow()
}
