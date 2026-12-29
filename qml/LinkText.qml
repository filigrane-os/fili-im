// The rich text of a message: its plain text escaped, line breaks kept, and the web addresses in it turned into links.
// Nothing a message holds is read as HTML: only the <a> tags written here reach the text.
import QtQml

QtObject {
    function escapeHtml(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }
    // The address without the punctuation of the sentence around it; a closing bracket stays when the address opened it
    function trimmed(url) {
        for (;;) {
            const last = url.charAt(url.length - 1);
            const open = ({ ")": "(", "]": "[" })[last];
            const extra = open ? url.split(last).length > url.split(open).length : /[.,;:!?…»”’*]/.test(last);
            if (!extra) return url;
            url = url.slice(0, -1);
        }
    }
    function html(text, color) {
        const re = /\b(?:https?:\/\/|www\.)[^\s<>"']+/gi;
        let out = "", from = 0, m;
        while ((m = re.exec(text)) !== null) {
            const url = trimmed(m[0]);
            // "https://" or "www." alone is no address
            if (!/^(?:https?:\/\/|www\.)[^\s.\/]/i.test(url)) continue;
            // The scheme in lower case: openUrl only takes http:// and https://
            const href = /^www\./i.test(url) ? "https://" + url : url.replace(/^https?/i, s => s.toLowerCase());
            out += escapeHtml(text.slice(from, m.index)) + "<a href=\"" + escapeHtml(href) + "\" style=\"color:" + color + "\">" + escapeHtml(url) + "</a>";
            from = m.index + url.length;
        }
        return out + escapeHtml(text.slice(from));
    }
}
