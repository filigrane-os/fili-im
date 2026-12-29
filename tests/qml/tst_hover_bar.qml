// The actions shown over a message (qml/HoverBar.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

Item {
    width: 400; height: 300
    Item {
        id: message
        x: 20; y: 100; width: 300; height: 60
        property bool deleted: false
        HoverHandler { id: hover }
        HoverBar {
            id: bar
            over: hover
            allowed: !message.deleted
            x: 4; y: -20; width: 100; height: 26
            // What the MouseArea of a button does when it appears under the pointer (QQuickMouseArea::itemChange): the hover is
            // delivered at once, at the cursor position rounded to whole pixels, here just out of the message. It needs the
            // real cursor, which a test cannot set.
            Item {
                id: button
                property bool deliver: false
                anchors.fill: parent
                onVisibleChanged: if (visible && deliver) test.mouseMove(message, 54, -1)
            }
        }
    }
    TestCase {
        id: test
        name: "hover_bar"
        when: windowShown
        function init() {
            failOnWarning(/Binding loop/);
            message.deleted = false;
            button.deliver = false;
            mouseMove(message, 200, 190);
            compare(bar.visible, false);
        }
        function test_shown_over_the_message() {
            mouseMove(message, 200, 40);
            compare(bar.visible, true);
            mouseMove(message, 200, 190);
            compare(bar.visible, false);
        }
        function test_stays_while_the_pointer_is_on_its_part_above_the_message() {
            mouseMove(message, 50, 30);
            mouseMove(message, 50, -10);
            compare(hover.hovered, false, "the pointer left the message");
            compare(bar.visible, true);
            mouseMove(message, 50, -40);
            compare(bar.visible, false);
        }
        function test_no_binding_loop_when_it_appears_under_the_pointer() {
            button.deliver = true;
            mouseMove(message, 54, 0);
            compare(bar.visible, true);
        }
        function test_not_shown_on_a_deleted_message() {
            message.deleted = true;
            mouseMove(message, 200, 40);
            compare(bar.visible, false);
            message.deleted = false;
            compare(bar.visible, true);
        }
    }
}
