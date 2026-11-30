import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:login_bear/screens/settings_screen.dart';
import 'package:login_bear/services/product_service.dart';
import 'package:login_bear/widgets/product_form_dialog.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late Future<List<Product>> _future = fetchProducts();
  String _query = '';
  String? _category;
  final _money = NumberFormat.currency(locale: 'es_MX', symbol: r'$');

  void _reload() => setState(() => _future = fetchProducts());

  // Ejecuta una operación del CRUD y refresca; el fallo se informa, nunca se traga.
  Future<void> _run(Future<void> Function() op, String ok) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await op();
      messenger.showSnackBar(SnackBar(content: Text(ok)));
      _reload();
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo completar la operación')),
      );
    }
  }

  Future<void> _edit(Map<int, String> cats, [Product? p]) async {
    final result = await showProductForm(context, cats, p);
    if (result == null) return;
    await _run(
      () => p == null ? createProduct(result) : updateProduct(result),
      p == null ? 'Producto creado' : 'Producto actualizado',
    );
  }

  Future<void> _delete(Product p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar "${p.name}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (sure == true) await _run(() => deleteProduct(p.id!), 'Producto eliminado');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Product>>(
      future: _future,
      builder: (context, snap) {
        final all = snap.data ?? const <Product>[];
        final cats = {for (final p in all) p.categoryId: p.category};
        final shown = all
            .where((p) =>
                p.name.toLowerCase().contains(_query.toLowerCase()) &&
                (_category == null || p.category == _category))
            .toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Productos'),
            actions: [
              IconButton(
                tooltip: 'Configuración',
                icon: const Icon(Icons.settings),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                icon: const Icon(Icons.logout),
                onPressed: () => signOutToLogin(context),
              ),
            ],
          ),
          floatingActionButton: snap.hasData && cats.isNotEmpty
              ? FloatingActionButton(
                  tooltip: 'Nuevo producto',
                  onPressed: () => _edit(cats),
                  child: const Icon(Icons.add),
                )
              : null,
          body: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snap.hasError
                  ? _Unavailable(onRetry: _reload)
                  : Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: SearchBar(
                          hintText: 'Buscar producto',
                          leading: const Icon(Icons.search),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                            for (final c in cats.values.toSet())
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(c),
                                  selected: _category == c,
                                  onSelected: (s) =>
                                      setState(() => _category = s ? c : null),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: shown.isEmpty
                            ? const Center(child: Text('Sin resultados'))
                            : GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 220,
                                  mainAxisExtent: 270,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                                itemCount: shown.length,
                                itemBuilder: (_, i) => _ProductCard(
                                  product: shown[i],
                                  price: _money.format(shown[i].price),
                                  onEdit: () => _edit(cats, shown[i]),
                                  onDelete: () => _delete(shown[i]),
                                ),
                              ),
                      ),
                    ]),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.price,
    required this.onEdit,
    required this.onDelete,
  });
  final Product product;
  final String price;
  final VoidCallback onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final low = p.stock < 50;
    const placeholder =
        Center(child: Icon(Icons.image_not_supported_outlined, size: 40));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: SizedBox(
            width: double.infinity,
            child: p.imageUrl == null
                ? placeholder
                : Image.network(p.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 0),
          child: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(p.category, style: Theme.of(context).textTheme.bodySmall),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(children: [
            Text(price, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(low ? 'Poco stock' : 'Stock: ${p.stock}',
                style: TextStyle(color: low ? Colors.orange : null, fontSize: 12)),
          ]),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit, size: 20),
              onPressed: onEdit),
          IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onDelete),
        ]),
      ]),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 56),
          const SizedBox(height: 12),
          const Text('Servidor no disponible'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ]),
      );
}
