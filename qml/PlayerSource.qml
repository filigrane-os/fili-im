// The address the media player reads for a path given by the daemon: a local streaming address (http) as it is, a
// saved file as a file:// URL. Computed from the path itself, never from a binding on it: in a change handler such a
// binding may not be updated yet, and a path read with the wrong rule becomes relative, which QML resolves against
// qrc:/ ("Attempting to play invalid Qt resource").
import QtQml

QtObject {
    function url(path) {
        if (!path) return "";
        if (/^https?:\/\//.test(path)) return path;
        return "file://" + encodeURI(path);
    }
}
