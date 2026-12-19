import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../trips/models/trip_model.dart';
import '../models/vehicle_model.dart';

/// Fetches vehicle permit validity and APR capability status with offline fallback.
class VehicleService {
  final ApiClient apiClient;
  final LocalCache localCache;

  VehicleService({
    required this.apiClient,
    required this.localCache,
  });

  Future<VehicleComplianceState> fetchVehicleCompliance() async {
    try {
      final data = await apiClient.get('/api/drivers/me');
      await localCache.saveVehicleSnapshot(data);
      return VehicleComplianceState.fromProfile(DriverComplianceProfile.fromJson(data));
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await localCache.readVehicleSnapshot();
        if (cached != null) {
          return VehicleComplianceState.fromProfile(
            DriverComplianceProfile.fromJson(
              cached.data,
              isFromCache: true,
              cachedAt: cached.cachedAt,
            ),
          );
        }
      }
      rethrow;
    }
  }
}
