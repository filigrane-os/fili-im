// The backgrounds of the conversations (qml/Wallpapers.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "wallpapers"
    Wallpapers { id: w; property string saved: ""; onChanged: json => saved = json }
    Image { id: image }
    function init() { w.load(""); w.saved = ""; }

    function test_each_conversation_has_its_own() {
        w.set([5], { pattern: "dots", bg: "#102030", fg: "" });
        w.set([7], { pattern: "waves", bg: "", fg: "#ffffff" });
        compare(w.of([5]).pattern, "dots");
        compare(w.of([7]).fg, "#ffffff");
        compare(w.of([9]).pattern, "plain");
    }
    function test_the_default_serves_those_without_a_choice() {
        w.set([5], { pattern: "dots", bg: "", fg: "" });
        w.set([], { pattern: "grid", bg: "", fg: "" });
        compare(w.of([5]).pattern, "dots");
        compare(w.of([9]).pattern, "grid");
        // Plain is a choice too
        w.set([9], w.none);
        compare(w.of([9]).pattern, "plain");
    }
    function test_a_person_keeps_one_background_on_every_platform() {
        w.set([5], { pattern: "dots", bg: "", fg: "" });
        compare(w.of([3, 5]).pattern, "dots");
        w.set([3, 5], { pattern: "grid", bg: "", fg: "" });
        compare(w.of([5, 3]).pattern, "grid");
        compare(Object.keys(w.byChat).length, 1);
    }
    function test_it_is_saved_and_read_back() {
        w.set([5], { pattern: "hearts", bg: "#102030", fg: "#aabbcc" });
        const json = w.saved;
        verify(json.indexOf("\n") < 0, "one line of the state file");
        w.load(json);
        compare(w.of([5]).bg, "#102030");
        compare(w.of([5]).fg, "#aabbcc");
    }
    function test_a_broken_value_is_plain() {
        w.load("{oops");
        compare(w.of([5]).pattern, "plain");
        w.load('{"5":{"pattern":"x","bg":"red\\"/>","fg":3},"6":null}');
        compare(w.of([5]).pattern, "plain");
        compare(w.of([5]).bg, "");
        compare(w.of([6]).fg, "");
    }
    function test_the_density_changes_the_distances() {
        w.set([5], { pattern: "hearts", bg: "", fg: "", density: 2 });
        w.load(w.saved);
        compare(w.of([5]).density, 2);
        compare(w.tileSize("hearts", 0).w, 36);
        compare(w.tileSize("hearts", 2).w, 18);
        compare(w.tileSize("hearts", -2).w, 72);
        // Out of range, or saved before there was a density
        w.load('{"5":{"pattern":"dots","density":40},"6":{"pattern":"dots"},"7":{"pattern":"dots","density":"x"}}');
        compare(w.of([5]).density, 3);
        compare(w.of([6]).density, 0);
        compare(w.of([7]).density, 0);
        for (const p of w.patterns.slice(1)) for (const d of [-3, 3]) {
            image.source = w.tile(p.key, "#ffffff", 1, d);
            tryCompare(image, "status", Image.Ready, 2000, p.key + " " + d);
            compare(image.implicitWidth, w.tileSize(p.key, d).w);
        }
    }
    function test_every_pattern_is_an_image() {
        for (const p of w.patterns.slice(1)) {
            image.source = w.tile(p.key, "#ffffff", 1);
            tryCompare(image, "status", Image.Ready, 2000, p.key);
            compare(image.implicitWidth, p.w);
            compare(image.implicitHeight, p.h);
        }
        compare(w.tile("plain", "#ffffff", 1), "");
    }
}
