import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fade_theme.dart';
import '../../data/fade_repository.dart';
import '../../models/app_user.dart';
import '../../widgets/fade_widgets.dart';
import '../auth/auth_service.dart';
import '../auth/google_account_link_section.dart';
import '../images/image_upload_field.dart';

class CustomerWorkspace extends StatefulWidget {
  const CustomerWorkspace({super.key, required this.profile});

  final AppUser profile;

  @override
  State<CustomerWorkspace> createState() => _CustomerWorkspaceState();
}

class _CustomerWorkspaceState extends State<CustomerWorkspace> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _CustomerHome(profile: widget.profile),
      _CustomerFavorites(profile: widget.profile),
      _CustomerBookings(profile: widget.profile),
      _CustomerProfile(profile: widget.profile),
    ];
    const destinations = [
      FadeMenuDestination('Home', Icons.storefront_outlined),
      FadeMenuDestination('Saved', Icons.favorite_border),
      FadeMenuDestination('Bookings', Icons.calendar_month),
      FadeMenuDestination('Profile', Icons.person_outline),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        ),
        title: const Text(
          'FADE',
          style: TextStyle(letterSpacing: 4, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await AuthService.instance.signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      drawer: FadeNavigationDrawer(
        roleName: 'CUSTOMER',
        destinations: destinations,
        selectedIndex: _index,
        onSelected: (index) => setState(() => _index = index),
      ),
      body: IndexedStack(index: _index, children: pages),
    );
  }
}

class _CustomerHome extends StatefulWidget {
  const _CustomerHome({required this.profile});

  final AppUser profile;

