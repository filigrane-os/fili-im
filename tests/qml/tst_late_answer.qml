// An answer that comes once its bubble is gone, the way Bubble.qml guards itself (`life`). Run by scripts/run-qml-tests.sh.
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "late answer"
    MessageCache { id: messageCache }
    property var answer: null
    function ask(then) { answer = then; }
    Component {
        id: bubble
        Item {
            property var message: ({ id: 5 })
            property string thumbPath: ""
            readonly property var life: ({ on: true })
            Component.onDestruction: life.on = false
            Component.onCompleted: {
                const alive = life, id = message.id, cache = messageCache;
                ask(r => { cache.note(id, { thumb: r.path }); if (!alive.on) return; thumbPath = r.path; });
            }
        }
    }
    function test_while_shown() {
        const b = bubble.createObject(this);
        answer({ path: "/a" });
        compare(b.thumbPath, "/a");
        b.destroy();
    }
    function test_once_gone() {
        const b = bubble.createObject(this);
        b.destroy();
        wait(50);
        answer({ path: "/late" });
        compare(messageCache.known(5).thumb, "/late");
    }
}
