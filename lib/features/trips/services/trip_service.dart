import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../models/trip_model.dart';
import '../models/trip_sections.dart';

/// Manages driver trips, passenger manifests, and delay/cancellation updates.
class TripService {
  final ApiClient apiClient;
  final LocalCache localCache;

  TripService({
    required this.apiClient,
    required this.localCache,
  });

  static const int _maxOfflineManifests = 10;
  static const Duration _offlineManifestMaxAge = Duration(minutes: 10);

  final Map<String, ({String state, DateTime savedAt})> _savedManifests = {};
  bool _isSavingManifests = false;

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

  /// Saves the passenger lists of the next [trips], so the driver can open them
  /// without internet even if they never opened them before (US-17). A list is
  /// fetched again only when its trip changed or the copy is getting old.
  Future<void> saveManifestsForOffline(
    List<DriverTripModel> trips, {
    DateTime? now,
  }) async {
    if (_isSavingManifests) return;
    _isSavingManifests = true;
    try {
      final at = now ?? DateTime.now();
      final next = comingTripsInOrder(trips, at)
          .where((t) => t.status != 'Rejected')
          .take(_maxOfflineManifests);
      for (final trip in next) {
        final state =
            '${trip.status}|${trip.bookedSeats}|${trip.lockedSeats}|${trip.totalDelayMinutes}';
        final saved = _savedManifests[trip.id];
        if (saved != null &&
            saved.state == state &&
            at.difference(saved.savedAt) < _offlineManifestMaxAge) {
          continue;
        }
        try {
          final data = await apiClient.get('/api/trips/${trip.id}/manifest');
          await localCache.saveManifestSnapshot(trip.id, data);
          _savedManifests[trip.id] = (state: state, savedAt: at);
        } on ApiException catch (e) {
          // No connection or signed out: the others would fail too.
          if (e.isNetworkError || e.isUnauthorized || e.code == 'SESSION_CHANGED') {
            return;
          }
        }
      }
    } finally {
      _isSavingManifests = false;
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
