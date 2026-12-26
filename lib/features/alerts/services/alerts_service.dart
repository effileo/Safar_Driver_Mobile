import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../models/driver_alert.dart';

/// Fetches driver alerts from `/api/drivers/alerts` with offline snapshot fallback.
class AlertsService {
  final ApiClient apiClient;
  final LocalCache localCache;

  AlertsService({
    required this.apiClient,
    required this.localCache,
  });

  Future<DriverAlertsResponse> fetchAlerts() async {
    try {
      final data = await apiClient.get('/api/drivers/alerts');
      await localCache.saveAlertsSnapshot(data);
      return DriverAlertsResponse.fromJson(data);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readAlertsSnapshot();
        if (cached != null) {
          return DriverAlertsResponse.fromJson(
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
