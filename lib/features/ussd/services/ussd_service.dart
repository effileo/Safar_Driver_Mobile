import '../../../core/network/api_client.dart';

class UssdSessionResponse {
  final String sessionId;
  final String type; // 'CON' or 'END'
  final String lang;
  final String response;
  final bool isLocalFallback;

  const UssdSessionResponse({
    required this.sessionId,
    required this.type,
    required this.lang,
    required this.response,
    this.isLocalFallback = false,
  });

  bool get isContinue => type == 'CON';
}

/// Calls `/api/ussd/session` on Safar Backend with a local mock GSM fallback.
class UssdService {
  final ApiClient apiClient;

  UssdService({required this.apiClient});

  Future<UssdSessionResponse> sendSessionStep({
    required String sessionId,
    required String phoneNumber,
    required String text,
    String serviceCode = '*842#',
  }) async {
    try {
      final data = await apiClient.post(
        '/api/ussd/session',
        body: <String, dynamic>{
          'sessionId': sessionId,
          'phoneNumber': phoneNumber,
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
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      return _localFallback(
        sessionId: sessionId,
        text: text,
        serviceCode: serviceCode,
      );
    }
  }

  UssdSessionResponse _localFallback({
    required String sessionId,
    required String text,
    required String serviceCode,
  }) {
    final trimmed = text.trim();
    final isShortcut = serviceCode.trim() == '*842*4#';

    if (trimmed.isEmpty && !isShortcut) {
      return UssdSessionResponse(
        sessionId: sessionId,
        type: 'CON',
        lang: 'EN',
        response: 'Welcome to Safar (*842#)\n1. English\n2. አማርኛ (Amharic)\n3. Afaan Oromo',
        isLocalFallback: true,
      );
    }

    final parts = trimmed.isEmpty ? <String>[] : trimmed.split('*');
    final lang = isShortcut
        ? 'EN'
        : switch (parts.first) {
            '2' => 'AM',
            '3' => 'AO',
            _ => 'EN',
          };
    final tokens = isShortcut ? <String>['4', ...parts] : parts.skip(1).toList();

    if (tokens.isEmpty) {
      final mainMenu = switch (lang) {
        'AM' => 'ሳፋር (*842#)\n1. ጉዞ ፈልግና ያዝ\n2. ትኬት አረጋግጥ\n3. የተያዘ መቀመጫ ሰርዝ\n4. የአሽከርካሪ ምናሌ',
        'AO' => 'Safar (*842#)\n1. Imala Barbaadi\n2. Tikkeettii Mirkaneessi\n3. Qabannaa Haqi\n4. Baafata Konkolaachisaa',
        _ => 'Safar (*842#)\n1. Search & Book Trip\n2. Check Booking\n3. Cancel Seat Hold\n4. Driver menu',
      };
      return UssdSessionResponse(
        sessionId: sessionId,
        type: 'CON',
        lang: lang,
        response: mainMenu,
        isLocalFallback: true,
      );
    }

    if (tokens.first != '4') {
      return UssdSessionResponse(
        sessionId: sessionId,
        type: 'END',
        lang: lang,
        response: 'Select option 4 for the Driver Menu (*842*4#).',
        isLocalFallback: true,
      );
    }

    final driverTokens = tokens.skip(1).toList();
    if (driverTokens.isEmpty) {
      final driverMenu = switch (lang) {
        'AM' => 'የሳፋር አሽከርካሪ ምናሌ\n1. የመንገደኞች ፍላጎት እይ\n2. የታቀደ ጉዞ አሳውቅ\n3. ጉዞዎቼ እና APR\n4. መዘግየት / መሰረዝ አሳውቅ',
        'AO' => 'Baafata Konkolaachisaa\n1. Fedhii Imaltootaa\n2. Imala Beeksisi\n3. Imala Koo & APR\n4. Turtii / Haquu',
        _ => 'Safar Driver Menu\n1. View Demand (Out/Return)\n2. Announce Intended Trip\n3. My Trips & APR Status\n4. Report Delay / Cancel',
      };
      return UssdSessionResponse(
        sessionId: sessionId,
        type: 'CON',
        lang: lang,
        response: driverMenu,
        isLocalFallback: true,
      );
    }

    switch (driverTokens.first) {
      case '1':
        return UssdSessionResponse(
          sessionId: sessionId,
          type: 'END',
          lang: lang,
          response:
              'Demand (Cached *842#):\n1. Mercato <-> Hawassa: Out 34 | Ret 21 (650 ETB)\n2. Addis <-> Adama: Out 22 | Ret 18 (220 ETB)',
          isLocalFallback: true,
        );
      case '2':
        if (driverTokens.length == 1) {
          return UssdSessionResponse(
            sessionId: sessionId,
            type: 'CON',
            lang: lang,
            response:
                'Select route to announce:\n1. Mercato -> Hawassa (650 ETB)\n2. Hawassa -> Mercato (650 ETB)',
            isLocalFallback: true,
          );
        }
        if (driverTokens.length == 2) {
          return UssdSessionResponse(
            sessionId: sessionId,
            type: 'CON',
            lang: lang,
            response: 'Select departure window:\n1. In 2 hours\n2. In 4 hours\n3. Tomorrow 08:00',
            isLocalFallback: true,
          );
        }
        return UssdSessionResponse(
          sessionId: sessionId,
          type: 'END',
          lang: lang,
          response:
              'Trip announced across Web, Mobile & *842#!\nMercato -> Hawassa\nCoach: ET-3-B4821\nFare: 650 ETB\nSMS receipt sent.',
          isLocalFallback: true,
        );
      case '3':
        return UssdSessionResponse(
          sessionId: sessionId,
          type: 'END',
          lang: lang,
          response: '1. Mercato->Hawassa | Boarding [APR-1904] (38/44)',
          isLocalFallback: true,
        );
      case '4':
        if (driverTokens.length == 1) {
          return UssdSessionResponse(
            sessionId: sessionId,
            type: 'CON',
            lang: lang,
            response: 'Select trip to update:\n1. Mercato->Hawassa (14:30)',
            isLocalFallback: true,
          );
        }
        if (driverTokens.length == 2) {
          return UssdSessionResponse(
            sessionId: sessionId,
            type: 'CON',
            lang: lang,
            response: 'Update trip:\n1. Report Delay (+30m)\n2. Cancel Trip',
            isLocalFallback: true,
          );
        }
        return UssdSessionResponse(
          sessionId: sessionId,
          type: 'END',
          lang: lang,
          response: 'Trip updated via *842#. Booked passengers notified via SMS.',
          isLocalFallback: true,
        );
      default:
        return UssdSessionResponse(
          sessionId: sessionId,
          type: 'END',
          lang: lang,
          response: 'Invalid menu selection. Dial *842# to try again.',
          isLocalFallback: true,
        );
    }
  }
}
