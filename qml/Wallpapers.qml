// The backgrounds of the conversations: the patterns (small SVG tiles that repeat), and the choice kept for each
// conversation: {pattern, bg, fg, density}, the colours as "#rrggbb", "" to follow the theme. Key 0 is the default, for the
// conversations without a choice of their own. Saved by the window (uiSet).
import QtQml

QtObject {
    id: store
    // key, tile width and height, SVG path; `fill`: the path is filled, otherwise it is a line of 1 px; `at`: the path is a
    // mark around 0,0 put at these places of the tile
    readonly property var patterns: [
        { key: "plain", w: 0, h: 0, d: "" },
        { key: "dots", w: 20, h: 20, at: [[10, 10]], d: "M-1.6 0a1.6 1.6 0 1 0 3.2 0a1.6 1.6 0 1 0 -3.2 0Z", fill: true },
        { key: "grid", w: 24, h: 24, d: "M0 12H24M12 0V24" },
        { key: "stripes", w: 14, h: 14, d: "M-2 2L2 -2M-2 16L16 -2M12 16L16 12" },
        { key: "zigzag", w: 24, h: 14, d: "M-6 4L0 10L6 4L12 10L18 4L24 10L30 4" },
        { key: "waves", w: 40, h: 16, d: "M-20 8Q-10 16 0 8T20 8T40 8T60 8" },
        { key: "scales", w: 32, h: 32, d: "M0 16A16 16 0 0 1 32 16M-16 32A16 16 0 0 1 16 32M16 32A16 16 0 0 1 48 32" },
        { key: "hexagons", w: 28, h: 48, d: "M14 0V8L28 16V32L14 40V48M14 8L0 16V32L14 40" },
        { key: "diamonds", w: 24, h: 32, d: "M12 0L24 16L12 32L0 16Z" },
        { key: "circles", w: 32, h: 32, d: "M0 16a16 16 0 1 0 32 0a16 16 0 1 0 -32 0ZM-16 0a16 16 0 1 0 32 0a16 16 0 1 0 -32 0ZM16 0a16 16 0 1 0 32 0a16 16 0 1 0 -32 0ZM-16 32a16 16 0 1 0 32 0a16 16 0 1 0 -32 0ZM16 32a16 16 0 1 0 32 0a16 16 0 1 0 -32 0Z" },
        { key: "crosses", w: 24, h: 24, at: [[12, 12]], d: "M0 -4V4M-4 0H4" },
        { key: "hearts", w: 36, h: 36, at: [[9, 9], [27, 27]], d: "M0 5C-7 0 -4 -5 0 -2C4 -5 7 0 0 5Z", fill: true }
    ]
    readonly property var none: ({ pattern: "plain", bg: "", fg: "", density: 0 })
    property var byChat: ({})
    signal changed(string json)

    function patternOf(key) { return patterns.find(p => p.key === key) || patterns[0]; }
    function isColor(s) { return /^#[0-9a-f]{6}$/i.test(s); }
    // density: -3 (few) to 3 (many), 0 as drawn above. The factor on the distances of the tile
    function spread(density) { return Math.pow(2, -(density || 0) / 2); }
    // The tile in whole pixels, so that the repeats meet
    function tileSize(key, density) {
        const p = patternOf(key), k = spread(density);
        return { w: Math.round(p.w * k), h: Math.round(p.h * k) };
    }
    // The tile as an image source; `color`: "#rrggbb". A line keeps its width and a mark its size whatever the density; marks
    // shrink only when they would touch each other
    function tile(key, color, opacity, density) {
        const p = patternOf(key);
        if (p.d === "" || !isColor(color)) return "";
        const t = tileSize(key, density), k = spread(density), mark = Math.min(1, 1.3 * k);
        const line = 1 / (p.at ? mark : k);
        const paint = p.fill ? "fill=\"" + color + "\" fill-opacity=\"" + opacity + "\""
                             : "fill=\"none\" stroke=\"" + color + "\" stroke-opacity=\"" + opacity + "\" stroke-width=\"" + line + "\"";
        const put = p.at ? p.at.map(c => "translate(" + c[0] * t.w / p.w + " " + c[1] * t.h / p.h + ") scale(" + mark + ")")
                         : ["scale(" + t.w / p.w + " " + t.h / p.h + ")"];
        return "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + t.w + "\" height=\"" + t.h
            + "\" viewBox=\"0 0 " + t.w + " " + t.h + "\">" + put.map(m => "<path transform=\"" + m + "\" d=\"" + p.d + "\" " + paint + "/>").join("") + "</svg>");
    }
    function clean(c) {
        const o = c && typeof c === "object" ? c : {};
        return { pattern: patternOf(o.pattern).key, bg: isColor(o.bg) ? o.bg : "", fg: isColor(o.fg) ? o.fg : "",
                 density: Number.isInteger(o.density) ? Math.max(-3, Math.min(3, o.density)) : 0 };
    }
    // `members`: the chat ids of the person (one background for all their platforms), or [] for the default
    function of(members) {
        const own = members.find(id => byChat[id] !== undefined);
        return own !== undefined ? byChat[own] : (byChat[0] || none);
    }
    function set(members, choice) {
        const map = Object.assign({}, byChat);
        members.forEach(id => delete map[id]);
        map[members.length ? members[0] : 0] = clean(choice);
        byChat = map;
        changed(JSON.stringify(map));
    }
    function load(json) {
        const map = {};
        try {
            const read = JSON.parse(json || "{}") || {};
            Object.keys(read).forEach(id => map[id] = clean(read[id]));
        } catch (e) { }
        byChat = map;
    }
}
