// Clock and seeking of the inline audio player (qml/AudioTime.qml). Run by scripts/run-qml-tests.sh (make test).
import QtQuick
import QtTest
import "../../qml"

TestCase {
    name: "audio_time"
    AudioTime { id: t }

    function test_clock() {
        compare(t.clock(0), "0:00");
        compare(t.clock(7400), "0:07");
        compare(t.clock(65000), "1:05");
        compare(t.clock(3723000), "1:02:03");
        compare(t.clock(-5), "0:00");
        compare(t.clock(undefined), "0:00");
    }
    function test_seek_is_clamped_to_the_clip() {
        compare(t.seekTo(50, 200, 60000), 15000);
        compare(t.seekTo(-10, 200, 60000), 0);
        compare(t.seekTo(260, 200, 60000), 60000);
    }
    function test_no_track_or_no_duration_seeks_nowhere() {
        compare(t.seekTo(50, 0, 60000), 0);
        compare(t.seekTo(50, 200, 0), 0);
    }
}
