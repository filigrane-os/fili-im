# Changelog

## 0.15.1

- A burst of messages in one conversation no longer silences the others: someone else writing meanwhile is announced.
- Menus: one taller than the window scrolls, a submenu without room beside its menu takes its place with a row to go back,
  and the arrow keys skip separators and unavailable entries in submenus too (fili-ui kit v0.46.0).

## 0.15.0

- Coming back to a conversation shows it at once, pictures included: it was emptied and read again each time. Only what
  changed meanwhile is updated.
- A conversation opens faster, above all with videos and links in it: the players and the buttons of a message are made when
  they are used, not for every message.
- Link previews are kept for 30 days (`~/.local/state/fili-im/previews.json`): they show at once when the window is opened
  again, without asking the site again, and the messages no longer move when their picture arrives.
- A preview that arrives after its conversation was left no longer causes an error.
- The web addresses in a message are links: a click opens them in the browser.
- The checks to pick messages no longer show under the pointer: they appear on every message once a first one is picked with
  Select in its menu (right click).
- A background for each conversation: eleven patterns that repeat, or none, with the colour of the pattern, the colour
  behind it and the density (few or many shapes). Right click on a conversation in the list, or beside its messages >
  Conversation Background…, the contact card, or the menu of the bar.
  "Use as Default" gives it to every conversation without one of its own.

## 0.14.1

