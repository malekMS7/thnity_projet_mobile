import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'public_profile_screen.dart';
import 'review_screen.dart';
import 'trip_detail_screen.dart';

class MyTripsScreen extends StatefulWidget {
  final int refreshTick;
  const MyTripsScreen({super.key, this.refreshTick = 0});

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  int _tab = 0; // 0 = Passager, 1 = Conducteur

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes trajets')),
        body: Column(
          children: [
            // Sélecteur segmenté fluide (sans conflit avec le balayage horizontal de la barre principale)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.fieldBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    _segmentButton(0, Icons.airline_seat_recline_normal_rounded, 'Passager'),
                    _segmentButton(1, Icons.directions_car_rounded, 'Conducteur'),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _tab == 0
                    ? _PassengerTab(key: const ValueKey('passenger'), refreshTick: widget.refreshTick)
                    : _DriverTab(key: const ValueKey('driver'), refreshTick: widget.refreshTick),
              ),
            ),
          ],
        ),
      );

  Widget _segmentButton(int idx, IconData icon, String label) {
    final active = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_tab == idx) return;
          HapticFeedback.selectionClick();
          setState(() => _tab = idx);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: active ? AppColors.cardShadow : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: active ? AppColors.petrol : AppColors.muted),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13.5,
                  color: active ? AppColors.petrol : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PassengerTab extends StatefulWidget {
  final int refreshTick;
  const _PassengerTab({super.key, required this.refreshTick});
  @override
  State<_PassengerTab> createState() => _PassengerTabState();
}

class _PassengerTabState extends State<_PassengerTab> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant _PassengerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(_reload);
    }
  }

  void _reload() {
    _f = Api.get('/bookings/mine').then((v) => v as List);
  }

  Future<void> _cancel(String id) async {
    HapticFeedback.mediumImpact();
    try {
      await Api.patch('/bookings/$id/cancel');
      setState(_reload);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: AppColors.petrol,
        onRefresh: () async => setState(_reload),
        child: FutureBuilder<List<dynamic>>(
          future: _f,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? EmptyStateView(
                      icon: Icons.cloud_off_outlined,
                      title: 'Erreur de chargement',
                      subtitle: '${s.error}',
                    )
                  : const Center(child: CircularProgressIndicator());
            }
            if (s.data!.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 60),
                  EmptyStateView(
                    icon: Icons.confirmation_number_outlined,
                    title: 'Aucune réservation',
                    subtitle: 'Recherche un trajet depuis l\'accueil pour réserver ta place.',
                  ),
                ],
              );
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.all(16),
              itemCount: s.data!.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, idx) {
                final b = s.data![idx] as Map;
                final dt = DateTime.parse(b['departure_time']).toLocal();
                return FadeSlideIn(
                  index: idx,
                  child: PressableScale(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TripDetailScreen(tripId: b['trip_id']),
                        ),
                      );
                      setState(_reload);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                DateFormat('EEE d MMM · HH:mm', 'fr').format(dt),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: AppColors.petrol,
                                ),
                              ),
                              const Spacer(),
                              StatusChip(b['status']),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${b['origin_label']} → ${b['destination_label']}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Conducteur : ${b['driver_name']} · ${b['seats']} place(s)',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                          ),
                          if (b['meeting_point'] != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppColors.green.withValues(alpha: 0.09),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.place_rounded, size: 16, color: AppColors.green),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Rendez-vous : ${b['meeting_point']}',
                                      style: const TextStyle(
                                        color: AppColors.green,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (b['driver_phone'] != null)
                                TextButton.icon(
                                  onPressed: () => launchUrl(Uri.parse('tel:${b['driver_phone']}')),
                                  icon: const Icon(Icons.phone_outlined, size: 16, color: AppColors.green),
                                  label: const Text('Appeler', style: TextStyle(color: AppColors.green)),
                                ),
                              if (['pending', 'accepted'].contains(b['status']))
                                TextButton(
                                  onPressed: () => _cancel(b['id']),
                                  child: const Text('Annuler', style: TextStyle(color: AppColors.red)),
                                ),
                              if (b['status'] == 'done' && b['reviewed'] != true)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(120, 40),
                                  ),
                                  onPressed: () async {
                                    final ok = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReviewScreen(
                                          bookingId: b['id'],
                                          targetName: b['driver_name'],
                                        ),
                                      ),
                                    );
                                    if (ok == true) setState(_reload);
                                  },
                                  icon: const Icon(Icons.star_outline_rounded, size: 16),
                                  label: const Text('Évaluer'),
                                ),
                              if (b['status'] == 'done' && b['reviewed'] == true)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Avis envoyé ✔',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.green,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}

