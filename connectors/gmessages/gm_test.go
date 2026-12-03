package main

import (
	"strings"
	"testing"

	"go.mau.fi/mautrix-gmessages/pkg/libgm/gmproto"
)

func message(status gmproto.MessageStatusType, parts ...*gmproto.MessageInfo) *gmproto.Message {
	return &gmproto.Message{
		MessageID: "m1", ConversationID: "c1", ParticipantID: "p2", Timestamp: 1_700_000_000_000_000,
		MessageStatus: &gmproto.MessageStatus{Status: status}, MessageInfo: parts,
	}
}

func text(s string) *gmproto.MessageInfo {
	return &gmproto.MessageInfo{Data: &gmproto.MessageInfo_MessageContent{MessageContent: &gmproto.MessageContent{Content: s}}}
}

func TestConvertDirectionAndTime(t *testing.T) {
	c := &Connector{}
	in, ok := c.convert(message(gmproto.MessageStatusType_INCOMING_COMPLETE, text("hi")))
	if !ok || in.FromMe || in.Sender != "p2" || in.Timestamp != 1_700_000_000_000 || in.Text.Plain != "hi" {
		t.Fatalf("incoming: %+v", in)
	}
	out, ok := c.convert(message(gmproto.MessageStatusType_OUTGOING_COMPLETE, text("yo")))
	if !ok || !out.FromMe || out.Sender != "" {
		t.Fatalf("outgoing: %+v", out)
	}
}

func TestConvertSkipsTombstonesAndEmpty(t *testing.T) {
	c := &Connector{}
	if _, ok := c.convert(message(gmproto.MessageStatusType_TOMBSTONE_PROTOCOL_SWITCH_TO_RCS, text("x"))); ok {
		t.Fatal("a tombstone is not a message")
	}
	if _, ok := c.convert(message(gmproto.MessageStatusType_INCOMING_COMPLETE)); ok {
		t.Fatal("an empty message is not shown")
	}
}

func TestConvertMediaRef(t *testing.T) {
	c := &Connector{}
	media := &gmproto.MessageInfo{Data: &gmproto.MessageInfo_MediaContent{MediaContent: &gmproto.MediaContent{
		MediaID: "abc", MimeType: "image/jpeg", MediaName: "a.jpg", Size: 10, DecryptionKey: []byte{1, 2, 3},
	}}}
	m, ok := c.convert(message(gmproto.MessageStatusType_INCOMING_COMPLETE, media, text("caption")))
	if !ok || m.Kind != "image" || m.Media == nil || !strings.HasPrefix(m.Media.Ref, "abc|") || m.Text.Plain != "caption" {
		t.Fatalf("media: %+v", m)
	}
}

func media(id string, key []byte) *gmproto.MessageInfo {
	return &gmproto.MessageInfo{Data: &gmproto.MessageInfo_MediaContent{MediaContent: &gmproto.MediaContent{
		MimeType: "image/jpeg", MediaID: id, DecryptionKey: key,
	}}}
}

// An MMS the phone has not downloaded yet has no media id: its reference stays empty (a fetch then asks the phone again)
func TestMediaRefEmptyUntilThePhoneHasTheFile(t *testing.T) {
	c := &Connector{}
	pending, ok := c.convert(message(gmproto.MessageStatusType_INCOMING_YET_TO_MANUAL_DOWNLOAD, media("", nil)))
	if !ok || pending.Media == nil || pending.Media.Ref != "" {
		t.Fatalf("pending: %+v", pending.Media)
	}
	done, _ := c.convert(message(gmproto.MessageStatusType_INCOMING_COMPLETE, media("abc", []byte{1, 2})))
	if done.Media.Ref != "abc|AQI" {
		t.Fatalf("ref: %q", done.Media.Ref)
	}
	thumb := media("", nil)
	thumb.GetMediaContent().ThumbnailMediaID, thumb.GetMediaContent().ThumbnailDecryptionKey = "th", []byte{1, 2}
	small, _ := c.convert(message(gmproto.MessageStatusType_INCOMING_COMPLETE, thumb))
	if small.Media.Ref != "th|AQI" {
		t.Fatalf("a picture without its full-size file uses its thumbnail: %q", small.Media.Ref)
	}
	inline := media("", nil)
	inline.GetMediaContent().MediaData = []byte{0xff, 0xd8}
	if got := inlineMedia(message(gmproto.MessageStatusType_INCOMING_COMPLETE, inline)); len(got) != 2 {
		t.Fatalf("inline: %v", got)
	}
	if !strings.Contains(pendingMediaReason(gmproto.MessageStatusType_INCOMING_YET_TO_MANUAL_DOWNLOAD), "open the message") {
		t.Fatal("a manual download asks to open the message on the phone")
	}
}

func TestFetchWithoutRefIsQuietUnlessAsked(t *testing.T) {
	c := &Connector{}
	_, err := c.fetchMedia(nil, nil, &Command{Ref: "|", Dest: "/nonexistent/x"})
	if e, ok := err.(*cmdError); !ok || e.code != "expired" {
		t.Fatalf("automatic fetch: %v", err)
	}
}

func TestReceiptKind(t *testing.T) {
	for status, want := range map[gmproto.MessageStatusType]string{
		gmproto.MessageStatusType_OUTGOING_COMPLETE:  "",
		gmproto.MessageStatusType_OUTGOING_DELIVERED: "delivered",
		gmproto.MessageStatusType_OUTGOING_DISPLAYED: "read",
		gmproto.MessageStatusType_INCOMING_COMPLETE:  "",
	} {
		if got := receiptKind(status); got != want {
			t.Fatalf("%v: %q, want %q", status, got, want)
		}
	}
}
