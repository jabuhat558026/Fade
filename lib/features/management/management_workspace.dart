import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/fade_theme.dart';
import '../../data/fade_repository.dart';
import '../../models/app_user.dart';
import '../../models/dashboard_metrics.dart';
import '../../widgets/fade_widgets.dart';
import '../auth/auth_service.dart';
import '../auth/google_account_link_section.dart';
import '../images/image_upload_field.dart';

class AdminWorkspace extends StatelessWidget {
  const AdminWorkspace({super.key, required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    return _WorkspaceFrame(
      roleName: 'ADMIN',
      destinations: const [
        _Destination('Overview', Icons.dashboard_outlined),
        _Destination('Shops', Icons.storefront_outlined),
        _Destination('Managers', Icons.manage_accounts_outlined),
        _Destination('Profile', Icons.person_outline),
      ],
      pages: [
        const _AdminOverview(),
        const _AdminShops(),
        const _AdminManagers(),
        _ManagementProfile(profile: profile),
      ],
    );
  }
}

class ManagerWorkspace extends StatelessWidget {
  const ManagerWorkspace({super.key, required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    final shopId = profile.assignedBarbershopId;
    return _WorkspaceFrame(
      roleName: 'MANAGER',
      destinations: const [
        _Destination('Overview', Icons.dashboard_outlined),
        _Destination('Haircuts', Icons.content_cut),
        _Destination('Barbers', Icons.people_outline),
        _Destination('Schedule', Icons.schedule),
        _Destination('Analytics', Icons.insights_outlined),
        _Destination('Appointments', Icons.calendar_month_outlined),
        _Destination('Profile', Icons.person_outline),
      ],
      pages: [
        _ManagerOverview(profile: profile),
        _ServiceManagement(shopId: shopId),
        _BarberManagement(shopId: shopId),
        _ScheduleManagement(shopId: shopId),
        _ManagerAnalytics(shopId: shopId),
        _BookingManagement(profile: profile),
        _ManagementProfile(profile: profile),
      ],
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _WorkspaceFrame extends StatefulWidget {
  const _WorkspaceFrame({
    required this.roleName,
    required this.destinations,
    required this.pages,
  });

  final String roleName;
  final List<_Destination> destinations;
  final List<Widget> pages;

  @override
  State<_WorkspaceFrame> createState() => _WorkspaceFrameState();
}

class _WorkspaceFrameState extends State<_WorkspaceFrame> {
  int _index = 0;
  bool _signingOut = false;

  @override
  Widget build(BuildContext context) {
    final title = widget.destinations[_index].label;
    return Scaffold(
      drawer: FadeNavigationDrawer(
        roleName: widget.roleName,
        destinations: widget.destinations
            .map((item) => FadeMenuDestination(item.label, item.icon))
            .toList(),
        selectedIndex: _index,
        onSelected: (index) => setState(() => _index = index),
      ),
      appBar: AppBar(
        backgroundColor: FadeTheme.surface,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        ),
        titleSpacing: 8,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FADE',
              style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w800),
            ),
            Text(
              '${widget.roleName}  /  $title',
              style: const TextStyle(
                color: FadeTheme.muted,
                fontSize: 11,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (_signingOut)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Sign out',
              onPressed: () async {
                setState(() => _signingOut = true);
                try {
                  await AuthService.instance.signOut();
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Sign out failed: $error')),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _signingOut = false);
                }
              },
              icon: const Icon(Icons.logout),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(index: _index, children: widget.pages),
    );
  }
}

class _AdminOverview extends StatelessWidget {
  const _AdminOverview();

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _AdminWelcomeCard(
          title: 'Platform overview',
          subtitle: 'A live view of Fade operations across every shop.',
          icon: Icons.insights_outlined,
        ),
        const SizedBox(height: 18),
        const FadeSectionTitle('At a glance'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _LiveCountCard(
              label: 'Barbershops',
              icon: Icons.storefront_outlined,
              stream: repository.watchShops(includeInactive: true),
            ),
            _LiveCountCard(
              label: 'Active shops',
              icon: Icons.check_circle_outline,
              stream: repository.watchShops(includeInactive: true),
              filter: (shop) => shop.data()['status'] == 'active',
            ),
            _LiveCountCard(
              label: 'Bookings',
              icon: Icons.calendar_month_outlined,
              stream: repository.bookings.snapshots(),
            ),
            _LiveCountCard(
              label: 'Barbers',
              icon: Icons.content_cut,
              stream: repository.barbers.snapshots(),
            ),
            _LiveCountCard(
              label: 'Customers',
              icon: Icons.people_outline,
              stream: repository.watchCustomers(),
            ),
            _RecordedRevenueCard(stream: repository.bookings.snapshots()),
          ],
        ),
        const SizedBox(height: 24),
        _AdminAnalytics(repository: repository),
        const SizedBox(height: 26),
        const FadeSectionTitle('Recent bookings'),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: repository.bookings.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return fadeStreamError(snapshot.error);
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final bookings = snapshot.data!.docs.toList()..sort(_newestFirst);
            if (bookings.isEmpty) {
              return const FadeEmptyState(
                title: 'No bookings yet',
                message: 'New customer appointments will appear here.',
                icon: Icons.calendar_month,
              );
            }
            return Column(
              children: bookings
                  .take(6)
                  .map(
                    (booking) =>
                        _BookingCard(booking: booking, canManage: false),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _AdminAnalytics extends StatefulWidget {
  const _AdminAnalytics({required this.repository});

  final FadeRepository repository;

  @override
  State<_AdminAnalytics> createState() => _AdminAnalyticsState();
}

class _AdminAnalyticsState extends State<_AdminAnalytics> {
  String _selectedMetric = 'Bookings';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: widget.repository.bookings.snapshots(),
      builder: (context, bookingSnapshot) {
        if (bookingSnapshot.hasError) {
          return fadeStreamError(bookingSnapshot.error);
        }
        if (!bookingSnapshot.hasData) {
          return const LinearProgressIndicator();
        }
        final bookings = bookingSnapshot.data!.docs
            .map((document) => document.data())
            .toList();
        final anchor = DateTime.now();
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: widget.repository.watchCustomers(),
          builder: (context, customerSnapshot) {
            if (customerSnapshot.hasError) {
              return fadeStreamError(customerSnapshot.error);
            }
            if (!customerSnapshot.hasData) {
              return const LinearProgressIndicator();
            }
            final customers = customerSnapshot.data!.docs
                .map((document) => document.data())
                .toList();
            final points = switch (_selectedMetric) {
              'Service value' => DashboardMetrics.completedValueByDay(
                bookings,
                anchor,
              ),
              'Customers' => DashboardMetrics.customersCreatedByDay(
                customers,
                anchor,
              ),
              _ => DashboardMetrics.bookingsCreatedByDay(bookings, anchor),
            };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FadeSectionTitle('Platform analytics'),
                const SizedBox(height: 4),
                const Text(
                  'Track performance across the last seven days.',
                  style: TextStyle(color: FadeTheme.muted, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['Bookings', 'Service value', 'Customers']
                      .map(
                        (metric) => ChoiceChip(
                          label: Text(metric),
                          selected: _selectedMetric == metric,
                          onSelected: (_) =>
                              setState(() => _selectedMetric = metric),
                          selectedColor: FadeTheme.gold.withValues(alpha: 0.2),
                          backgroundColor: FadeTheme.surface,
                          side: BorderSide(
                            color: _selectedMetric == metric
                                ? FadeTheme.gold.withValues(alpha: 0.65)
                                : const Color(0xFF35332F),
                          ),
                          labelStyle: TextStyle(
                            color: _selectedMetric == metric
                                ? FadeTheme.gold
                                : FadeTheme.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                _DashboardTrendChart(
                  title: switch (_selectedMetric) {
                    'Service value' => 'Completed service value',
                    'Customers' => 'New customers',
                    _ => 'Bookings created',
                  },
                  points: points,
                  currency: _selectedMetric == 'Service value',
                ),
                if (_selectedMetric == 'Service value')
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(
                      'Completed booking value is not proof of payment.',
                      style: TextStyle(color: FadeTheme.muted, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 8),
                _PopularServicesCard(
                  services: DashboardMetrics.popularServices(bookings),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _AdminWelcomeCard extends StatelessWidget {
  const _AdminWelcomeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [FadeTheme.gold.withValues(alpha: 0.22), FadeTheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FadeTheme.gold.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 7),
                Text(
                  subtitle,
                  style: const TextStyle(color: FadeTheme.muted, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: FadeTheme.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: FadeTheme.gold, size: 28),
          ),
        ],
      ),
    );
  }
}

class _DashboardTrendChart extends StatelessWidget {
  const _DashboardTrendChart({
    required this.title,
    required this.points,
    this.currency = false,
  });

  final String title;
  final List<DailyMetric> points;
  final bool currency;

  @override
  Widget build(BuildContext context) {
    final total = points.fold<double>(
      0,
      (runningTotal, point) => runningTotal + point.value,
    );
    return Card(
      color: FadeTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF2C2B28)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  currency
                      ? '₱${total.toStringAsFixed(0)}'
                      : total.toStringAsFixed(0),
                  style: const TextStyle(
                    color: FadeTheme.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: FadeTheme.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '7 DAYS',
                    style: TextStyle(
                      color: FadeTheme.gold,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 120,
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _TrendLinePainter(points)),
                  ),
                  if (points.every((point) => point.value == 0))
                    const Center(
                      child: Text(
                        'No activity recorded yet',
                        style: TextStyle(color: FadeTheme.muted, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: points
                  .map(
                    (point) => Expanded(
                      child: Text(
                        point.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: FadeTheme.muted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendLinePainter extends CustomPainter {
  const _TrendLinePainter(this.points);

  final List<DailyMetric> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const inset = 8.0;
    final chart = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    final gridPaint = Paint()
      ..color = const Color(0xFF383733)
      ..strokeWidth = 1;
    for (var row = 0; row < 4; row++) {
      final y = chart.top + chart.height * row / 3;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }

    final maximum = points.fold<double>(
      0,
      (value, point) => point.value > value ? point.value : value,
    );
    if (maximum == 0) return;
    final coordinates = <Offset>[];
    for (var index = 0; index < points.length; index++) {
      final x = points.length == 1
          ? chart.center.dx
          : chart.left + chart.width * index / (points.length - 1);
      final normalized = points[index].value / maximum;
      final y = chart.bottom - (chart.height * 0.88 * normalized);
      coordinates.add(Offset(x, y));
    }

    final line = Path()..moveTo(coordinates.first.dx, coordinates.first.dy);
    for (final point in coordinates.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final fill = Path.from(line)
      ..lineTo(coordinates.last.dx, chart.bottom)
      ..lineTo(coordinates.first.dx, chart.bottom)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          colors: [
            FadeTheme.gold.withValues(alpha: 0.32),
            FadeTheme.gold.withValues(alpha: 0.01),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(chart),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = FadeTheme.gold
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dotPaint = Paint()..color = FadeTheme.gold;
    final outlinePaint = Paint()
      ..color = FadeTheme.surface
      ..style = PaintingStyle.fill;
    for (final point in coordinates) {
      canvas.drawCircle(point, 5, outlinePaint);
      canvas.drawCircle(point, 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendLinePainter oldDelegate) =>
      oldDelegate.points != points;
}

class _PopularServicesCard extends StatelessWidget {
  const _PopularServicesCard({required this.services});

  final List<PopularServiceMetric> services;

  @override
  Widget build(BuildContext context) {
    final maximum = services.fold<int>(
      1,
      (value, service) => service.bookings > value ? service.bookings : value,
    );
    return Card(
      color: FadeTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF2C2B28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.trending_up, color: FadeTheme.gold, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Popular haircuts',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const Text(
                  'BY BOOKINGS',
                  style: TextStyle(
                    color: FadeTheme.muted,
                    fontSize: 10,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            if (services.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Haircut rankings appear after bookings.',
                  style: TextStyle(color: FadeTheme.muted),
                ),
              )
            else
              ...services.asMap().entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: FadeTheme.gold.withValues(
                              alpha: 0.14,
                            ),
                            child: Text(
                              '${entry.key + 1}',
                              style: const TextStyle(
                                color: FadeTheme.gold,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              entry.value.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.value.bookings}',
                            style: const TextStyle(
                              color: FadeTheme.gold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: entry.value.bookings / maximum,
                          minHeight: 5,
                          color: FadeTheme.gold,
                          backgroundColor: FadeTheme.background,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecordedRevenueCard extends StatelessWidget {
  const _RecordedRevenueCard({required this.stream});

  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 164,
      child: Card(
        color: FadeTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF2C2B28)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              final total =
                  snapshot.data?.docs
                      .where(
                        (booking) =>
                            booking.data()['bookingStatus'] == 'completed',
                      )
                      .fold<double>(
                        0,
                        (total, booking) =>
                            total +
                            ((booking.data()['price'] as num?)?.toDouble() ??
                                0),
                      ) ??
                  0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.payments_outlined,
                    color: FadeTheme.gold,
                    size: 20,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Recorded value',
                    style: TextStyle(color: FadeTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '₱${total.toStringAsFixed(0)}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: FadeTheme.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Completed bookings',
                    style: TextStyle(color: FadeTheme.muted, fontSize: 11),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LiveCountCard extends StatelessWidget {
  const _LiveCountCard({
    required this.label,
    required this.stream,
    required this.icon,
    this.filter,
  });

  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final String label;
  final IconData icon;
  final bool Function(QueryDocumentSnapshot<Map<String, dynamic>>)? filter;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 164,
      child: Card(
        color: FadeTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF2C2B28)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              final documents = snapshot.data?.docs ?? [];
              final count = filter == null
                  ? documents.length
                  : documents.where(filter!).length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: FadeTheme.gold, size: 20),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: FadeTheme.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    snapshot.hasData ? '$count' : '—',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: FadeTheme.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (snapshot.hasError)
                    const Text(
                      'Could not load',
                      style: TextStyle(color: Colors.redAccent, fontSize: 11),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AdminShops extends StatelessWidget {
  const _AdminShops();

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repository.watchShops(includeInactive: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final shops = snapshot.data!.docs.toList()
          ..sort((a, b) => _nameOf(a.data()).compareTo(_nameOf(b.data())));
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _AdminWelcomeCard(
              title: 'Barbershop directory',
              subtitle: 'Create shops and control which locations customers can discover.',
              icon: Icons.storefront_outlined,
            ),
            const SizedBox(height: 16),
            FadeSectionTitle(
              'Barbershops',
              trailing: IconButton.filled(
                onPressed: () {
                  final id = repository.shops.doc().id;
                  showDialog<void>(
                    context: context,
                    builder: (_) => _ShopEditorDialog(shopId: id),
                  );
                },
                icon: const Icon(Icons.add),
                tooltip: 'Add barbershop',
              ),
            ),
            const SizedBox(height: 12),
            if (shops.isEmpty)
              const FadeEmptyState(
                title: 'No barbershops yet',
                message: 'Add a barbershop to make it available for customers.',
              )
            else
              ...shops.map((shop) {
                final data = shop.data();
                final active = data['status'] == 'active';
                return Card(
                  color: FadeTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0xFF2C2B28)),
                  ),
                  child: ListTile(
                    leading: FadeImage(
                      url: data['imageUrl'] as String? ?? '',
                      height: 56,
                      width: 56,
                      borderRadius: 12,
                    ),
                    title: Text(
                      _nameOf(data),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data['address'] as String? ?? 'No address',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 7),
                          _StatusTag(
                            label: active ? 'ACTIVE' : 'INACTIVE',
                            active: active,
                          ),
                        ],
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => _ShopEditorDialog(
                              shopId: shop.id,
                              initial: data,
                            ),
                          );
                        } else {
                          try {
                            await repository.setActive(
                              repository.shops,
                              shop.id,
                              !active,
                            );
                          } catch (error) {
                            if (context.mounted) _showError(context, error);
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'status',
                          child: Text(active ? 'Deactivate' : 'Activate'),
                        ),
                      ],
                    ),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          _ShopEditorDialog(shopId: shop.id, initial: data),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _ShopEditorDialog extends StatefulWidget {
  const _ShopEditorDialog({required this.shopId, this.initial});

  final String shopId;
  final Map<String, dynamic>? initial;

  @override
  State<_ShopEditorDialog> createState() => _ShopEditorDialogState();
}

class _ShopEditorDialogState extends State<_ShopEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.initial?['name'] as String?,
  );
  late final _description = TextEditingController(
    text: widget.initial?['description'] as String?,
  );
  late final _address = TextEditingController(
    text: widget.initial?['address'] as String?,
  );
  late final _phone = TextEditingController(
    text: widget.initial?['contactNumber'] as String?,
  );
  late final _hours = TextEditingController(
    text: widget.initial?['operatingHours'] as String?,
  );
  String _imageUrl = '';
  String _imagePublicId = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initial?['imageUrl'] as String? ?? '';
    _imagePublicId = widget.initial?['imagePublicId'] as String? ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _address.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'address': _address.text.trim(),
      'contactNumber': _phone.text.trim(),
      'operatingHours': _hours.text.trim(),
      'imageUrl': _imageUrl,
      'imagePublicId': _imagePublicId,
    };
    try {
      final repository = FadeRepository();
      if (widget.initial == null) {
        await repository.createShop(data, shopId: widget.shopId);
      } else {
        await repository.updateShop(widget.shopId, data);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'Add barbershop' : 'Edit barbershop',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ImageUploadField(
                  imageKind: 'barbershop',
                  barbershopId: widget.shopId,
                  initialUrl: _imageUrl,
                  onUploaded: (image) => setState(() {
                    _imageUrl = image.secureUrl;
                    _imagePublicId = image.publicId;
                  }),
                ),
                const SizedBox(height: 12),
                _field(_name, 'Name'),
                _field(_description, 'Description', maxLines: 3),
                _field(_address, 'Address'),
                _field(_phone, 'Contact number', required: false),
                _field(_hours, 'Operating hours (e.g. Mon–Sat 9 AM–7 PM)'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _AdminManagers extends StatefulWidget {
  const _AdminManagers();

  @override
  State<_AdminManagers> createState() => _AdminManagersState();
}

class _AdminManagersState extends State<_AdminManagers> {
  final _uidController = TextEditingController();
  String? _shopId;
  bool _saving = false;

  @override
  void dispose() {
    _uidController.dispose();
    super.dispose();
  }

  Future<void> _assign() async {
    if (_shopId == null || _uidController.text.trim().isEmpty) {
      _showError(context, 'Enter a Firebase user UID and choose a shop.');
      return;
    }
    setState(() => _saving = true);
    try {
      await FadeRepository().assignManager(
        shopId: _shopId!,
        managerUid: _uidController.text.trim(),
      );
      _uidController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Manager assigned to the barbershop.')),
        );
      }
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const _AdminWelcomeCard(
          title: 'Manager access',
          subtitle: 'Assign trusted managers to a single active barbershop and manage account access.',
          icon: Icons.manage_accounts_outlined,
        ),
        const SizedBox(height: 18),
        const FadeSectionTitle('Assign a manager'),
        const SizedBox(height: 6),
        const Text(
          'Create the manager’s Firebase Auth account and have them sign in once first. Then assign their UID here.',
          style: TextStyle(color: FadeTheme.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _uidController,
          decoration: const InputDecoration(labelText: 'Manager Firebase UID'),
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: repository.watchShops(includeInactive: false),
          builder: (context, snapshot) {
            if (snapshot.hasError) return fadeStreamError(snapshot.error);
            if (!snapshot.hasData) {
              return const LinearProgressIndicator();
            }
            final shops = snapshot.data!.docs;
            if (shops.isEmpty) {
              return const Text(
                'Add an active barbershop before assigning a manager.',
              );
            }
            if (!shops.any((shop) => shop.id == _shopId)) {
              _shopId = shops.first.id;
            }
            return DropdownButtonFormField<String>(
              initialValue: _shopId,
              decoration: const InputDecoration(labelText: 'Barbershop'),
              items: shops
                  .map(
                    (shop) => DropdownMenuItem(
                      value: shop.id,
                      child: Text(_nameOf(shop.data())),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _shopId = value),
            );
          },
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _saving ? null : _assign,
          child: Text(_saving ? 'Assigning...' : 'Assign manager'),
        ),
        const SizedBox(height: 26),
        const FadeSectionTitle('Current managers'),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: repository.watchManagers(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return fadeStreamError(snapshot.error);
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final managers = snapshot.data!.docs;
            if (managers.isEmpty) {
              return const FadeEmptyState(
                title: 'No managers assigned',
                message:
                    'Manager accounts and their assigned shops appear here.',
              );
            }
            return Column(
              children: managers.map((manager) {
                final data = manager.data();
                final active = data['status'] == 'active';
                return Card(
                  color: FadeTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFF2C2B28)),
                  ),
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(data['fullName'] as String? ?? manager.id),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${data['email'] ?? manager.id}\n'
                            'Shop: ${data['assignedBarbershopId'] ?? 'Unassigned'}',
                          ),
                          const SizedBox(height: 7),
                          _StatusTag(
                            label: active ? 'ACTIVE' : 'INACTIVE',
                            active: active,
                          ),
                        ],
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        try {
                          if (action == 'status') {
                            await repository.setActive(
                              repository.users,
                              manager.id,
                              !active,
                            );
                          } else {
                            final shopId =
                                data['assignedBarbershopId'] as String?;
                            if (shopId != null) {
                              await repository.removeManager(shopId);
                            }
                          }
                        } catch (error) {
                          if (context.mounted) _showError(context, error);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'status',
                          child: Text(active ? 'Deactivate' : 'Activate'),
                        ),
                        const PopupMenuItem(
                          value: 'remove',
                          child: Text('Remove manager role'),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ManagerOverview extends StatelessWidget {
  const _ManagerOverview({required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    final shopId = profile.assignedBarbershopId;
    if (shopId == null || shopId.isEmpty) {
      return const FadeEmptyState(
        title: 'No barbershop assigned',
        message: 'Ask an Admin to assign your account to a barbershop.',
        icon: Icons.storefront_outlined,
      );
    }
    final repository = FadeRepository();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: repository.shops.doc(shopId).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return fadeStreamError(snapshot.error);
            final name =
                snapshot.data?.data()?['name'] as String? ?? 'Assigned shop';
            return Text(name, style: Theme.of(context).textTheme.headlineSmall);
          },
        ),
        const SizedBox(height: 8),
        const Text(
          'Live operations overview',
          style: TextStyle(color: FadeTheme.muted),
        ),
        const SizedBox(height: 16),
        _ManagerBookingMetrics(
          stream: repository.bookings
              .where('barbershopId', isEqualTo: shopId)
              .snapshots(),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _LiveCountCard(
              label: 'Total haircuts',
              icon: Icons.content_cut,
              stream: repository.watchServices(
                shopId: shopId,
                includeInactive: true,
              ),
            ),
            _LiveCountCard(
              label: 'Total barbers',
              icon: Icons.people_outline,
              stream: repository.watchBarbers(
                shopId: shopId,
                includeInactive: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const FadeSectionTitle('Upcoming appointments'),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: repository.bookings
              .where('barbershopId', isEqualTo: shopId)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return fadeStreamError(snapshot.error);
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final now = FadeRepository.dateKey(DateTime.now());
            final list = snapshot.data!.docs.where((doc) {
              final data = doc.data();
              final status = data['bookingStatus'];
              return (status == 'pending' || status == 'confirmed') &&
                  (data['appointmentDate'] as String? ?? '').compareTo(now) >=
                      0;
            }).toList()..sort(_appointmentOrder);
            if (list.isEmpty) {
              return const Text(
                'There are no upcoming appointments.',
                style: TextStyle(color: FadeTheme.muted),
              );
            }
            return Column(
              children: list
                  .take(5)
                  .map((item) => _BookingCard(booking: item, canManage: true))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ManagerAnalytics extends StatelessWidget {
  const _ManagerAnalytics({required this.shopId});

  final String? shopId;

  @override
  Widget build(BuildContext context) {
    final id = shopId;
    if (id == null || id.isEmpty) return const _NoAssignedShop();
    final repository = FadeRepository();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repository.bookings
          .where('barbershopId', isEqualTo: id)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bookings = snapshot.data!.docs
            .map((booking) => booking.data())
            .toList();
        final anchor = DateTime.now();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const FadeSectionTitle('Shop analytics • 7 days'),
            const SizedBox(height: 10),
            _DashboardTrendChart(
              title: 'Bookings created',
              points: DashboardMetrics.bookingsCreatedByDay(bookings, anchor),
            ),
            _DashboardTrendChart(
              title: 'Verified revenue',
              points: DashboardMetrics.verifiedRevenueByDay(bookings, anchor),
              currency: true,
            ),
            _PopularServicesCard(
              services: DashboardMetrics.popularServices(bookings),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                'Verified revenue includes only bookings marked paid. Fade does not currently process payments.',
                style: TextStyle(color: FadeTheme.muted, fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ManagerBookingMetrics extends StatelessWidget {
  const _ManagerBookingMetrics({required this.stream});

  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final bookings = snapshot.data!.docs
            .map((booking) => booking.data())
            .toList();
        final today = DateTime.now();
        final values = <(String, String)>[
          (
            "Today's bookings",
            '${DashboardMetrics.appointmentsForDay(bookings, today)}',
          ),
          (
            'Pending',
            '${DashboardMetrics.appointmentsForDay(bookings, today, status: 'pending')}',
          ),
          (
            'Confirmed',
            '${DashboardMetrics.appointmentsForDay(bookings, today, status: 'confirmed')}',
          ),
          (
            'Completed',
            '${DashboardMetrics.appointmentsForDay(bookings, today, status: 'completed')}',
          ),
          (
            "Today's verified revenue",
            '₱${DashboardMetrics.verifiedRevenueForDay(bookings, today).toStringAsFixed(2)}',
          ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: values
                  .map(
                    (entry) =>
                        _StaticMetricCard(label: entry.$1, value: entry.$2),
                  )
                  .toList(),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Only paymentStatus=paid counts as verified. Fade currently records payment methods but does not process payments.',
                style: TextStyle(color: FadeTheme.muted, fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StaticMetricCard extends StatelessWidget {
  const _StaticMetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: Card(
        color: FadeTheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: FadeTheme.muted)),
              const SizedBox(height: 8),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: FadeTheme.gold,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceManagement extends StatelessWidget {
  const _ServiceManagement({required this.shopId});

  final String? shopId;

  @override
  Widget build(BuildContext context) {
    if (shopId == null) return const _NoAssignedShop();
    final repository = FadeRepository();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repository.watchServices(shopId: shopId, includeInactive: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!.docs.toList()
          ..sort((a, b) => _nameOf(a.data()).compareTo(_nameOf(b.data())));
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FadeSectionTitle(
              'Haircuts',
              trailing: IconButton.filled(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _ServiceEditorDialog(shopId: shopId!),
                ),
                icon: const Icon(Icons.add),
              ),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const FadeEmptyState(
                title: 'No haircuts',
                message: 'Add the first haircut this shop offers.',
              )
            else
              ...items.map((item) {
                final data = item.data();
                final active = data['status'] == 'active';
                return Card(
                  color: FadeTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFF2C2B28)),
                  ),
                  child: ListTile(
                    leading: FadeImage(
                      url: data['imageUrl'] as String? ?? '',
                      height: 54,
                      width: 54,
                    ),
                    title: Text(_nameOf(data)),
                    subtitle: Text(
                      '${data['duration'] ?? 30} min • ₱${data['price'] ?? ''} • '
                      '${active ? 'Active' : 'Inactive'}',
                    ),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _ServiceEditorDialog(
                        shopId: shopId!,
                        serviceId: item.id,
                        initial: data,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => _ServiceEditorDialog(
                              shopId: shopId!,
                              serviceId: item.id,
                              initial: data,
                            ),
                          );
                        } else {
                          try {
                            await repository.setActive(
                              repository.services,
                              item.id,
                              !active,
                            );
                          } catch (error) {
                            if (context.mounted) _showError(context, error);
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'status',
                          child: Text(active ? 'Deactivate' : 'Activate'),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _ServiceEditorDialog extends StatefulWidget {
  const _ServiceEditorDialog({
    required this.shopId,
    this.serviceId,
    this.initial,
  });

  final String shopId;
  final String? serviceId;
  final Map<String, dynamic>? initial;

  @override
  State<_ServiceEditorDialog> createState() => _ServiceEditorDialogState();
}

class _ServiceEditorDialogState extends State<_ServiceEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.initial?['name'] as String?,
  );
  late final _description = TextEditingController(
    text: widget.initial?['description'] as String?,
  );
  late final _price = TextEditingController(
    text: widget.initial?['price']?.toString() ?? '',
  );
  late final _duration = TextEditingController(
    text: widget.initial?['duration']?.toString() ?? '30',
  );
  String _imageUrl = '';
  String _imagePublicId = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initial?['imageUrl'] as String? ?? '';
    _imagePublicId = widget.initial?['imagePublicId'] as String? ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'price': double.parse(_price.text),
      'duration': int.parse(_duration.text),
      'category': 'Haircut',
      'imageUrl': _imageUrl,
      'imagePublicId': _imagePublicId,
    };
    try {
      final repository = FadeRepository();
      if (widget.serviceId == null) {
        await repository.createService(shopId: widget.shopId, data: data);
      } else {
        await repository.updateService(widget.serviceId!, data);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.serviceId == null ? 'Add haircut' : 'Edit haircut'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ImageUploadField(
                  imageKind: 'service',
                  barbershopId: widget.shopId,
                  initialUrl: _imageUrl,
                  onUploaded: (image) => setState(() {
                    _imageUrl = image.secureUrl;
                    _imagePublicId = image.publicId;
                  }),
                ),
                const SizedBox(height: 12),
                _field(_name, 'Haircut style'),
                _field(_description, 'Description', maxLines: 3),
                _field(_price, 'Price', number: true),
                _field(
                  _duration,
                  'Duration (minutes)',
                  number: true,
                  integer: true,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _BarberManagement extends StatelessWidget {
  const _BarberManagement({required this.shopId});

  final String? shopId;

  @override
  Widget build(BuildContext context) {
    if (shopId == null) return const _NoAssignedShop();
    final repository = FadeRepository();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repository.watchBarbers(shopId: shopId, includeInactive: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!.docs.toList()
          ..sort((a, b) => _nameOf(a.data()).compareTo(_nameOf(b.data())));
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FadeSectionTitle(
              'Barbers',
              trailing: IconButton.filled(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _BarberEditorDialog(shopId: shopId!),
                ),
                icon: const Icon(Icons.add),
              ),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const FadeEmptyState(
                title: 'No barbers',
                message: 'Add barber profiles for this barbershop.',
              )
            else
              ...items.map((item) {
                final data = item.data();
                final active = data['status'] == 'active';
                return Card(
                  color: FadeTheme.surface,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundImage:
                          (data['profileImage'] as String? ?? '').isNotEmpty
                          ? NetworkImage(data['profileImage'] as String)
                          : null,
                      child: (data['profileImage'] as String? ?? '').isEmpty
                          ? const Icon(Icons.person)
                          : null,
                    ),
                    title: Text(_nameOf(data)),
                    subtitle: Text(
                      '${data['title'] ?? 'Barber'} • ${active ? 'Active' : 'Inactive'}',
                    ),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _BarberEditorDialog(
                        shopId: shopId!,
                        barberId: item.id,
                        initial: data,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => _BarberEditorDialog(
                              shopId: shopId!,
                              barberId: item.id,
                              initial: data,
                            ),
                          );
                        } else {
                          try {
                            await repository.setActive(
                              repository.barbers,
                              item.id,
                              !active,
                            );
                          } catch (error) {
                            if (context.mounted) _showError(context, error);
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'status',
                          child: Text(active ? 'Deactivate' : 'Activate'),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _BarberEditorDialog extends StatefulWidget {
  const _BarberEditorDialog({
    required this.shopId,
    this.barberId,
    this.initial,
  });

  final String shopId;
  final String? barberId;
  final Map<String, dynamic>? initial;

  @override
  State<_BarberEditorDialog> createState() => _BarberEditorDialogState();
}

class _BarberEditorDialogState extends State<_BarberEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.initial?['fullName'] as String?,
  );
  late final _title = TextEditingController(
    text: widget.initial?['title'] as String?,
  );
  late final _description = TextEditingController(
    text: widget.initial?['description'] as String?,
  );
  String _imageUrl = '';
  String _imagePublicId = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initial?['profileImage'] as String? ?? '';
    _imagePublicId = widget.initial?['profileImagePublicId'] as String? ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'fullName': _name.text.trim(),
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'profileImage': _imageUrl,
      'profileImagePublicId': _imagePublicId,
    };
    try {
      final repository = FadeRepository();
      if (widget.barberId == null) {
        await repository.createBarber(shopId: widget.shopId, data: data);
      } else {
        await repository.updateBarber(widget.barberId!, data);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.barberId == null ? 'Add barber' : 'Edit barber'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ImageUploadField(
                  imageKind: 'barber',
                  barbershopId: widget.shopId,
                  initialUrl: _imageUrl,
                  onUploaded: (image) => setState(() {
                    _imageUrl = image.secureUrl;
                    _imagePublicId = image.publicId;
                  }),
                ),
                const SizedBox(height: 12),
                _field(_name, 'Full name'),
                _field(_title, 'Professional title'),
                _field(_description, 'Experience or description', maxLines: 3),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _ScheduleManagement extends StatefulWidget {
  const _ScheduleManagement({required this.shopId});

  final String? shopId;

  @override
  State<_ScheduleManagement> createState() => _ScheduleManagementState();
}

class _ScheduleManagementState extends State<_ScheduleManagement> {
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String? _barberId;
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 0);
  int _interval = 30;
  bool _saving = false;

  Future<void> _chooseDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (result != null) setState(() => _date = result);
  }

  Future<void> _chooseTime(bool isStart) async {
    final result = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (result == null) return;
    setState(() {
      if (isStart) {
        _start = result;
      } else {
        _end = result;
      }
    });
  }

  Future<void> _createSchedule() async {
    final shopId = widget.shopId;
    final barberId = _barberId;
    if (shopId == null || barberId == null) {
      _showError(context, 'Choose an active barber first.');
      return;
    }
    setState(() => _saving = true);
    try {
      await FadeRepository().createSlots(
        shopId: shopId,
        barberId: barberId,
        date: _date,
        range: TimeOfDayRange(
          start: TimeOfDayValue(_start.hour, _start.minute),
          end: TimeOfDayValue(_end.hour, _end.minute),
        ),
        intervalMinutes: _interval,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Availability slots created.')),
        );
      }
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleDateAvailability(bool block) async {
    try {
      final barberId = _barberId;
      if (barberId == null) return;
      await FadeRepository().setDateBlocked(
        barberId: barberId,
        date: FadeRepository.dateKey(_date),
        blocked: block,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              block ? 'Available times blocked.' : 'Blocked times reopened.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopId = widget.shopId;
    if (shopId == null) return const _NoAssignedShop();
    final repository = FadeRepository();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: repository.watchBarbers(shopId: shopId, includeInactive: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final barbers = snapshot.data!.docs
            .where((barber) => barber.data()['status'] == 'active')
            .toList();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const FadeSectionTitle('Manage availability'),
            const SizedBox(height: 14),
            if (barbers.isEmpty)
              const Text('Add an active barber before creating schedules.')
            else ...[
              DropdownButtonFormField<String>(
                initialValue: barbers.any((barber) => barber.id == _barberId)
                    ? _barberId
                    : (_barberId = barbers.first.id),
                decoration: const InputDecoration(labelText: 'Barber'),
                items: barbers
                    .map(
                      (barber) => DropdownMenuItem(
                        value: barber.id,
                        child: Text(barber.data()['fullName'] as String? ?? ''),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _barberId = value),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _chooseDate,
                icon: const Icon(Icons.calendar_today),
                label: Text(displayDate(FadeRepository.dateKey(_date))),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _chooseTime(true),
                      child: Text('Start ${_start.format(context)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _chooseTime(false),
                      child: Text('End ${_end.format(context)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _interval,
                decoration: const InputDecoration(
                  labelText: 'Appointment start interval',
                ),
                items: const [15, 30, 60]
                    .map(
                      (minutes) => DropdownMenuItem(
                        value: minutes,
                        child: Text('Every $minutes minutes'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _interval = value);
                },
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _saving ? null : _createSchedule,
                child: Text(_saving ? 'Creating...' : 'Create available slots'),
              ),
              const SizedBox(height: 22),
              if (_barberId != null)
                StreamBuilder<
                  List<QueryDocumentSnapshot<Map<String, dynamic>>>
                >(
                  stream: repository.watchSlots(
                    barberId: _barberId!,
                    date: FadeRepository.dateKey(_date),
                  ),
                  builder: (context, slotSnapshot) {
                    if (slotSnapshot.hasError) {
                      return fadeStreamError(slotSnapshot.error);
                    }
                    if (!slotSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final slots = slotSnapshot.data!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FadeSectionTitle(
                          'Availability • ${displayDate(FadeRepository.dateKey(_date))}',
                          trailing: PopupMenuButton<bool>(
                            tooltip: 'Date availability',
                            onSelected: (block) =>
                                _toggleDateAvailability(block),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: true,
                                child: Text('Block available slots'),
                              ),
                              PopupMenuItem(
                                value: false,
                                child: Text('Reopen blocked slots'),
                              ),
                            ],
                          ),
                        ),
                        if (slots.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                              'No schedule created for this date.',
                              style: TextStyle(color: FadeTheme.muted),
                            ),
                          )
                        else
                          ...slots.map((slot) {
                            final data = slot.data();
                            final status = data['status'] as String? ?? '';
                            return Card(
                              color: FadeTheme.surface,
                              child: ListTile(
                                title: Text(
                                  displayTime(data['time'] as String?),
                                ),
                                subtitle: Text(status.toUpperCase()),
                                trailing:
                                    status == 'available' || status == 'blocked'
                                    ? IconButton(
                                        tooltip: status == 'available'
                                            ? 'Block time'
                                            : 'Reopen time',
                                        onPressed: () => _toggleSlot(
                                          context,
                                          repository,
                                          slot.id,
                                          status == 'available',
                                        ),
                                        icon: Icon(
                                          status == 'available'
                                              ? Icons.block
                                              : Icons.check_circle_outline,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.event_busy,
                                        color: FadeTheme.gold,
                                      ),
                              ),
                            );
                          }),
                      ],
                    );
                  },
                ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _toggleSlot(
    BuildContext context,
    FadeRepository repository,
    String slotId,
    bool blocked,
  ) async {
    try {
      await repository.setSlotBlocked(slotId: slotId, blocked: blocked);
    } catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }
}

class _BookingManagement extends StatefulWidget {
  const _BookingManagement({required this.profile});

  final AppUser profile;

  @override
  State<_BookingManagement> createState() => _BookingManagementState();
}

class _BookingManagementState extends State<_BookingManagement> {
  String _view = 'day';
  DateTime _anchor = DateTime.now();

  DateTime get _rangeStart {
    final day = DateTime(_anchor.year, _anchor.month, _anchor.day);
    if (_view == 'week') {
      return day.subtract(Duration(days: day.weekday - DateTime.monday));
    }
    if (_view == 'month') return DateTime(day.year, day.month);
    return day;
  }

  DateTime get _rangeEnd {
    if (_view == 'week') return _rangeStart.add(const Duration(days: 7));
    if (_view == 'month') {
      return DateTime(_rangeStart.year, _rangeStart.month + 1);
    }
    return _rangeStart.add(const Duration(days: 1));
  }

  String get _rangeLabel {
    if (_view == 'month') return '${_anchor.month}/${_anchor.year}';
    final first = displayDate(FadeRepository.dateKey(_rangeStart));
    if (_view == 'day') return first;
    final last = displayDate(
      FadeRepository.dateKey(_rangeEnd.subtract(const Duration(days: 1))),
    );
    return '$first – $last';
  }

  void _moveRange(int amount) {
    setState(() {
      if (_view == 'week') {
        _anchor = _anchor.add(Duration(days: 7 * amount));
      } else if (_view == 'month') {
        _anchor = DateTime(_anchor.year, _anchor.month + amount, 1);
      } else {
        _anchor = _anchor.add(Duration(days: amount));
      }
    });
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _anchor,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date != null) setState(() => _anchor = date);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FadeRepository().watchBookings(widget.profile),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bookings = snapshot.data!.docs.where((booking) {
          final data = booking.data();
          final timestamp = data['appointmentAt'] as Timestamp?;
          final date =
              timestamp?.toDate() ??
              DateTime.tryParse(
                (data['appointmentDate'] as String? ?? '').replaceAllMapped(
                  RegExp(r'^(\d{4})(\d{2})(\d{2})$'),
                  (match) => '${match[1]}-${match[2]}-${match[3]}',
                ),
              );
          return date != null &&
              !date.isBefore(_rangeStart) &&
              date.isBefore(_rangeEnd);
        }).toList()..sort(_appointmentOrder);
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FadeSectionTitle(
              'Appointments',
              trailing: IconButton(
                tooltip: 'Choose date',
                onPressed: _selectDate,
                icon: const Icon(Icons.calendar_month),
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'day', label: Text('Day')),
                ButtonSegment(value: 'week', label: Text('Week')),
                ButtonSegment(value: 'month', label: Text('Month')),
              ],
              selected: {_view},
              onSelectionChanged: (selection) =>
                  setState(() => _view = selection.first),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Previous $_view',
                  onPressed: () => _moveRange(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  _rangeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                IconButton(
                  tooltip: 'Next $_view',
                  onPressed: () => _moveRange(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            if (bookings.isEmpty)
              const FadeEmptyState(
                title: 'No appointments',
                message: 'No bookings fall in this calendar range.',
                icon: Icons.calendar_month,
              )
            else
              ...bookings.map(
                (booking) => _BookingCard(booking: booking, canManage: true),
              ),
          ],
        );
      },
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.canManage});

  final QueryDocumentSnapshot<Map<String, dynamic>> booking;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final data = booking.data();
    final status = data['bookingStatus'] as String? ?? 'pending';
    final choices = switch (status) {
      'pending' => const ['confirmed', 'cancelled'],
      'confirmed' => const ['completed', 'cancelled'],
      _ => const <String>[],
    };
    return Card(
      color: FadeTheme.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF2C2B28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data['barbershopName'] as String? ?? 'Barbershop',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 5),
            Text(
              '${data['serviceName'] ?? ''} with ${data['barberName'] ?? ''}',
            ),
            const SizedBox(height: 5),
            Text(
              '${data['customerName'] ?? ''} • '
              '${displayDate(data['appointmentDate'] as String?)} at '
              '${displayTime(data['appointmentTime'] as String?)}',
              style: const TextStyle(color: FadeTheme.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _StatusTag(
                  label: status.toUpperCase(),
                  active: status == 'confirmed' || status == 'completed',
                ),
                const Spacer(),
                Text(
                  '${data['paymentStatus'] ?? 'pending'} • '
                  '${data['paymentMethod'] ?? ''}',
                  style: const TextStyle(color: FadeTheme.muted, fontSize: 12),
                ),
              ],
            ),
            if (canManage && choices.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  tooltip: 'Update booking',
                  onSelected: (value) async {
                    try {
                      await FadeRepository().updateBookingStatus(
                        booking.id,
                        value,
                      );
                    } catch (error) {
                      if (context.mounted) _showError(context, error);
                    }
                  },
                  itemBuilder: (_) => choices
                      .map(
                        (choice) => PopupMenuItem(
                          value: choice,
                          child: Text(
                            choice[0].toUpperCase() + choice.substring(1),
                          ),
                        ),
                      )
                      .toList(),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Update status',
                      style: TextStyle(color: FadeTheme.gold),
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

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? FadeTheme.gold : FadeTheme.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _NoAssignedShop extends StatelessWidget {
  const _NoAssignedShop();

  @override
  Widget build(BuildContext context) {
    return const FadeEmptyState(
      title: 'No barbershop assigned',
      message: 'Ask an Admin to assign your account to a barbershop.',
      icon: Icons.storefront_outlined,
    );
  }
}

class _ManagementProfile extends StatelessWidget {
  const _ManagementProfile({required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    final role = profile.role == AppRole.admin ? 'Admin' : 'Manager';
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (profile.role == AppRole.admin) ...[
          const _AdminWelcomeCard(
            title: 'Admin account',
            subtitle:
                'Your Fade platform administrator profile and sign-in options.',
            icon: Icons.admin_panel_settings_outlined,
          ),
          const SizedBox(height: 18),
        ],
        Card(
          color: FadeTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFF2C2B28)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 36,
                  backgroundColor: FadeTheme.background,
                  child: Icon(
                    Icons.person_outline,
                    color: FadeTheme.gold,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  profile.fullName.isEmpty ? role : profile.fullName,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  profile.email,
                  style: const TextStyle(color: FadeTheme.muted),
                ),
                const SizedBox(height: 14),
                _StatusTag(label: role.toUpperCase(), active: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const FadeSectionTitle('Account details'),
        const SizedBox(height: 8),
        _profileRow('Name', profile.fullName),
        _profileRow('Email', profile.email),
        _profileRow('Role', role),
        const SizedBox(height: 8),
        const GoogleAccountLinkSection(),
        if (profile.role == AppRole.manager)
          _profileRow(
            'Assigned barbershop',
            profile.assignedBarbershopId ?? 'Not assigned',
          ),
      ],
    );
  }

  Widget _profileRow(String label, String value) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(color: FadeTheme.muted)),
      subtitle: Text(value),
    );
  }
}

Widget _field(
  TextEditingController controller,
  String label, {
  bool required = true,
  bool number = false,
  bool integer = false,
  int maxLines = 1,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        if (required && (value == null || value.trim().isEmpty)) {
          return 'Enter $label.';
        }
        if (number && value != null && value.trim().isNotEmpty) {
          final parsed = double.tryParse(value);
          if (parsed == null || !parsed.isFinite || parsed <= 0) {
            return 'Enter a number greater than zero.';
          }
          if (integer && int.tryParse(value) == null) {
            return 'Enter a whole number.';
          }
        }
        return null;
      },
    ),
  );
}

String _nameOf(Map<String, dynamic> data) =>
    data['name'] as String? ?? data['fullName'] as String? ?? 'Untitled';

int _newestFirst(
  QueryDocumentSnapshot<Map<String, dynamic>> left,
  QueryDocumentSnapshot<Map<String, dynamic>> right,
) {
  final leftTime = left.data()['createdAt'] as Timestamp?;
  final rightTime = right.data()['createdAt'] as Timestamp?;
  return (rightTime?.millisecondsSinceEpoch ?? 0).compareTo(
    leftTime?.millisecondsSinceEpoch ?? 0,
  );
}

int _appointmentOrder(
  QueryDocumentSnapshot<Map<String, dynamic>> left,
  QueryDocumentSnapshot<Map<String, dynamic>> right,
) {
  final leftDate = left.data()['appointmentDate'] as String? ?? '';
  final rightDate = right.data()['appointmentDate'] as String? ?? '';
  final dateCompare = leftDate.compareTo(rightDate);
  if (dateCompare != 0) return dateCompare;
  return (left.data()['appointmentTime'] as String? ?? '').compareTo(
    right.data()['appointmentTime'] as String? ?? '',
  );
}

void _showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(error is String ? error : 'Request failed: $error')),
  );
}
