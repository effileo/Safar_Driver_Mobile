import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';

/// One payment the station made to the driver.
class DriverPayment {
  final String id;
  final double amountEtb;
  final DateTime paidAt;
  final String route;
  final String stationName;

  const DriverPayment({
    required this.id,
    required this.amountEtb,
    required this.paidAt,
    required this.route,
    required this.stationName,
  });
}

class TripSettlementModel {
  final String tripId;
  final String origin;
  final String destination;
  final String routeLabel;
  final String stationName;
  final String plateNo;
  final DateTime? plannedDeparture;
  final String tripStatus;
  final double officialFareEtb;
  final int paidPassengers;
  final int unpaidPassengers;
  final double grossFaresEtb;
  final int mobileMoneyPax;
  final double mobileMoneyEtb;
  final int walkInCashPax;
  final double walkInCashEtb;
  final double taxPercent;
  final double taxEtb;

  /// What the driver receives: the fares after tax.
  final double netDriverPayoutEtb;
  final double cashHandoverEtb;
  final double settledTotalEtb;
  final double outstandingEtb;
  final String settlementStatus;
  final String? settlementId;
  final String? verifiedByOperatorName;
  final List<DriverPayment> payments;

  /// Whether the station approved the trip to leave.
  final bool isApproved;

  const TripSettlementModel({
    required this.tripId,
    required this.origin,
    required this.destination,
    required this.routeLabel,
    required this.stationName,
    required this.plateNo,
    this.plannedDeparture,
    required this.tripStatus,
    required this.officialFareEtb,
    required this.paidPassengers,
    this.unpaidPassengers = 0,
    required this.grossFaresEtb,
    required this.mobileMoneyPax,
    required this.mobileMoneyEtb,
    required this.walkInCashPax,
    required this.walkInCashEtb,
    this.taxPercent = 0,
    this.taxEtb = 0,
    required this.netDriverPayoutEtb,
    required this.cashHandoverEtb,
    this.settledTotalEtb = 0,
    this.outstandingEtb = 0,
    required this.settlementStatus,
    this.settlementId,
    this.verifiedByOperatorName,
    this.payments = const <DriverPayment>[],
    this.isApproved = false,
  });

  factory TripSettlementModel.fromJson(Map<String, dynamic> json) {
    final settlementObj = json['settlement'] as Map<String, dynamic>?;
    final depStr = json['plannedDeparture'] as String?;
    final netDriverPayoutEtb =
        (json['netDriverPayoutEtb'] as num?)?.toDouble() ?? 0;
    final settledTotalEtb = (json['settledTotalEtb'] as num?)?.toDouble() ??
        (settlementObj?['settledAmountEtb'] as num?)?.toDouble() ??
        0;
    final rawOutstanding = (json['outstandingEtb'] as num?)?.toDouble() ??
        (netDriverPayoutEtb - settledTotalEtb);
    final outstandingEtb = rawOutstanding < 0 ? 0.0 : rawOutstanding;
    final origin = (json['origin'] as String?) ?? '';
    final destination = (json['destination'] as String?) ?? '';
    // Data saved before the server listed every payment only has the latest one.
    final paymentsRaw = (json['payments'] as List<dynamic>?) ??
        <dynamic>[
          if (settlementObj != null)
            <String, dynamic>{
              'id': settlementObj['id'],
              'amountEtb': settlementObj['settledAmountEtb'],
              'paidAt': settlementObj['settledAt'],
            },
        ];
    final payments = <DriverPayment>[
      for (final raw in paymentsRaw.whereType<Map<String, dynamic>>())
        if (DateTime.tryParse((raw['paidAt'] as String?) ?? '') case final paidAt?)
          DriverPayment(
            id: (raw['id'] as String?) ?? '',
            amountEtb: (raw['amountEtb'] as num?)?.toDouble() ?? 0,
            paidAt: paidAt,
            route: '$origin → $destination',
            stationName: (json['stationName'] as String?) ?? '',
          ),
    ];
    final unpaidRaw = (json['unpaidPassengers'] as num?)?.toInt() ?? 0;

    return TripSettlementModel(
      tripId: (json['tripId'] as String?) ?? '',
      origin: origin,
      destination: destination,
      routeLabel: (json['routeLabel'] as String?) ?? '',
      stationName: (json['stationName'] as String?) ?? '',
      plateNo: (json['plateNo'] as String?) ?? '',
      plannedDeparture: depStr != null ? DateTime.tryParse(depStr) : null,
      tripStatus: (json['tripStatus'] as String?) ?? '',
      officialFareEtb: (json['officialFareEtb'] as num?)?.toDouble() ?? 0,
      paidPassengers: (json['paidPassengers'] as num?)?.toInt() ?? 0,
      unpaidPassengers: unpaidRaw < 0 ? 0 : unpaidRaw,
      grossFaresEtb: (json['grossFaresEtb'] as num?)?.toDouble() ?? 0,
      mobileMoneyPax: (json['mobileMoneyPax'] as num?)?.toInt() ?? 0,
      mobileMoneyEtb: (json['mobileMoneyEtb'] as num?)?.toDouble() ?? 0,
      walkInCashPax: (json['walkInCashPax'] as num?)?.toInt() ?? 0,
      walkInCashEtb: (json['walkInCashEtb'] as num?)?.toDouble() ?? 0,
      // Both are 0 in data saved before the server sent the tax.
      taxPercent: (json['taxPercent'] as num?)?.toDouble() ?? 0,
      taxEtb: (json['taxEtb'] as num?)?.toDouble() ?? 0,
      netDriverPayoutEtb: netDriverPayoutEtb,
      cashHandoverEtb: (json['cashHandoverEtb'] as num?)?.toDouble() ?? 0,
      settledTotalEtb: settledTotalEtb,
      outstandingEtb: outstandingEtb,
      settlementStatus: (json['settlementStatus'] as String?) ?? 'PENDING',
      settlementId: settlementObj?['id'] as String?,
      verifiedByOperatorName: settlementObj?['verifiedByOperatorName'] as String?,
      payments: payments,
      isApproved:
          (json['isApproved'] as bool?) ?? json['tripStatus'] == 'Approved',
    );
  }
}

