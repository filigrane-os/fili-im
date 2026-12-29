// The conversations kept in memory (qml/MessageCache.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "message cache"
    MessageCache { id: c; chats: 2; tail: 3 }
    function init() { c.kept = []; c.facts = {}; }
    function msg(id, chat, text) { return { id: id, chat: chat || 1, timestamp: id * 10, text: text || "" }; }
    function ids(list) { return list.map(m => m.id).join(" "); }

    function test_only_the_last_conversations_are_kept() {
        c.store("1", [msg(1)], false);
        c.store("2", [msg(2)], false);
        c.store("1", [msg(1)], false);
        c.store("3", [msg(3)], false);
        verify(c.recall("1") !== null);
        compare(c.recall("2"), null);
        compare(c.recall("9"), null);
    }
    function test_the_end_of_a_long_one_is_kept() {
        c.store("1", [1, 2, 3, 4, 5].map(i => msg(i)), false);
        compare(ids(c.recall("1").messages), "3 4 5");
        verify(c.recall("1").more, "the older ones can be loaded again");
    }
    function test_nothing_changed_nothing_replaced() {
        const shown = [msg(1), msg(2)];
        const next = c.merge(shown, [{ chat: 1, list: [msg(2), msg(1)] }], 60);
        verify(next[0] === shown[0] && next[1] === shown[1] && next.length === 2);
    }
    function test_new_changed_and_deleted() {
        const shown = [msg(1), msg(2), msg(3)];
        const next = c.merge(shown, [{ chat: 1, list: [msg(1), msg(3, 1, "edited"), msg(4)] }], 60);
        compare(ids(next), "1 3 4");
        verify(next[0] === shown[0]);
        compare(next[1].text, "edited");
    }
    function test_older_pages_and_other_platforms_stay() {
        const shown = [msg(1), msg(2, 7), msg(3), msg(4)];
        compare(ids(c.merge(shown, [{ chat: 1, list: [msg(4), msg(5)] }], 2)), "1 2 3 4 5");
        // Without an answer (the request failed) nothing is taken away
        compare(ids(c.merge(shown, [], 2)), "1 2 3 4");
        // Before the first message shown: comes by scrolling up
        compare(ids(c.merge([msg(3), msg(4)], [{ chat: 1, list: [msg(1), msg(3), msg(4)] }], 60)), "3 4");
    }
    function test_a_gap_replaces_everything() {
        compare(c.merge([msg(1), msg(2)], [{ chat: 1, list: [msg(8), msg(9)] }], 2), null);
    }
    function test_facts_add_up() {
        c.note(5, { path: "/a" });
        c.note(5, { title: "b" });
        compare(c.known(5).path, "/a");
        compare(c.known(5).title, "b");
        compare(c.known(6).path, undefined);
    }
}
