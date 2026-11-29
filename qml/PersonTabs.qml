// The platform tab last used with each person who has several conversations (canonical chat id -> chat id of the
// platform, absent = All conversations), so opening the person again comes back to it. Saved by the window (uiSet).
import QtQml

QtObject {
    property var byPerson: ({})
    signal changed(string json)
    // `members`: the chat ids of the person; a single conversation has no tabs to remember
    function remember(id, scope, members) {
        if (!id || members.length < 2 || (byPerson[id] || 0) === scope) return;
        const map = Object.assign({}, byPerson);
        if (scope === 0 || !members.includes(scope)) delete map[id]; else map[id] = scope;
        byPerson = map;
        changed(JSON.stringify(map));
    }
    // The tab to show: the remembered one while it is still one of the person's conversations, else All (0)
    function recall(id, members) {
        const s = byPerson[id] || 0;
        return members.includes(s) ? s : 0;
    }
    function load(json) {
        try { byPerson = JSON.parse(json || "{}") || {}; } catch (e) { byPerson = {}; }
    }
}
