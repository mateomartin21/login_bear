import 'package:flutter/material.dart';
import 'package:login_bear/services/product_service.dart';

/// Alta/edición de producto. [categories] = id → nombre, tomadas del catálogo cargado.
Future<Product?> showProductForm(
  BuildContext context,
  Map<int, String> categories, [
  Product? edit,
]) {
  final name = TextEditingController(text: edit?.name);
  final price = TextEditingController(text: edit?.price.toString());
  final stock = TextEditingController(text: edit?.stock.toString());
  final image = TextEditingController(text: edit?.imageUrl);
  final key = GlobalKey<FormState>();
  var cat = edit?.categoryId ?? categories.keys.first;
  String? required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Requerido' : null;

  return showDialog<Product>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(edit == null ? 'Nuevo producto' : 'Editar producto'),
        content: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: required,
              ),
              DropdownButtonFormField<int>(
                initialValue: cat,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  for (final e in categories.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => cat = v ?? cat),
              ),
              TextFormField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Precio'),
                validator: (v) =>
                    (double.tryParse(v ?? '') ?? -1) < 0 ? 'Número inválido' : null,
              ),
              TextFormField(
                controller: stock,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Stock'),
                validator: (v) =>
                    (int.tryParse(v ?? '') ?? -1) < 0 ? 'Número inválido' : null,
              ),
              TextFormField(
                controller: image,
                decoration:
                    const InputDecoration(labelText: 'URL de imagen (Supabase)'),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (!key.currentState!.validate()) return;
              Navigator.pop(
                ctx,
                Product(
                  id: edit?.id,
                  name: name.text.trim(),
                  price: double.parse(price.text),
                  stock: int.parse(stock.text),
                  categoryId: cat,
                  imageUrl:
                      image.text.trim().isEmpty ? null : image.text.trim(),
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
