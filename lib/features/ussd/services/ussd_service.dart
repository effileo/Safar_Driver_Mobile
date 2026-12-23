import '../../../core/network/api_client.dart';

class UssdSessionResponse {
  final String sessionId;
  final String type; // 'CON' or 'END'
  final String lang;
  final String response;

  const UssdSessionResponse({
    required this.sessionId,
    required this.type,
    required this.lang,
    required this.response,
  });

  bool get isContinue => type == 'CON';
}

/// Calls `/api/ussd/simulator` on Safar Backend for signed-in drivers.
class UssdService {
  final ApiClient apiClient;

  UssdService({required this.apiClient});

  Future<UssdSessionResponse> sendSessionStep({
    required String sessionId,
    required String text,
    String serviceCode = '*842#',
  }) async {
    final data = await apiClient.post(
      '/api/ussd/simulator',
      body: <String, dynamic>{
        'sessionId': sessionId,
        'text': text,
        'serviceCode': serviceCode,
      },
    );
    return UssdSessionResponse(
      sessionId: (data['sessionId'] as String?) ?? sessionId,
      type: (data['type'] as String?) ?? 'END',
      lang: (data['lang'] as String?) ?? 'EN',
      response: (data['response'] as String?) ?? '',
    );
  }
}
