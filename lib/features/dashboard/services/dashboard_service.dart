import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../trips/models/trip_model.dart';
import '../models/queue_request.dart';

/// The announced trip, and its return when the driver added one.
class AnnounceResult {
  final DriverTripModel trip;
  final DriverTripModel? returnTrip;

  const AnnounceResult({
    required this.trip,
    this.returnTrip,
  });

  factory AnnounceResult.fromJson(Map<String, dynamic> json) {
    final tripJson = (json['trip'] as Map<String, dynamic>?) ?? json;
    final returnTripJson = json['returnTrip'] as Map<String, dynamic>?;
    return AnnounceResult(
      trip: DriverTripModel.fromJson(tripJson),
      returnTrip: returnTripJson == null
          ? null
          : DriverTripModel.fromJson(returnTripJson),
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

  /// The driver's queue requests, newest first, or null when this server does
  /// not offer them yet.
  Future<List<QueueRequest>?> fetchQueueRequests() async {
    try {
      final data = await apiClient.get('/api/queue-requests');
      final raw = data['requests'];
      if (raw is! List) return null;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(QueueRequest.tryFromJson)
          .nonNulls
          .toList();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> requestQueue({
    required String routeId,
    required String vehicleId,
    required DateTime plannedDeparture,
  }) =>
      apiClient.post(
        '/api/queue-requests',
        body: <String, dynamic>{
          'routeId': routeId,
          'vehicleId': vehicleId,
          'plannedDeparture': plannedDeparture.toUtc().toIso8601String(),
          'channel': 'Mobile',
        },
      );

  Future<void> cancelQueueRequest(String id) =>
      apiClient.post('/api/queue-requests/${Uri.encodeComponent(id)}/cancel');

  /// Announces one trip, or going and return together when [returnDeparture]
  /// is given: the server then saves both or neither.
  Future<AnnounceResult> announce({
    required String routeId,
    required String vehicleId,
    required DateTime plannedDeparture,
    DateTime? returnDeparture,
    int? offeredSeats,
  }) async {
    final body = <String, dynamic>{
      'routeId': routeId,
      'vehicleId': vehicleId,
      'plannedDeparture': plannedDeparture.toUtc().toIso8601String(),
      if (returnDeparture != null)
        'returnDeparture': returnDeparture.toUtc().toIso8601String(),
      'channel': 'Mobile',
    };
    if (offeredSeats != null) {
      body['offeredSeats'] = offeredSeats;
    }

    final data = await apiClient.post(
      returnDeparture == null ? '/api/trips' : '/api/trips/round-trip',
      body: body,
    );
    return AnnounceResult.fromJson(data);
  }
}
