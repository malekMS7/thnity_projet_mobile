import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/theme.dart';
import 'my_trips_screen.dart';
import 'nearby_trips_screen.dart';
import 'notifications_screen.dart';
import 'results_screen.dart';
import 'trip_detail_screen.dart';
import 'verify_email_screen.dart';

class HomeScreen extends StatefulWidget {
  final int refreshTick;
  final VoidCallback? onSeeAllTrips;
  final VoidCallback? onPublishTap;
  const HomeScreen({
    super.key,
    this.refreshTick = 0,
    this.onSeeAllTrips,
    this.onPublishTap,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _from = TextEditingController(text: 'Ennasr');
  final _to = TextEditingController(text: "SUP'COM");
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  int _seats = 1;
  double _swapTurns = 0;

  Map? _me;
  Map? _nextTrip;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadDashboard();
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final results = await Future.wait([
        Api.get('/auth/me'),
        Api.get('/trips/mine/next'),
        Api.get('/notifications/unread-count'),
      ]);
      if (!mounted) return;
      setState(() {
        _me = results[0] as Map?;
        _nextTrip = results[1] as Map?;
        _unreadCount = ((results[2] as Map?)?['count'] as int?) ?? 0;
      });
    } catch (_) {}
  }

  void _swap() {
    HapticFeedback.lightImpact();
    setState(() {
      _swapTurns += 0.5;
      final t = _from.text;
      _from.text = _to.text;
      _to.text = t;
    });
  }