class _DriverTab extends StatefulWidget {
  final int refreshTick;
  const _DriverTab({super.key, required this.refreshTick});
  @override
  State<_DriverTab> createState() => _DriverTabState();
}

class _DriverTabState extends State<_DriverTab> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant _DriverTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      setState(_reload);
    }
  }

  void _reload() {
    _f = Api.get('/trips/mine/published').then((v) => v as List);
  }

  Future<void> _action(String tripId, String act) async {
    HapticFeedback.mediumImpact();
    try {
      await Api.patch('/trips/$tripId/$act');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(act == 'complete' ? 'Trajet terminé ✔' : 'Trajet annulé')),
      );
      setState(_reload);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: AppColors.petrol,
        onRefresh: () async => setState(_reload),
        child: FutureBuilder<List<dynamic>>(
          future: _f,
          builder: (c, s) {
            if (!s.hasData) {
              return s.hasError
                  ? EmptyStateView(
                      icon: Icons.cloud_off_outlined,
                      title: 'Erreur de chargement',
                      subtitle: '${s.error}',
                    )
                  : const Center(child: CircularProgressIndicator());
            }
            if (s.data!.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 60),
                  EmptyStateView(
                    icon: Icons.directions_car_outlined,
                    title: 'Aucun trajet publié',
                    subtitle: 'Glisse vers l\'onglet « Publier » pour proposer tes places libres.',
                  ),
                ],
              );
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.all(16),
              itemCount: s.data!.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, idx) => FadeSlideIn(
                index: idx,
                child: _buildDriverCard(s.data![idx] as Map),
              ),
            );
          },
        ),
      );

  Widget _buildDriverCard(Map t) {
    final dt = DateTime.parse(t['departure_time']).toLocal();
    final pending = int.tryParse('${t['pending_count']}') ?? 0;
    final active = ['open', 'full'].contains(t['status']);
    final canComplete = active && DateTime.now().isAfter(dt);

    return PressableScale(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RequestsScreen(tripId: t['id'])),
        );
        setState(_reload);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pending > 0 ? AppColors.orange.withValues(alpha: 0.45) : AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  DateFormat('EEE d MMM · HH:mm', 'fr').format(dt),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.petrol,
                  ),
                ),
                const Spacer(),
                StatusChip(t['status']),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${t['origin_label']} → ${t['destination_label']}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                Badge(
                  isLabelVisible: pending > 0,
                  backgroundColor: AppColors.orange,
                  label: Text('$pending'),
                  child: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${t['seats_left']}/${t['seats_total']} places libres${pending > 0 ? ' · $pending demande(s) à traiter' : ''}',
              style: TextStyle(
                fontSize: 12.5,
                color: pending > 0 ? AppColors.orange : AppColors.muted,
                fontWeight: pending > 0 ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (active) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (canComplete)
                    TextButton.icon(
                      onPressed: () => _action(t['id'], 'complete'),
                      icon: const Icon(Icons.check_circle_outline, size: 16, color: AppColors.green),
                      label: const Text('Terminer', style: TextStyle(color: AppColors.green)),
                    ),
                  TextButton.icon(
                    onPressed: () => _action(t['id'], 'cancel'),
                    icon: const Icon(Icons.cancel_outlined, size: 16, color: AppColors.red),
                    label: const Text('Annuler', style: TextStyle(color: AppColors.red)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Demandes reçues : glisser à droite pour accepter / à gauche pour refuser, ou utiliser les boutons.
class RequestsScreen extends StatefulWidget {
  final String tripId;
  const RequestsScreen({super.key, required this.tripId});
  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<List<dynamic>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _f = Api.get('/bookings/trip/${widget.tripId}').then((v) => v as List);
  }

  Future<void> _decide(String id, String decision) async {
    HapticFeedback.mediumImpact();
    try {
      await Api.patch('/bookings/$id/decision', {'decision': decision});
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Demandes & passagers')),
        body: RefreshIndicator(
          color: AppColors.petrol,
          onRefresh: () async => setState(_reload),
          child: FutureBuilder<List<dynamic>>(
            future: _f,
            builder: (c, s) {
              if (!s.hasData) {
                return s.hasError
                    ? EmptyStateView(
                        icon: Icons.error_outline,
                        title: 'Chargement impossible',
                        subtitle: '${s.error}',
                      )
                    : const Center(child: CircularProgressIndicator());
              }
              if (s.data!.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.people_outline_rounded,
                  title: 'Aucune demande reçue',
                  subtitle: 'Les demandes des passagers apparaîtront ici dès leur envoi.',
                );
              }
              final hasPending = s.data!.any((b) => (b as Map)['status'] == 'pending');
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.all(16),
                children: [
                  if (hasPending)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.petrol.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.swipe_rounded, size: 17, color: AppColors.petrol),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Astuce : glisse une demande vers la droite pour accepter, vers la gauche pour refuser.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.petrol, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final raw in s.data!) _buildBookingItem(raw as Map),
                ],
              );
            },
          ),
        ),
      );

  Widget _buildBookingItem(Map b) {
    final isPending = b['status'] == 'pending';
    final card = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PublicProfileScreen(userId: b['passenger_id']),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.petrol,
                  child: Text(
                    b['passenger_name'][0],
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b['passenger_name']} · ${b['seats']} pl.',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            '${b['institution']} · ',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                          const Icon(Icons.star_rounded, size: 14, color: AppColors.orange),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              '${b['rating']} (${b['reviews_count']} avis)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                          ),
                        ],
                      ),
                      if (b['phone'] != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.phone_rounded, size: 13, color: AppColors.green),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${b['phone']}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isPending) StatusChip(b['status']),
              ],
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: BorderSide(color: AppColors.red.withValues(alpha: 0.35)),
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: () => _decide(b['id'], 'refused'),
                    child: const Text('Refuser'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: () => _decide(b['id'], 'accepted'),
                    child: const Text('Accepter'),
                  ),
                ),
              ],
            ),
          ],
          if (b['status'] == 'done' && b['reviewed'] != true) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(170, 42)),
                onPressed: () async {
                  final ok = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReviewScreen(
                        bookingId: b['id'],
                        targetName: b['passenger_name'],
                      ),
                    ),
                  );
                  if (ok == true) setState(_reload);
                },
                icon: const Icon(Icons.star_outline_rounded, size: 16),
                label: const Text('Évaluer ce passager'),
              ),
            ),
          ],
        ],
      ),
    );

    if (!isPending) return card;

    return Dismissible(
      key: ValueKey('req_${b['id']}'),
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.white),
            SizedBox(width: 8),
            Text('Accepter', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('Refuser', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            SizedBox(width: 8),
            Icon(Icons.cancel_outlined, color: Colors.white),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        await _decide(
          b['id'],
          direction == DismissDirection.startToEnd ? 'accepted' : 'refused',
        );
        return false;
      },
      child: card,
    );
  }
}
