package dev.museonocturno;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.Map;

final class NotionLoginAttempts {
    private static final Duration TTL = Duration.ofMinutes(5);
    private static final int MAX_ATTEMPTS = 256;
    private final SecureRandom random = new SecureRandom();
    private final Map<String, Attempt> attempts = new HashMap<>();
    private final Clock clock;

    record Callback(String challenge, String state) {}
    record Result(String uid, String grant) {}

    private static final class Attempt {
        final Instant expires;
        final String state;
        boolean callbackReceived;
        Result result;

        Attempt(Instant expires, String state) {
            this.expires = expires;
            this.state = state;
        }
    }

    NotionLoginAttempts(Clock clock) {
        this.clock = clock;
    }

    synchronized String start(String challenge) {
        discardExpired();
        if (attempts.size() >= MAX_ATTEMPTS || attempts.containsKey(challenge)) return null;
        var state = nonce();
        attempts.put(challenge, new Attempt(clock.instant().plus(TTL), state));
        return state;
    }

    synchronized Callback consumeState(String state) {
        discardExpired();
        if (state == null) return null;
        for (var entry : attempts.entrySet()) {
            var attempt = entry.getValue();
            if (state.equals(attempt.state) && !attempt.callbackReceived) {
                attempt.callbackReceived = true;
                return new Callback(entry.getKey(), state);
            }
        }
        return null;
    }

    synchronized String finish(Callback callback, String uid) {
        discardExpired();
        var attempt = attempts.get(callback.challenge());
        if (attempt == null || !attempt.state.equals(callback.state()) || !attempt.callbackReceived
                || attempt.result != null) return null;
        if (uid == null) {
            attempts.remove(callback.challenge());
            return null;
        }
        var grant = nonce();
        attempt.result = new Result(uid, grant);
        return grant;
    }

    synchronized Result claim(String verifier, String grant) {
        discardExpired();
        var challenge = challenge(verifier);
        var attempt = attempts.get(challenge);
        if (attempt == null || attempt.result == null || !MessageDigest.isEqual(
                attempt.result.grant().getBytes(StandardCharsets.US_ASCII),
                grant.getBytes(StandardCharsets.US_ASCII))) return null;
        return attempts.remove(challenge).result;
    }

    private String nonce() {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private void discardExpired() {
        var now = clock.instant();
        attempts.values().removeIf(attempt -> !attempt.expires.isAfter(now));
    }

    static String challenge(String verifier) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(verifier.getBytes(StandardCharsets.US_ASCII)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
