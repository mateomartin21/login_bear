package dev.museonocturno;

import static org.junit.jupiter.api.Assertions.*;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class NotionLoginAttemptsTest {
    private static final Instant START = Instant.parse("2026-12-03T12:00:00Z");
    private final NotionLoginAttempts attempts = new NotionLoginAttempts(Clock.fixed(START, ZoneOffset.UTC));

    @Test
    void requiresBothOneTimeStateAndTheAppVerifier() {
        var verifier = "a".repeat(43);
        var challenge = NotionLoginAttempts.challenge(verifier);
        var state = attempts.start(challenge);
        assertNull(attempts.consumeState("invalid-state"));
        assertNull(attempts.claim(verifier, "wrong"));
        var callback = attempts.consumeState(state);
        assertEquals(challenge, callback.challenge());
        assertNull(attempts.consumeState(state));
        var grant = attempts.finish(callback, "notion:user-id");
        assertNotNull(grant);
        assertNull(attempts.claim("b".repeat(43), grant));
        assertNull(attempts.claim(verifier, "wrong"));
        assertEquals("notion:user-id", attempts.claim(verifier, grant).uid());
        assertNull(attempts.claim(verifier, grant));
    }

    @Test
    void consumesDeniedLoginWithoutCreatingAnIdentity() {
        var verifier = "x".repeat(43);
        var challenge = NotionLoginAttempts.challenge(verifier);
        var state = attempts.start(challenge);
        assertNull(attempts.finish(attempts.consumeState(state), null));
        assertNull(attempts.claim(verifier, "wrong"));
    }

    @Test
    void expiresCompletedAndPendingLogins() {
        var clock = new Clock() {
            Instant now = START;
            @Override public Instant instant() { return now; }
            @Override public java.time.ZoneId getZone() { return ZoneOffset.UTC; }
            @Override public Clock withZone(java.time.ZoneId zone) { return Clock.fixed(now, zone); }
        };
        var store = new NotionLoginAttempts(clock);
        var verifier = "a".repeat(43);
        var challenge = NotionLoginAttempts.challenge(verifier);
        var active = store.start(challenge);
        var pending = store.start(NotionLoginAttempts.challenge("b".repeat(43)));
        var grant = store.finish(store.consumeState(active), "notion:user-id");
        clock.now = START.plus(Duration.ofMinutes(6));
        assertNull(store.claim(verifier, grant));
        assertNull(store.consumeState(pending));
    }
}
