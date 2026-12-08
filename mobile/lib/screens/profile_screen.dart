import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'admin_screen.dart';
import 'login_screen.dart';
import 'public_profile_screen.dart';
import 'verify_email_screen.dart';

/// Feuille réutilisable pour créer, modifier ou supprimer le véhicule du conducteur.
Future<bool?> showVehicleSheet(BuildContext context, [Map? current]) {
  final model = TextEditingController(text: current?['model'] ?? '');
  final color = TextEditingController(text: current?['color'] ?? '');
  final plate = TextEditingController(text: current?['plate'] ?? '');
  int seats = (current?['seats'] as int?) ?? 4;

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mon véhicule',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: model,
                decoration: const InputDecoration(
                  labelText: 'Modèle (ex. Renault Clio 4)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: color,
                      decoration: const InputDecoration(labelText: 'Couleur'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: plate,
                      decoration: const InputDecoration(labelText: 'Matricule (optionnel)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Places passagers : $seats', style: const TextStyle(fontWeight: FontWeight.w600)),
              Slider(
                value: seats.toDouble(),
                min: 1,
                max: 7,
                divisions: 6,
                label: '$seats',
                onChanged: (v) => setLocal(() => seats = v.round()),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (current != null)
                    TextButton(
                      onPressed: () async {
                        await Api.delete('/vehicles/mine');
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      },
                      child: const Text('Supprimer', style: TextStyle(color: AppColors.red)),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(minimumSize: const Size(140, 46)),
                    onPressed: () async {
                      if (model.text.trim().length < 2) return;
                      try {
                        await Api.put('/vehicles/mine', {
                          'model': model.text.trim(),
                          'color': color.text.trim().isEmpty ? null : color.text.trim(),
                          'plate': plate.text.trim().isEmpty ? null : plate.text.trim(),
                          'seats': seats,
                        });
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on ApiException catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                        }
                      }
                    },
                    child: const Text('Enregistrer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ProfileScreen extends StatefulWidget {
  final int refreshTick;
  const ProfileScreen({super.key, this.refreshTick = 0});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<dynamic> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(_reload);
    }
  }

  void _reload() {
    _future = Api.get('/auth/me');
  }

  Future<void> _editPersonalInfo(Map u) async {
    final first = TextEditingController(text: u['first_name'] ?? '');
    final last = TextEditingController(text: u['last_name'] ?? '');
    final phone = TextEditingController(text: u['phone'] ?? '');
    int year = (u['study_year'] as int?) ?? 2;
    String rolePref = (u['role_pref'] as String?) ?? 'both';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Informations personnelles',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: first,
                        decoration: const InputDecoration(labelText: 'Prénom'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: last,
                        decoration: const InputDecoration(labelText: 'Nom'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Téléphone (+216 ...)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: year,
                  decoration: const InputDecoration(labelText: "Année d'études"),
                  items: [
                    for (var y = 1; y <= 5; y++)
                      DropdownMenuItem(value: y, child: Text('${y}e année')),
                  ],
                  onChanged: (v) => setLocal(() => year = v ?? 2),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final r in {
                      'passenger': 'Voyager',
                      'driver': 'Conduire',
                      'both': 'Les deux',
                    }.entries)
                      ChoiceChip(
                        label: Text(r.value),
                        selected: rolePref == r.key,
                        onSelected: (_) => setLocal(() => rolePref = r.key),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      await Api.patch('/auth/me', {
                        'firstName': first.text.trim(),
                        'lastName': last.text.trim(),
                        'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                        'studyYear': year,
                        'rolePref': rolePref,
                      });
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } on ApiException catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    }
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) setState(_reload);
  }

  Future<void> _openSecurity() async {
    final currentPwd = TextEditingController();
    final newPwd = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confidentialité et sécurité',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Adresse exacte et téléphone masqués jusqu\'à l\'acceptation.\n'
                '• Jeton JWT chiffré dans le Keystore sécurisé de l\'appareil.',
                style: TextStyle(fontSize: 12),
              ),
              const Divider(height: 24),
              const Text('Changer mon mot de passe', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: currentPwd,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe actuel'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: newPwd,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nouveau mot de passe (8+ car., lettre + chiffre)',
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  try {
                    await Api.post('/auth/change-password', {
                      'currentPassword': currentPwd.text,
                      'newPassword': newPwd.text,
                    });
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Mot de passe mis à jour ✔')),
                      );
                    }
                  } on ApiException catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  }
                },
                child: const Text('Mettre à jour le mot de passe'),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () async {
                    if (currentPwd.text.isEmpty) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Saisis ton mot de passe actuel pour confirmer la suppression.')),
                      );
                      return;
                    }
                    try {
                      await Api.delete('/auth/me', {'password': currentPwd.text});
                      await Api.logout();
                      if (!ctx.mounted) return;
                      Navigator.pushAndRemoveUntil(
                        ctx,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (_) => false,
                      );
                    } on ApiException catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    }
                  },
                  child: const Text(
                    'Supprimer définitivement mon compte',
                    style: TextStyle(color: AppColors.red, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: RefreshIndicator(
          onRefresh: () async => setState(_reload),
          child: FutureBuilder(
            future: _future,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? Center(child: Text('${s.error}'))
                    : const Center(child: CircularProgressIndicator());
              }
              final u = s.data as Map;
              final v = u['vehicle'] as Map?;
              final verified = u['verified'] == true;
              final isAdmin = u['role'] == 'admin';

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.petrol,
                      child: Text(
                        u['first_name'][0],
                        style: const TextStyle(color: Colors.white, fontSize: 28),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      '${u['first_name']} ${u['last_name']}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Center(
                    child: Text(
                      '${u['institution']}${u['study_year'] != null ? ' · ${u['study_year']}e année' : ''}${verified ? ' · profil vérifié ✔' : ''}',
                    ),
                  ),
                  if (!verified) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: ActionChip(
                        avatar: const Icon(Icons.mark_email_unread_outlined, size: 16, color: AppColors.orange),
                        label: const Text('Vérifier mon e-mail @supcom.tn'),
                        onPressed: () async {
                          final ok = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => VerifyEmailScreen(email: u['email']),
                            ),
                          );
                          if (ok == true) setState(_reload);
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _stat('${u['rating']} ★', 'Note moyenne'),
                      _stat('${u['trips_count']}', 'Trajets'),
                      _stat('${u['reviews_count']}', 'Avis'),
                    ],
                  ),
                  const Divider(height: 32),
                  ListTile(
                    leading: const Icon(Icons.directions_car),
                    title: const Text('Mon véhicule'),
                    subtitle: Text(
                      v == null
                          ? 'Non renseigné — toucher pour ajouter'
                          : '${v['model']} · ${v['color'] ?? ''} · ${v['seats']} places',
                    ),
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: () async {
                      final ok = await showVehicleSheet(context, v);
                      if (ok == true) setState(_reload);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: const Text('Informations personnelles'),
                    subtitle: Text('${u['email']}${u['phone'] != null ? ' · ${u['phone']}' : ''}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _editPersonalInfo(u),
                  ),
                  ListTile(
                    leading: const Icon(Icons.star_outline),
                    title: const Text('Mes avis reçus'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PublicProfileScreen(userId: u['id'], isSelf: true),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: const Text('Confidentialité et sécurité'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openSecurity,
                  ),
                  if (isAdmin)
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.petrol),
                      title: const Text(
                        'Espace Administrateur',
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.petrol),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AdminScreen()),
                      ),
                    ),
                  ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.red),
                    title: const Text('Se déconnecter', style: TextStyle(color: AppColors.red)),
                    onTap: () async {
                      await Api.logout();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (_) => false,
                        );
                      }
                    },
                  ),
                ],
              );
            },
          ),
        ),
      );

  Widget _stat(String v, String l) => Column(
        children: [
          Text(
            v,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.petrol),
          ),
          Text(l, style: const TextStyle(fontSize: 12)),
        ],
      );
}
