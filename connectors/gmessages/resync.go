// Catching up: the phone pushes new messages over a long poll that breaks (network change, suspend, the phone
// sleeping), and what it pushed while the poll was down is not always pushed again. So the connector compares the
// phone's conversation list with what it has seen, and fetches what is newer: after the poll recovers, after the
// phone answers again, after a stall, when the session becomes active again, and every few minutes as a safety net.
package main

import (
	"context"
	"sync"
	"time"

	"go.mau.fi/mautrix-gmessages/pkg/libgm"
	"go.mau.fi/mautrix-gmessages/pkg/libgm/gmproto"
)

var (
	// stallCheckDelay: after libgm says no data came for a while, give its extra GET_UPDATES call this long to
	// deliver, then catch up.
	stallCheckDelay = 2 * time.Minute
	// catchUpEvery: a catch-up even when everything looks fine (a stale push subscription looks healthy).
	catchUpEvery = 15 * time.Minute
	// retryFirst, retryMax: a catch-up that failed (the phone did not answer) is tried again, backing off.
	retryFirst = 30 * time.Second
	retryMax   = 10 * time.Minute
	// skew: the phone's clock and this computer's may differ; a gap is taken this much wider.
	skew = int64(2 * time.Minute / time.Millisecond)
)

// seenLog remembers, per conversation, the timestamp (ms) of the newest message the daemon was given.
type seenLog struct {
	mu sync.Mutex
	ts map[string]int64
}

func (s *seenLog) get(conv string) int64 {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.ts[conv]
}

func (s *seenLog) note(conv string, ts int64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.ts == nil {
		s.ts = map[string]int64{}
	}
	if ts > s.ts[conv] {
		s.ts[conv] = ts
	}
}

// since: messages of conv newer than this (ms) may never have reached the daemon. It is the newest message the daemon
// was given, or the start of the connector (older ones came as history from an earlier run). After a disconnection
// it goes back to the last data received before it: a message that arrived after the gap must not hide one lost in
// it. The daemon ignores what it already has, so going back too far only costs a few fetched messages.
func (c *Connector) since(conv string) int64 {
	t := max(c.seen.get(conv), c.startedAt)
	c.mu.Lock()
	gap := c.gapFrom
	c.mu.Unlock()
	if gap > 0 {
		t = min(t, max(gap-skew, c.startedAt))
	}
	return t
}

// stale: the conversation's newest message (lastTS in µs, as the phone gives it) may be one the daemon has not seen.
func (c *Connector) stale(conv string, lastTS int64) bool {
	return lastTS/1000 > c.since(conv)
}

// noteData records that the phone sent something (ms, this computer's clock).
func (c *Connector) noteData() {
	c.mu.Lock()
	c.lastData = time.Now().UnixMilli()
	c.mu.Unlock()
}

// markGap: the connection is in trouble; events from the last data received on may be lost.
func (c *Connector) markGap() {
	c.mu.Lock()
	defer c.mu.Unlock()
	from := c.lastData
	if from == 0 {
		from = c.startedAt
	}
	if c.gapFrom == 0 || from < c.gapFrom {
		c.gapFrom = from
	}
}

// splitCaughtUp separates fetched messages: the ones newer than the threshold were missed (they go out as live
// messages, so they are counted and notified unless the daemon already has them), the others are history.
func splitCaughtUp(msgs []Message, threshold int64) (missed, history []Message) {
	for _, m := range msgs {
		if m.Timestamp > threshold {
			missed = append(missed, m)
		} else {
			history = append(history, m)
		}
	}
	return missed, history
}

// liveMessage: libgm marks messages replayed after a reconnection as old; one that may never have reached the daemon
// is live (the daemon notifies it only if it did not have it).
func (c *Connector) liveMessage(msg Message, isOld bool) bool {
	return !isOld || msg.Timestamp > c.since(msg.Chat)
}

// catchUp: requestSync once the first sync is done (before it, BROWSER_ACTIVE starts the first one).
func (c *Connector) catchUp(reason string) {
	c.mu.Lock()
	ready := c.synced
	c.mu.Unlock()
	if ready {
		c.requestSync(reason)
	}
}

// requestSync asks for a catch-up (or the first full sync). A request made while one runs is not lost: it runs again
// right after, since the first may have listed the conversations before the event that asked for it.
func (c *Connector) requestSync(reason string) {
	cli := c.cli()
	if cli == nil {
		return
	}
	c.mu.Lock()
	if c.syncing {
		c.syncAgain = true
		c.mu.Unlock()
		return
	}
	c.syncing = true
	c.mu.Unlock()
	c.log.Debug().Str("reason", reason).Msg("catching up")
	go c.syncLoop(cli)
}

