package dev.museonocturno;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.bean.override.convention.TestBean;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = "spring.datasource.url=jdbc:h2:mem:upload-test")
class ArtworkUploadTest {
    @LocalServerPort int port;
    @TestBean ArtworkStorage artworkStorage;
    private final HttpClient client = HttpClient.newHttpClient();
    private final ObjectMapper json = new ObjectMapper();
    private static final String VALID_DRAFT = """
            {"title":"Obra nueva","artist":"Artista","period":"2026","category":"Pintura"}
            """;
    private static final String PUBLIC_URL =
            "https://example.supabase.co/storage/v1/object/public/productos/obras/fixture.png";

    static ArtworkStorage artworkStorage() {
        return new ArtworkStorage(new ObjectMapper(), "", "", "", false) {
            @Override void requireUser(String token) {
                if (!"Bearer test".equals(token)) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED);
            }
            @Override Uploaded upload(MultipartFile file) {
                assertEquals("test.png", file.getOriginalFilename());
                return new Uploaded("productos/obras/fixture.png", PUBLIC_URL);
            }
        };
    }

    @Test
    void savesThePublicUrlReturnedByStorageForAFile() throws Exception {
        var created = send(VALID_DRAFT, "Bearer test");
        assertEquals(201, created.statusCode(), created.body());
        assertEquals(PUBLIC_URL, json.readTree(created.body()).get("imageUrl").asString());
    }

    @Test
    void rejectsAnInvalidDraftBeforeUploading() throws Exception {
        assertEquals(400, send("{}", "Bearer test").statusCode());
    }

    @Test
    void rejectsAnUnauthenticatedUpload() throws Exception {
        assertEquals(401, send(VALID_DRAFT, null).statusCode());
    }

    private HttpResponse<String> send(String draft, String authorization) throws IOException, InterruptedException {
        String body = "--fixture\r\nContent-Disposition: form-data; name=\"draft\"\r\n\r\n" + draft
                + "\r\n--fixture\r\nContent-Disposition: form-data; name=\"image\"; filename=\"test.png\"\r\n"
                + "Content-Type: image/png\r\n\r\npayload\r\n--fixture--\r\n";
        var request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + "/api/artworks"))
                .header("Content-Type", "multipart/form-data; boundary=fixture");
        if (authorization != null) request.header("Authorization", authorization);
        return client.send(request.POST(HttpRequest.BodyPublishers.ofString(body)).build(),
                HttpResponse.BodyHandlers.ofString());
    }
}