  @override
  State<_CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<_CustomerHome> {
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FadeRepository().watchShops(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final shops = snapshot.data!.docs.where((shop) {
          final data = shop.data();
          final query = _search.toLowerCase();
          return (data['name'] as String? ?? '').toLowerCase().contains(
                query,
              ) ||
              (data['address'] as String? ?? '').toLowerCase().contains(query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Welcome${widget.profile.fullName.isEmpty ? '' : ', ${widget.profile.fullName.split(' ').first}'}',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Find your next great cut.',
              style: TextStyle(color: FadeTheme.muted),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _search = value.trim()),
              decoration: const InputDecoration(
                hintText: 'Search barbershops or location',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 24),
            const FadeSectionTitle('Barbershops'),
            const SizedBox(height: 12),
            if (shops.isEmpty)
              const FadeEmptyState(
                title: 'No barbershops found',
                message:
                    'Try another search, or check back when shops are listed.',
              )
            else
              ...shops.map(
                (shop) => _ShopCard(
                  shopId: shop.id,
                  uid: widget.profile.uid,
                  data: shop.data(),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _ShopDetailsPage(
                        shopId: shop.id,
                        data: shop.data(),
                        profile: widget.profile,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({
    required this.shopId,
    required this.uid,
    required this.data,
    required this.onTap,
  });

  final String shopId;
  final String uid;
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: FadeTheme.surface,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            child: FadeImage(
              url: data['imageUrl'] as String? ?? '',
              height: 170,
              width: double.infinity,
              borderRadius: 0,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['name'] as String? ?? 'Barbershop',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          data['address'] as String? ?? 'Location not provided',
                          style: const TextStyle(color: FadeTheme.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                _FavoriteToggleButton(
                  uid: uid,
                  kind: FavoriteKind.shop,
                  itemId: shopId,
                ),
                IconButton(
                  onPressed: onTap,
                  tooltip: 'View shop',
                  icon: const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: FadeTheme.gold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoriteToggleButton extends StatelessWidget {
  const _FavoriteToggleButton({
    required this.uid,
    required this.kind,
    required this.itemId,
  });

  final String uid;
  final FavoriteKind kind;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return StreamBuilder<Set<String>>(
      stream: repository.watchFavorites(uid, kind),
      builder: (context, snapshot) {
        final saved = snapshot.data?.contains(itemId) ?? false;
        return IconButton(
          tooltip: saved ? 'Remove from saved' : 'Save to favorites',
          onPressed: () async {
            try {
              await repository.setFavorite(
                uid: uid,
                kind: kind,
                itemId: itemId,
                favorite: !saved,
              );
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Could not update favorite: $error')),
                );
              }
            }
          },
          icon: Icon(
            saved ? Icons.favorite : Icons.favorite_border,
            color: saved ? FadeTheme.gold : FadeTheme.muted,
          ),
        );
      },
    );
  }
}

class _ShopDetailsPage extends StatelessWidget {
  const _ShopDetailsPage({
    required this.shopId,
    required this.data,
    required this.profile,
  });

  final String shopId;
  final Map<String, dynamic> data;
  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return Scaffold(
      appBar: AppBar(title: Text(data['name'] as String? ?? 'Barbershop')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          FadeImage(
            url: data['imageUrl'] as String? ?? '',
            height: 220,
            width: double.infinity,
          ),
          const SizedBox(height: 18),
          Text(
            data['name'] as String? ?? '',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(data['description'] as String? ?? ''),
          const SizedBox(height: 8),
          Text(
            data['address'] as String? ?? '',
            style: const TextStyle(color: FadeTheme.muted),
          ),
          if ((data['contactNumber'] as String? ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Contact: ${data['contactNumber']}',
                style: const TextStyle(color: FadeTheme.muted),
              ),
            ),
          if ((data['operatingHours'] as String? ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Hours: ${data['operatingHours']}',
                style: const TextStyle(color: FadeTheme.muted),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                _openShopMap(context, data['address'] as String? ?? ''),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Open location in Maps'),
          ),
          const SizedBox(height: 20),
          FadeSectionTitle(
            'Haircuts',
            trailing: TextButton(
              onPressed: () => _openBooking(context),
              child: const Text('Book a haircut'),
            ),
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: repository.watchServices(shopId: shopId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return fadeStreamError(snapshot.error);
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!.docs;
              if (items.isEmpty) {
                return const Text(
                  'This shop has not listed any haircuts yet.',
                  style: TextStyle(color: FadeTheme.muted),
                );
              }
              return Column(
                children: items.map((service) {
                  final serviceData = service.data();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: FadeImage(
                      url: serviceData['imageUrl'] as String? ?? '',
                      height: 54,
                      width: 54,
                    ),
                    title: Text(serviceData['name'] as String? ?? 'Haircut'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if ((serviceData['description'] as String? ?? '')
                            .isNotEmpty)
                          Text(
                            serviceData['description'] as String,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '${serviceData['duration'] ?? 30} min  •  '
                          '₱${serviceData['price'] ?? ''}',
                          style: const TextStyle(color: FadeTheme.gold),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FavoriteToggleButton(
                          uid: profile.uid,
                          kind: FavoriteKind.service,
                          itemId: service.id,
                        ),
                        const Icon(Icons.chevron_right, color: FadeTheme.muted),
                      ],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _ServiceDetailsPage(
                          profile: profile,
                          serviceId: service.id,
                          data: serviceData,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const FadeSectionTitle('Barbers'),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: repository.watchBarbers(shopId: shopId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return fadeStreamError(snapshot.error);
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.data!.docs;
              if (items.isEmpty) {
                return const Text(
                  'No barbers are currently listed.',
                  style: TextStyle(color: FadeTheme.muted),
                );
              }
              return Column(
                children: items
                    .map(
                      (barber) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundImage:
                              (barber.data()['profileImage'] as String? ?? '')
                                  .isEmpty
                              ? null
                              : NetworkImage(
                                  barber.data()['profileImage'] as String,
                                ),
                          child:
                              (barber.data()['profileImage'] as String? ?? '')
                                  .isEmpty
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(barber.data()['fullName'] as String? ?? ''),
                        subtitle: Text(
                          barber.data()['title'] as String? ?? 'Barber',
                        ),
                        trailing: _FavoriteToggleButton(
                          uid: profile.uid,
                          kind: FavoriteKind.barber,
                          itemId: barber.id,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _openBooking(context),
            icon: const Icon(Icons.calendar_month),
            label: const Text('Book an appointment'),
          ),
        ],
      ),
    );
  }

  void _openBooking(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _BookingFlowPage(
          profile: profile,
          shopId: shopId,
          shopName: data['name'] as String? ?? '',
        ),
      ),
    );
  }
}

class _CustomerFavorites extends StatelessWidget {
  const _CustomerFavorites({required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    final repository = FadeRepository();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: repository.users.doc(profile.uid).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final user = snapshot.data?.data() ?? <String, dynamic>{};
        final shopIds = _favoriteIds(user['favoriteShopIds']);
        final serviceIds = _favoriteIds(user['favoriteServiceIds']);
        final barberIds = _favoriteIds(user['favoriteBarberIds']);
        if (shopIds.isEmpty && serviceIds.isEmpty && barberIds.isEmpty) {
          return const FadeEmptyState(
            title: 'Nothing saved yet',
            message: 'Save a barbershop, haircut, or barber to find it here.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const FadeSectionTitle('Saved barbershops'),
            _FavoriteDocuments(
              ids: shopIds,
              stream: repository.watchShops(),
              itemBuilder: (shop) {
                final data = shop.data();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(data['name'] as String? ?? 'Barbershop'),
                  subtitle: Text(data['address'] as String? ?? ''),
                  trailing: const Icon(Icons.map_outlined),
                  onTap: () =>
                      _openShopMap(context, data['address'] as String? ?? ''),
                );
              },
            ),
            const SizedBox(height: 18),
            const FadeSectionTitle('Saved haircuts'),
            _FavoriteDocuments(
              ids: serviceIds,
              stream: repository.watchServices(),
              itemBuilder: (service) {
                final data = service.data();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.content_cut),
                  title: Text(data['name'] as String? ?? 'Haircut'),
                  subtitle: Text(
                    '${data['duration'] ?? 30} min • ₱${data['price'] ?? ''}',
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            const FadeSectionTitle('Saved barbers'),
            _FavoriteDocuments(
              ids: barberIds,
              stream: repository.watchBarbers(),
              itemBuilder: (barber) {
                final data = barber.data();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline),
                  title: Text(data['fullName'] as String? ?? 'Barber'),
                  subtitle: Text(data['title'] as String? ?? ''),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _FavoriteDocuments extends StatelessWidget {
  const _FavoriteDocuments({
    required this.ids,
    required this.stream,
    required this.itemBuilder,
  });

  final Set<String> ids;
  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final Widget Function(QueryDocumentSnapshot<Map<String, dynamic>>)
  itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'No saved items.',
          style: TextStyle(color: FadeTheme.muted),
        ),
      );
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final documents = snapshot.data!.docs
            .where((document) => ids.contains(document.id))
            .toList();
        if (documents.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Saved items are currently unavailable.',
              style: TextStyle(color: FadeTheme.muted),
            ),
          );
        }
        return Column(children: documents.map(itemBuilder).toList());
      },
    );
  }
}

Set<String> _favoriteIds(Object? value) =>
    value is List ? value.whereType<String>().toSet() : <String>{};

class _ServiceDetailsPage extends StatelessWidget {
  const _ServiceDetailsPage({
    required this.profile,
    required this.serviceId,
    required this.data,
  });

  final AppUser profile;
  final String serviceId;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final shopId = data['barbershopId'] as String? ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(data['name'] as String? ?? 'Haircut')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          FadeImage(
            url: data['imageUrl'] as String? ?? '',
            height: 230,
            width: double.infinity,
          ),
          const SizedBox(height: 18),
          Text(
            data['name'] as String? ?? 'Haircut',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            '${data['duration'] ?? 30} minute haircut',
            style: const TextStyle(color: FadeTheme.muted),
          ),
          const SizedBox(height: 12),
          Text(data['description'] as String? ?? ''),
          const SizedBox(height: 16),
          Text(
            '₱${data['price'] ?? ''}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: FadeTheme.gold, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            future: FadeRepository().shops.doc(shopId).get(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return fadeStreamError(snapshot.error);
              final shopName =
                  snapshot.data?.data()?['name'] as String? ?? 'Barbershop';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'At $shopName',
                    style: const TextStyle(color: FadeTheme.muted),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _BookingFlowPage(
                          profile: profile,
                          shopId: shopId,
                          shopName: shopName,
                          initialServiceId: serviceId,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_month),
                    label: const Text('Book this haircut'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BookingFlowPage extends StatefulWidget {
  const _BookingFlowPage({
    required this.profile,
    required this.shopId,
    required this.shopName,
    this.initialServiceId,
  });

  final AppUser profile;
  final String shopId;
  final String shopName;
  final String? initialServiceId;

  @override
  State<_BookingFlowPage> createState() => _BookingFlowPageState();
}

class _BookingFlowPageState extends State<_BookingFlowPage> {
  final _repository = FadeRepository();
  String? _serviceId;
  String? _barberId;
  String? _slotId;
  String _paymentMethod = 'Pay in shop';
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;

  String get _dateKey => FadeRepository.dateKey(_date);

  @override
  void initState() {
    super.initState();
    _serviceId = widget.initialServiceId;
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (selected == null) return;
    setState(() {
      _date = selected;
      _slotId = null;
    });
  }

  Future<void> _confirmBooking() async {
    final serviceId = _serviceId;
    final barberId = _barberId;
    final slotId = _slotId;
    if (serviceId == null || barberId == null || slotId == null) return;
    setState(() => _saving = true);
    try {
      final bookingId = await _repository.bookAppointment(
        customer: widget.profile,
        shopId: widget.shopId,
        serviceId: serviceId,
        barberId: barberId,
        slotDocumentId: slotId,
        paymentMethod: _paymentMethod,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: FadeTheme.gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Appointment reserved',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Reference saved in Bookings: ${bookingId.substring(0, 8)}…',
                      style: const TextStyle(
                        color: FadeTheme.muted,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Booking failed: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Book • ${widget.shopName}')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Choose a haircut, barber, and an available time at this shop.',
            style: TextStyle(color: FadeTheme.muted),
          ),
          const SizedBox(height: 20),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _repository.watchServices(shopId: widget.shopId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return fadeStreamError(snapshot.error);
              if (!snapshot.hasData) {
                return const LinearProgressIndicator();
              }
              final services = snapshot.data!.docs;
              if (services.isEmpty) {
                return const FadeEmptyState(
                  title: 'No haircuts available',
                  message: 'This shop has not listed any active haircuts.',
                );
              }
              if (!services.any((item) => item.id == _serviceId)) {
                _serviceId = services.first.id;
              }
              return DropdownButtonFormField<String>(
                initialValue: _serviceId,
                decoration: const InputDecoration(labelText: 'Haircut'),
                items: services
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(
                          '${item.data()['name'] ?? 'Haircut'} • '
                          '₱${item.data()['price'] ?? ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _serviceId = value;
                }),
              );
            },
          ),
          const SizedBox(height: 14),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _repository.watchBarbers(shopId: widget.shopId),
            builder: (context, snapshot) {
              if (snapshot.hasError) return fadeStreamError(snapshot.error);
              if (!snapshot.hasData) {
                return const LinearProgressIndicator();
              }
              final barbers = snapshot.data!.docs;
              if (barbers.isEmpty) {
                return const FadeEmptyState(
                  title: 'No barbers available',
                  message: 'This shop has not listed active barbers.',
                );
              }
              if (!barbers.any((item) => item.id == _barberId)) {
                _barberId = barbers.first.id;
              }
              return DropdownButtonFormField<String>(
                initialValue: _barberId,
                decoration: const InputDecoration(labelText: 'Barber'),
                items: barbers
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(
                          item.data()['fullName'] as String? ?? 'Barber',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _barberId = value;
                  _slotId = null;
                }),
              );
            },
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _selectDate,
            icon: const Icon(Icons.calendar_today),
            label: Text(displayDate(_dateKey)),
          ),
          const SizedBox(height: 14),
          const Text('Available time slots'),
          const SizedBox(height: 8),
          if (_barberId == null)
            const Text('Select a barber first.')
          else
            StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: _repository.watchSlots(
                barberId: _barberId!,
                date: _dateKey,
              ),
              builder: (context, snapshot) {
                if (snapshot.hasError) return fadeStreamError(snapshot.error);
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final available = snapshot.data!.where((slot) {
                  if (slot.data()['status'] != 'available') return false;
                  if (_dateKey != FadeRepository.dateKey(DateTime.now())) {
                    return true;
                  }
                  final time = slot.data()['time'] as String? ?? '0000';
                  final minutes =
                      (int.tryParse(time.substring(0, 2)) ?? 0) * 60 +
                      (int.tryParse(time.substring(2, 4)) ?? 0);
                  final now = DateTime.now();
                  return minutes > now.hour * 60 + now.minute;
                }).toList();
                if (available.isEmpty) {
                  return const Text(
                    'No available times for this date.',
                    style: TextStyle(color: FadeTheme.muted),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: available.map((slot) {
                    final selected = slot.id == _slotId;
                    return ChoiceChip(
                      label: Text(displayTime(slot.data()['time'] as String?)),
                      selected: selected,
                      onSelected: (_) => setState(() => _slotId = slot.id),
                    );
                  }).toList(),
                );
              },
            ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: _paymentMethod,
            decoration: const InputDecoration(labelText: 'Payment method'),
            items:
                const [
                      'Pay in shop',
                      'GCash',
                      'Maya / PayMaya',
                      'Credit or Debit Card',
                      'Bank Transfer',
                    ]
                    .map(
                      (method) =>
                          DropdownMenuItem(value: method, child: Text(method)),
                    )
                    .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _paymentMethod = value);
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Pay in shop at your appointment. Payment stays pending in Fade; online payment options are not processed.',
            style: TextStyle(color: FadeTheme.muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _saving || _slotId == null ? null : _confirmBooking,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirm appointment'),
          ),
        ],
      ),
    );
  }
}

class _CustomerBookings extends StatelessWidget {
  const _CustomerBookings({required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FadeRepository().watchBookings(profile),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fadeStreamError(snapshot.error);
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bookings = snapshot.data!.docs.toList()
          ..sort((left, right) {
            final leftTime = left.data()['createdAt'] as Timestamp?;
            final rightTime = right.data()['createdAt'] as Timestamp?;
            return (rightTime?.millisecondsSinceEpoch ?? 0).compareTo(
              leftTime?.millisecondsSinceEpoch ?? 0,
            );
          });
        if (bookings.isEmpty) {
          return const FadeEmptyState(
            title: 'No bookings yet',
            message: 'Your upcoming appointments and booking history will show here.',
            icon: Icons.calendar_month,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const FadeSectionTitle('My bookings'),
            const SizedBox(height: 12),
            ...bookings.map((booking) {
              final data = booking.data();
              final status = data['bookingStatus'] as String? ?? 'pending';
              final canCancel = status == 'pending' || status == 'confirmed';
              return Card(
                color: FadeTheme.surface,
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['barbershopName'] as String? ?? 'Barbershop',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${data['serviceName'] ?? ''} with ${data['barberName'] ?? ''}',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${displayDate(data['appointmentDate'] as String?)} • '
                        '${displayTime(data['appointmentTime'] as String?)}',
                        style: const TextStyle(color: FadeTheme.muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Reference: ${booking.id}',
                        style: const TextStyle(
                          color: FadeTheme.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _StatusLabel(status),
                          const Spacer(),
                          Text(
                            '${data['paymentStatus'] ?? 'pending'} • '
                            '${data['paymentMethod'] ?? 'Unselected'}',
                            style: const TextStyle(
                              color: FadeTheme.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (canCancel)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () =>
                                _confirmCancelBooking(context, booking.id),
                            child: const Text('Cancel booking'),
                          ),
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

class _CustomerProfile extends StatefulWidget {
  const _CustomerProfile({required this.profile});

  final AppUser profile;

  @override
  State<_CustomerProfile> createState() => _CustomerProfileState();
}

class _CustomerProfileState extends State<_CustomerProfile> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.profile.fullName,
  );
  late final TextEditingController _phoneController = TextEditingController(
    text: widget.profile.phone,
  );
  String _profileImage = '';
  String _profileImagePublicId = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _profileImage = widget.profile.profileImage;
    _profileImagePublicId = widget.profile.profileImagePublicId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter your full name.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await FadeRepository().updateProfile(
        uid: widget.profile.uid,
        fullName: _nameController.text,
        phone: _phoneController.text,
        profileImage: _profileImage,
        profileImagePublicId: _profileImagePublicId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Profile update failed: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const FadeSectionTitle('My profile'),
        const SizedBox(height: 16),
        ImageUploadField(
          imageKind: 'profile',
          circularPreview: true,
          initialUrl: _profileImage,
          onUploaded: (image) => setState(() {
            _profileImage = image.secureUrl;
            _profileImagePublicId = image.publicId;
          }),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: widget.profile.email,
          readOnly: true,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Contact number'),
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save profile'),
        ),
        const SizedBox(height: 12),
        const GoogleAccountLinkSection(),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _PaymentHistoryPage(profile: widget.profile),
            ),
          ),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Payment history'),
        ),
      ],
    );
  }
}

class _PaymentHistoryPage extends StatelessWidget {
  const _PaymentHistoryPage({required this.profile});

  final AppUser profile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment history')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FadeRepository().watchBookings(profile),
        builder: (context, snapshot) {
          if (snapshot.hasError) return fadeStreamError(snapshot.error);
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = snapshot.data!.docs.toList()
            ..sort((left, right) {
              final leftTime = left.data()['createdAt'] as Timestamp?;
              final rightTime = right.data()['createdAt'] as Timestamp?;
              return (rightTime?.millisecondsSinceEpoch ?? 0).compareTo(
                leftTime?.millisecondsSinceEpoch ?? 0,
              );
            });
          if (records.isEmpty) {
            return const FadeEmptyState(
              title: 'No payment records',
              message:
                  'Payment method and status details appear after a booking.',
              icon: Icons.receipt_long_outlined,
            );
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Fade records payment methods only; no payment is processed.',
                style: TextStyle(color: FadeTheme.muted),
              ),
              const SizedBox(height: 12),
              ...records.map((record) {
                final data = record.data();
                return Card(
                  color: FadeTheme.surface,
                  child: ListTile(
                    leading: const Icon(
                      Icons.receipt_long_outlined,
                      color: FadeTheme.gold,
                    ),
                    title: Text(data['barbershopName'] as String? ?? 'Booking'),
                    subtitle: Text(
                      '${data['paymentMethod'] ?? 'Unselected'} • '
                      '${data['paymentStatus'] ?? 'pending'} • '
                      '${displayDate(data['appointmentDate'] as String?)}',
                    ),
                    trailing: Text('${data['price'] ?? ''}'),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(status.toUpperCase()),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
      backgroundColor: status == 'confirmed'
          ? Colors.green.withValues(alpha: 0.18)
          : status == 'cancelled'
          ? Colors.red.withValues(alpha: 0.18)
          : FadeTheme.gold.withValues(alpha: 0.18),
    );
  }
}

Future<void> _openShopMap(BuildContext context, String address) async {
  if (address.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This shop has no address listed yet.')),
    );
    return;
  }
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': address,
  });
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open Google Maps.')),
    );
  }
}

Future<void> _confirmCancelBooking(
  BuildContext context,
  String bookingId,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Cancel appointment?'),
      content: const Text('The reserved barber time slot will be released.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Keep booking'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Cancel appointment'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await FadeRepository().cancelBooking(bookingId);
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Could not cancel: $error')));
  }
}
