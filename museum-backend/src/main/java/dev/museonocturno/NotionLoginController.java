package dev.museonocturno;

import java.io.IOException;
import java.net.URI;
import java.security.GeneralSecurityException;
import java.time.Clock;
import java.util.Map;
import org.slf4j.LoggerFactory;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import tools.jackson.core.JacksonException;

@RestController
@RequestMapping("/api/auth/notion")
class NotionLoginController {
    private static final String APP_CALLBACK = "com.example.login-bear.notion://auth";
    record Claim(String verifier, String grant) {}

    private final NotionOAuth oauth;
    private final FirebaseCustomToken firebase;
    private final NotionLoginAttempts attempts = new NotionLoginAttempts(Clock.systemUTC());

    NotionLoginController(NotionOAuth oauth, FirebaseCustomToken firebase) {
        this.oauth = oauth;
        this.firebase = firebase;
    }

    @GetMapping("/start")
    ResponseEntity<?> start(@RequestParam String challenge) {
        if (!challenge.matches("[0-9a-f]{64}")) return response(HttpStatus.BAD_REQUEST).build();
        if (!available()) return toApp("error=unavailable");
        var state = attempts.start(challenge);
        if (state == null) return toApp("error=retry");
        return response(HttpStatus.SEE_OTHER).location(oauth.authorize(state)).build();
    }

    @GetMapping("/callback")
    ResponseEntity<?> callback(@RequestParam(required = false) String state,
                                    @RequestParam(required = false) String code,
                                    @RequestParam(required = false) String error) {
        var callback = attempts.consumeState(state);
        if (callback == null) {
            return browserMessage(HttpStatus.BAD_REQUEST, "Esta solicitud ya no es válida. Vuelve a Nocturna.");
        }
        String uid = null;
        try {
            if (error == null && code != null && !code.isBlank() && code.length() <= 2048) {
                uid = oauth.exchange(code);
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (IOException | JacksonException e) {
            LoggerFactory.getLogger(getClass()).warn("Notion authorization could not be completed");
        }
        var grant = attempts.finish(callback, uid);
        if (grant != null) return toApp("grant=" + grant);
        return toApp("error=" + ("access_denied".equals(error) ? "cancelled" : "failed"));
    }

    @PostMapping("/complete")
    ResponseEntity<?> complete(@RequestBody Claim claim) {
        if (claim == null || !validNonce(claim.verifier()) || !validNonce(claim.grant())) {
            return response(HttpStatus.BAD_REQUEST).build();
        }
        if (!available()) return response(HttpStatus.SERVICE_UNAVAILABLE).build();
        var result = attempts.claim(claim.verifier(), claim.grant());
        if (result == null) return response(HttpStatus.UNAUTHORIZED).build();
        try {
            return response(HttpStatus.OK).body(Map.of("firebaseToken", firebase.issue(result.uid())));
        } catch (IOException | GeneralSecurityException | RuntimeException e) {
            LoggerFactory.getLogger(getClass()).warn("Firebase could not create a Notion login token");
            return response(HttpStatus.SERVICE_UNAVAILABLE).build();
        }
    }

    private static boolean validNonce(String value) {
        return value != null && value.matches("[A-Za-z0-9_-]{43}");
    }

    private static ResponseEntity<Void> toApp(String query) {
        return response(HttpStatus.SEE_OTHER).location(URI.create(APP_CALLBACK + "?" + query)).build();
    }

    private boolean available() {
        if (!oauth.configured()) return false;
        try {
            firebase.prepare();
            return true;
        } catch (IOException | GeneralSecurityException | RuntimeException e) {
            LoggerFactory.getLogger(getClass()).warn("Firebase signing for Notion is not configured");
            return false;
        }
    }

    private static ResponseEntity.BodyBuilder response(HttpStatus status) {
        return ResponseEntity.status(status).cacheControl(CacheControl.noStore())
                .header("Referrer-Policy", "no-referrer");
    }

    private static ResponseEntity<String> browserMessage(HttpStatus status, String text) {
        return response(status).contentType(MediaType.parseMediaType("text/plain;charset=UTF-8")).body(text);
    }
}
