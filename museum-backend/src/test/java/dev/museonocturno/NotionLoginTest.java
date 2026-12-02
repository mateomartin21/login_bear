package dev.museonocturno;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.Base64;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.bean.override.convention.TestBean;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:notion-test", "MUSEUM_AUTH_EMULATOR=true"
})
class NotionLoginTest {
    private static final String VERIFIER = "v".repeat(43);
    private static final String PERSON = "0195371b-b4e0-7f72-a476-00f176732a45";
    private static final ObjectMapper JSON = new ObjectMapper();
    private final HttpClient client = HttpClient.newHttpClient();

    @LocalServerPort int port;
    @TestBean NotionOAuth notionOAuth;

    static NotionOAuth notionOAuth() {
        return new NotionOAuth(JSON, "demo-id", "demo-secret", "https://example.com/api/auth/notion/callback") {
            @Override String exchange(String code) throws IOException {
                assertEquals("valid-code", code);
                return identity(JSON.readTree("""
                        {"owner":{"type":"user","user":{"type":"person","id":"%s"}}}
                        """.formatted(PERSON)));
            }
        };
    }

    @Test
    void authorizesOnceAndIssuesAFirebaseTokenForTheNotionUser() throws Exception {
        var start = get("/start?challenge=" + NotionLoginAttempts.challenge(VERIFIER));
        assertEquals(303, start.statusCode());
        assertEquals("api.notion.com", location(start).getHost());
        var state = parameter(location(start), "state");
        assertEquals(400, get("/callback?state=unknown&code=valid-code").statusCode());

        var callback = get("/callback?state=" + state + "&code=valid-code");
        assertEquals(303, callback.statusCode());
        assertEquals("com.example.login-bear.notion", location(callback).getScheme());
        var grant = parameter(location(callback), "grant");
        assertEquals(400, get("/callback?state=" + state + "&code=valid-code").statusCode());
        assertEquals(401, complete("x".repeat(43), grant).statusCode());

        var completed = complete(VERIFIER, grant);
        assertEquals(200, completed.statusCode(), completed.body());
        assertEquals("no-store", completed.headers().firstValue("Cache-Control").orElseThrow());
        var token = JSON.readTree(completed.body()).path("firebaseToken").asString().split("\\.");
        assertEquals(3, token.length);
        assertTrue(Base64.getUrlDecoder().decode(token[2]).length > 0);
        assertEquals("RS256", JSON.readTree(Base64.getUrlDecoder().decode(token[0])).path("alg").asString());
        assertEquals("notion:" + PERSON,
                JSON.readTree(Base64.getUrlDecoder().decode(token[1])).path("uid").asString());
        assertEquals(401, complete(VERIFIER, grant).statusCode());
    }

    @Test
    void cancellationReturnsToTheAppWithoutGrantingAccess() throws Exception {
        var start = get("/start?challenge=" + NotionLoginAttempts.challenge("a".repeat(43)));
        var state = parameter(location(start), "state");
        var callback = get("/callback?state=" + state + "&error=access_denied");
        assertEquals(303, callback.statusCode());
        assertEquals("error=cancelled", location(callback).getRawQuery());
    }

    @Test
    void rejectsWorkspaceAuthorizationAsAUserIdentity() {
        assertThrows(IOException.class, () -> NotionOAuth.identity(JSON.readTree("""
                {"owner":{"type":"workspace","workspace":true}}
                """)));
    }

    private HttpResponse<String> get(String path) throws Exception {
        return client.send(HttpRequest.newBuilder(endpoint(path)).GET().build(),
                HttpResponse.BodyHandlers.ofString());
    }

    private HttpResponse<String> complete(String verifier, String grant) throws Exception {
        var request = HttpRequest.newBuilder(endpoint("/complete"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(JSON.writeValueAsString(Map.of(
                        "verifier", verifier, "grant", grant)))).build();
        return client.send(request, HttpResponse.BodyHandlers.ofString());
    }

    private URI endpoint(String path) {
        return URI.create("http://127.0.0.1:" + port + "/api/auth/notion" + path);
    }

    private static URI location(HttpResponse<?> response) {
        return URI.create(response.headers().firstValue("Location").orElseThrow());
    }

    private static String parameter(URI uri, String name) {
        for (var item : uri.getRawQuery().split("&")) {
            if (item.startsWith(name + "=")) return item.substring(name.length() + 1);
        }
        throw new AssertionError("Missing query parameter " + name);
    }
}
