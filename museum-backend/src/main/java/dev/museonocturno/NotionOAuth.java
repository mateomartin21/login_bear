package dev.museonocturno;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.util.UriComponentsBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

@Component
class NotionOAuth {
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final ObjectMapper json;
    private final String clientId, secret, redirect;

    NotionOAuth(ObjectMapper json,
                @Value("${MUSEUM_NOTION_CLIENT_ID:}") String clientId,
                @Value("${MUSEUM_NOTION_CLIENT_SECRET:}") String secret,
                @Value("${MUSEUM_NOTION_REDIRECT_URI:}") String redirect) {
        this.json = json;
        this.clientId = clientId;
        this.secret = secret;
        this.redirect = redirect;
    }

    boolean configured() {
        if (clientId.isBlank() || secret.isBlank() || redirect.isBlank()) return false;
        try {
            var uri = URI.create(redirect);
            return uri.getHost() != null && uri.getUserInfo() == null && uri.getFragment() == null
                    && ("https".equals(uri.getScheme()) || ("http".equals(uri.getScheme())
                        && ("localhost".equals(uri.getHost()) || "127.0.0.1".equals(uri.getHost()))));
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    URI authorize(String state) {
        return UriComponentsBuilder.fromUriString("https://api.notion.com/v1/oauth/authorize")
                .queryParam("client_id", "{client}")
                .queryParam("redirect_uri", "{redirect}")
                .queryParam("response_type", "code")
                .queryParam("owner", "user")
                .queryParam("state", "{state}")
                .encode()
                .buildAndExpand(clientId, redirect, state)
                .toUri();
    }

    String exchange(String code) throws IOException, InterruptedException {
        var credentials = Base64.getEncoder().encodeToString((clientId + ":" + secret)
                .getBytes(StandardCharsets.UTF_8));
        var body = json.writeValueAsString(Map.of(
                "grant_type", "authorization_code", "code", code, "redirect_uri", redirect));
        var request = HttpRequest.newBuilder(URI.create("https://api.notion.com/v1/oauth/token"))
                .timeout(Duration.ofSeconds(10))
                .header("Authorization", "Basic " + credentials)
                .header("Content-Type", "application/json")
                .header("Notion-Version", "2026-03-11")
                .POST(HttpRequest.BodyPublishers.ofString(body))
                .build();
        var response = http.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) throw new IOException("Notion rejected the code");
        return identity(json.readTree(response.body()));
    }

    static String identity(JsonNode response) throws IOException {
        var owner = response.path("owner");
        var user = owner.path("user");
        var id = user.path("id").asString("");
        if (!"user".equals(owner.path("type").asString(""))
                || !"person".equals(user.path("type").asString(""))
                || !id.matches("[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")) {
            throw new IOException("Notion did not return a person");
        }
        return "notion:" + java.util.UUID.fromString(id);
    }
}