- The actions of a message no longer cause a display loop when they appear under the pointer at the edge of the message (#43).

## 0.14.0

- Themes may bring ornaments ([decor] of the theme file, see the noel theme): snow, a frame and figures around the window, in the sidebar, on dialogs and buttons. A window that is already open takes them, and gives them back, when the theme changes. Nothing changes under a theme without them (fili-ui kit v0.43.1).
- Menus open at the pointer when the theme insets the content of the window.

## 0.13.2

- Messages missed while a connection was down arrive: Google Messages catches up when its connection recovers, the phone
  comes back or the link went quiet (and every 15 minutes), WhatsApp reconnects within 10 seconds and notices a dead
  connection after a suspend in 70 seconds instead of 3 minutes. The open conversation and the bar show the caught-up
  messages without reloading.

## 0.13.1

- The Messages panel of the bar calls fili-im by name: it found no chats on an installed system, where fili-im is a package in /usr/bin

## 0.13.0

- Messages panel of the fili-bar: reply without opening the window, voice messages included; a clicked notification
  opens the panel on its conversation.

## 0.12.0

- Received PDFs show their pages: the top of the first one in the bubble (with the number of pages), all of them in
  Quick Look (wheel, Up/Down, Page Up/Down). A PDF under 10 MB is downloaded when its message appears, like a picture.
  Needs poppler-utils.

## 0.11.0

- Share: Conversations declares that it receives files (`shell/share/fili-im.toml`). Choosing a conversation puts them in
  the message being written there; nothing is sent until you send it.
- `fili-im open CHAT --file FILE`.

## 0.10.0

- A Minimize button in the header (fili-ui 0.24.0): the window is put aside in the taskbar and comes back to its place (`fili-window`).

## 0.9.3 - 2026-12-05

- A window that needs you also tells the compositor: niri marks it urgent and its icon in the taskbar takes the accent.

## 0.9.2 - 2026-12-04

- Theme: fili-ui 0.20.0 (the theme's colours by name, secondary and info roles).

## 0.9.1 - 2026-12-04

- The window follows the theme in use, named themes included (Luxe...): the theme is read by the kit.

## 0.9.0 - 2026-12-03

- My messages show what became of them: one check = sent, two = delivered, two in the accent colour = read (hover for
  the word), in the conversation and on the last message in the list of conversations. Google Messages now reports delivered and read too.
- "Find a conversation" is a bare field, without a frame.
- fili-ui kit v0.18.0.

## 0.8.0 - 2026-12-03

- The sidebar folds to a rail instead of disappearing in a narrow window: each account shows its platform with a dot of
  its state. Button at the start of the header, Ctrl+B (outside text fields), and by itself below 900 px.
- `send --file` sends files to a conversation (used by the Share sheet of the other applications).
- Contacts that are only a number get their name from the address book (Rolodex) when it is installed; Conversations
  also provides its contacts and their pictures to it.
- The reply banner stays on one line when the quoted message has several.
- fili-ui kit v0.16.0.

## 0.7.0 - 2026-12-02

- The "Text" view: a switch bubbles / text in the header of a conversation (also Ctrl+1, Ctrl+2 and View > As Bubbles / As
  Text in the bar). The conversation becomes one text where a selection runs over as many messages as one wants (drag,
  Shift+click, Ctrl+A, Copy); Ctrl + drag takes a block (the times, the names). Only the last 500 messages are laid out,
  "Load earlier messages" shows more.
- Picking messages: a check appears on a message under the pointer (also Select in its menu); a click on a message then
  picks it, Shift+click picks the range from the last one. A bar says "N selected" with Copy (one line per message, with the
  time and the name) and Cancel; Esc cancels, Ctrl+A picks every message.
- The name of the contact in the header no longer runs under the new switch in a narrow window.
- fili-ui kit v0.13.0.

## 0.6.0 - 2026-12-01

- Private reading (Ctrl+Shift+P, the eye in the header, the menu of the bar): opening a conversation neither sends a read
  receipt nor marks it read, so it stays unread until "Mark as Read"; the footer says it is on, and it is kept across
  launches.
- Google Messages: a picture that comes without its full-size file (an MMS) shows its thumbnail instead of an empty
  frame; pictures received before this version load on a click, and when the phone has not sent the file the footer says
  why.
- The download button of a message saves its file in Downloads (it opened Quick Look) and the footer shows its path, a
  click opens it; Open and Save to Downloads are also in the message's More menu.
- Opening a link or a file from a conversation focuses the browser (or the default handler) instead of leaving the focus in
  Conversations.
- fili-ui kit v0.9.1 and the night ink look of Facteur: header, sidebar under small-capital headings, list on the neutral selection, empty states with the Filigrane mark.
- Voice messages and audio files play in their bubble.

## 0.5.1 - 2026-11-29

- A received video plays in place in its bubble; its button or Space continues it in Quick Look.
- Quick Look plays streamed videos again instead of "Attempting to play invalid Qt resource".
- A window that was killed no longer stays a zombie nor keeps the next one from opening.

- The daemon runs as `fili-im-daemon` in ps, top and pkill, so it is never mistaken for the window.
- A person with conversations on several platforms opens again on the platform tab last used with them instead of
  All conversations; the choice is kept across sessions.

## 0.5.0 - 2026-11-26

- The Window button of the header is the kit's (`fili-ui` v0.7.1): a click maximizes the column (niri's Mod+F) or gives it back its
  width, and its picture shows which; resting the pointer on it for a second opens the window panel, a right click opens it at once.
- A clearer selection from the kit: the current tab, the selected sidebar row and selected text are a translucent wash of the accent
  instead of grey steps; the kit's dialogs have a × at the top right.
- The bar module shows unread messages in the normal text colour instead of the warning yellow.
- `make run` starts the development build with the QML read from `qml/`: a change of a .qml file needs no build.

## 0.4.2 - 2026-11-26

- The text and the placeholder of the composer sit in the middle of the field again (0.4.1 put them low).

## 0.4.1 - 2026-11-26

- Each conversation keeps its draft (text and files waiting) when you switch to another one, until it is sent or emptied.
- A long message scrolls inside the composer, which grows up to 140 px: the line being typed stays in view.
- Enter makes a new line and Shift+Enter sends (they were the other way round).
- QML tests of the composer drafts (`scripts/run-qml-tests.sh`, in `make test`).

## 0.4.0 - 2026-11-24

- The interface controls (theme, buttons, menus, text fields, dialogs, tab row, avatars, About and shortcuts cards, window and debug panels) come from the shared `fili-ui` kit instead of local copies.
- Back and forward capsule in the header with a history of the conversations shown: Alt+Left / Alt+Right, the bar menu and `ctl action back|forward`.
- Open conversations are tabs that move and close like in every Filigrane application (one window: they do not detach).
- Profile pictures show in the list, the open conversation and the contact card.

## 0.3.0 - 2026-11-22

- The assistant is now named Lia: the header button and the menu entry say "Ask Lia", and the hidden brief is `shell/lia/<app_id>.md` (the older `rob/` is still read).
- A catalog of the commands of the window (`shell/ctl/<app_id>.json`, `fili-api show`) that follows the shared format; the assistant is driven by `fili-ai` as one client of the Filigrane contracts.

## 0.2.0 - 2026-11-21

- Everything Conversations brings to the desktop now lives in this repository and is installed with it (`make install`): the launcher and icon, and what the Filigrane shell reads, in `shell/`, instead of being kept in the distribution's repository: the `messages` module of the fili-bar (`shell/fili-bar/messages/`, with its French translations), the fallback menu of the bar (`shell/appmenu/fili-im.json`) and the brief of Rob for this application (`shell/rob/fili-im.md`). The package puts it in `/usr/share/filigrane/shell/`, `fili-bar link-system` (run at login) links it into the bar and the menus; a module, menu or brief of your own with the same name wins.
- New `make install-data` (everything but the programs). `scripts/check-shell-menu.py` (run by `make test`, so by the CI) checks that the bar menu agrees with the actions and shortcuts of the window, and that the brief of Rob exists.

## 0.1.5 - 2026-11-19

- The window asks for attention: the header and footer take the accent colour when a message arrives while another window is in front (`[window] attention`, `--no-attention`).
- Header: an Ask Rob button (left of the window button) shows Rob's small floating field for Conversations (`fili-chat here`).
- Quick Look and video links follow the default audio output of the system instead of the one found when the player was created.
- Command line: `fili-im chats --find NAME` filters conversations by a part of the title (case and accents ignored), and `fili-im send` accepts a part of the title instead of the number: one match sends, several list the candidates and send nothing.

## 0.1.4 - 2026-11-18

- Debug panel (View > Debug Logs, Ctrl+Shift+L): the window's log, selectable, above the footer; Copy, Open Log,
  Clear, Ask Rob. The window logs to `~/.local/state/filigrane/logs/fili-im.log`, the daemon to `fili-im-daemon.log`.
- A real bug (panic, QML error, Ask Rob) becomes an incident through `fili-incident` (`[debug] incidents = "off"` in
  `fili-im.toml` turns it off).
- View > Restart Service: the daemon and its connectors start afresh, the window reconnects on its own.

## 0.1.3 - 2026-11-16

- `make release` builds only the `fili-im` program of the package (the packaging CI could not link `fili-im-fake`).

## 0.1.2 - 2026-11-16

- A conversation view that stays put: messages go through a ListModel updated in place (no rebuild of every bubble
  when one comes in or changes), the view stays at the very end after a send or a receipt until you scroll.

- Clicking a quoted message (a reply) goes to the original message and flashes it.
- Pictures in a message are shown in cover mode: a tall picture fills its box (cropped) instead of floating in black
  bars; Quick Look still shows the whole picture.

## 0.1.1 - 2026-11-16

- A conversation opens at the very bottom (margin included) and stays there while its pictures and previews load,
  until you scroll.
- Packaging: `make install` (programs, desktop entry, icon, licenses) and `package.env` for Filigrane's xbps package
  and `bootstrap.sh`.

## 0.1.0 - 2026-11-16

First release: WhatsApp and Google Messages in one window.

- Window (Qt Quick): inbox filters, accounts, conversation list, conversation tabs, composer, footer, pairing dialog
  that opens at once and shows the code, About card, bar menu, link previews (Open Graph, YouTube and other video
  pages through yt-dlp), Quick Look, voice messages, contact cards, status menu.
- Accounts: right click on an account removes it (unlinks the device, deletes its messages after a confirmation);
  "Add Account…" lists the installed connectors.
- Google Messages connector (`connectors/gmessages`, Go, libgm from mautrix-gmessages, AGPL-3.0): SMS, MMS and RCS of
  an Android phone, linked like Messages for web. Pairing signs in to the Google account in a throw-away browser
  profile (no automation switches, which Google refuses) and confirms an emoji on the phone; the old QR code is kept
  as the second method. Text, images, videos and files, replies, reactions, delete, read marks, typing, media
  download.
- Message text has a looser line spacing; the view always follows the last message, sent or received.
- Daemon: a command sent to a connector that has just started waits for its hello.

## Earlier work (before 0.1.0)

- Phase P1, WhatsApp connector (`connectors/whatsapp`, Go, whatsmeow): pairing by QR code or phone code, text in and
  out with WhatsApp markup as spans, replies, reactions, edits, deletes for everyone, delivery and read receipts,
  typing, mute and archive, history sync in batches, contacts and groups, LID ids mapped to phone numbers, media
  received (downloaded on demand). Sending files is not done yet.
- `fili-im pair` draws the QR code in the terminal.

- Phase P0, foundations: connector protocol v1 (`docs/connector-protocol.md`), capability model, SQLite store with
  FTS5 search, daemon (connector supervision with back-off, outbox, notifications, fili-bar alert files, control
  socket), CLI, `fili-im-fake` connector, conformance suite.
