package main

import (
	"errors"
	"testing"
	"time"

	"go.mau.fi/whatsmeow"
)

func TestReconnectBackOffIsCapped(t *testing.T) {
	cli := &whatsmeow.Client{AutoReconnectErrors: 200}
	if !capReconnect(cli)(errors.New("no network")) {
		t.Fatal("the connector keeps reconnecting")
	}
	if cli.AutoReconnectErrors != maxReconnectErrors {
		t.Fatalf("errors %d: the next wait would be %v", cli.AutoReconnectErrors, time.Duration(cli.AutoReconnectErrors)*2*time.Second)
	}
	cli.AutoReconnectErrors = 2
	capReconnect(cli)(errors.New("no network"))
	if cli.AutoReconnectErrors != 2 {
		t.Fatal("a short back-off is left alone")
	}
}

func TestDeadSocketIsNoticedWithinTwoMinutes(t *testing.T) {
	if whatsmeow.KeepAliveMaxFailTime > 2*time.Minute {
		t.Fatalf("keepalive failures tolerated for %v", whatsmeow.KeepAliveMaxFailTime)
	}
}
