// Sidebar on the kit (night ink look of fili-ui 0.9): Inbox (All, Unread) and Accounts (one row per account, a dot of its
// state and the state in words), foldable sections; the user's presence and Add Account at the bottom.
import QtQuick
import Fili.Im
import Fili.UI

FiliSidebar {
    id: side
    function stateWord(a) {
        const words = {
            connected: Conversations.tr("connected"), connecting: Conversations.tr("connecting"),
            needs_pairing: Conversations.tr("needs pairing"), logged_out: Conversations.tr("signed out"),
            banned: Conversations.tr("blocked"), phone_offline: Conversations.tr("phone offline"), error: Conversations.tr("error"), offline: Conversations.tr("offline")
        };
        return words[a.state] || a.state;
    }
    // The dot of an account: its presence once connected, muted while it connects, danger when it needs the user
    function stateColor(a) {
        if (a.state === "connected") return win.presenceColor(win.presenceOf(a.key));
        if (a.state === "connecting") return FiliTheme.muted;
        return FiliTheme.danger;
    }
    function pairFirst() {
        const a = win.accounts.find(x => x.state === "needs_pairing" || x.state === "logged_out");
        if (a) win.startPairing(a.key);
    }
    // With several platforms the account is named by its platform (and by its owner when a platform has two accounts)
    function accountLabel(a) {
        if (!win.multi) return a.self_name || side.platformName(a.platform);
        const same = win.accounts.filter(x => x.platform === a.platform).length > 1;
        return side.platformName(a.platform) + (same && a.self_name ? " · " + a.self_name : "");
    }
    function platformName(p) { return win.platformName(p); }

    FiliSidebarSection {
        title: Conversations.tr("Inbox")
        count: win.unreadTotal > 0 ? String(win.unreadTotal) : ""
        FiliSidebarRow {
            iconName: "inbox"
            label: Conversations.tr("All")
            selected: win.filter === "all"
            count: win.unreadTotal > 0 ? String(win.unreadTotal) : ""
            unread: win.unreadTotal > 0
            onClicked: win.filter = "all"
            onContextRequested: (x, y) => win.openInboxMenu(x, y)
        }
        FiliSidebarRow {
            iconName: "mail-unread"
            label: Conversations.tr("Unread")
            selected: win.filter === "unread"
            onClicked: win.filter = "unread"
            onContextRequested: (x, y) => win.openInboxMenu(x, y)
        }
    }
    FiliSidebarSection {
        title: Conversations.tr("Accounts")
        Repeater {
            model: win.accounts
            FiliSidebarRow {
                required property var modelData
                // Full: a dot of the state. Folded: the account's icon with the dot of its state under it
                dotColor: side.folded ? "transparent" : side.stateColor(modelData)
                iconName: side.folded ? ({ whatsapp: "whatsapp", gmessages: "gmessages" })[modelData.platform] || "chat" : ""
                railDot: side.stateColor(modelData)
                label: side.accountLabel(modelData)
                // Connected: the dot says the presence; otherwise the state in words
                count: modelData.state === "connected" || side.folded ? "" : side.stateWord(modelData)
                selected: win.filter === "account:" + modelData.key
                onClicked: win.filter = "account:" + modelData.key
                onContextRequested: (x, y) => win.openAccountMenu(modelData, x, y)
            }
        }
    }

    actions: [
        // Presence of the user (a click opens the four choices), as wide as the rows above: out of the padding of the actions
        Item {
            width: 1
            height: statusRow.height
            FiliSidebarRow {
                id: statusRow
                x: -(FiliTheme.space2 + 2)
                width: side.width - FiliTheme.borderWidth
                dotColor: win.presenceColor(win.presence)
                label: win.presenceLabel(win.presence)
                count: side.folded ? "" : "▾"
                onClicked: { const p = statusRow.mapToItem(null, FiliTheme.space3, 0); win.openStatusMenu(p.x, p.y - 4 * 26 - 12); }
            }
        },
        FiliButton {
            visible: !side.folded
            label: Conversations.tr("Add Account…")
            onClicked: { const p = mapToItem(null, 0, 0); win.addAccount(p.x, p.y - 80); }
        },
        // Folded: the plus under the status
        Item {
            visible: side.folded
            width: 1
            height: side.folded ? addRow.height : 0
            FiliSidebarRow {
                id: addRow
                x: -(FiliTheme.space2 + 2)
                width: side.width - FiliTheme.borderWidth
                iconName: "plus"
                label: Conversations.tr("Add Account…")
                onClicked: { const p = addRow.mapToItem(null, FiliTheme.space3, 0); win.addAccount(p.x, p.y - 80); }
            }
        }
    ]
}
