import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../trips/models/trip_model.dart';

/// Result returned when announcing an outbound-and-return round trip.
class RoundTripResult {
  final DriverTripModel trip;
  final DriverTripModel returnTrip;

  const RoundTripResult({
    required this.trip,
    required this.returnTrip,
  });

  factory RoundTripResult.fromJson(Map<String, dynamic> json) {
    final tripJson =
        (json['trip'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final returnTripJson =
        (json['returnTrip'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    return RoundTripResult(
      trip: DriverTripModel.fromJson(tripJson),
      returnTrip: DriverTripModel.fromJson(returnTripJson),
    );
  }
}

/// Fetches read-only outbound/return demand, compliance state, and publishes trips.
class DashboardService {
  final ApiClient apiClient;
  final LocalCache localCache;

  DashboardService({
    required this.apiClient,
    required this.localCache,
  });

  Future<DriverComplianceProfile> fetchComplianceProfile() async {
    try {
      final data = await apiClient.get('/api/drivers/me');
      await localCache.saveVehicleSnapshot(data);
      return DriverComplianceProfile.fromJson(data);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readVehicleSnapshot();
        if (cached != null) {
          return DriverComplianceProfile.fromJson(
            cached.data,
            isFromCache: true,
            cachedAt: cached.cachedAt,
          );
        }
      }
      rethrow;
    }
  }

  Future<DemandResponse> fetchDemand({
    String? routeId,
    String? date,
  }) async {
    final query = <String, String>{};
    if (routeId != null && routeId.isNotEmpty) {
      query['routeId'] = routeId;
    }
    if (date != null && date.isNotEmpty) {
      query['date'] = date;
    }

    try {
      final data = await apiClient.get('/api/drivers/demand', queryParameters: query);
      await localCache.saveDemandSnapshot(data, date: date, routeId: routeId);
      return DemandResponse.fromJson(data);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readDemandSnapshot(
          date: date,
          routeId: routeId,
        );
        if (cached != null) {
          return DemandResponse.fromJson(
            cached.data,
            isFromCache: true,
            cachedAt: cached.cachedAt,
          );
        }
      }
      rethrow;
    }
  }

  Future<RoundTripResult> announceRoundTrip({
    required String routeId,
    required String vehicleId,
    required DateTime plannedDeparture,
    required DateTime returnDeparture,
    int? offeredSeats,
  }) async {
    final body = <String, dynamic>{
      'routeId': routeId,
      'vehicleId': vehicleId,
      'plannedDeparture': plannedDeparture.toUtc().toIso8601String(),
      'returnDeparture': returnDeparture.toUtc().toIso8601String(),
      'channel': 'Mobile',
    };
    if (offeredSeats != null) {
      body['offeredSeats'] = offeredSeats;
    }

    final data = await apiClient.post('/api/trips/round-trip', body: body);
    return RoundTripResult.fromJson(data);
  }
}
