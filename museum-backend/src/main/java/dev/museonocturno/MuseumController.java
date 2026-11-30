package dev.museonocturno;

import java.io.IOException;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

@RestController
@RequestMapping("/api")
@CrossOrigin(origins = {"http://localhost:7357", "http://127.0.0.1:7357"})
public class MuseumController {
    record Artwork(Integer id, String title, String artist, String period, String imageUrl, String sourceUrl,
                   String category, String observation, String imageAsset) {}
    record Exhibition(String id, String title, List<Integer> artworkIds) {}
    record Draft(String title, List<Integer> artworkIds) {}

    private final JdbcTemplate db;

    MuseumController(JdbcTemplate db, ObjectMapper json) throws IOException {
        this.db = db;
        // La primera vez se siembra la tabla con las 12 obras de The Met incluidas en el JAR.
        if (db.queryForObject("select count(*) from artworks", Integer.class) == 0) {
            try (var source = new ClassPathResource("artworks.json").getInputStream()) {
                for (var art : json.readValue(source, new TypeReference<List<Artwork>>() {})) insert(art.id(), art);
            }
        }
    }

    @GetMapping("/artworks")
    List<Artwork> artworks() {
        return db.query("select * from artworks order by id", (row, index) -> new Artwork(row.getInt("id"),
                row.getString("title"), row.getString("artist"), row.getString("period"),
                row.getString("image_url"), row.getString("source_url"), row.getString("category"),
                row.getString("observation"), row.getString("image_asset")));
    }

    @PostMapping("/artworks")
    @ResponseStatus(HttpStatus.CREATED)
    Artwork createArtwork(@RequestBody Artwork draft) {
        // ponytail: max+1 no es seguro con escrituras concurrentes; usar una secuencia si hay varios editores.
        int id = db.queryForObject("select coalesce(max(id), 0) + 1 from artworks", Integer.class);
        return insert(id, validate(draft));
    }

    @PutMapping("/artworks/{id}")
    Artwork updateArtwork(@PathVariable int id, @RequestBody Artwork draft) {
        var art = validate(draft);
        requireFound(db.update("update artworks set title = ?, artist = ?, period = ?, image_url = ?, "
                + "source_url = ?, category = ?, observation = ? where id = ?", art.title(), art.artist(),
                art.period(), art.imageUrl(), art.sourceUrl(), art.category(), art.observation(), id));
        return artworks().stream().filter(item -> item.id() == id).findFirst().orElseThrow();
    }

    @DeleteMapping("/artworks/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteArtwork(@PathVariable int id) {
        boolean used = exhibitions().stream().anyMatch(room -> room.artworkIds().contains(id));
        if (used) throw new ResponseStatusException(HttpStatus.CONFLICT, "Artwork is part of an album");
        requireFound(db.update("delete from artworks where id = ?", id));
    }

    private Artwork insert(int id, Artwork art) {
        db.update("insert into artworks (id, title, artist, period, image_url, source_url, category, observation, "
                + "image_asset) values (?, ?, ?, ?, ?, ?, ?, ?, ?)", id, art.title(), art.artist(), art.period(),
                art.imageUrl(), art.sourceUrl(), art.category(), art.observation(), art.imageAsset());
        return new Artwork(id, art.title(), art.artist(), art.period(), art.imageUrl(), art.sourceUrl(),
                art.category(), art.observation(), art.imageAsset());
    }

    private static Artwork validate(Artwork art) {
        String observation = art.observation() == null ? "" : art.observation().strip();
        if (blank(art.title(), 150) || blank(art.artist(), 150) || blank(art.period(), 60)
                || blank(art.category(), 40) || observation.length() > 500
                || art.imageUrl() == null || !art.imageUrl().startsWith("https://") || art.imageUrl().length() > 500) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid artwork");
        }
        return new Artwork(0, art.title().strip(), art.artist().strip(), art.period().strip(), art.imageUrl().strip(),
                art.sourceUrl(), art.category().strip(), observation, null);
    }

    private static boolean blank(String value, int max) {
        return value == null || value.isBlank() || value.strip().length() > max;
    }

    @GetMapping("/exhibitions")
    List<Exhibition> exhibitions() {
        return db.query("select id, title, artwork_ids from exhibitions order by title, id",
                (row, index) -> new Exhibition(row.getString("id"), row.getString("title"),
                    Arrays.stream(row.getString("artwork_ids").split(",")).map(Integer::valueOf).toList()));
    }

    @PostMapping("/exhibitions")
    @ResponseStatus(HttpStatus.CREATED)
    Exhibition create(@RequestBody Draft draft) {
        var exhibition = validate(UUID.randomUUID().toString(), draft);
        db.update("insert into exhibitions (id, title, artwork_ids) values (?, ?, ?)",
                exhibition.id(), exhibition.title(), ids(exhibition));
        return exhibition;
    }

    @PutMapping("/exhibitions/{id}")
    Exhibition update(@PathVariable UUID id, @RequestBody Draft draft) {
        var exhibition = validate(id.toString(), draft);
        requireFound(db.update("update exhibitions set title = ?, artwork_ids = ? where id = ?",
                exhibition.title(), ids(exhibition), exhibition.id()));
        return exhibition;
    }

    @DeleteMapping("/exhibitions/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void delete(@PathVariable UUID id) {
        requireFound(db.update("delete from exhibitions where id = ?", id.toString()));
    }

    private Exhibition validate(String id, Draft draft) {
        String title = draft.title() == null ? "" : draft.title().strip();
        var ids = draft.artworkIds();
        if (title.isEmpty() || title.length() > 100 || ids == null || ids.isEmpty()
                || ids.size() > 30 || ids.stream().anyMatch(value -> value == null || !artworkIds().contains(value))
                || new HashSet<>(ids).size() != ids.size()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid title or artwork selection");
        }
        return new Exhibition(id, title, ids);
    }

    private Set<Integer> artworkIds() {
        return artworks().stream().map(Artwork::id).collect(Collectors.toUnmodifiableSet());
    }

    private static String ids(Exhibition exhibition) {
        return exhibition.artworkIds().stream().map(String::valueOf).collect(Collectors.joining(","));
    }

    private static void requireFound(int rows) {
        if (rows == 0) throw new ResponseStatusException(HttpStatus.NOT_FOUND);
    }
}
