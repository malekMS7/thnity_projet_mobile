import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: FutureBuilder(future: Api.get('/auth/me'), builder: (c, s) {
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final u = s.data as Map; final v = u['vehicle'] as Map?;
      return ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: CircleAvatar(radius: 36, backgroundColor: AppColors.petrol, child: Text(u['first_name'][0], style: const TextStyle(color: Colors.white, fontSize: 28)))),
        const SizedBox(height: 12),
        Center(child: Text('${u['first_name']} ${u['last_name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
        Center(child: Text('${u['institution']}${u['verified'] == true ? ' · profil vérifié ✔' : ''}')),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _stat('${u['rating']} ★', 'Note moyenne'), _stat('${u['trips_count']}', 'Trajets'), _stat('${u['reviews_count']}', 'Avis')]),
        const Divider(height: 32),
        ListTile(leading: const Icon(Icons.directions_car), title: const Text('Mon véhicule'),
            subtitle: Text(v == null ? 'Non renseigné' : '${v['model']} · ${v['color'] ?? ''} · ${v['seats']} places')),
        const ListTile(leading: Icon(Icons.person_outline), title: Text('Informations personnelles')),
        const ListTile(leading: Icon(Icons.shield_outlined), title: Text('Confidentialité et sécurité')),
        ListTile(leading: const Icon(Icons.logout, color: AppColors.red), title: const Text('Se déconnecter', style: TextStyle(color: AppColors.red)),
            onTap: () async { await Api.logout(); if (context.mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false); }),
      ]);
    }),
  );
  Widget _stat(String v, String l) => Column(children: [Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.petrol)), Text(l, style: const TextStyle(fontSize: 12))]);
}
