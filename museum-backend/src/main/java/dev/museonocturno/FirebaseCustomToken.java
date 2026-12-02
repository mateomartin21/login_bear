package dev.museonocturno;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.security.KeyFactory;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.spec.PKCS8EncodedKeySpec;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

@Component
final class FirebaseCustomToken {
    private static final String AUDIENCE =
            "https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit";
    private static final Base64.Encoder WEB = Base64.getUrlEncoder().withoutPadding();
    private record Signer(String email, PrivateKey key) {}

    private final ObjectMapper json;
    private final String credentials;
    private final boolean emulator;
    private final String bind;
    private Signer signer;

    FirebaseCustomToken(ObjectMapper json,
                        @Value("${GOOGLE_APPLICATION_CREDENTIALS:}") String credentials,
                        @Value("${MUSEUM_AUTH_EMULATOR:false}") boolean emulator,
                        @Value("${server.address:127.0.0.1}") String bind) {
        this.json = json;
        this.credentials = credentials;
        this.emulator = emulator;
        this.bind = bind;
    }

    synchronized void prepare() throws IOException, GeneralSecurityException {
        if (signer != null) return;
        if (emulator) {
            // The demo issuer is only usable with the local Firebase Auth emulator.
            if (!"127.0.0.1".equals(bind)) throw new IOException("Emulator requires loopback binding");
            var generator = KeyPairGenerator.getInstance("RSA");
            generator.initialize(2048);
            signer = new Signer("nocturna-demo@demo-museo-nocturno.iam.gserviceaccount.com",
                    generator.generateKeyPair().getPrivate());
            return;
        }
        if (credentials.isBlank()) throw new IOException("Firebase service account is not configured");
        try (var file = Files.newInputStream(Path.of(credentials))) {
            var account = json.readTree(file);
            var email = account.path("client_email").asString("");
            var pem = account.path("private_key").asString("");
            if (!"service_account".equals(account.path("type").asString("")) || email.isBlank() || pem.isBlank()) {
                throw new IOException("Firebase service account is invalid");
            }
            var der = Base64.getDecoder().decode(pem.replace("-----BEGIN PRIVATE KEY-----", "")
                    .replace("-----END PRIVATE KEY-----", "").replaceAll("\\s", ""));
            var key = KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(der));
            signer = new Signer(email, key);
        }
    }

    String issue(String uid) throws IOException, GeneralSecurityException {
        prepare();
        var now = Instant.now().getEpochSecond();
        var header = WEB.encodeToString(json.writeValueAsBytes(Map.of("alg", "RS256", "typ", "JWT")));
        var claims = WEB.encodeToString(json.writeValueAsBytes(Map.of(
                "iss", signer.email(), "sub", signer.email(), "aud", AUDIENCE,
                "iat", now, "exp", now + 120, "uid", uid)));
        var data = header + "." + claims;
        var signature = Signature.getInstance("SHA256withRSA");
        signature.initSign(signer.key());
        signature.update(data.getBytes(StandardCharsets.US_ASCII));
        return data + "." + WEB.encodeToString(signature.sign());
    }
}
