import 'package:flutter/material.dart';

import 'artwork_view.dart';
import 'museum_api.dart';

const artworkCategories = ['Pintura', 'Grabado', 'Textil', 'Objetos'];

/// CRUD de obras contra Spring Boot. Devuelve true si algo cambió.
class ArtworkAdmin extends StatefulWidget {
  const ArtworkAdmin(this.api, this.works, {super.key});

  final MuseumApi api;
  final List<Artwork> works;

  @override
  State<ArtworkAdmin> createState() => _ArtworkAdminState();
}

class _ArtworkAdminState extends State<ArtworkAdmin> {
  late var _works = widget.works;
  bool _changed = false;

  // Ejecuta una operación, recarga el catálogo y avisa del fallo; nunca lo traga.
  Future<void> _run(Future<void> Function() op, String ok) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await op();
      final fresh = await widget.api.artworks();
      if (!mounted) return;
      setState(() {
        _works = fresh;
        _changed = true;
      });
      messenger.showSnackBar(SnackBar(content: Text(ok)));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo completar. ¿La obra está en un álbum?'),
        ),
      );
    }
  }

  Future<void> _edit([Artwork? art]) async {
    final fields = await showDialog<Json>(
      context: context,
      builder: (_) => _ArtworkForm(art),
    );
    if (fields == null) return;
    await _run(
      () => widget.api.saveArtwork(art?.id, fields),
      art == null ? 'Obra creada' : 'Obra actualizada',
    );
  }

  Future<void> _delete(Artwork art) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${art.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (sure == true) {
      await _run(() => widget.api.deleteArtwork(art.id), 'Obra eliminada');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) Navigator.of(context).pop(_changed);
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Administrar obras')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _edit,
        icon: const Icon(Icons.add),
        label: const Text('Nueva obra'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: _works.length,
        itemBuilder: (_, i) {
          final art = _works[i];
          return ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(width: 54, height: 54, child: ArtworkImage(art)),
            ),
            title: Text(art.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${art.artist} · ${art.category}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(art),
                ),
                IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(art),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _ArtworkForm extends StatefulWidget {
  const _ArtworkForm(this.art);

  final Artwork? art;

  @override
  State<_ArtworkForm> createState() => _ArtworkFormState();
}

class _ArtworkFormState extends State<_ArtworkForm> {
  final _key = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.art?.title);
  late final _artist = TextEditingController(text: widget.art?.artist);
  late final _period = TextEditingController(text: widget.art?.period);
  late final _image = TextEditingController(text: widget.art?.imageUrl);
  late final _note = TextEditingController(text: widget.art?.observation);
  late var _category = artworkCategories.contains(widget.art?.category)
      ? widget.art!.category
      : artworkCategories.first;

  @override
  void dispose() {
    for (final c in [_title, _artist, _period, _image, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      v == null || v.trim().isEmpty ? 'Requerido' : null;

  Widget _field(TextEditingController c, String label, {bool req = true}) =>
      TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label),
        validator: req ? _required : null,
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.art == null ? 'Nueva obra' : 'Editar obra'),
    content: Form(
      key: _key,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_title, 'Título'),
            _field(_artist, 'Artista'),
            _field(_period, 'Periodo'),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                for (final c in artworkCategories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            TextFormField(
              controller: _image,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(
                labelText: 'URL de imagen (Supabase, https)',
              ),
              validator: (v) => (v ?? '').trim().toLowerCase().startsWith('https://')
                  ? null
                  : 'Debe empezar con https://',
            ),
            _field(_note, 'Observación', req: false),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (!_key.currentState!.validate()) return;
          Navigator.pop<Json>(context, {
            'title': _title.text.trim(),
            'artist': _artist.text.trim(),
            'period': _period.text.trim(),
            'category': _category,
            // El esquema va en minúsculas aunque el teclado lo capitalice.
            'imageUrl': _image.text.trim().replaceFirst(
              RegExp('^https://', caseSensitive: false),
              'https://',
            ),
            'observation': _note.text.trim(),
          });
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
