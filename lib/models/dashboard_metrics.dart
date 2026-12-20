import 'package:cloud_firestore/cloud_firestore.dart';

class DailyMetric {
  const DailyMetric({required this.date, required this.value});

  final DateTime date;
  final double value;

  String get label =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1];
}

class PopularServiceMetric {
  const PopularServiceMetric({required this.name, required this.bookings});

  final String name;
  final int bookings;
}

class DashboardMetrics {
  static List<DailyMetric> bookingsCreatedByDay(
    Iterable<Map<String, dynamic>> bookings,
    DateTime anchor,
  ) {
    return _dailySeries(
      anchor,
      bookings,
      dateOf: (booking) => _asDate(booking['createdAt']),
    );
  }

  static List<DailyMetric> completedValueByDay(
    Iterable<Map<String, dynamic>> bookings,
    DateTime anchor,
  ) {
    return _dailySeries(
      anchor,
      bookings.where((booking) => booking['bookingStatus'] == 'completed'),
      dateOf: _appointmentDate,
      valueOf: (booking) => (booking['price'] as num?)?.toDouble() ?? 0,
    );
  }

  static List<DailyMetric> verifiedRevenueByDay(
    Iterable<Map<String, dynamic>> bookings,
    DateTime anchor,
  ) {
    return _dailySeries(
      anchor,
      bookings.where((booking) => booking['paymentStatus'] == 'paid'),
      dateOf: _appointmentDate,
      valueOf: (booking) => (booking['price'] as num?)?.toDouble() ?? 0,
    );
  }

  static List<DailyMetric> customersCreatedByDay(
    Iterable<Map<String, dynamic>> users,
    DateTime anchor,
  ) {
    return _dailySeries(
      anchor,
      users.where((user) => user['role'] == 'customer'),
      dateOf: (user) => _asDate(user['createdAt']),
    );
  }

  static List<PopularServiceMetric> popularServices(
    Iterable<Map<String, dynamic>> bookings, {
    int limit = 5,
  }) {
    final counts = <String, int>{};
    for (final booking in bookings) {
      final name = (booking['serviceName'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      counts.update(name, (total) => total + 1, ifAbsent: () => 1);
    }
    final services =
        counts.entries
            .map(
              (entry) =>
                  PopularServiceMetric(name: entry.key, bookings: entry.value),
            )
            .toList()
          ..sort((left, right) => right.bookings.compareTo(left.bookings));
    return services.take(limit).toList();
  }

  static int appointmentsForDay(
    Iterable<Map<String, dynamic>> bookings,
    DateTime day, {
    String? status,
  }) {
    return bookings.where((booking) {
      if (status != null && booking['bookingStatus'] != status) return false;
      final appointment = _appointmentDate(booking);
      return appointment != null && _sameDay(appointment, day);
    }).length;
  }

  static double verifiedRevenueForDay(
    Iterable<Map<String, dynamic>> bookings,
    DateTime day,
  ) {
    return bookings
        .where(
          (booking) =>
              booking['paymentStatus'] == 'paid' &&
              _appointmentDate(booking) != null &&
              _sameDay(_appointmentDate(booking)!, day),
        )
        .fold<double>(
          0,
          (total, booking) =>
              total + ((booking['price'] as num?)?.toDouble() ?? 0),
        );
  }

  static List<DailyMetric> _dailySeries(
    DateTime anchor,
    Iterable<Map<String, dynamic>> records, {
    required DateTime? Function(Map<String, dynamic>) dateOf,
    double Function(Map<String, dynamic>)? valueOf,
  }) {
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    final firstDay = today.subtract(const Duration(days: 6));
    final totals = <String, double>{};
    for (var index = 0; index < 7; index++) {
      final day = firstDay.add(Duration(days: index));
      totals[_dateKey(day)] = 0;
    }
    for (final record in records) {
      final date = dateOf(record);
      if (date == null) continue;
      final day = DateTime(date.year, date.month, date.day);
      final key = _dateKey(day);
      if (totals.containsKey(key)) {
        totals.update(key, (total) => total + (valueOf?.call(record) ?? 1));
      }
    }
    return [
      for (var index = 0; index < 7; index++)
        DailyMetric(
          date: firstDay.add(Duration(days: index)),
          value: totals[_dateKey(firstDay.add(Duration(days: index)))] ?? 0,
        ),
    ];
  }

  static DateTime? _appointmentDate(Map<String, dynamic> booking) {
    final timestamp = _asDate(booking['appointmentAt']);
    if (timestamp != null) return timestamp;
    final key = booking['appointmentDate'] as String?;
    if (key == null || !RegExp(r'^\d{8}$').hasMatch(key)) return null;
    return DateTime.tryParse(
      '${key.substring(0, 4)}-${key.substring(4, 6)}-${key.substring(6, 8)}',
    );
  }

  static DateTime? _asDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
}
