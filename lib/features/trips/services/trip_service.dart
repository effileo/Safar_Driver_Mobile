import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../models/trip_model.dart';

/// Manages driver trips, passenger manifests, and delay/cancellation updates.
class TripService {
  final ApiClient apiClient;
  final LocalCache localCache;

  TripService({
    required this.apiClient,
    required this.localCache,
  });

  Future<DriverTripsResult> fetchDriverTrips({String? status}) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty && status != 'All') {
      query['status'] = status;
    }

    try {
      final data = await apiClient.get('/api/drivers/trips', queryParameters: query);
      if (query.isEmpty) {
        await localCache.saveTripsSnapshot(data);
      }
      final listRaw = (data['trips'] as List<dynamic>?) ?? const <dynamic>[];
      return DriverTripsResult(
        trips: listRaw
            .whereType<Map<String, dynamic>>()
            .map(DriverTripModel.fromJson)
            .toList(),
      );
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readTripsSnapshot();
        if (cached != null) {
          final listRaw = (cached.data['trips'] as List<dynamic>?) ?? const <dynamic>[];
          return DriverTripsResult(
            trips: listRaw
                .whereType<Map<String, dynamic>>()
                .map(DriverTripModel.fromJson)
                .toList(),
            isFromCache: true,
            cachedAt: cached.cachedAt,
          );
        }
      }
      rethrow;
    }
  }

  Future<TripManifestResponse> fetchTripManifest(String tripId) async {
    try {
      final data = await apiClient.get('/api/trips/$tripId/manifest');
      await localCache.saveManifestSnapshot(tripId, data);
      return TripManifestResponse.fromJson(data);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readManifestSnapshot(tripId);
        if (cached != null) {
          return TripManifestResponse.fromJson(
            cached.data,
            isFromCache: true,
            cachedAt: cached.cachedAt,
          );
        }
      }
      rethrow;
    }
  }

  Future<TripStatusUpdateResult> reportDelayOrCancel({
    required String tripId,
    required String status,
    required String reason,
    int? delayMinutes,
  }) async {
    final body = <String, dynamic>{
      'status': status,
      'reason': reason.trim(),
      'channel': 'Mobile',
    };
    if (status == 'Delayed' && delayMinutes != null) {
      body['delayMinutes'] = delayMinutes;
    }

    final data = await apiClient.patch('/api/trips/$tripId/status', body: body);
    return TripStatusUpdateResult.fromJson(data);
  }
}

/// Static prototype fixtures preserved for offline/smoke-test previews.
class DriverTripService {
  static const List<RouteDemandSummary> demandList = [
    RouteDemandSummary(
      route: 'Addis Ababa ↔ Hawassa',
      outboundBooked: 38,
      outboundRequests: 14,
      returnBooked: 29,
      returnRequests: 19,
    ),
    RouteDemandSummary(
      route: 'Addis Ababa ↔ Adama',
      outboundBooked: 22,
      outboundRequests: 9,
      returnBooked: 18,
      returnRequests: 12,
    ),
  ];

  static const List<DriverTripModel> initialTrips = [
    DriverTripModel(
      id: 'TRP-2026-0842',
      origin: 'Mercato',
      destination: 'Hawassa',
      route: 'Mercato → Hawassa',
      departureTime: '14:30',
      plateNo: 'ET-3-B4821',
      bookedSeats: 38,
      capacity: 44,
      officialFareEtb: 650,
      status: 'Boarding',
      approvalCode: 'APR-1904',
    ),
  ];
}
