// The conversations already shown, kept in memory while the window is open: coming back to one shows it at once, then what
// the daemon answers is merged into it. Nothing is written to disk.
import QtQml

QtObject {
    // The conversations kept, and the messages kept of each (its end; the older ones are loaded by scrolling up, as usual)
    property int chats: 20
    property int tail: 120
    property var kept: []       // [{ key, messages, more }], the last one shown at the end
    // What was found out about a message (path of its picture, title of its video): a bubble built again has its size at once
    property var facts: ({})

    function store(key, messages, more) {
        if (key === "" || messages.length === 0) return;
        const cut = messages.length > tail;
        kept = kept.filter(k => k.key !== key).concat([{ key: key, messages: cut ? messages.slice(-tail) : messages, more: more || cut }]).slice(-chats);
    }
    function recall(key) { return kept.find(k => k.key === key) || null; }
    function note(id, fact) { facts[id] = Object.assign({}, facts[id], fact); }
    function known(id) { return facts[id] || {}; }

    // `shown` brought up to date with the newest messages of each conversation, `answers`: [{ chat, list }]; `page`: how many
    // were asked for. A message that did not change stays the same object. null: too much came in meanwhile, the two do not
    // meet and the answer has to replace what is shown
    function merge(shown, answers, page) {
        let next = shown;
        const oldest = shown.length ? shown[0].timestamp : 0;
        for (const a of answers) {
            const fresh = new Map(a.list.map(m => [m.id, m]));
            const had = next.filter(m => m.chat === a.chat);
            const full = a.list.length >= page;
            if (full && !had.some(m => fresh.has(m.id))) return null;
            // Older than the answer: nothing is known about them, they stay. The others are gone when they are not in it
            const from = full ? Math.min(...a.list.map(m => m.timestamp)) : -1;
            const ids = new Set(had.map(m => m.id));
            next = next.filter(m => m.chat !== a.chat || fresh.has(m.id) || m.timestamp <= from)
                .map(m => { const f = m.chat === a.chat ? fresh.get(m.id) : undefined; return f && JSON.stringify(f) !== JSON.stringify(m) ? f : m; })
                .concat(a.list.filter(m => !ids.has(m.id) && m.timestamp >= oldest));
        }
        return next.slice().sort((a, b) => (a.timestamp - b.timestamp) || (a.id - b.id));
    }
}
