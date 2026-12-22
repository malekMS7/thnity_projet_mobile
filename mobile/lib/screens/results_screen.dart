import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'trip_detail_screen.dart';

class ResultsScreen extends StatefulWidget {
  final String from, to;
  final DateTime date;
  final int seats;
  const ResultsScreen({
    super.key,
    required this.from,
    required this.to,
    required this.date,
    required this.seats,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late DateTime _date;
  late Future<List<dynamic>> _future;
  bool _myInstitution = false;

  @override
  void initState() {
    super.initState();
    _date = widget.date;
    _load();
  }

  void _load() {
    _future = Api.get('/trips/search', query: {
      'from': widget.from,
      'to': widget.to,
      'seats': '${widget.seats}',
      'date': DateFormat('yyyy-MM-dd').format(_date),
      if (_myInstitution) 'institution': "SUP'COM",
    }).then((v) => v as List);
  }

  void _shiftDay(int delta) {
    final today = DateUtils.dateOnly(DateTime.now());
    final next = DateUtils.dateOnly(_date).add(Duration(days: delta));
    if (next.isBefore(today)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _date = next;
      _load();
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (d != null) {
      setState(() {
        _date = d;
        _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPrev = DateUtils.dateOnly(_date).isAfter(DateUtils.dateOnly(DateTime.now()));
    final fromLabel = widget.from.isEmpty ? 'Tout départ' : widget.from;
    final toLabel = widget.to.isEmpty ? 'Toute arrivée' : widget.to;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    fromLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5),
                  child: Icon(Icons.arrow_forward_rounded, size: 15, color: AppColors.petrol),
                ),
                Flexible(
                  child: Text(
                    toLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.swipe_rounded, size: 12, color: AppColors.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${widget.seats} place${widget.seats > 1 ? "s" : ""} · Glisse pour changer de jour',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -320) {
            _shiftDay(1);
          } else if (v > 320 && canPrev) {
            _shiftDay(-1);
          }
        },
        child: Column(
          children: [
            // Barre interactive de navigation par date + filtre établissement
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.fieldBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32),
                          onPressed: canPrev ? () => _shiftDay(-1) : null,
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: canPrev ? AppColors.petrol : AppColors.muted.withValues(alpha: 0.35),
                          ),
                        ),
                        InkWell(
                          onTap: _pickDate,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.petrol),
                                const SizedBox(width: 6),
                                Text(
                                  DateFormat('EEE d MMM', 'fr').format(_date),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                    color: AppColors.petrol,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32),
                          onPressed: () => _shiftDay(1),
                          icon: const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.petrol),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FilterChip(
                        label: const Text("SUP'COM uniquement", style: TextStyle(fontSize: 12)),
                        selected: _myInstitution,
                        onSelected: (v) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _myInstitution = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.petrol,
                onRefresh: () async => setState(_load),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: FutureBuilder<List<dynamic>>(
                    key: ValueKey('${DateFormat('yyyy-MM-dd').format(_date)}_$_myInstitution'),
                    future: _future,
                    builder: (c, s) {
                      if (s.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (s.hasError) {
                        return EmptyStateView(
                          icon: Icons.cloud_off_outlined,
                          title: 'Impossible de charger les trajets',
                          subtitle: '${s.error}',
                          action: OutlinedButton(
                            onPressed: () => setState(_load),
                            child: const Text('Réessayer'),
                          ),
                        );
                      }
                      final trips = s.data!;
                      if (trips.isEmpty) {
                        return ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 60),
                            EmptyStateView(
                              icon: Icons.search_off_rounded,
                              title: 'Aucun trajet pour cette date',
                              subtitle: 'Glisse vers la gauche ou touche Jour suivant › pour explorer les prochains départs.',
                              action: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(minimumSize: const Size(180, 44)),
                                onPressed: () => _shiftDay(1),
                                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                                label: const Text('Voir le lendemain'),
                              ),
                            ),
                          ],
                        );
                      }
                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        padding: const EdgeInsets.all(16),
                        itemCount: trips.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, i) => FadeSlideIn(
                          index: i,
                          child: _TripCard(
                            trip: trips[i] as Map,
                            onReturn: () => setState(_load),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  final Map trip;
  final VoidCallback onReturn;
  const _TripCard({required this.trip, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.parse(trip['departure_time']).toLocal();
    final time = DateFormat('HH:mm').format(dt);
    final name = trip['driver_name'] as String;
    final verified = trip['driver_verified'] == true;

    return PressableScale(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: trip['id'])),
        );
        onReturn();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Horaire & Timeline Départ -> Arrivée
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.petrol.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          time,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.petrol,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.petrol, width: 2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${trip['origin_label']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              margin: const EdgeInsets.only(left: 3, top: 2, bottom: 2),
                              width: 2,
                              height: 14,
                              color: AppColors.border,
                            ),
                            Row(
                              children: [
                                const Icon(Icons.location_on, size: 11, color: AppColors.orange),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${trip['destination_label']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Prix & Places libres
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${trip['price_per_seat']} DT',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${trip['seats_left']} pl. libre${(trip['seats_left'] as num) > 1 ? "s" : ""}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: AppColors.border),
            ),
            // Barre conducteur en bas de la carte
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: AppColors.petrol,
                  child: Text(
                    name.isNotEmpty ? name[0] : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      if (verified) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.verified_rounded, size: 15, color: AppColors.green),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.star_rounded, size: 16, color: AppColors.orange),
                const SizedBox(width: 3),
                Text(
                  '${trip['rating']} (${trip['reviews_count']})',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
