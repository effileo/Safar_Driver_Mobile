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
