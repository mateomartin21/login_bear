import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:login_bear/screens/login_screens.dart';

Future<void> signOutToLogin(BuildContext context) async {
  final navigator = Navigator.of(context);
  await FirebaseAuth.instance.signOut();
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreens()),
    (_) => false,
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final created = user?.metadata.creationTime;
    final photo = user?.photoURL;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                CircleAvatar(
                  radius: 40,
                  backgroundImage: photo == null ? null : NetworkImage(photo),
                  child: photo == null
                      ? Text((user?.email ?? '?')[0].toUpperCase(),
                          style: const TextStyle(fontSize: 32))
                      : null,
                ),
                const SizedBox(height: 16),
                Text(user?.email ?? 'Sin correo',
                    style: Theme.of(context).textTheme.titleMedium),
                const Divider(height: 32),
                _row('UID', user?.uid ?? '-'),
                _row(
                  'Cuenta creada',
                  created == null
                      ? '-'
                      : DateFormat('dd/MM/yyyy HH:mm').format(created),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => signOutToLogin(context),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 110,
              child: Text(k, style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: SelectableText(v)),
        ]),
      );
}
