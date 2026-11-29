// The player address of a streamed or saved video (qml/PlayerSource.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "player_source"
    PlayerSource { id: s }

    function test_a_stream_is_played_as_is() {
        compare(s.url("http://127.0.0.1:35271/token"), "http://127.0.0.1:35271/token");
    }
    function test_a_saved_file_is_a_file_url() {
        compare(s.url("/home/u/.local/share/fili-im/media/whatsapp-1/in/6866.mp4"),
                "file:///home/u/.local/share/fili-im/media/whatsapp-1/in/6866.mp4");
        compare(s.url("/tmp/a b.mp4"), "file:///tmp/a%20b.mp4");
    }
    function test_switching_from_stream_to_file_never_gives_a_relative_or_qrc_url() {
        // The stream fails, the saved copy replaces it: the old rule (remote = true) gave a bare path, read as qrc:/
        for (const p of ["http://127.0.0.1:1/x", "/home/u/v.mp4"]) {
            const u = s.url(p);
            verify(/^(file|https?):\/\//.test(u), u);
        }
    }
    function test_no_path_no_source() {
        compare(s.url(""), "");
        compare(s.url(undefined), "");
    }
}
