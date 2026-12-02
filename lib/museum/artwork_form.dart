import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'museum_api.dart';

const artworkCategories = ['Pintura', 'Grabado', 'Textil', 'Objetos'];

class ArtworkDraft {
  const ArtworkDraft(this.fields, this.image);

  final Json fields;
  final XFile? image;
}

class ArtworkForm extends StatefulWidget {
  const ArtworkForm(this.art, {super.key});

  final Artwork? art;

  @override
  State<ArtworkForm> createState() => _ArtworkFormState();
}

class _ArtworkFormState extends State<ArtworkForm> {
  XFile? _file;
  bool _picking = false;
  String? _fileError;

  Future<void> _pickImage() async {
    setState(() {
      _picking = true;
      _fileError = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      if (await file.length() > 6 * 1024 * 1024) {
        if (mounted) setState(() => _fileError = 'El archivo supera los 6 MB.');
        return;
      }
      if (mounted) setState(() => _file = file);
    } on Exception {
      if (mounted) setState(() => _fileError = 'No se pudo leer la imagen.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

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
            TextButton.icon(
              onPressed: _picking ? null : _pickImage,
              icon: const Icon(Icons.upload_file),
              label: const Text('Seleccionar imagen'),
            ),
            if (_fileError case final error?) Text(error),
            if (_file case final image?)
              ListTile(
                title: Text(image.name),
                trailing: IconButton(
                  tooltip: 'Quitar archivo',
                  onPressed: () => setState(() => _file = null),
                  icon: const Icon(Icons.close),
                ),
              )
            else
              TextFormField(
                controller: _image,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textCapitalization: TextCapitalization.none,
                decoration: const InputDecoration(
                  labelText: 'URL de imagen (Supabase, https)',
                ),
                validator: (v) =>
                    (v ?? '').trim().toLowerCase().startsWith('https://')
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
        onPressed: _picking
            ? null
            : () {
                if (!_key.currentState!.validate()) return;
                Navigator.pop(
                  context,
                  ArtworkDraft({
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
                  }, _file),
                );
              },
        child: const Text('Guardar'),
      ),
    ],
  );
}
