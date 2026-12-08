import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'my_trips_screen.dart';
import 'trip_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = Api.get('/notifications').then((v) => v as List);
  }

  Future<void> _readAll() async {
    await Api.patch('/notifications/read-all');
    setState(_reload);
  }

  Future<void> _open(Map n) async {
    if (n['read'] != true) {
      await Api.patch('/notifications/${n['id']}/read');
    }
    if (!mounted) return;
    final link = (n['link'] as String?) ?? '';
    if (link.startsWith('/trips/')) {
      final id = link.substring('/trips/'.length);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: id)),
      );
    } else if (link.startsWith('/requests/')) {
      final id = link.substring('/requests/'.length);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RequestsScreen(tripId: id)),
      );
    }
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
          actions: [
            TextButton(
              onPressed: _readAll,
              child: const Text('Tout lire'),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async => setState(_reload),
          child: FutureBuilder<List<dynamic>>(
            future: _future,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? Center(child: Text('${s.error}'))
                    : const Center(child: CircularProgressIndicator());
              }
              final list = s.data!;
              if (list.isEmpty) {
                return const Center(child: Text('Aucune notification pour le moment.'));
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final n = list[i] as Map;
                  final unread = n['read'] != true;
                  final dt = DateTime.parse(n['created_at']).toLocal();
                  return Card(
                    color: unread ? AppColors.cream : Colors.grey.shade100,
                    elevation: 0,
                    child: ListTile(
                      onTap: () => _open(n),
                      leading: Icon(
                        unread ? Icons.notifications_active : Icons.notifications_none,
                        color: unread ? AppColors.orange : AppColors.petrol,
                      ),
                      title: Text(
                        n['title'] ?? '',
                        style: TextStyle(
                          fontWeight: unread ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        '${n['body'] ?? ''}\n${DateFormat('d MMM · HH:mm', 'fr').format(dt)}',
                      ),
                      isThreeLine: true,
                      trailing: unread
                          ? const CircleAvatar(radius: 5, backgroundColor: AppColors.orange)
                          : null,
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
}