class SettlementsResponse {
  final double totalNetPayoutEtb;
  final double totalOutstandingEtb;
  final int settledTripsCount;
  final int partialTripsCount;
  final int pendingTripsCount;
  final List<TripSettlementModel> settlements;
  final bool isFromCache;
  final DateTime? cachedAt;

  const SettlementsResponse({
    required this.totalNetPayoutEtb,
    this.totalOutstandingEtb = 0,
    required this.settledTripsCount,
    this.partialTripsCount = 0,
    required this.pendingTripsCount,
    required this.settlements,
    this.isFromCache = false,
    this.cachedAt,
  });

  /// Every payment of every trip, newest first.
  List<DriverPayment> get payments =>
      <DriverPayment>[for (final trip in settlements) ...trip.payments]
        ..sort((a, b) => b.paidAt.compareTo(a.paidAt));

  factory SettlementsResponse.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final summary = (json['summary'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final listRaw = (json['settlements'] as List<dynamic>?) ?? const <dynamic>[];
    final settlements = listRaw
        .whereType<Map<String, dynamic>>()
        .map(TripSettlementModel.fromJson)
        .toList();
    final rawTotalOutstanding =
        (summary['totalOutstandingEtb'] as num?)?.toDouble() ??
            settlements.fold<double>(
              0,
              (sum, item) => sum + item.outstandingEtb,
            );
    final totalOutstandingEtb =
        rawTotalOutstanding < 0 ? 0.0 : rawTotalOutstanding;
    final partialTripsCount = (summary['partialTripsCount'] as num?)?.toInt() ??
        settlements
            .where(
              (item) => item.settlementStatus.trim().toUpperCase() == 'PARTIAL',
            )
            .length;

    return SettlementsResponse(
      totalNetPayoutEtb: (summary['totalNetPayoutEtb'] as num?)?.toDouble() ?? 0,
      totalOutstandingEtb: totalOutstandingEtb,
      settledTripsCount: (summary['settledTripsCount'] as num?)?.toInt() ?? 0,
      partialTripsCount: partialTripsCount,
      pendingTripsCount: (summary['pendingTripsCount'] as num?)?.toInt() ?? 0,
      settlements: settlements,
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }
}

/// Fetches driver cash settlement ledgers with offline cache fallback.
class EarningsService {
  final ApiClient apiClient;
  final LocalCache localCache;

  EarningsService({
    required this.apiClient,
    required this.localCache,
  });

  Future<SettlementsResponse> fetchSettlements() async {
    try {
      final data = await apiClient.get('/api/drivers/settlements');
      await localCache.saveSettlementsSnapshot(data);
      return SettlementsResponse.fromJson(data);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readSettlementsSnapshot();
        if (cached != null) {
          return SettlementsResponse.fromJson(
            cached.data,
            isFromCache: true,
            cachedAt: cached.cachedAt,
          );
        }
      }
      rethrow;
    }
  }
}
