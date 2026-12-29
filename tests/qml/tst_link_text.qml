// The links of a message (qml/LinkText.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "link_text"
    when: windowShown
    width: 400; height: 100
    visible: true
    LinkText { id: l }
    TextEdit {
        id: edit
        property string opened: ""
        width: 400
        readOnly: true
        selectByMouse: true
        textFormat: TextEdit.RichText
        onLinkActivated: link => opened = link
    }

    function a(href, shown) { return "<a href=\"" + href + "\" style=\"color:#fff\">" + (shown || href) + "</a>"; }

    function test_an_address_becomes_a_link() {
        compare(l.html("https://example.org/3aBcDeFgHiJkLmNo7", "#fff"), a("https://example.org/3aBcDeFgHiJkLmNo7"));
        compare(l.html("a http://x.fr b https://y.fr/z", "#fff"), "a " + a("http://x.fr") + " b " + a("https://y.fr/z"));
        compare(l.html("www.x.fr", "#fff"), a("https://www.x.fr", "www.x.fr"));
        compare(l.html("Https://x.fr", "#fff"), a("https://x.fr", "Https://x.fr"));
    }
    function test_the_punctuation_around_stays_out() {
        compare(l.html("(see https://x.fr/a).", "#fff"), "(see " + a("https://x.fr/a") + ").");
        compare(l.html("https://x.fr/a_(b)!", "#fff"), a("https://x.fr/a_(b)") + "!");
    }
    function test_the_text_is_never_html() {
        compare(l.html("<b>1 & 2</b>", "#fff"), "&lt;b&gt;1 &amp; 2&lt;/b&gt;");
        compare(l.html("https://x.fr/?a=1&b=2", "#fff"), a("https://x.fr/?a=1&amp;b=2"));
        compare(l.html("https:// www.", "#fff"), "https:// www.");
    }
    function test_a_click_opens_the_address() {
        edit.text = l.html("https://x.fr/?a=1&b=2", "#fff");
        mouseClick(edit, 20, 8);
        compare(edit.opened, "https://x.fr/?a=1&b=2");
    }
}
