import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Gafete de perfil con los datos de FirebaseAuth.currentUser.
class MuseumSettings extends StatelessWidget {
  const MuseumSettings({required this.user, required this.onExit, super.key});

  final User? user;
  final Future<void> Function() onExit;

  @override
  Widget build(BuildContext context) {
    final photo = user?.photoURL;
    final created = user?.metadata.creationTime;
    final usesNotion = user?.uid.startsWith('notion:') ?? false;
    final label =
        user?.email ?? (usesNotion ? 'Cuenta de Notion' : 'Sin correo');
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundImage: photo == null ? null : NetworkImage(photo),
                    child: photo == null
                        ? Text(
                            usesNotion
                                ? 'N'
                                : (user?.email ?? '?')[0].toUpperCase(),
                            style: const TextStyle(fontSize: 32),
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(label, style: Theme.of(context).textTheme.titleMedium),
                  const Divider(height: 32),
                  _row('UID', user?.uid ?? '-'),
                  _row('Cuenta creada', created == null ? '-' : _date(created)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onExit,
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }

  Widget _row(String key, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(key, style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        Expanded(child: SelectableText(value)),
      ],
    ),
  );
}
