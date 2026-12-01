import 'package:flutter/material.dart';

import 'artwork_form.dart';
import 'artwork_view.dart';
import 'museum_api.dart';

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
  bool _saving = false;

  // Ejecuta una operación, recarga el catálogo y avisa del fallo; nunca lo traga.
  Future<void> _run(Future<void> Function() op, String ok, String error) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await op();
      _changed = true;
      final fresh = await widget.api.artworks();
      if (!mounted) return;
      setState(() {
        _works = fresh;
      });
      messenger.showSnackBar(SnackBar(content: Text(ok)));
    } on Exception {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit([Artwork? art]) async {
    final draft = await showDialog<ArtworkDraft>(
      context: context,
      builder: (_) => ArtworkForm(art),
    );
    if (!mounted || draft == null) return;
    await _run(
      () => widget.api.saveArtwork(art?.id, draft.fields, image: draft.image),
      art == null ? 'Obra creada' : 'Obra actualizada',
      'No se pudo guardar la obra. Revisa la imagen y la conexión.',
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
    if (mounted && sure == true) {
      await _run(
        () => widget.api.deleteArtwork(art.id),
        'Obra eliminada',
        'No se pudo eliminar. Comprueba si la obra pertenece a un álbum.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_saving) Navigator.of(context).pop(_changed);
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Administrar obras'),
        bottom: _saving
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _edit,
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
            title: Text(
              art.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('${art.artist} · ${art.category}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _saving ? null : () => _edit(art),
                ),
                IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _saving ? null : () => _delete(art),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
