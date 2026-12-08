import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';

/// Boîte de dialogue réutilisable pour signaler un utilisateur à la modération.
Future<void> showReportDialog(
  BuildContext context, {
  required String targetId,
  required String targetName,
  String? tripId,
}) async {
  const reasons = {
    'behaviour': 'Comportement inapproprié',
    'no_show': 'Absence au rendez-vous',
    'dangerous_driving': 'Conduite dangereuse',
    'fake_profile': 'Faux profil',
    'harassment': 'Harcèlement',
    'other': 'Autre motif',
  };
  String reason = 'behaviour';
  final details = TextEditingController();

  final sent = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text('Signaler $targetName'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: reason,
                decoration: const InputDecoration(labelText: 'Motif'),
                items: [
                  for (final e in reasons.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setLocal(() => reason = v ?? 'behaviour'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: details,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Précisions (facultatif)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await Api.post('/reports', {
                  'targetId': targetId,
                  if (tripId != null) 'tripId': tripId,
                  'reason': reason,
                  if (details.text.trim().isNotEmpty) 'details': details.text.trim(),
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              } on ApiException catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                }
              }
            },
            child: const Text('Envoyer'),
          ),
        ],
      ),
    ),
  );
  details.dispose();
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Signalement transmis à la modération.')),
    );
  }
}

class PublicProfileScreen extends StatefulWidget {
  final String userId;
  final bool isSelf;
  const PublicProfileScreen({super.key, required this.userId, this.isSelf = false});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = Future.wait([
      Api.get('/users/${widget.userId}'),
      Api.get('/reviews/user/${widget.userId}'),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profil & avis')),
        body: FutureBuilder<List<dynamic>>(
          future: _future,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? Center(child: Text('${s.error}'))
                  : const Center(child: CircularProgressIndicator());
            }
            final u = s.data![0] as Map;
            final reviews = s.data![1] as List;
            final v = u['vehicle'] as Map?;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.petrol,
                    child: Text(
                      (u['name'] as String)[0],
                      style: const TextStyle(color: Colors.white, fontSize: 26),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    u['name'],
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                Center(
                  child: Text(
                    '${u['institution']}${u['study_year'] != null ? ' · ${u['study_year']}e année' : ''}${u['verified'] == true ? ' · vérifié ✔' : ''}',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _stat('${u['rating']} ★', 'Note'),
                    _stat('${u['trips_as_driver']}', 'Trajets conduits'),
                    _stat('${u['reviews_count']}', 'Avis'),
                  ],
                ),
                if (v != null) ...[
                  const SizedBox(height: 14),
                  Center(
                    child: Chip(
                      avatar: const Icon(Icons.directions_car, size: 16),
                      label: Text('${v['model']} · ${v['color'] ?? ''} · ${v['seats']} places'),
                    ),
                  ),
                ],
                if (!widget.isSelf) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => showReportDialog(
                        context,
                        targetId: widget.userId,
                        targetName: u['name'],
                      ),
                      icon: const Icon(Icons.flag_outlined, color: AppColors.red, size: 18),
                      label: const Text('Signaler ce profil', style: TextStyle(color: AppColors.red)),
                    ),
                  ),
                ],
                const Divider(height: 28),
                Text(
                  'Avis reçus (${reviews.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                if (reviews.isEmpty)
                  const Text('Aucun avis pour le moment.'),
                for (final r in reviews)
                  Card(
                    color: AppColors.cream,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                r['author_name'],
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              const Spacer(),
                              const Icon(Icons.star, size: 16, color: AppColors.orange),
                              Text(' ${r['rating']}/5'),
                            ],
                          ),
                          if ((r['tags'] as List?)?.isNotEmpty ?? false) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final tag in (r['tags'] as List))
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('$tag', style: const TextStyle(fontSize: 11)),
                                  ),
                              ],
                            ),
                          ],
                          if (r['comment'] != null && '${r['comment']}'.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('${r['comment']}'),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('d MMM yyyy', 'fr').format(DateTime.parse(r['created_at']).toLocal()),
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );

  Widget _stat(String v, String l) => Column(
        children: [
          Text(
            v,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.petrol),
          ),
          Text(l, style: const TextStyle(fontSize: 12)),
        ],
      );
}
