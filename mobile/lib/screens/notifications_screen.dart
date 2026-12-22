import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    HapticFeedback.selectionClick();
    await Api.patch('/notifications/read-all');
    setState(_reload);
  }

  Future<void> _markRead(String id) async {
    HapticFeedback.lightImpact();
    await Api.patch('/notifications/$id/read');
    if (mounted) setState(_reload);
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
            TextButton.icon(
              onPressed: _readAll,
              icon: const Icon(Icons.done_all_rounded, size: 17),
              label: const Text('Tout lire'),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.petrol,
          onRefresh: () async => setState(_reload),
          child: FutureBuilder<List<dynamic>>(
            future: _future,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? EmptyStateView(
                        icon: Icons.cloud_off_outlined,
                        title: 'Chargement impossible',
                        subtitle: '${s.error}',
                      )
                    : const Center(child: CircularProgressIndicator());
              }
              final list = s.data!;
              if (list.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.notifications_none_rounded,
                  title: 'Aucune notification',
                  subtitle: 'Tu seras averti ici dès qu\'une demande ou confirmation arrive.',
                );
              }
              return ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final n = list[i] as Map;
                  final unread = n['read'] != true;
                  final dt = DateTime.parse(n['created_at']).toLocal();
                  final card = PressableScale(
                    onTap: () => _open(n),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: unread ? AppColors.orange.withValues(alpha: 0.40) : AppColors.border,
                        ),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: (unread ? AppColors.orange : AppColors.petrol).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              unread ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                              color: unread ? AppColors.orange : AppColors.petrol,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        n['title'] ?? '',
                                        style: TextStyle(
                                          fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    if (unread)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: AppColors.orange,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n['body'] ?? '',
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.ink, height: 1.35),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  DateFormat('d MMM · HH:mm', 'fr').format(dt),
                                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  if (!unread) return FadeSlideIn(index: i, child: card);

                  return FadeSlideIn(
                    index: i,
                    child: Dismissible(
                      key: ValueKey('notif_${n['id']}'),
                      direction: DismissDirection.horizontal,
                      background: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          color: AppColors.petrol,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.check_rounded, color: Colors.white),
                            SizedBox(width: 8),
                            Text('Marquer lu', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      confirmDismiss: (_) async {
                        await _markRead(n['id']);
                        return false;
                      },
                      child: card,
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
}
