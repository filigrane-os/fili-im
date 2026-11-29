// The platform tab remembered for each person (qml/PersonTabs.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "person_tabs"
    PersonTabs { id: t; property string saved: ""; onChanged: json => saved = json }
    function init() { t.byPerson = {}; t.saved = ""; }

    function test_a_person_reopens_on_the_last_platform_tab() {
        compare(t.recall(1, [1, 2]), 0, "All conversations at first");
        t.remember(1, 2, [1, 2]);
        compare(t.recall(1, [1, 2]), 2);
        compare(JSON.parse(t.saved)["1"], 2, "the choice is saved");
    }
    function test_each_person_keeps_their_own_tab() {
        t.remember(1, 2, [1, 2]);
        t.remember(3, 4, [3, 4]);
        compare(t.recall(1, [1, 2]), 2);
        compare(t.recall(3, [3, 4]), 4);
    }
    function test_back_to_all_forgets_the_platform() {
        t.remember(1, 2, [1, 2]);
        t.remember(1, 0, [1, 2]);
        compare(t.recall(1, [1, 2]), 0);
        compare(t.byPerson[1], undefined);
    }
    function test_a_platform_gone_falls_back_to_all() {
        t.remember(1, 2, [1, 2]);
        compare(t.recall(1, [1, 5]), 0, "the remembered conversation is no longer one of the person's");
    }
    function test_a_single_conversation_remembers_nothing() {
        t.remember(7, 7, [7]);
        compare(t.saved, "");
    }
    function test_load_survives_a_broken_value() {
        t.load("{not json");
        compare(Object.keys(t.byPerson).length, 0);
        t.load('{"1":2}');
        compare(t.recall(1, [1, 2]), 2);
    }
}
