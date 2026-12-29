// A conversation background: a colour and a pattern over it, one small SVG tile repeated (no shader, drawn once).
import QtQuick
import QtQuick.Window
import Fili.UI

Rectangle {
    id: w
    property var choice: ({ pattern: "plain", bg: "", fg: "" })
    readonly property int density: choice.density || 0
    readonly property var shape: wallpapers.patternOf(choice.pattern)
    readonly property var tileSize: wallpapers.tileSize(choice.pattern, density)
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio)
    color: choice.bg !== "" ? choice.bg : FiliTheme.background
    clip: true
    function hex(c) { return "#" + [c.r, c.g, c.b].map(v => ("0" + Math.round(v * 255).toString(16)).slice(-2)).join(""); }
    // Drawn at the pixels of the screen, then brought back to size: the lines stay sharp on a scaled output
    Image {
        visible: w.shape.d !== ""
        width: Math.ceil(w.width * w.dpr)
        height: Math.ceil(w.height * w.dpr)
        scale: 1 / w.dpr
        transformOrigin: Item.TopLeft
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
        sourceSize: Qt.size(Math.round(w.tileSize.w * w.dpr), Math.round(w.tileSize.h * w.dpr))
        source: w.choice.fg !== "" ? wallpapers.tile(w.shape.key, w.choice.fg, 1, w.density) : wallpapers.tile(w.shape.key, w.hex(FiliTheme.muted), 0.35, w.density)
    }
}
