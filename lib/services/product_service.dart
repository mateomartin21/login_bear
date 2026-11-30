import 'dart:convert';
import 'package:http/http.dart' as http;

// 10.0.2.2 = localhost de la PC visto desde el emulador Android.
// Dispositivo físico: --dart-define=API_BASE_URL=http://IP_DE_TU_PC:8090
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8090',
);

class Product {
  final int? id;
  final String name;
  final double price;
  final int stock;
  final int categoryId;
  final String category;
  final String? imageUrl;

  const Product({
    this.id,
    required this.name,
    required this.price,
    required this.stock,
    required this.categoryId,
    this.category = 'Sin categoría',
    this.imageUrl,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['productId'] as int,
        name: json['name'] as String,
        price: (json['price'] as num).toDouble(),
        stock: json['stock'] as int,
        categoryId: json['categoryId'] as int,
        // equivale a product['category']['category'] del JSON
        category: (json['category'] as Map<String, dynamic>?)?['category']
                as String? ??
            'Sin categoría',
        imageUrl: json['imageUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'categoryId': categoryId,
        'price': price,
        'stock': stock,
        'active': true,
        'imageUrl': imageUrl,
      };
}

const _timeout = Duration(seconds: 10);
const _jsonHeaders = {'Content-Type': 'application/json'};

void _check(http.Response res, Set<int> ok) {
  if (!ok.contains(res.statusCode)) {
    throw Exception('API respondió ${res.statusCode}');
  }
}

Future<List<Product>> fetchProducts() async {
  final res =
      await http.get(Uri.parse('$apiBaseUrl/products')).timeout(_timeout);
  _check(res, {200});
  final list = jsonDecode(res.body) as List<dynamic>;
  return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
}

Future<void> createProduct(Product p) async => _check(
      await http
          .post(Uri.parse('$apiBaseUrl/products'),
              headers: _jsonHeaders, body: jsonEncode(p.toJson()))
          .timeout(_timeout),
      {200, 201},
    );

Future<void> updateProduct(Product p) async => _check(
      await http
          .put(Uri.parse('$apiBaseUrl/products/${p.id}'),
              headers: _jsonHeaders, body: jsonEncode(p.toJson()))
          .timeout(_timeout),
      {200},
    );

Future<void> deleteProduct(int id) async => _check(
      await http
          .delete(Uri.parse('$apiBaseUrl/products/$id'))
          .timeout(_timeout),
      {200},
    );
