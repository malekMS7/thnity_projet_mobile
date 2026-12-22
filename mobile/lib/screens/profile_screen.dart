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
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 4,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mon véhicule',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.petrol),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: model,
                decoration: const InputDecoration(
                  labelText: 'Modèle (ex. Renault Clio 4)',
                  prefixIcon: Icon(Icons.directions_car_outlined),
                ),
              ),
              const SizedBox(height: 12),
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
                      decoration: const InputDecoration(labelText: 'Matricule'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Places passagers : $seats', style: const TextStyle(fontWeight: FontWeight.w700)),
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
                    style: ElevatedButton.styleFrom(minimumSize: const Size(150, 48)),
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 4,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Informations personnelles',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.petrol),
                ),
                const SizedBox(height: 14),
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
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Téléphone (+216 ...)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: year,
                  decoration: const InputDecoration(labelText: "Année d'études"),
                  items: [
                    for (var y = 1; y <= 5; y++)
                      DropdownMenuItem(value: y, child: Text('${y}e année')),
                  ],
                  onChanged: (v) => setLocal(() => year = v ?? 2),
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 16),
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
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 4,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confidentialité et sécurité',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.petrol),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Adresse exacte et téléphone masqués jusqu\'à l\'acceptation.\n'
                '• Jeton JWT chiffré dans le Keystore sécurisé de l\'appareil.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
              ),
              const Divider(height: 24),
              const Text('Changer mon mot de passe', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(
                controller: currentPwd,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe actuel'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newPwd,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nouveau mot de passe (8+ car., lettre + chiffre)',
                ),
              ),
              const SizedBox(height: 14),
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
        appBar: AppBar(title: const Text('Mon profil')),
        body: RefreshIndicator(
          color: AppColors.petrol,
          onRefresh: () async => setState(_reload),
          child: FutureBuilder(
            future: _future,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? EmptyStateView(
                        icon: Icons.cloud_off_outlined,
                        title: 'Profil indisponible',
                        subtitle: '${s.error}',
                      )
                    : const Center(child: CircularProgressIndicator());
              }
              final u = s.data as Map;
              final v = u['vehicle'] as Map?;
              final verified = u['verified'] == true;
              final isAdmin = u['role'] == 'admin';

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.all(20),
                children: [
                  // --- Carte Hero Profil ---
                  FadeSlideIn(
                    index: 0,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 2),
                            ),
                            child: CircleAvatar(
                              radius: 34,
                              backgroundColor: Colors.white.withValues(alpha: 0.16),
                              child: Text(
                                u['first_name'][0],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${u['first_name']} ${u['last_name']}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${u['institution']}${u['study_year'] != null ? ' · ${u['study_year']}e année' : ''}',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          if (verified)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified_rounded, size: 15, color: Colors.lightGreenAccent),
                                  SizedBox(width: 6),
                                  Text(
                                    'Compte vérifié',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ActionChip(
                              avatar: const Icon(Icons.mark_email_unread_outlined, size: 16, color: AppColors.orange),
                              label: const Text('Vérifier mon adresse e-mail'),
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
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _stat('${u['rating']} ★', 'Note'),
                                Container(width: 1, height: 28, color: Colors.white24),
                                _stat('${u['trips_count']}', 'Trajets'),
                                Container(width: 1, height: 28, color: Colors.white24),
                                _stat('${u['reviews_count']}', 'Avis'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // --- Menu Paramètres & Compte ---
                  FadeSlideIn(
                    index: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                        children: [
                          _menuTile(
                            icon: Icons.directions_car_outlined,
                            color: AppColors.petrol,
                            title: 'Mon véhicule',
                            subtitle: v == null
                                ? 'Non renseigné — toucher pour ajouter'
                                : '${v['model']}${v['color'] != null ? ' · ${v['color']}' : ''} · ${v['seats']} places',
                            onTap: () async {
                              final ok = await showVehicleSheet(context, v);
                              if (ok == true) setState(_reload);
                            },
                          ),
                          const Divider(height: 1, indent: 64, color: AppColors.border),
                          _menuTile(
                            icon: Icons.person_outline_rounded,
                            color: AppColors.petrol,
                            title: 'Informations personnelles',
                            subtitle: '${u['email']}${u['phone'] != null ? ' · ${u['phone']}' : ''}',
                            onTap: () => _editPersonalInfo(u),
                          ),
                          const Divider(height: 1, indent: 64, color: AppColors.border),
                          _menuTile(
                            icon: Icons.star_outline_rounded,
                            color: AppColors.orange,
                            title: 'Mes avis reçus',
                            subtitle: 'Consulter ma réputation communautaire',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PublicProfileScreen(userId: u['id'], isSelf: true),
                              ),
                            ),
                          ),
                          const Divider(height: 1, indent: 64, color: AppColors.border),
                          _menuTile(
                            icon: Icons.shield_outlined,
                            color: AppColors.green,
                            title: 'Confidentialité et sécurité',
                            subtitle: 'Mot de passe & données personnelles',
                            onTap: _openSecurity,
                          ),
                          if (isAdmin) ...[
                            const Divider(height: 1, indent: 64, color: AppColors.border),
                            _menuTile(
                              icon: Icons.admin_panel_settings_outlined,
                              color: AppColors.petrol,
                              title: 'Espace Administrateur',
                              subtitle: 'Statistiques, modération & comptes',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AdminScreen()),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                  const SizedBox(height: 14),

                  FadeSlideIn(
                    index: 2,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red,
                        backgroundColor: Colors.white,
                        side: BorderSide(color: AppColors.red.withValues(alpha: 0.30)),
                      ),
                      onPressed: () async {
                        await Api.logout();
                        if (context.mounted) {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (_) => false,
                          );
                        }
                      },
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Se déconnecter'),
                    ),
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
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text(l, style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
        ],
      );

  Widget _menuTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.muted),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        onTap: onTap,
      );
}
