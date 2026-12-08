import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Administration'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Statistiques'),
                Tab(text: 'Signalements'),
                Tab(text: 'Comptes'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [_StatsTab(), _ReportsTab(), _UsersTab()],
          ),
        ),
      );
}

class _StatsTab extends StatefulWidget {
  const _StatsTab();
  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  late Future<dynamic> _f;

  @override
  void initState() {
    super.initState();
    _f = Api.get('/admin/stats');
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (c, s) {
          if (!s.hasData) {
            return s.hasError
                ? Center(child: Text('${s.error}'))
                : const Center(child: CircularProgressIndicator());
          }
          final d = s.data as Map;
          final items = [
            ('Étudiants inscrits', '${d['users']}', Icons.people_outline),
            ('Comptes vérifiés', '${d['verified_users']}', Icons.verified_user_outlined),
            ('Comptes bloqués', '${d['blocked_users']}', Icons.block),
            ('Trajets publiés', '${d['trips']}', Icons.route_outlined),
            ('Trajets à venir', '${d['upcoming_trips']}', Icons.schedule),
            ('Trajets terminés', '${d['done_trips']}', Icons.check_circle_outline),
            ('Places confirmées', '${d['accepted_bookings']}', Icons.event_seat_outlined),
            ('Note moyenne', '${d['avg_rating']} ★', Icons.star_outline),
            ('Signalements ouverts', '${d['open_reports']}', Icons.flag_outlined),
          ];
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.5,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final it = items[i];
              return Card(
                color: AppColors.cream,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(it.$3, color: AppColors.petrol, size: 22),
                      const SizedBox(height: 6),
                      Text(
                        it.$2,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.petrol,
                        ),
                      ),
                      Text(it.$1, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
}

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();
  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  bool _onlyOpen = true;
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _f = Api.get(
      '/admin/reports',
      query: {if (_onlyOpen) 'status': 'open'},
    ).then((v) => v as List);
  }

  Future<void> _setStatus(String id, String status) async {
    await Api.patch('/admin/reports/$id', {'status': status});
    setState(_reload);
  }

  Future<void> _blockTarget(String userId, bool block) async {
    await Api.patch('/admin/users/$userId/block', {'blocked': block});
    setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Ouverts uniquement'),
                  selected: _onlyOpen,
                  onSelected: (v) => setState(() {
                    _onlyOpen = v;
                    _reload();
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<dynamic>>(
              future: _f,
              builder: (c, s) {
                if (!s.hasData) {
                  return s.hasError
                      ? Center(child: Text('${s.error}'))
                      : const Center(child: CircularProgressIndicator());
                }
                if (s.data!.isEmpty) {
                  return const Center(child: Text('Aucun signalement.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: s.data!.length,
                  itemBuilder: (_, i) {
                    final r = s.data![i] as Map;
                    return Card(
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
                                Expanded(
                                  child: Text(
                                    '${r['target_name']} (${r['reason']})',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                StatusChip(r['status']),
                              ],
                            ),
                            Text(
                              'Signalé par ${r['reporter_name']}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (r['details'] != null && '${r['details']}'.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('${r['details']}'),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (r['status'] == 'open') ...[
                                  TextButton(
                                    onPressed: () => _setStatus(r['id'], 'dismissed'),
                                    child: const Text('Classer'),
                                  ),
                                  TextButton(
                                    onPressed: () => _setStatus(r['id'], 'resolved'),
                                    child: const Text(
                                      'Marquer résolu',
                                      style: TextStyle(color: AppColors.green),
                                    ),
                                  ),
                                ],
                                TextButton(
                                  onPressed: () => _blockTarget(
                                    r['target_id'],
                                    !(r['target_blocked'] == true),
                                  ),
                                  child: Text(
                                    r['target_blocked'] == true ? 'Débloquer le compte' : 'Bloquer le compte',
                                    style: const TextStyle(color: AppColors.red),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final _q = TextEditingController();
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _reload() {
    _f = Api.get('/admin/users', query: {'q': _q.text.trim()}).then((v) => v as List);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _q,
              onSubmitted: (_) => setState(_reload),
              decoration: InputDecoration(
                labelText: 'Rechercher un étudiant (nom ou e-mail)',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => setState(_reload),
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<dynamic>>(
              future: _f,
              builder: (c, s) {
                if (!s.hasData) {
                  return s.hasError
                      ? Center(child: Text('${s.error}'))
                      : const Center(child: CircularProgressIndicator());
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: s.data!.length,
                  itemBuilder: (_, i) {
                    final u = s.data![i] as Map;
                    final verified = u['verified'] == true;
                    final blocked = u['blocked'] == true;
                    return Card(
                      color: AppColors.cream,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          '${u['first_name']} ${u['last_name']}${verified ? ' ✔' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${u['email']} · ★ ${u['rating']} · ${u['reports_count']} signalement(s)',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: u['role'] == 'admin'
                            ? const Chip(label: Text('Admin', style: TextStyle(fontSize: 11)))
                            : PopupMenuButton<String>(
                                onSelected: (act) async {
                                  if (act == 'verify') {
                                    await Api.patch('/admin/users/${u['id']}/verify');
                                  } else if (act == 'block') {
                                    await Api.patch(
                                      '/admin/users/${u['id']}/block',
                                      {'blocked': !blocked},
                                    );
                                  }
                                  setState(_reload);
                                },
                                itemBuilder: (_) => [
                                  if (!verified)
                                    const PopupMenuItem(
                                      value: 'verify',
                                      child: Text('Vérifier le compte'),
                                    ),
                                  PopupMenuItem(
                                    value: 'block',
                                    child: Text(blocked ? 'Débloquer' : 'Bloquer'),
                                  ),
                                ],
                              ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
}
