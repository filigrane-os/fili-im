package main

import (
	"testing"
)

func TestBrowserActiveCatchesUpAfterAGap(t *testing.T) {
	c := &Connector{}
	if !c.browserActive("s1") {
		t.Fatal("the first activation syncs")
	}
	c.synced = true
	if c.browserActive("s1") {
		t.Fatal("the same session again, nothing missed: no catch-up")
	}
	if !c.browserActive("s2") {
		t.Fatal("a new session catches up")
	}
	c.inactive = true
	if !c.browserActive("s2") {
		t.Fatal("a session that was inactive catches up, even with the same id")
	}
	c.noData = true
	if !c.browserActive("s2") {
		t.Fatal("after a stall the session catches up, even with the same id")
	}
	if c.inactive || c.noData {
		t.Fatal("an active session clears the gap flags")
	}
}

func TestStaleConversationsAreTheOnesWithUnseenMessages(t *testing.T) {
	c := &Connector{startedAt: 1_000}
	c.seen.note("c1", 5_000)
	if c.stale("c1", 5_000_000) {
		t.Fatal("the newest message was seen")
	}
	if !c.stale("c1", 5_001_000) {
		t.Fatal("a newer message than the one seen is missed")
	}
	if !c.stale("c2", 2_000_000) {
		t.Fatal("a conversation never seen, with a message since the start, is missed")
	}
	if c.stale("c3", 500_000) {
		t.Fatal("a conversation whose messages predate the start is history")
	}
}

func TestAMessageAfterAGapDoesNotHideTheOnesLostInIt(t *testing.T) {
	c := &Connector{startedAt: 1_000}
	c.seen.note("c1", 100_000)
	c.lastData = 100_000
	c.markGap()                // the long poll breaks
	c.seen.note("c1", 900_000) // the first live message after it comes back
	lost := int64(500_000)     // one sent while it was down
	if !c.stale("c1", 900_000_000) {
		t.Fatal("the conversation is fetched again despite the newer live message")
	}
	missed, _ := splitCaughtUp([]Message{{ID: "lost", Timestamp: lost}, {ID: "live", Timestamp: 900_000}}, c.since("c1"))
	if len(missed) != 2 {
		t.Fatalf("the lost message goes out as live: %+v", missed)
	}
	c.markGap()
	if c.gapFrom != 100_000 {
		t.Fatal("a gap keeps its earliest start")
	}
}

func TestSplitCaughtUp(t *testing.T) {
	msgs := []Message{{ID: "a", Timestamp: 10}, {ID: "b", Timestamp: 20}, {ID: "c", Timestamp: 30}}
	missed, history := splitCaughtUp(msgs, 20)
	if len(missed) != 1 || missed[0].ID != "c" || len(history) != 2 {
		t.Fatalf("missed %+v history %+v", missed, history)
	}
}

func TestReplayedMessagesNeverSeenAreLive(t *testing.T) {
	c := &Connector{startedAt: 1_000}
	c.seen.note("c1", 5_000)
	if !c.liveMessage(Message{Chat: "c1", Timestamp: 4_000}, false) {
		t.Fatal("a message libgm calls new is live")
	}
	if c.liveMessage(Message{Chat: "c1", Timestamp: 4_000}, true) {
		t.Fatal("an old replay of a message older than what was seen stays history")
	}
	if !c.liveMessage(Message{Chat: "c1", Timestamp: 6_000}, true) {
		t.Fatal("an old replay of a message never given to the daemon is live")
	}
}

func TestRequestSyncWithoutClientDoesNothing(t *testing.T) {
	c := &Connector{}
	c.requestSync("test")
	if c.syncing {
		t.Fatal("no client, no sync")
	}
}
