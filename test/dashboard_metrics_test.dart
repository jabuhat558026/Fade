import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fade/models/dashboard_metrics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DashboardMetrics', () {
    final anchor = DateTime(2026, 12, 19, 12);

    test('builds seven-day booking and customer trends', () {
      final bookings = [
        {'createdAt': Timestamp.fromDate(DateTime(2026, 12, 19, 8))},
        {'createdAt': Timestamp.fromDate(DateTime(2026, 12, 18, 8))},
        {'createdAt': Timestamp.fromDate(DateTime(2026, 12, 10, 8))},
      ];
      final users = [
        {
          'role': 'customer',
          'createdAt': Timestamp.fromDate(DateTime(2026, 12, 19, 9)),
        },
        {
          'role': 'manager',
          'createdAt': Timestamp.fromDate(DateTime(2026, 12, 19, 10)),
        },
      ];

      final bookingTrend = DashboardMetrics.bookingsCreatedByDay(
        bookings,
        anchor,
      );
      final customerTrend = DashboardMetrics.customersCreatedByDay(
        users,
        anchor,
      );

      expect(bookingTrend, hasLength(7));
      expect(bookingTrend.last.value, 1);
      expect(bookingTrend[5].value, 1);
      expect(
        bookingTrend.fold<double>(0, (total, day) => total + day.value),
        2,
      );
      expect(customerTrend.last.value, 1);
    });

    test('counts verified revenue and completed service value accurately', () {
      final bookings = [
        {
          'appointmentDate': '20261219',
          'bookingStatus': 'completed',
          'paymentStatus': 'paid',
          'price': 250,
          'serviceName': 'Classic Cut',
        },
        {
          'appointmentDate': '20261219',
          'bookingStatus': 'completed',
          'paymentStatus': 'pending',
          'price': 100,
          'serviceName': 'Classic Cut',
        },
        {
          'appointmentDate': '20261219',
          'bookingStatus': 'pending',
          'paymentStatus': 'paid',
          'price': 500,
          'serviceName': 'Beard Trim',
        },
      ];

      expect(DashboardMetrics.verifiedRevenueForDay(bookings, anchor), 750);
      expect(
        DashboardMetrics.verifiedRevenueByDay(bookings, anchor).last.value,
        750,
      );
      expect(
        DashboardMetrics.completedValueByDay(bookings, anchor).last.value,
        350,
      );
      expect(
        DashboardMetrics.appointmentsForDay(
          bookings,
          anchor,
          status: 'completed',
        ),
        2,
      );
      final popularService = DashboardMetrics.popularServices(bookings).first;
      expect(popularService.name, 'Classic Cut');
      expect(popularService.bookings, 2);
    });
  });
}