  void _shiftDate(int deltaDays) {
    final today = DateUtils.dateOnly(DateTime.now());
    final candidate = DateUtils.dateOnly(_date).add(Duration(days: deltaDays));
    if (candidate.isBefore(today)) return;
    HapticFeedback.selectionClick();
    setState(() => _date = candidate);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          from: _from.text.trim(),
          to: _to.text.trim(),
          date: _date,
          seats: _seats,
        ),
      ),
    );
    _loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final firstName = _me?['first_name'] as String?;
    final verified = _me == null ? true : (_me?['verified'] == true);
    final canPrevDay = DateUtils.dateOnly(_date).isAfter(DateUtils.dateOnly(DateTime.now()));

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.petrol,
          onRefresh: _loadDashboard,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              // --- En-tête de bienvenue ---
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstName != null ? 'Bonjour, $firstName 👋' : 'Bienvenue sur Thniyti 👋',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Où vas-tu ?',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.petrol,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: IconButton(
                      tooltip: 'Notifications',
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                        );
                        _loadDashboard();
                      },
                      icon: Badge(
                        isLabelVisible: _unreadCount > 0,
                        backgroundColor: AppColors.orange,
                        label: Text('$_unreadCount'),
                        child: const Icon(Icons.notifications_outlined, color: AppColors.petrol),
                      ),
                    ),
                  ),
                ],
              ),

              if (!verified) ...[
                const SizedBox(height: 14),
                PressableScale(
                  onTap: () async {
                    final ok = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VerifyEmailScreen(email: _me?['email'] as String?),
                      ),
                    );
                    if (ok == true) _loadDashboard();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.orange.withValues(alpha: 0.30)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.verified_user_outlined, color: AppColors.orange),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Vérifie ton e-mail universitaire',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Requis pour publier ou réserver un trajet.',
                                style: TextStyle(fontSize: 12, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: AppColors.orange),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // --- Carte Hero de recherche d'itinéraire (zéro rognage sur Départ / Arrivée) ---
              FadeSlideIn(
                index: 0,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.petrol.withValues(alpha: 0.24),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Bloc blanc unifié Départ -> Arrivée avec bouton d'inversion centré
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Stack(
                          alignment: Alignment.centerRight,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Timeline verticale Départ -> Arrivée
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: AppColors.petrol, width: 3),
                                      ),
                                    ),
                                    Container(
                                      width: 2,
                                      height: 36,
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(2),
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [AppColors.petrol, AppColors.orange],
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.location_on, size: 20, color: AppColors.orange),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                // Champs Départ & Arrivée avec libellés explicites non rognés
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'DÉPART',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.9,
                                          color: AppColors.petrol,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Padding(
                                        padding: const EdgeInsets.only(right: 44),
                                        child: TextField(
                                          controller: _from,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            filled: false,
                                            hintText: 'Ex. Ennasr, La Marsa…',
                                            hintStyle: TextStyle(
                                              color: AppColors.muted,
                                              fontWeight: FontWeight.w400,
                                            ),
                                            contentPadding: EdgeInsets.symmetric(vertical: 4),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.only(top: 6, bottom: 8, right: 48),
                                        child: Divider(height: 1, thickness: 1, color: AppColors.border),
                                      ),
                                      const Text(
                                        'ARRIVÉE',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.9,
                                          color: AppColors.orange,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Padding(
                                        padding: const EdgeInsets.only(right: 44),
                                        child: TextField(
                                          controller: _to,
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            filled: false,
                                            hintText: "Ex. SUP'COM, El Ghazala…",
                                            hintStyle: TextStyle(
                                              color: AppColors.muted,
                                              fontWeight: FontWeight.w400,
                                            ),
                                            contentPadding: EdgeInsets.symmetric(vertical: 4),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // Bouton d'inversion rotatif à cheval sur la ligne de séparation
                            Material(
                              color: AppColors.petrol.withValues(alpha: 0.10),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: _swap,
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: AnimatedRotation(
                                    turns: _swapTurns,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOutBack,
                                    child: const Icon(
                                      Icons.swap_vert_rounded,
                                      color: AppColors.petrol,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Ligne Date (avec chevrons jour -1 / +1) & Compteur de places assorti
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Jour précédent',
                                    onPressed: canPrevDay ? () => _shiftDate(-1) : null,
                                    icon: Icon(
                                      Icons.chevron_left_rounded,
                                      color: canPrevDay ? Colors.white : Colors.white38,
                                      size: 20,
                                    ),
                                  ),
                                  Expanded(
                                    child: InkWell(
                                      onTap: _pickDate,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.calendar_today_rounded, size: 15, color: Colors.white),
                                          const SizedBox(width: 7),
                                          Flexible(
                                            child: Text(
                                              DateFormat('EEE d MMM', 'fr').format(_date),
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Jour suivant',
                                    onPressed: () => _shiftDate(1),
                                    icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 20),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Sélecteur de places unifié
                          Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                  padding: EdgeInsets.zero,
                                  onPressed: _seats > 1
                                      ? () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _seats--);
                                        }
                                      : null,
                                  icon: Icon(
                                    Icons.remove_rounded,
                                    size: 18,
                                    color: _seats > 1 ? Colors.white : Colors.white38,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.person_outline, size: 15, color: Colors.white),
                                      const SizedBox(width: 3),
                                      Text(
                                        '$_seats',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                  padding: EdgeInsets.zero,
                                  onPressed: _seats < 4
                                      ? () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _seats++);
                                        }
                                      : null,
                                  icon: Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: _seats < 4 ? Colors.white : Colors.white38,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Bouton principal Rechercher
                      PressableScale(
                        onTap: _search,
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.orange, AppColors.orangeLight],
                            ),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.orange.withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_rounded, color: Colors.white, size: 21),
                              SizedBox(width: 8),
                              Text(
                                'Rechercher un trajet',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // --- Raccourcis rapides : Carte GPS & Proposer un trajet ---
              FadeSlideIn(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.map_outlined,
                        color: AppColors.petrol,
                        title: 'Autour de moi',
                        subtitle: 'Carte & GPS',
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const NearbyTripsScreen()),
                          );
                          _loadDashboard();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.add_road_rounded,
                        color: AppColors.orange,
                        title: 'Proposer',
                        subtitle: 'Publier un trajet',
                        onTap: widget.onPublishTap,
                      ),
                    ),
                  ],
                ),
              ),

              // --- Mon prochain trajet ---
              if (_nextTrip != null) ...[
                const SizedBox(height: 22),
                FadeSlideIn(
                  index: 2,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Mon prochain trajet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const Spacer(),
                          if (widget.onSeeAllTrips != null)
                            TextButton(
                              onPressed: widget.onSeeAllTrips,
                              child: const Text('Voir tout →'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _NextTripCard(
                        trip: _nextTrip!,
                        onReturn: _loadDashboard,
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // --- Itinéraires populaires SUP'COM ---
              FadeSlideIn(
                index: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Itinéraires fréquents SUP\'COM',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: const [
                          'Ennasr 2',
                          'La Marsa',
                          'El Menzah 6',
                          'Tunis Centre',
                          'Ariana',
                        ].length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          const origins = [
                            'Ennasr 2',
                            'La Marsa',
                            'El Menzah 6',
                            'Tunis Centre',
                            'Ariana',
                          ];
                          final r = origins[idx];
                          final active = _from.text.trim().toLowerCase() == r.toLowerCase();
                          return PressableScale(
                            onTap: () => setState(() {
                              _from.text = r;
                              _to.text = "SUP'COM";
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: active ? AppColors.petrol : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: active ? AppColors.petrol : AppColors.border,
                                ),
                                boxShadow: AppColors.cardShadow,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.route_outlined,
                                    size: 15,
                                    color: active ? Colors.white : AppColors.orange,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    "$r → SUP'COM",
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: active ? Colors.white : AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _QuickActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _NextTripCard extends StatelessWidget {
  final Map trip;
  final VoidCallback onReturn;
  const _NextTripCard({required this.trip, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.parse(trip['departure_time']).toLocal();
    final isDriver = trip['role'] == 'driver';
    final pending = (trip['pending_count'] as int?) ?? 0;

    return PressableScale(
      onTap: () async {
        if (isDriver) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RequestsScreen(tripId: trip['trip_id'])),
          );
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => TripDetailScreen(tripId: trip['trip_id'])),
          );
        }
        onReturn();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isDriver ? Icons.directions_car_rounded : Icons.airline_seat_recline_normal_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        DateFormat('EEE d MMM · HH:mm', 'fr').format(dt),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.petrol,
                        ),
                      ),
                      const Spacer(),
                      StatusChip(trip['status']),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${trip['origin_label']} → ${trip['destination_label']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isDriver
                        ? (pending > 0 ? '🔔 $pending demande(s) en attente' : 'Conducteur · Aucun passager en attente')
                        : 'Passager avec ${trip['other_name'] ?? ''}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: pending > 0 ? FontWeight.w600 : FontWeight.w400,
                      color: pending > 0 ? AppColors.orange : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
