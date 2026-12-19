import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';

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
  final double grossFaresEtb;
  final int mobileMoneyPax;
  final double mobileMoneyEtb;
  final int walkInCashPax;
  final double walkInCashEtb;
  final double stationFeeRate;
  final double stationFeeEtb;
  final double netDriverPayoutEtb;
  final double cashHandoverEtb;
  final String settlementStatus;
  final String? settlementId;
  final String? verifiedByOperatorName;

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
    required this.grossFaresEtb,
    required this.mobileMoneyPax,
    required this.mobileMoneyEtb,
    required this.walkInCashPax,
    required this.walkInCashEtb,
    required this.stationFeeRate,
    required this.stationFeeEtb,
    required this.netDriverPayoutEtb,
    required this.cashHandoverEtb,
    required this.settlementStatus,
    this.settlementId,
    this.verifiedByOperatorName,
  });

  factory TripSettlementModel.fromJson(Map<String, dynamic> json) {
    final settlementObj = json['settlement'] as Map<String, dynamic>?;
    final depStr = json['plannedDeparture'] as String?;

    return TripSettlementModel(
      tripId: (json['tripId'] as String?) ?? '',
      origin: (json['origin'] as String?) ?? '',
      destination: (json['destination'] as String?) ?? '',
      routeLabel: (json['routeLabel'] as String?) ?? '',
      stationName: (json['stationName'] as String?) ?? 'Mercato',
      plateNo: (json['plateNo'] as String?) ?? '',
      plannedDeparture: depStr != null ? DateTime.tryParse(depStr) : null,
      tripStatus: (json['tripStatus'] as String?) ?? '',
      officialFareEtb: (json['officialFareEtb'] as num?)?.toDouble() ?? 0,
      paidPassengers: (json['paidPassengers'] as num?)?.toInt() ?? 0,
      grossFaresEtb: (json['grossFaresEtb'] as num?)?.toDouble() ?? 0,
      mobileMoneyPax: (json['mobileMoneyPax'] as num?)?.toInt() ?? 0,
      mobileMoneyEtb: (json['mobileMoneyEtb'] as num?)?.toDouble() ?? 0,
      walkInCashPax: (json['walkInCashPax'] as num?)?.toInt() ?? 0,
      walkInCashEtb: (json['walkInCashEtb'] as num?)?.toDouble() ?? 0,
      stationFeeRate: (json['stationFeeRate'] as num?)?.toDouble() ?? 0.10,
      stationFeeEtb: (json['stationFeeEtb'] as num?)?.toDouble() ?? 0,
      netDriverPayoutEtb: (json['netDriverPayoutEtb'] as num?)?.toDouble() ?? 0,
      cashHandoverEtb: (json['cashHandoverEtb'] as num?)?.toDouble() ?? 0,
      settlementStatus: (json['settlementStatus'] as String?) ?? 'PENDING',
      settlementId: settlementObj?['id'] as String?,
      verifiedByOperatorName: settlementObj?['verifiedByOperatorName'] as String?,
    );
  }
}

class SettlementsResponse {
  final double totalNetPayoutEtb;
  final int settledTripsCount;
  final int pendingTripsCount;
  final List<TripSettlementModel> settlements;
  final bool isFromCache;
  final DateTime? cachedAt;

  const SettlementsResponse({
    required this.totalNetPayoutEtb,
    required this.settledTripsCount,
    required this.pendingTripsCount,
    required this.settlements,
    this.isFromCache = false,
    this.cachedAt,
  });

  factory SettlementsResponse.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final summary = (json['summary'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final listRaw = (json['settlements'] as List<dynamic>?) ?? const <dynamic>[];
    return SettlementsResponse(
      totalNetPayoutEtb: (summary['totalNetPayoutEtb'] as num?)?.toDouble() ?? 0,
      settledTripsCount: (summary['settledTripsCount'] as num?)?.toInt() ?? 0,
      pendingTripsCount: (summary['pendingTripsCount'] as num?)?.toInt() ?? 0,
      settlements: listRaw
          .whereType<Map<String, dynamic>>()
          .map(TripSettlementModel.fromJson)
          .toList(),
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
