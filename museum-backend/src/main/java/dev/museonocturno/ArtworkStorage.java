package dev.museonocturno;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.ObjectMapper;

@Component
class ArtworkStorage {
    record Uploaded(String path, String url) {}

    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final ObjectMapper json;
    private final String root, key, authEndpoint;

    ArtworkStorage(ObjectMapper json,
                   @Value("${MUSEUM_SUPABASE_URL:}") String url,
                   @Value("${MUSEUM_SUPABASE_KEY:}") String key,
                   @Value("${MUSEUM_FIREBASE_API_KEY:}") String firebaseKey,
                   @Value("${MUSEUM_AUTH_EMULATOR:false}") boolean emulator) {
        this.json = json;
        this.root = url.replaceFirst("/+$", "") + "/storage/v1/object";
        this.key = key;
        authEndpoint = emulator
                ? "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:lookup?key=local-demo-key"
                : firebaseKey.isBlank() ? "" : "https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + firebaseKey;
    }

    void requireUser(String authorization) {
        if (authorization == null || !authorization.startsWith("Bearer ") || authorization.length() <= 7) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED);
        }
        if (authEndpoint.isEmpty()) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE);
        var body = json.writeValueAsString(Map.of("idToken", authorization.substring(7)));
        var response = send(request(authEndpoint).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body)));
        if (response.statusCode() >= 500) throw new ResponseStatusException(HttpStatus.BAD_GATEWAY);
        if (response.statusCode() != 200 || json.readTree(response.body()).path("users").isEmpty()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED);
        }
    }

    Uploaded upload(MultipartFile file) {
        if (key.isBlank() || !root.startsWith("https://")) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Storage is not configured");
        }
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Unreadable image", e);
        }
        var signature = HexFormat.of().formatHex(bytes, 0, Math.min(12, bytes.length));
        String type;
        if (signature.startsWith("89504e470d0a1a0a")) type = "png";
        else if (signature.startsWith("ffd8ff")) type = "jpeg";
        else if (signature.startsWith("52494646") && signature.endsWith("57454250")) type = "webp";
        else throw new ResponseStatusException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Use JPEG, PNG or WebP");

        String path = "productos/obras/" + UUID.randomUUID() + "." + type;
        var response = send(storageRequest(root + "/" + path)
                .header("Content-Type", "image/" + type)
                .POST(HttpRequest.BodyPublishers.ofByteArray(bytes)));
        if (response.statusCode() / 100 != 2) {
            LoggerFactory.getLogger(getClass()).warn("Supabase upload returned HTTP {}", response.statusCode());
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Storage rejected the image");
        }
        return new Uploaded(path, root + "/public/" + path);
    }

    void discard(Uploaded image, RuntimeException failure) {
        try {
            var response = send(storageRequest(root + "/" + image.path()).DELETE());
            if (response.statusCode() / 100 != 2) throw new IllegalStateException("Storage rejected removal");
        } catch (RuntimeException cleanup) {
            failure.addSuppressed(cleanup);
            LoggerFactory.getLogger(getClass()).warn("Could not remove unused upload {}", image.path(), cleanup);
        }
    }

    private HttpRequest.Builder storageRequest(String url) {
        var builder = request(url).header("apikey", key);
        return key.startsWith("sb_secret_") ? builder : builder.header("Authorization", "Bearer " + key);
    }

    private static HttpRequest.Builder request(String url) {
        return HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofSeconds(15));
    }

    private HttpResponse<String> send(HttpRequest.Builder request) {
        try {
            return client.send(request.build(), HttpResponse.BodyHandlers.ofString());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Request interrupted", e);
        } catch (IOException e) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Remote service unavailable", e);
        }
    }
}