func (c *Connector) syncLoop(cli *libgm.Client) {
	for {
		ok := c.sync(cli)
		c.mu.Lock()
		if !ok {
			c.scheduleRetry()
		} else {
			c.retryDelay = 0
		}
		if c.syncAgain && c.client == cli {
			c.syncAgain = false
			c.mu.Unlock()
			continue
		}
		c.syncing, c.syncAgain = false, false
		c.mu.Unlock()
		return
	}
}

// scheduleRetry (c.mu held): try again later, backing off.
func (c *Connector) scheduleRetry() {
	if c.retry != nil {
		return
	}
	if c.retryDelay == 0 {
		c.retryDelay = retryFirst
	} else {
		c.retryDelay = min(2*c.retryDelay, retryMax)
	}
	c.retry = time.AfterFunc(c.retryDelay, func() {
		c.mu.Lock()
		c.retry = nil
		c.mu.Unlock()
		c.requestSync("retry")
	})
}

// sync lists the conversations, then fetches recent messages: of every conversation the first time, of the ones with
// something new afterwards. false when the phone could not be asked (to be tried again).
func (c *Connector) sync(cli *libgm.Client) bool {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()
	resp, err := cli.ListConversations(ctx, &gmproto.ListConversationsRequest{Count: syncChats, Folder: gmproto.ListConversationsRequest_INBOX})
	if err != nil {
		c.log.Warn().Err(err).Msg("listing conversations failed")
		c.out.Event("error", map[string]any{"message": "Could not list the Google Messages conversations; will retry"})
		return false
	}
	c.mu.Lock()
	full, gap := !c.synced, c.gapFrom
	c.mu.Unlock()
	convs := resp.GetConversations()
	var fetch []string
	unread := map[string]bool{}
	for _, conv := range convs {
		c.conversation(conv)
		if full || c.stale(conv.GetConversationID(), conv.GetLastMessageTimestamp()) {
			fetch = append(fetch, conv.GetConversationID())
			unread[conv.GetConversationID()] = conv.GetUnread()
		}
	}
	c.out.State("connected", "", c.self())
	total, done := len(fetch), 0
	var mu sync.Mutex
	sem := make(chan struct{}, syncParallel)
	var wg sync.WaitGroup
	failed := false
	for _, id := range fetch {
		wg.Add(1)
		sem <- struct{}{}
		go func(id string) {
			defer wg.Done()
			defer func() { <-sem }()
			ok := c.history(ctx, cli, id, unread[id])
			mu.Lock()
			done++
			n := done
			if !ok {
				failed = true
			}
			mu.Unlock()
			if full && (n%10 == 0 || n == total) {
				c.out.Event("history.batch", map[string]any{"messages": []Message{}, "progress": map[string]any{"done": n, "total": total}})
			}
		}(id)
	}
	wg.Wait()
	c.mu.Lock()
	c.synced = true
	if !failed && c.gapFrom == gap {
		c.gapFrom = 0 // caught up; a gap that began meanwhile stays for the next round
	}
	c.mu.Unlock()
	return !failed
}

// ---- What asks for a catch-up ----------------------------------------------------------------------------------

// browserActive: the phone talks to this session. A new session, a session that had been inactive, a stall or a
// first connection all mean events may have been missed.
func (c *Connector) browserActive(session string) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	need := !c.synced || c.session != session || c.inactive || c.noData
	c.session, c.inactive, c.noData = session, false, false
	return need
}

// dataArrived: an event came from the phone; after a quiet spell, catch up on what the quiet spell may have hidden.
func (c *Connector) dataArrived() {
	c.mu.Lock()
	was := c.noData
	c.noData = false
	c.mu.Unlock()
	c.noteData()
	if was {
		c.catchUp("data resumed")
	}
}

// noDataReceived: libgm saw nothing for a while and asked the phone for updates; check after a moment.
func (c *Connector) noDataReceived() {
	c.markGap()
	c.mu.Lock()
	c.noData = true
	c.mu.Unlock()
	time.AfterFunc(stallCheckDelay, func() {
		c.mu.Lock()
		still := c.noData
		c.mu.Unlock()
		if still {
			c.catchUp("stall")
		}
	})
}

// tick: the periodic catch-up, once the first sync is done; stops with the connector.
func (c *Connector) tick(stop <-chan struct{}) {
	t := time.NewTicker(catchUpEvery)
	defer t.Stop()
	for {
		select {
		case <-stop:
			return
		case <-t.C:
			c.mu.Lock()
			ready := c.synced && !c.inactive
			c.mu.Unlock()
			if ready {
				c.requestSync("periodic")
			}
		}
	}
}
