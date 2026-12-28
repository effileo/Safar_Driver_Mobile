import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';

/// Reactive language state holding EN / AM / AO selection.
class LanguageController extends ChangeNotifier {
  String _lang;
  bool _hasUserSelected = false;

  LanguageController([String initialLang = AppConfig.defaultLanguage])
      : _lang = AppConfig.supportedLanguages.contains(initialLang)
            ? initialLang
            : AppConfig.defaultLanguage;

  String get lang => _lang;
  bool get hasUserSelected => _hasUserSelected;

  void setLanguage(String newLang, {bool userSelected = true}) {
    if (userSelected) {
      _hasUserSelected = true;
    }
    if (!AppConfig.supportedLanguages.contains(newLang) || _lang == newLang) {
      return;
    }
    _lang = newLang;
    notifyListeners();
  }

  String tr(String key) => AppLocalizations.translate(_lang, key);
}

/// Multilingual translation catalog for English (EN), Amharic (AM), and Afaan Oromo (AO).
class AppLocalizations {
  AppLocalizations._();

  static Locale localeFor(String lang) => switch (lang) {
        'AM' => const Locale('am'),
        'AO' => const Locale('om'),
        _ => const Locale('en'),
      };

  static Map<String, Map<String, String>> get catalog => _strings;

  static String translate(String lang, String key) {
    final map = _strings[lang] ?? _strings['EN']!;
    return map[key] ?? _strings['EN']![key] ?? key;
  }

  static String shortMonthName(int month, {String lang = 'EN'}) {
    final clamped = month < 1 ? 1 : (month > 12 ? 12 : month);
    return translate(lang, 'month_short_$clamped');
  }

  static final RegExp _delayedNotePattern = RegExp(
    r'^Delayed\s+\+(\d+)m:\s*(.+)$',
  );
  static final RegExp _cancelledNotePattern = RegExp(
    r'^Cancelled:\s*(.+)$',
  );

  static String translateDelayReason(
    String reason,
    String Function(String) tr,
  ) {
    switch (reason.trim()) {
      case 'Traffic / Highway':
        return tr('delay_reason_traffic');
      case 'Mechanical Check':
        return tr('delay_reason_mechanical');
      case 'Road / Weather':
        return tr('delay_reason_weather');
      case 'Driver unavailable':
        return tr('cancel_reason_driver_unavailable');
      case 'Traffic / Highway delay reported via *842#':
        return tr('ussd_delay_reason_traffic');
      case 'Cancelled by driver via *842#':
        return tr('ussd_cancel_reason_driver');
      default:
        return reason;
    }
  }

  /// Translates server-formatted delay/cancellation notes (`Delayed +Xm: <reason>`
  /// and `Cancelled: <reason>`) and known reasons while preserving driver-typed
  /// reasons and unrecognized note formats unchanged.
  static String formatDelayOrCancelNote(
    String note,
    String Function(String) tr,
  ) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return note;

    final delayedMatch = _delayedNotePattern.firstMatch(trimmed);
    if (delayedMatch != null) {
      final mins = delayedMatch.group(1)!;
      final reason = delayedMatch.group(2)!.trim();
      final translatedReason = translateDelayReason(reason, tr);
      return '${tr('status_delayed')} +$mins ${tr('min_short')}: $translatedReason';
    }

    final cancelledMatch = _cancelledNotePattern.firstMatch(trimmed);
    if (cancelledMatch != null) {
      final reason = cancelledMatch.group(1)!.trim();
      final translatedReason = translateDelayReason(reason, tr);
      return '${tr('status_cancelled')}: $translatedReason';
    }

    return note;
  }

  static String formatApiError(
    ApiException error,
    String Function(String) tr,
  ) {
    if (error.isNetworkError) return tr('network_error_message');
    return switch (error.code) {
      'INVALID_CREDENTIALS' => tr('error_invalid_credentials'),
      'WRONG_CURRENT_PIN' => tr('error_wrong_current_pin'),
      'PIN_UNCHANGED' => tr('error_pin_unchanged'),
      'ACCOUNT_LOCKED' => tr('error_account_locked'),
      'ACCOUNT_DISABLED' => tr('error_account_disabled'),
      'DRIVER_INACTIVE' => tr('error_driver_inactive'),
      'RATE_LIMITED' => tr('error_rate_limited'),
      'AUTH_REQUIRED' => tr('error_auth_required'),
      'AUTH_TOKEN_INVALID' => tr('error_auth_token_invalid'),
      'AUTH_TOKEN_MISSING' => tr('error_auth_token_missing'),
      'ROLE_FORBIDDEN' => tr('error_role_forbidden'),
      'TRIP_FORBIDDEN' => tr('error_trip_forbidden'),
      'LICENSE_EXPIRED' => tr('error_license_expired'),
      'PERMIT_EXPIRED' => tr('error_permit_expired'),
      'TRIP_NOT_FOUND' => tr('error_trip_not_found'),
      'VEHICLE_NOT_FOUND' => tr('error_vehicle_not_found'),
      'NO_REGISTERED_VEHICLE' => tr('error_no_registered_vehicle'),
      'ROUTE_NOT_FOUND' => tr('error_route_not_found'),
      'ROUTE_NOT_ASSIGNED' => tr('error_route_not_assigned'),
      'ROUTE_NOT_ALLOWED' => tr('error_route_not_allowed'),
      'INVALID_TRIP_STATE' => tr('error_invalid_trip_state'),
      'INVALID_DEPARTURE_TIME' => tr('error_invalid_departure_time'),
      'CAPACITY_EXCEEDED' => tr('error_capacity_exceeded'),
      'STATION_ROUTE_MISMATCH' => tr('error_station_route_mismatch'),
      'VALIDATION_ERROR' => tr('error_validation_error'),
      'LICENSE_EXPIRES_BEFORE_DEPARTURE' =>
        tr('error_license_expires_before_departure'),
      'PERMIT_EXPIRES_BEFORE_DEPARTURE' =>
        tr('error_permit_expires_before_departure'),
      'TRIP_OVERLAP' => tr('error_trip_overlap'),
      'RETURN_TOO_EARLY' => tr('error_return_too_early'),
      'RETURN_ROUTE_NOT_FOUND' => tr('error_return_route_not_found'),
      'QUEUE_EMPTY' => tr('error_queue_empty'),
      'QUEUE_REQUEST_OVERLAP' => tr('error_queue_overlap'),
      'QUEUE_REQUEST_CLOSED' ||
      'QUEUE_REQUEST_EXPIRED' ||
      'QUEUE_REQUEST_NOT_FOUND' =>
        tr('error_queue_closed'),
      _ => tr('error_generic'),
    };
  }

  static const Map<String, Map<String, String>> _strings = {
    'EN': {
      'cancel_reason_driver_unavailable':
          'Driver unavailable',
      'nid_hidden_offline': 'Shown when you are online',
      'add_return_trip':
          'Add a return trip',
      'return_optional_hint':
          'Optional. Passengers there can find you earlier.',
      'return_waiting_hint':
          '{count} passengers wait in {city} · {day}',
      'starting_from': 'From {city}',
      'going_trip_title':
          'Going',
      'return_date_label':
          'Return date',
      'return_time_label':
          'Return time',
      'arrives_about':
          'Arrives about {time} (estimate)',
      'return_after_arrival':
          'The return must be after you arrive, about {time}.',
      'both_trips_announced':
          'Both trips are announced',
      'error_return_too_early':
          'The return must be after you arrive.',
      'error_return_route_not_found':
          'There is no return route for this road yet. Ask your station.',
      'seats_page_title':
          'Seats',
      'view_seats':
          'View seats',
      'seat_booked':
          'Booked',
      'seat_held':
          'Paying now',
      'seat_free':
          'Free',
      'seat_number':
          'Seat {n}',
      'seat_driver':
          'Driver',
      'seat_tap_hint':
          'Tap a seat to see who booked it',
      'seat_not_on_vehicle':
          'Bookings with a seat number this vehicle does not have: {list}',
      'next_trip_label': 'Next trip',
      'other_trips_label': 'Other trips',
      'demand_road_label': '{a} passengers wait in {from}, {b} wait in {to}',
      'seat_plan_label': 'Seat plan of the vehicle: {count} seats',
      'money_road_label':
          '{paid} of {total} ETB sent to you',
      'announce_short': 'Announce',
      'from_label': 'From',
      'to_label': 'To',
      'app_title': 'SAFAR DRIVER',
      'welcome_driver': 'Welcome Back, Driver',
      'mol_subtitle': 'MoL Regulated Intercity Transit',
      'driver_sign_in': 'Driver Sign In',
      'temp_lock_title': 'Temporary Security Lock',
      'phone_label': 'Registered Phone Number',
      'pin_label': 'Driver PIN / Password',
      'pin_hint': 'Enter 6-digit PIN',
      'keep_shift': 'Keep shift active',
      'sign_in_btn': 'Sign In to Shift',
      'nid_notice_title': 'Operator NID Onboarding Only',
      'nid_notice_body':
          'No self-registration. Accounts are issued by a Station Operator using FAN/NID & vehicle plate.',
      'landing_slide_1_title': 'Know who is waiting before you drive',
      'landing_slide_1_body':
          'See demand, announce your trip and follow your money.',
      'landing_map_label': 'A minibus on the road from Addis Ababa to Hawassa',
      'landing_slide_2_title': 'APR-Verified Trips & Clean Manifests',
      'landing_slide_2_body':
          'Keep vehicle compliance ready, verify passenger lists clearly, and see when your money is sent.',
      'landing_slide_3_title': 'Stay Connected Offline Via *842# USSD',
      'landing_slide_3_body':
          'Access cached manifests anytime and dial the built-in *842# USSD simulator without mobile data.',
      'get_started_btn': 'Get Started',
      'account_locked_title': 'Account Locked (15:00)',
      'disabled_cooldown': 'Disabled during cooldown',
      'contact_operator': 'Contact your Station Operator',
      'tab_demand': 'Demand',
      'tab_trips': 'Trips',
      'tab_settle': 'Settle',
      'tab_vehicle': 'Vehicle',
      'corridor_demand_today': 'CORRIDOR DEMAND · TODAY',
      'outbound': 'OUTBOUND',
      'return_dir': 'RETURN',
      'waiting': 'waiting',
      'info_only_notice': 'Info only — you decide when to drive',
      'announce_trip_btn': '+ Announce Intended Trip',
      'announce_sheet_title': 'Announce Intended Trip',
      'official_mol_fare': 'Official MoL Fare',
      'publish_trip_btn': 'Publish Intended Trip',
      'trip_announced_title': 'Trip Announced!',
      'open_manifest_btn': 'Open Passenger Manifest',
      'back_to_demand_btn': 'Back to Demand',
      'empty_demand_title': 'No recorded demand for this period',
      'empty_demand_body':
          'No passenger reservations or trip requests exist on this corridor right now.',
      'my_trips_manifest': 'My Trips & Manifest',
      'passenger_manifest': 'PASSENGER MANIFEST',
      'report_delay': 'Report Delay',
      'cancel_trip': 'Cancel Trip',
      'delay_cancel_title': 'Delay & Cancel Alert',
      'send_delay_alert': 'Send Delay Alert',
      'request_cancellation': 'Request Trip Cancellation',
      'cash_settlement':
          'Trip Payment',
      'net_driver_payout':
          'YOUR MONEY FOR THIS TRIP',
      'settlement_ledger':
          'PAYMENT DETAILS',
      'vehicle_apr_status': 'Vehicle & APR Status',
      'compliance_blocked': 'Compliance Blocked',
      'apr_capability_slip': 'APR CAPABILITY SLIP',
      'offline_banner_title': 'Offline Mode — Cached Data',
      'reconnected_snackbar': 'Reconnected — data refreshed',
      'launch_ussd_btn': 'Launch *842# USSD Simulator',
      'ussd_simulator_title': '*842# Dial Simulator',
      'sign_out': 'Sign Out',
      'profile_title': 'Driver Profile',
      'login_empty_fields': 'Enter your registered phone number and driver PIN.',
      'operator_desk_title': 'Station Operator Desk',
      'operator_desk_body':
          'Drivers cannot self-register or reset locks directly. Present your National ID (FAN/NID) and driving license to your Station Operator to unlock or reset your PIN.',
      'close_btn': 'Close',
      'lockout_audit_note': 'Lockout event recorded in audit trail (FR-13).',
      'sign_in_locked_prefix': 'Sign In Locked',
      'left_suffix': 'left',
      'lockout_body_prefix': '5 consecutive failed PIN attempts for',
      'lockout_body_suffix': 'Wait for cooldown or verify NID at your station desk.',
      'next_peak_window': 'NEXT PEAK WINDOW',
      'high_demand': 'High Demand',
      'moderate_demand': 'Moderate',
      'seats_word': 'Seats',
      'seats_lower': 'seats',
      'departure_time_label': 'Departure Time',
      'offered_seats_label': 'Offered Seats',
      'station_label': 'Station',
      'refresh_demand_btn': 'Refresh Demand',
      'switch_to_prefix': 'Switch to',
      'no_vehicle': 'No Vehicle',
      'flagged_status': 'Flagged',
      'reserved_word': 'reserved',
      'open_word': 'open',
      'per_seat': 'per seat',
      'today_word': 'Today',
      'filter_all': 'All',
      'filter_announced': 'Announced',
      'filter_boarding': 'Boarding',
      'filter_approved': 'Approved',
      'filter_delayed': 'Delayed',
      'filter_cancelled': 'Cancelled',
      'filter_flagged': 'Flagged',
      'dep_short': 'Dep',
      'scheduled_word': 'Scheduled',
      'operator_note_prefix': 'Operator note',
      'no_trips_filter_prefix': 'No trips in',
      'no_trips_filter_suffix': 'state.',
      'confirmed_word': 'Confirmed',
      'no_passengers_yet': 'No passengers reserved on this trip yet.',
      'delay_reason_label': 'DELAY REASON',
      'estimated_delay_label': 'ESTIMATED DELAY',
      'delay_alerts_channels': 'Sends instant SMS, *842# & Push alerts in EN / AM / AO.',
      'need_cancel_trip': 'Need to cancel this trip?',
      'cancel_refund_note':
          'Auto-triggers Telebirr / CBE Birr refunds (FR-08) and notifies passengers.',
      'cancel_reason_hint': 'Cancellation reason (required, 2–300 chars)',
      'min_short': 'min',
      'booked_notify_suffix': 'booked passengers will be notified',
      'settled_status':
          'Sent',
      'pending_status':
          'Not sent yet',
      'no_settlements_yet':
          'No trip payments yet.',
      'passengers_paid_label': 'Passengers paid',
      'tax_label': 'Tax ({percent}%)',
      'you_receive_label': 'You receive',
      'after_tax_note': 'After {percent}% tax',
      'gross_fares_label':
          'Total',
      'mobile_money_label':
          'Paid digitally',
      'walk_in_cash_label':
          'Cash paid at the station',
      'confirmed_by_prefix': 'Confirmed by',
      'transfer_title':
          'WHERE YOUR MONEY IS',
      'transfer_held':
          'Passengers paid {amount} ETB',
      'transfer_held_detail':
          'Held safely by the station',
      'transfer_no_money':
          'No passenger has paid yet',
      'transfer_approved':
          'You and your vehicle are approved to leave',
      'transfer_waiting_approval':
          'Waiting for approval to leave',
      'transfer_next':
          'Then the station sends the money to your account',
      'transfer_sent':
          '{amount} ETB sent to your account',
      'transfer_partly':
          '{paid} of {total} ETB sent to your account',
      'transfer_badge_approved':
          'Approved, not sent yet',
      'transfer_none':
          'No money is sent to you for this trip. Passengers who paid get their money back.',
      'paid_digital':
          'Paid digitally',
      'paid_cash':
          'Paid in cash',
      'et_time_morning':
          '{from}–{to} in the morning',
      'et_time_afternoon':
          '{from}–{to} in the afternoon',
      'et_time_evening':
          '{from}–{to} in the evening',
      'et_time_night':
          '{from}–{to} at night',
      'receipt_summary_title':
          'Payment Summary',
      'download_receipt_btn':
          'View Payment Summary',
      'done_btn': 'Done',
      'total_net_payout_label':
          'YOU RECEIVE AFTER TAX',
      'loading_settlements_msg':
          'Loading trip payments...',
      'loading_vehicle_msg': 'Loading vehicle & APR compliance...',
      'verified_status': 'Verified',
      'blocked_status': 'Blocked',
      'apr_check_failed': 'APR Check Failed',
      'blocked_rules_title': 'BLOCKED RULES (FR-02 / FR-03)',
      'pending_renewal': 'Pending Renewal',
      'seat_limit_check': 'Seat Limit Check',
      'verification_status': 'Verification Status',
      'pending_operator': 'Pending Operator',
      'request_reinspection_btn': 'Request Operator Re-Inspection',
      'blocked_publish_btn': 'Publish Intended Trip (Blocked)',
      'contact_prefix': 'Contact',
      'station_operator_suffix': 'Station Operator',
      'reinspection_dialog_body':
          'Re-inspection and license/permit renewals must be verified in person by your Station Operator using your National ID and vehicle permit.',
      'active_status': 'Active',
      'expired_status': 'Expired',
      'nid_field_label': 'National ID (NID)',
      'license_field_label': 'Driving License',
      'license_expiry_label': 'License Expiry',
      'preferred_lang_label': 'Preferred Language',
      'ussd_badge_title': 'In-App USSD Simulator',
      'ussd_live_gateway': 'Safar USSD Gateway',
      'ussd_connection_failed':
          'No connection. Your request was not confirmed. Check My Trips when you are back online before trying again.',
      'ussd_main_chip': '*842# Main',
      'ussd_driver_chip': '*842*4# Driver',
      'ussd_reply_hint': 'Enter menu option (e.g. 1)',
      'cancel_btn': 'Cancel',
      'send_btn': 'Send',
      'sending_btn': 'Sending...',
      'ok_btn': 'OK',
      'pax_short': 'Pax',
      'trip_word': 'Trip',
      'filter_departed': 'Departed',
      'filter_arrived': 'Arrived',
      'tomorrow_word': 'Tomorrow',
      'pick_date_label': 'Pick Date',
      'retry_btn': 'Retry',
      'loading_demand_msg': 'Loading live corridor demand...',
      'route_permit_label': 'Route Operating Permit',
      'driver_license_label': 'Driver License',
      'last_station_check_label': 'Last station check',
      'valid_status': 'Valid',
      'passed_status': 'Passed',
      'failed_status': 'Failed',
      'not_inspected_status': 'Not inspected',
      'blocked_default_msg':
          'Trip announcements and departures are locked until renewed by your Station Operator.',
      'max_prefix': 'Max',
      'demand_unavailable_msg': 'Demand data is unavailable right now.',
      'announce_service_unavailable':
          'Trip announcing is currently unavailable. Please try again when connected.',
      'announce_no_vehicle':
          'No vehicle is assigned to your account. Contact your Station Operator.',
      'announce_unknown_capacity':
          'Vehicle seat capacity is unavailable. Contact your Station Operator.',
      'direction_unavailable_error': 'This direction is not available for announcing.',
      'config_error_title': 'App Setup Error',
      'config_error_body':
          'This app was not set up correctly. Please contact your Station Operator.',
      'saved_data_notice': 'Saved data. Last updated {time}',
      'saved_data_notice_no_time': 'Saved data. Showing last saved copy.',
      'offline_banner_subtitle_no_sync':
          'Showing saved data • Try *842# when signal is low',
      'offline_banner_subtitle_synced':
          'Last synced {time} • Try *842# when signal is low',
      'action_disabled_offline':
          'Unavailable while offline. Refresh when back online.',
      'action_disabled_saved_data':
          'Unavailable on saved data. Refresh first.',
      'refresh_btn': 'Refresh',
      'network_error_message':
          'Cannot reach the server. Check your connection and try again.',
      'session_expired_message':
          'Your session has expired. Please sign in again.',
      'cancel_reason_validation_error':
          'Enter a cancellation reason (2 to 300 characters).',
      'cancel_confirm_title': 'Cancel this trip?',
      'cancel_confirm_body':
          'Cancel {route} departing {departure}? {count} booked passenger(s) will be notified. This cannot be undone.',
      'keep_trip_btn': 'Keep Trip',
      'confirm_cancel_btn': 'Confirm Cancel',
      'trip_action_service_unavailable':
          'Trip updates are currently unavailable. Please try again.',
      'trip_cancelled_result':
          'Trip cancelled. {notified} notified, {refunds} refund(s) initiated.',
      'delay_alert_sent_result':
          'Delay alert sent to {notified} passenger(s).',
      'language_update_failed': 'Could not save language setting.',
      'can_announce_trips': 'Can announce trips',
      'rejected_inspection_note':
          'Last inspection failed. You can still announce new trips, and each trip needs its own station approval before it departs.',
      'ethiopian_time_label': 'Ethiopian time',
      'vehicle_select_label': 'Vehicle',
      'announce_no_valid_permit_vehicle':
          'No vehicle has a valid operating permit. Contact your Station Operator.',
      'announce_past_time_error': 'Departure time cannot be in the past.',
      'error_license_expires_before_departure':
          'Your driving license expires before the chosen departure time.',
      'error_permit_expires_before_departure':
          'This vehicle\'s operating permit expires before the chosen departure time.',
      'error_trip_overlap':
          'You or this vehicle already has another trip around the chosen departure time.',
      'total_delay_label': 'Total delay',
      'new_departure_label': 'New departure',
      'original_departure_label': 'Original',
      'delay_additive_note':
          'Delay minutes are added to any earlier delay.',
      'current_total_delay_label': 'Current total delay',
      'delay_alert_sent_details_result':
          'Delay alert sent to {notified} passenger(s). Total delay: +{delay} min. Original: {original}, new departure: {estimated}.',
      'partly_settled_status':
          'Partly sent',
      'already_received_label':
          'Sent to your account',
      'still_to_be_paid_label':
          'Held by the station',
      'total_outstanding_label':
          'HELD BY THE STATION',
      'unpaid_passengers_notice':
          '{count} confirmed passenger(s) have not paid and are not included in the amount.',
      'status_announced': 'Announced',
      'status_boarding': 'Boarding',
      'status_approved': 'Approved',
      'status_departed': 'Departed',
      'status_arrived': 'Arrived',
      'status_delayed': 'Delayed',
      'status_cancelled': 'Cancelled',
      'status_rejected': 'Rejected',
      'status_flagged': 'Flagged',
      'status_confirmed': 'Confirmed',
      'status_locked': 'Locked',
      'status_boarded': 'Boarded',
      'status_expired': 'Expired',
      'status_released': 'Released',
      'status_unknown': 'Unknown',
      'channel_ussd': '*842# USSD',
      'channel_walk_in':
          'At the station',
      'channel_web_mobile_money':
          'Website',
      'channel_mobile_money':
          'Mobile app',
      'delay_reason_traffic': 'Traffic / Highway',
      'delay_reason_mechanical': 'Mechanical Check',
      'delay_reason_weather': 'Road / Weather',
      'ussd_delay_reason_traffic': 'Traffic / Highway delay reported via *842#',
      'ussd_cancel_reason_driver': 'Cancelled by driver via *842#',
      'month_short_1': 'Jan',
      'month_short_2': 'Feb',
      'month_short_3': 'Mar',
      'month_short_4': 'Apr',
      'month_short_5': 'May',
      'month_short_6': 'Jun',
      'month_short_7': 'Jul',
      'month_short_8': 'Aug',
      'month_short_9': 'Sep',
      'month_short_10': 'Oct',
      'month_short_11': 'Nov',
      'month_short_12': 'Dec',
      'error_invalid_credentials':
          'Invalid phone number or PIN. Check your details and try again.',
      'error_account_locked':
          'Your account is temporarily locked due to failed sign-in attempts.',
      'error_account_disabled':
          'This account has been disabled. Contact your Station Operator.',
      'error_driver_inactive':
          'Your driver profile is inactive. Contact your Station Operator.',
      'error_rate_limited': 'Too many requests. Wait a moment and try again.',
      'error_auth_required': 'Please sign in to continue.',
      'error_auth_token_invalid':
          'Your session is no longer valid. Please sign in again.',
      'error_auth_token_missing':
          'Authentication is required. Please sign in again.',
      'error_role_forbidden': 'This action is not permitted for your account.',
      'error_trip_forbidden': 'You are not allowed to manage this trip.',
      'error_license_expired':
          'Your driving license has expired. Contact your Station Operator.',
      'error_permit_expired':
          'This vehicle\'s operating permit has expired. Contact your Station Operator.',
      'error_trip_not_found': 'This trip could not be found.',
      'error_vehicle_not_found': 'The selected vehicle could not be found.',
      'error_no_registered_vehicle':
          'No vehicle is registered to your account. Contact your Station Operator.',
      'no_route_title': 'No route registered',
      'error_route_not_assigned': 'No route is registered for you yet. Please ask your station operator.',
      'error_route_not_allowed': 'You can only drive your registered route.',
      'registered_route_label': 'Registered route',
      'vehicle_type_standard': 'Standard minibus',
      'vehicle_type_high_roof': 'High-roof minibus',
      'vehicle_type_coaster': 'Coaster minibus',
      'vehicle_type_bus': 'Bus',
      'vehicle_type_car': 'Car',
      'error_route_not_found': 'This route could not be found.',
      'error_invalid_trip_state':
          'This trip cannot be updated in its current state.',
      'error_invalid_departure_time':
          'Please choose a valid future departure time.',
      'error_capacity_exceeded':
          'Offered seats exceed the vehicle\'s seat capacity.',
      'error_station_route_mismatch':
          'This route does not match your assigned station.',
      'error_validation_error':
          'Some entered details are not valid. Check and try again.',
      'error_generic': 'The request could not be completed. Please try again.',
      'channel_web_badge': '✓ Web',
      'channel_mobile_badge': '✓ Mobile',
      'ussd_invalid_code_hint':
          'Dial *842# (Main) or *842*4# (Driver Menu).',
      'ussd_subtitle': 'Safar Intercity USSD · EN / AM / AO',
      'ussd_call_btn_label': 'Dial USSD code',
      'ussd_delete_btn_label': 'Delete digit',
      'passenger_word': 'Passenger',
      'alerts_title': 'Alerts',
      'alerts_empty': 'No alerts yet. Approvals, payments and busy routes appear here.',
      'alert_approved': 'Your trip {route} on {date} was approved.',
      'alert_rejected': 'Your trip {route} on {date} was rejected.',
      'alert_reason': 'Reason: {reason}',
      'alert_paid':
          'The station sent {amount} ETB to your account for {route}.',
      'alert_demand': '{seats} seats requested for {route} on {date}.',
      'nobody_waiting': 'Nobody waiting',
      'trips_coming': 'Coming',
      'trips_history': 'History',
      'no_coming_trips': 'No coming trips.',
      'no_past_trips': 'No past trips.',
      'queue_ask_btn':
          'Ask to take this queue',
      'queue_ask_note':
          'The station operator must approve first. Your trip is announced, and passengers can book, only after that.',
      'queue_send_btn':
          'Send request',
      'queue_sent':
          'Request sent. Waiting for the station operator.',
      'queue_already_asked':
          'You asked for this queue. Waiting for the operator.',
      'queue_my_requests':
          'My queue requests',
      'queue_status_pending':
          'Waiting for operator',
      'queue_status_expired':
          'No answer in time',
      'queue_cancel_btn':
          'Cancel request',
      'queue_cancel_confirm':
          'Cancel this request?',
      'queue_keep_btn':
          'Keep request',
      'alert_queue_approved':
          'Your request for the queue {route} on {date} was approved. The trip is announced.',
      'alert_queue_rejected':
          'Your request for the queue {route} on {date} was rejected.',
      'error_queue_empty':
          'Nobody is waiting on this route that day any more. You can announce a normal trip.',
      'error_queue_overlap':
          'You already asked for another queue at that time.',
      'error_queue_closed':
          'This request was already answered, cancelled or is too late.',
      'queue_title':
          'Queue: people who need a seat',
      'queue_people':
          '{people} in the queue',
      'queue_empty':
          'No one in the queue',
      'queue_fits':
          'They would take {people} of your {seats} seats.',
      'queue_more_than_full':
          'Fills your minibus ({seats} seats), and {left} more still need a seat.',
      'queue_booked':
          '{people} already have a seat.',
      'error_wrong_current_pin':
          'The current PIN is not correct.',
      'error_pin_unchanged':
          'The new PIN must be different from the current PIN.',
      'earnings_title':
          'Earnings',
      'earnings_open_btn':
          'See earnings by day, week and month',
      'earnings_received':
          'Sent to your account',
      'period_today':
          'Today',
      'period_week':
          'This week',
      'period_month':
          'This month',
      'earnings_payments':
          'Transfers',
      'earnings_none':
          'Nothing was sent to you in this period.',
      'help_title':
          'Help',
      'help_announce_q':
          'How do I announce a trip?',
      'help_announce_a':
          'Press + Announce. Choose the route, date, time and vehicle, then publish. You can add a return trip. Trips can be up to 60 days ahead.',
      'help_delay_q':
          'How do I report a delay or cancel?',
      'help_delay_a':
          'Open the trip in Trips, then press Report Delay or Cancel Trip. You can do this until the trip departs. Booked passengers are told by SMS.',
      'help_offline_q':
          'What if I have no internet?',
      'help_offline_a':
          'The app shows the last saved data. To announce, delay or cancel without internet, dial *842# from your registered phone.',
      'help_ussd_q':
          'How do I use *842#?',
      'help_ussd_a':
          'Choose a language, then 4 for the driver menu. Type the number of your choice. 0 goes back, 00 returns to the menu and 99 shows more.',
      'help_money_q':
          'When do I get my money?',
      'help_money_a':
          'Passengers pay before the trip, and the station holds the money safely. After you and your vehicle are approved to leave, the station sends it to your account. See each trip in Settle and all transfers in Earnings.',
      'help_pin_q':
          'I forgot my PIN',
      'help_pin_a':
          'Go to your Station Operator with your National ID and driving licence. They will reset your PIN. After 5 wrong PINs, sign-in is locked for 15 minutes.',
      'change_pin_title':
          'Change PIN',
      'current_pin_label':
          'Current PIN',
      'new_pin_label':
          'New PIN (6 digits)',
      'repeat_pin_label':
          'New PIN again',
      'pin_must_be_six':
          'The new PIN must be 6 digits.',
      'pin_no_match':
          'The two new PINs are not the same.',
      'pin_changed':
          'Your PIN was changed.',
      'pin_rules':
          'Choose a PIN that others cannot guess, and do not share it. 5 wrong PINs lock your account for 15 minutes.',
    },
    'AM': {
      'cancel_reason_driver_unavailable':
          'አሽከርካሪው መገኘት አልቻለም',
      'nid_hidden_offline': 'ኢንተርኔት ሲኖርዎት ይታያል',
      'add_return_trip':
          'የመልስ ጉዞ ጨምር',
      'return_optional_hint':
          'አማራጭ ነው። እዚያ ያሉ ተሳፋሪዎች ቀድመው ያገኙዎታል።',
      'return_waiting_hint':
          '{count} ተሳፋሪዎች በ{city} ይጠብቃሉ · {day}',
      'starting_from': 'ከ {city}',
      'going_trip_title':
          'የመሄጃ ጉዞ',
      'return_date_label':
          'የመልስ ቀን',
      'return_time_label':
          'የመልስ ሰዓት',
      'arrives_about':
          'በግምት {time} ይደርሳል',
      'return_after_arrival':
          'የመልስ ጉዞው ከደረሱ በኋላ መሆን አለበት፣ በግምት {time}።',
      'both_trips_announced':
          'ሁለቱም ጉዞዎች ታውቀዋል',
      'error_return_too_early':
          'የመልስ ጉዞው ከደረሱ በኋላ መሆን አለበት።',
      'error_return_route_not_found':
          'ለዚህ መንገድ የመልስ መስመር እስካሁን የለም። ጣቢያዎን ይጠይቁ።',
      'seats_page_title':
          'መቀመጫዎች',
      'view_seats':
          'መቀመጫዎችን ይመልከቱ',
      'seat_booked':
          'የተያዘ',
      'seat_held':
          'በመክፈል ላይ',
      'seat_free':
          'ክፍት',
      'seat_number':
          'መቀመጫ {n}',
      'seat_driver':
          'አሽከርካሪ',
      'seat_tap_hint':
          'ማን እንደያዘው ለማየት መቀመጫ ይንኩ',
      'seat_not_on_vehicle':
          'ይህ ተሽከርካሪ በሌለው የመቀመጫ ቁጥር የተያዙ፦ {list}',
      'next_trip_label': 'ቀጣይ ጉዞ',
      'other_trips_label': 'ሌሎች ጉዞዎች',
      'demand_road_label': '{a} ተሳፋሪዎች በ{from}፣ {b} በ{to} እየጠበቁ ነው',
      'seat_plan_label': 'የተሽከርካሪው የመቀመጫ አቀማመጥ፦ {count} መቀመጫዎች',
      'money_road_label':
          'ከ{total} ብር {paid} ብር ተልኮልዎታል',
      'announce_short': 'አሳውቅ',
      'from_label': 'ከ',
      'to_label': 'ወደ',
      'app_title': 'ሳፋር አሽከርካሪ',
      'welcome_driver': 'እንኳን ደህና መጡ አሽከርካሪ',
      'mol_subtitle': 'በትራንስፖርት ሚኒስቴር የተፈቀደ ጉዞ',
      'driver_sign_in': 'የአሽከርካሪ መግቢያ',
      'temp_lock_title': 'ጊዜያዊ የደህንነት መቆለፊያ',
      'phone_label': 'የተመዘገበ ስልክ ቁጥር',
      'pin_label': 'የአሽከርካሪ ፒን / የይለፍ ቃል',
      'pin_hint': 'ባለ 6 አሃዝ ፒን ያስገቡ',
      'keep_shift': 'ፈረቃዬን ክፍት አድርግ',
      'sign_in_btn': 'ወደ ፈረቃ ግባ',
      'nid_notice_title': 'ምዝገባ በጣቢያ ኦፕሬተር ብቻ',
      'nid_notice_body':
          'በራስ መመዝገብ አይቻልም። መለያዎች በጣቢያ ኦፕሬተር በመታወቂያ እና በሰሌዳ ቁጥር ይሰጣሉ።',
      'landing_slide_1_title': 'ከመነሳትዎ በፊት ማን እየጠበቀ እንደሆነ ይወቁ',
      'landing_slide_1_body': 'ፍላጎትን ይመልከቱ፣ ጉዞዎን ያሳውቁ፣ ክፍያዎን ይከታተሉ።',
      'landing_map_label': 'ከአዲስ አበባ ወደ ሀዋሳ በመንገድ ላይ ያለ ሚኒባስ',
      'landing_slide_2_title': 'በAPR የተረጋገጠ ጉዞ እና ንጹህ ዝርዝር',
      'landing_slide_2_body':
          'የተሽከርካሪ ፈቃድን ይከታተሉ፣ የተሳፋሪዎችን ዝርዝር ያረጋግጡ እና ገንዘብዎ መቼ እንደተላከ ይመልከቱ።',
      'landing_slide_3_title': 'ያለ ኢንተርኔት በ *842# USSD ይገናኙ',
      'landing_slide_3_body':
          'የተቀመጠ መረጃን በማንኛውም ጊዜ ይመልከቱ እና በመተግበሪያው ውስጥ ያለውን *842# መደወያ ይጠቀሙ።',
      'get_started_btn': 'ጀምር',
      'account_locked_title': 'መለያ ተቆልፏል (15:00)',
      'disabled_cooldown': 'በመቆለፊያ ጊዜ ተሰናክሏል',
      'contact_operator': 'የጣቢያ ኦፕሬተርዎን ያግኙ',
      'tab_demand': 'ፍላጎት',
      'tab_trips': 'ጉዞዎች',
      'tab_settle': 'ክፍያ',
      'tab_vehicle': 'ተሽከርካሪ',
      'corridor_demand_today': 'የመንገደኞች ፍላጎት · ዛሬ',
      'outbound': 'መውጫ',
      'return_dir': 'መመለሻ',
      'waiting': 'ተሳፋሪዎች',
      'info_only_notice': 'መረጃ ብቻ — መቼ እንደሚነዱ እርስዎ ይወስናሉ',
      'announce_trip_btn': '+ የታቀደ ጉዞ አሳውቅ',
      'announce_sheet_title': 'የታቀደ ጉዞ አሳውቅ',
      'official_mol_fare': 'የሚኒስቴሩ ቋሚ ታሪፍ',
      'publish_trip_btn': 'የታቀደ ጉዞ አትም',
      'trip_announced_title': 'ጉዞ ታውቋል!',
      'open_manifest_btn': 'የተሳፋሪዎች ዝርዝር ክፈት',
      'back_to_demand_btn': 'ወደ ፍላጎት ተመለስ',
      'empty_demand_title': 'ለዚህ ወቅት የተመዘገበ ፍላጎት የለም',
      'empty_demand_body': 'በአሁኑ ጊዜ በዚህ መስመር የተመዘገበ ቦታ ወይም የጉዞ ጥያቄ የለም።',
      'my_trips_manifest': 'ጉዞዎቼ እና ዝርዝር',
      'passenger_manifest': 'የተሳፋሪዎች ዝርዝር',
      'report_delay': 'መዘግየት አሳውቅ',
      'cancel_trip': 'ጉዞ ሰርዝ',
      'delay_cancel_title': 'የመዘግየት እና መሰረዝ ማሳወቂያ',
      'send_delay_alert': 'የመዘግየት መልዕክት ላክ',
      'request_cancellation': 'ጉዞ እንዲሰረዝ ጠይቅ',
      'cash_settlement':
          'የጉዞ ክፍያ',
      'net_driver_payout':
          'ለዚህ ጉዞ የእርስዎ ገንዘብ',
      'settlement_ledger':
          'የክፍያ ዝርዝር',
      'vehicle_apr_status': 'ተሽከርካሪ እና APR ሁኔታ',
      'compliance_blocked': 'ህጋዊ ፈቃድ ታግዷል',
      'apr_capability_slip': 'የAPR ብቃት ማረጋገጫ',
      'offline_banner_title': 'ከመስመር ውጭ — የተቀመጠ መረጃ',
      'reconnected_snackbar': 'ዳግም ተገናኝተዋል — መረጃ ተዘመነ',
      'launch_ussd_btn': '*842# USSD መሞከሪያ ክፈት',
      'ussd_simulator_title': '*842# መደወያ',
      'sign_out': 'ውጣ',
      'profile_title': 'የአሽከርካሪ መገለጫ',
      'login_empty_fields': 'የተመዘገበ ስልክ ቁጥርዎን እና የአሽከርካሪ ፒንዎን ያስገቡ።',
      'operator_desk_title': 'የጣቢያ ኦፕሬተር ዴስክ',
      'operator_desk_body':
          'አሽከርካሪዎች በራሳቸው መመዝገብ ወይም መቆለፊያ መክፈት አይችሉም። ፒንዎን ለመክፈት ወይም ለማደስ መታወቂያዎን (FAN/NID) እና መንጃ ፈቃድዎን ለጣቢያ ኦፕሬተር ያቅርቡ።',
      'close_btn': 'ዝጋ',
      'lockout_audit_note': 'የመቆለፊያ ክስተቱ በኦዲት መዝገብ ተመዝግቧል (FR-13)።',
      'sign_in_locked_prefix': 'መግቢያ ተቆልፏል',
      'left_suffix': 'ቀርቷል',
      'lockout_body_prefix': '5 ተከታታይ የተሳሳተ የፒን ሙከራ ለ',
      'lockout_body_suffix': 'እስኪከፈት ይጠብቁ ወይም በጣቢያዎ ዴስክ መታወቂያዎን ያረጋግጡ።',
      'next_peak_window': 'ቀጣይ ከፍተኛ የፍላጎት ሰዓት',
      'high_demand': 'ከፍተኛ ፍላጎት',
      'moderate_demand': 'መካከለኛ ፍላጎት',
      'seats_word': 'መቀመጫዎች',
      'seats_lower': 'መቀመጫዎች',
      'departure_time_label': 'የመነሻ ሰዓት',
      'offered_seats_label': 'የሚቀርቡ መቀመጫዎች',
      'station_label': 'ጣቢያ',
      'refresh_demand_btn': 'ፍላጎትን አድስ',
      'switch_to_prefix': 'ቀይር ወደ',
      'no_vehicle': 'ተሽከርካሪ የለም',
      'flagged_status': 'ምልክት የተደረገበት',
      'reserved_word': 'የተያዘ',
      'open_word': 'ክፍት',
      'per_seat': 'በአንድ መቀመጫ',
      'today_word': 'ዛሬ',
      'filter_all': 'ሁሉም',
      'filter_announced': 'የታወቁ',
      'filter_boarding': 'በመሳፈር ላይ',
      'filter_approved': 'የጸደቁ',
      'filter_delayed': 'የዘገዩ',
      'filter_cancelled': 'የተሰረዙ',
      'filter_flagged': 'ምልክት ያለባቸው',
      'dep_short': 'መነሻ',
      'scheduled_word': 'የታቀደ',
      'operator_note_prefix': 'የኦፕሬተር ማስታወሻ',
      'no_trips_filter_prefix': 'ምንም ጉዞ የለም በ',
      'no_trips_filter_suffix': 'ሁኔታ።',
      'confirmed_word': 'የተረጋገጠ',
      'no_passengers_yet': 'እስካሁን በዚህ ጉዞ የተያዘ መንገደኛ የለም።',
      'delay_reason_label': 'የመዘግየት ምክንያት',
      'estimated_delay_label': 'ግምታዊ መዘግየት',
      'delay_alerts_channels': 'ፈጣን SMS፣ *842# እና የመተግበሪያ ማሳወቂያ በ EN / AM / AO ይልካል።',
      'need_cancel_trip': 'ይህን ጉዞ መሰረዝ ይፈልጋሉ?',
      'cancel_refund_note': 'የTelebirr / CBE Birr ተመላሽ ክፍያን (FR-08) በራስ-ሰር ያስጀምራል።',
      'cancel_reason_hint': 'የመሰረዝ ምክንያት (ግዴታ፣ 2–300 ቁምፊዎች)',
      'min_short': 'ደቂቃ',
      'booked_notify_suffix': 'የተመዘገቡ መንገደኞች ይነገራቸዋል',
      'settled_status':
          'ተልኳል',
      'pending_status':
          'ገና አልተላከም',
      'no_settlements_yet':
          'እስካሁን የጉዞ ክፍያ የለም።',
      'passengers_paid_label': 'ተሳፋሪዎች የከፈሉት',
      'tax_label': 'ግብር ({percent}%)',
      'you_receive_label': 'እርስዎ የሚቀበሉት',
      'after_tax_note': 'ከ{percent}% ግብር በኋላ',
      'gross_fares_label':
          'ጠቅላላ',
      'mobile_money_label':
          'በዲጂታል የተከፈለ',
      'walk_in_cash_label':
          'በጣቢያው በጥሬ ገንዘብ የተከፈለ',
      'confirmed_by_prefix': 'የተረጋገጠው በ',
      'transfer_title':
          'ገንዘብዎ ያለበት ደረጃ',
      'transfer_held':
          'ተሳፋሪዎች {amount} ብር ከፍለዋል',
      'transfer_held_detail':
          'በጣቢያው በጥንቃቄ ተይዟል',
      'transfer_no_money':
          'እስካሁን የከፈለ ተሳፋሪ የለም',
      'transfer_approved':
          'እርስዎ እና ተሽከርካሪዎ ለመነሳት ጸድቃችኋል',
      'transfer_waiting_approval':
          'ለመነሳት ማጽደቅ በመጠባበቅ ላይ',
      'transfer_next':
          'ከዚያ ጣቢያው ገንዘቡን ወደ ሂሳብዎ ይልካል',
      'transfer_sent':
          '{amount} ብር ወደ ሂሳብዎ ተልኳል',
      'transfer_partly':
          'ከ{total} ብር {paid} ብር ወደ ሂሳብዎ ተልኳል',
      'transfer_badge_approved':
          'ጸድቋል፣ ገና አልተላከም',
      'transfer_none':
          'ለዚህ ጉዞ ወደ እርስዎ የሚላክ ገንዘብ የለም። የከፈሉ ተሳፋሪዎች ገንዘባቸው ይመለስላቸዋል።',
      'paid_digital':
          'በዲጂታል ከፍሏል',
      'paid_cash':
          'በጥሬ ገንዘብ ከፍሏል',
      'et_time_morning':
          'ጠዋት {from}–{to} ሰዓት',
      'et_time_afternoon':
          'ከሰዓት {from}–{to} ሰዓት',
      'et_time_evening':
          'ምሽት {from}–{to} ሰዓት',
      'et_time_night':
          'ሌሊት {from}–{to} ሰዓት',
      'receipt_summary_title':
          'የክፍያ ማጠቃለያ',
      'download_receipt_btn':
          'የክፍያ ማጠቃለያ እይ',
      'done_btn': 'ዝጋ',
      'total_net_payout_label':
          'ከግብር በኋላ የሚቀበሉት',
      'loading_settlements_msg':
          'የጉዞ ክፍያዎችን በመጫን ላይ...',
      'loading_vehicle_msg': 'የተሽከርካሪ እና APR ሁኔታ በመጫን ላይ...',
      'verified_status': 'ተረጋግጧል',
      'blocked_status': 'ታግዷል',
      'apr_check_failed': 'የAPR ምርመራ አልተሳካም',
      'blocked_rules_title': 'የታገዱ ህጎች (FR-02 / FR-03)',
      'pending_renewal': 'እድሳት በመጠባበቅ ላይ',
      'seat_limit_check': 'የመቀመጫ ገደብ ምርመራ',
      'verification_status': 'የማረጋገጫ ሁኔታ',
      'pending_operator': 'ኦፕሬተር በመጠባበቅ ላይ',
      'request_reinspection_btn': 'የኦፕሬተር ድጋሚ ምርመራ ጠይቅ',
      'blocked_publish_btn': 'የታቀደ ጉዞ አትም (ታግዷል)',
      'contact_prefix': 'ያግኙ',
      'station_operator_suffix': 'የጣቢያ ኦፕሬተር',
      'reinspection_dialog_body':
          'ድጋሚ ምርመራ እና የፈቃድ እድሳት በጣቢያ ኦፕሬተር በአካል በመታወቂያ እና በተሽከርካሪ ፈቃድ መረጋገጥ አለበት።',
      'active_status': 'ንቁ',
      'expired_status': 'ጊዜው ያለፈበት',
      'nid_field_label': 'ብሔራዊ መታወቂያ (NID)',
      'license_field_label': 'የመንጃ ፈቃድ ቁጥር',
      'license_expiry_label': 'የፈቃድ ማብቂያ ቀን',
      'preferred_lang_label': 'የተመረጠ ቋንቋ',
      'ussd_badge_title': 'የውስጥ USSD መሞከሪያ',
      'ussd_live_gateway': 'የሳፋር USSD መግቢያ',
      'ussd_connection_failed':
          'ግንኙነት የለም። ጥያቄዎ አልተረጋገጠም። ድጋሚ ከመሞከርዎ በፊት ወደ መስመር ሲመለሱ ጉዞዎቼን ያረጋግጡ።',
      'ussd_main_chip': '*842# ዋና',
      'ussd_driver_chip': '*842*4# አሽከርካሪ',
      'ussd_reply_hint': 'የምናሌ ምርጫ ያስገቡ (ለምሳሌ 1)',
      'cancel_btn': 'ሰርዝ',
      'send_btn': 'ላክ',
      'sending_btn': 'በመላክ ላይ...',
      'ok_btn': 'እሺ',
      'pax_short': 'ተሳፋሪ',
      'trip_word': 'ጉዞ',
      'filter_departed': 'ተነስቷል',
      'filter_arrived': 'ደርሷል',
      'tomorrow_word': 'ነገ',
      'pick_date_label': 'ቀን ይምረጡ',
      'retry_btn': 'ድጋሚ ሞክር',
      'loading_demand_msg': 'የመንገደኞች ፍላጎት በመጫን ላይ...',
      'route_permit_label': 'የመስመር ስራ ፈቃድ',
      'driver_license_label': 'የመንጃ ፈቃድ',
      'last_station_check_label': 'የመጨረሻ የጣቢያ ምርመራ',
      'valid_status': 'ትክክለኛ',
      'passed_status': 'አልፏል',
      'failed_status': 'ወድቋል',
      'not_inspected_status': 'አልተመረመረም',
      'blocked_default_msg':
          'የጉዞ ማሳወቂያዎች እና መነሻዎች በጣቢያ ኦፕሬተርዎ እስኪታደሱ ድረስ ተቆልፈዋል።',
      'max_prefix': 'ከፍተኛ',
      'demand_unavailable_msg': 'የመንገደኞች ፍላጎት መረጃ በአሁኑ ጊዜ አይገኝም።',
      'announce_service_unavailable':
          'ጉዞ ማሳወቅ በአሁኑ ጊዜ አይገኝም። እባክዎ ሲገናኙ ድጋሚ ይሞክሩ።',
      'announce_no_vehicle':
          'ለመለያዎ የተመደበ ተሽከርካሪ የለም። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'announce_unknown_capacity':
          'የተሽከርካሪ መቀመጫ ብዛት አይገኝም። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'direction_unavailable_error': 'ይህ አቅጣጫ ለጉዞ ማሳወቅ አይገኝም።',
      'config_error_title': 'የመተግበሪያ ቅንብር ስህተት',
      'config_error_body':
          'ይህ መተግበሪያ በትክክል አልተዘጋጀም። እባክዎ የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'saved_data_notice': 'የተቀመጠ መረጃ። መጨረሻ የዘመነው {time}',
      'saved_data_notice_no_time':
          'የተቀመጠ መረጃ። የመጨረሻውን የተቀመጠ ቅጂ በማሳየት ላይ።',
      'offline_banner_subtitle_no_sync':
          'የተቀመጠ መረጃ በማሳየት ላይ • ምልክት ሲቀንስ *842# ይሞክሩ',
      'offline_banner_subtitle_synced':
          'መጨረሻ የተዘመነው {time} • ምልክት ሲቀንስ *842# ይሞክሩ',
      'action_disabled_offline':
          'ከመስመር ውጭ እያሉ አይገኝም። ሲገናኙ ያድሱ።',
      'action_disabled_saved_data':
          'በተቀመጠ መረጃ ላይ አይገኝም። መጀመሪያ ያድሱ።',
      'refresh_btn': 'አድስ',
      'network_error_message':
          'ከአገልጋዩ ጋር መገናኘት አልተቻለም። ግንኙነትዎን ያረጋግጡና ድጋሚ ይሞክሩ።',
      'session_expired_message':
          'የመግቢያ ጊዜዎ አብቅቷል። እባክዎ ድጋሚ ይግቡ።',
      'cancel_reason_validation_error':
          'የመሰረዝ ምክንያት ያስገቡ (ከ 2 እስከ 300 ቁምፊዎች)።',
      'cancel_confirm_title': 'ይህ ጉዞ ይሰረዝ?',
      'cancel_confirm_body':
          '{departure} የሚነሳው {route} ጉዞ ይሰረዝ? {count} የተመዘገቡ መንገደኞች ይነገራቸዋል። ይህ ድርጊት ሊመለስ አይችልም።',
      'keep_trip_btn': 'ጉዞውን አቆይ',
      'confirm_cancel_btn': 'መሰረዝን አረጋግጥ',
      'trip_action_service_unavailable':
          'የጉዞ ማሻሻያዎች በአሁኑ ጊዜ አይገኙም። እባክዎ ድጋሚ ይሞክሩ።',
      'trip_cancelled_result':
          'ጉዞ ተሰርዟል። ለ {notified} ተነግሯል፣ {refunds} ተመላሽ ክፍያ(ዎች) ተጀምረዋል።',
      'delay_alert_sent_result':
          'የመዘግየት ማሳወቂያ ለ {notified} መንገደኛ(ዎች) ተልኳል።',
      'language_update_failed': 'የቋንቋ ቅንብርን ማስቀመጥ አልተቻለም።',
      'can_announce_trips': 'ጉዞ ማሳወቅ ይችላሉ',
      'rejected_inspection_note':
          'የመጨረሻው ምርመራ አልተሳካም። አሁንም አዲስ ጉዞ ማሳወቅ ይችላሉ፤ ነገር ግን እያንዳንዱ ጉዞ ከመነሳቱ በፊት የራሱ የጣቢያ ማረጋገጫ ያስፈልገዋል።',
      'ethiopian_time_label': 'የኢትዮጵያ ሰዓት',
      'vehicle_select_label': 'ተሽከርካሪ',
      'announce_no_valid_permit_vehicle':
          'ትክክለኛ የስራ ፈቃድ ያለው ተሽከርካሪ የለም። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'announce_past_time_error': 'የመነሻ ሰዓት ካለፈ ጊዜ ሊሆን አይችልም።',
      'error_license_expires_before_departure':
          'የመንጃ ፈቃድዎ ከተመረጠው የመነሻ ሰዓት በፊት ያበቃል።',
      'error_permit_expires_before_departure':
          'የዚህ ተሽከርካሪ የስራ ፈቃድ ከተመረጠው የመነሻ ሰዓት በፊት ያበቃል።',
      'error_trip_overlap':
          'እርስዎ ወይም ይህ ተሽከርካሪ በተመረጠው የመነሻ ሰዓት አካባቢ ሌላ ጉዞ አለብዎት።',
      'total_delay_label': 'ጠቅላላ መዘግየት',
      'new_departure_label': 'አዲስ መነሻ',
      'original_departure_label': 'የመጀመሪያ',
      'delay_additive_note':
          'የመዘግየት ደቂቃዎች ከቀድሞ ማንኛውም መዘግየት ጋር ይደመራሉ።',
      'current_total_delay_label': 'የአሁኑ ጠቅላላ መዘግየት',
      'delay_alert_sent_details_result':
          'የመዘግየት ማሳወቂያ ለ {notified} መንገደኛ(ዎች) ተልኳል። ጠቅላላ መዘግየት: +{delay} ደቂቃ። የመጀመሪያ: {original}፣ አዲስ መነሻ: {estimated}።',
      'partly_settled_status':
          'በከፊል ተልኳል',
      'already_received_label':
          'ወደ ሂሳብዎ የተላከ',
      'still_to_be_paid_label':
          'በጣቢያው የተያዘ',
      'total_outstanding_label':
          'በጣቢያው የተያዘ',
      'unpaid_passengers_notice':
          '{count} የተረጋገጡ መንገደኛ(ዎች) አልከፈሉም እና በዚህ መጠን ውስጥ አልተካተቱም።',
      'status_announced': 'የታወቀ',
      'status_boarding': 'በመሳፈር ላይ',
      'status_approved': 'የጸደቀ',
      'status_departed': 'ተነስቷል',
      'status_arrived': 'ደርሷል',
      'status_delayed': 'የዘገየ',
      'status_cancelled': 'የተሰረዘ',
      'status_rejected': 'ውድቅ የተደረገ',
      'status_flagged': 'ምልክት የተደረገበት',
      'status_confirmed': 'የተረጋገጠ',
      'status_locked': 'የተቆለፈ',
      'status_boarded': 'ተሳፍሯል',
      'status_expired': 'ጊዜው ያለፈበት',
      'status_released': 'የተለቀቀ',
      'status_unknown': 'ያልታወቀ',
      'channel_ussd': '*842# USSD',
      'channel_walk_in':
          'በጣቢያው',
      'channel_web_mobile_money':
          'ድረ-ገጽ',
      'channel_mobile_money':
          'የሞባይል መተግበሪያ',
      'delay_reason_traffic': 'የትራፊክ መጨናነቅ / አውራ ጎዳና',
      'delay_reason_mechanical': 'የሜካኒክ ምርመራ',
      'delay_reason_weather': 'የመንገድ / የአየር ሁኔታ',
      'ussd_delay_reason_traffic': 'የትራፊክ መጨናነቅ / አውራ ጎዳና መዘግየት (*842#)',
      'ussd_cancel_reason_driver': 'በአሽከርካሪው ተሰርዟል (*842#)',
      'month_short_1': 'ጃንዩ',
      'month_short_2': 'ፌብሩ',
      'month_short_3': 'ማርች',
      'month_short_4': 'ኤፕሪ',
      'month_short_5': 'ሜይ',
      'month_short_6': 'ጁን',
      'month_short_7': 'ጁላይ',
      'month_short_8': 'ኦገስ',
      'month_short_9': 'ሴፕቴ',
      'month_short_10': 'ኦክቶ',
      'month_short_11': 'ኖቬም',
      'month_short_12': 'ዲሴም',
      'error_invalid_credentials':
          'የተሳሳተ ስልክ ቁጥር ወይም ፒን። መረጃዎን ያረጋግጡና ድጋሚ ይሞክሩ።',
      'error_account_locked':
          'በተደጋጋሚ የተሳሳተ የመግቢያ ሙከራ ምክንያት መለያዎ ለጊዜው ተቆልፏል።',
      'error_account_disabled': 'ይህ መለያ ታግዷል። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'error_driver_inactive': 'የአሽከርካሪ መለያዎ ንቁ አይደለም። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'error_rate_limited': 'በጣም ብዙ ሙከራዎች ተደርገዋል። ትንሽ ቆይተው ድጋሚ ይሞክሩ።',
      'error_auth_required': 'ለመቀጠል እባክዎ ይግቡ።',
      'error_auth_token_invalid': 'የመግቢያ ፈቃድዎ ትክክለኛ አይደለም። እባክዎ ድጋሚ ይግቡ።',
      'error_auth_token_missing': 'ማረጋገጫ ያስፈልጋል። እባክዎ ድጋሚ ይግቡ።',
      'error_role_forbidden': 'ይህ ድርጊት ለመለያዎ አልተፈቀደም።',
      'error_trip_forbidden': 'ይህን ጉዞ የማስተዳደር ፈቃድ የለዎትም።',
      'error_license_expired':
          'የመንጃ ፈቃድዎ ጊዜው አልፎበታል። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'error_permit_expired':
          'የዚህ ተሽከርካሪ የስራ ፈቃድ ጊዜው አልፎበታል። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'error_trip_not_found': 'ይህ ጉዞ ሊገኝ አልቻለም።',
      'error_vehicle_not_found': 'የተመረጠው ተሽከርካሪ ሊገኝ አልቻለም።',
      'error_no_registered_vehicle':
          'በመለያዎ የተመዘገበ ተሽከርካሪ የለም። የጣቢያ ኦፕሬተርዎን ያግኙ።',
      'no_route_title': 'የተመዘገበ መስመር የለም',
      'error_route_not_assigned': 'የተመዘገበ መስመር የለዎትም። እባክዎ የጣቢያ ኦፕሬተርን ያነጋግሩ።',
      'error_route_not_allowed': 'በተመዘገቡበት መስመር ላይ ብቻ መሥራት ይችላሉ።',
      'registered_route_label': 'የተመዘገበ መስመር',
      'vehicle_type_standard': 'መደበኛ ሚኒባስ',
      'vehicle_type_high_roof': 'ከፍ ያለ ጣሪያ ሚኒባስ',
      'vehicle_type_coaster': 'ኮስተር ሚኒባስ',
      'vehicle_type_bus': 'አውቶቡስ',
      'vehicle_type_car': 'መኪና',
      'error_route_not_found': 'ይህ መስመር ሊገኝ አልቻለም።',
      'error_invalid_trip_state': 'ይህ ጉዞ አሁን ባለበት ሁኔታ ሊሻሻል አይችልም።',
      'error_invalid_departure_time': 'እባክዎ ትክክለኛ የወደፊት የመነሻ ሰዓት ይምረጡ።',
      'error_capacity_exceeded': 'የቀረቡት መቀመጫዎች ከተሽከርካሪው የመቀመጫ አቅም በላይ ናቸው።',
      'error_station_route_mismatch': 'ይህ መስመር ከተመደቡበት ጣቢያ ጋር አይጣጣምም።',
      'error_validation_error': 'የገባው መረጃ ትክክለኛ አይደለም። ያረጋግጡና ድጋሚ ይሞክሩ።',
      'error_generic': 'ጥያቄውን ማጠናቀቅ አልተቻለም። እባክዎ ድጋሚ ይሞክሩ።',
      'channel_web_badge': '✓ ድረ-ገጽ',
      'channel_mobile_badge': '✓ ሞባይል',
      'ussd_invalid_code_hint':
          'እባክዎ *842# (ዋና) ወይም *842*4# (የአሽከርካሪ ምናሌ) ይደውሉ።',
      'ussd_subtitle': 'የሳፋር የከተማ-ለከተማ USSD · EN / AM / AO',
      'ussd_call_btn_label': 'USSD ቁጥር ደውል',
      'ussd_delete_btn_label': 'አሃዝ ሰርዝ',
      'passenger_word': 'መንገደኛ',
      'alerts_title': 'ማሳወቂያዎች',
      'alerts_empty': 'እስካሁን ማሳወቂያ የለም። ፈቃዶች፣ ክፍያዎች እና ብዙ ተሳፋሪ ያላቸው መስመሮች እዚህ ይታያሉ።',
      'alert_approved': 'የ{date} የ{route} ጉዞዎ ጸድቋል።',
      'alert_rejected': 'የ{date} የ{route} ጉዞዎ ውድቅ ተደርጓል።',
      'alert_reason': 'ምክንያት: {reason}',
      'alert_paid':
          'ጣቢያው ለ{route} {amount} ብር ወደ ሂሳብዎ ልኳል።',
      'alert_demand': 'ለ{route} {seats} መቀመጫዎች ተጠይቀዋል ({date})።',
      'nobody_waiting': 'የሚጠብቅ ሰው የለም',
      'trips_coming': 'ቀጣይ',
      'trips_history': 'ታሪክ',
      'no_coming_trips': 'ቀጣይ ጉዞ የለም።',
      'no_past_trips': 'ያለፈ ጉዞ የለም።',
      'queue_ask_btn':
          'ይህን ወረፋ ለመውሰድ ጠይቅ',
      'queue_ask_note':
          'መጀመሪያ የጣቢያ ኦፕሬተር ማጽደቅ አለበት። ጉዞዎ የሚታወቀውና ተሳፋሪዎች መቀመጫ የሚይዙት ከዚያ በኋላ ብቻ ነው።',
      'queue_send_btn':
          'ጥያቄ ላክ',
      'queue_sent':
          'ጥያቄዎ ተልኳል። የጣቢያ ኦፕሬተርን በመጠበቅ ላይ።',
      'queue_already_asked':
          'ይህን ወረፋ ጠይቀዋል። ኦፕሬተሩን በመጠበቅ ላይ።',
      'queue_my_requests':
          'የወረፋ ጥያቄዎቼ',
      'queue_status_pending':
          'ኦፕሬተርን በመጠበቅ ላይ',
      'queue_status_expired':
          'በጊዜው መልስ አልተሰጠም',
      'queue_cancel_btn':
          'ጥያቄውን ሰርዝ',
      'queue_cancel_confirm':
          'ይህ ጥያቄ ይሰረዝ?',
      'queue_keep_btn':
          'ጥያቄውን አቆይ',
      'alert_queue_approved':
          'የ{date} የ{route} ወረፋ ጥያቄዎ ጸድቋል። ጉዞው ታውቋል።',
      'alert_queue_rejected':
          'የ{date} የ{route} ወረፋ ጥያቄዎ ውድቅ ተደርጓል።',
      'error_queue_empty':
          'በዚያ ቀን በዚህ መስመር የሚጠብቅ ሰው ከእንግዲህ የለም። መደበኛ ጉዞ ማሳወቅ ይችላሉ።',
      'error_queue_overlap':
          'በዚያ ሰዓት ሌላ ወረፋ አስቀድመው ጠይቀዋል።',
      'error_queue_closed':
          'ይህ ጥያቄ አስቀድሞ ተመልሷል፣ ተሰርዟል ወይም ጊዜው አልፏል።',
      'queue_title':
          'ወረፋ፦ መቀመጫ የሚፈልጉ ሰዎች',
      'queue_people':
          '{people} ሰዎች በወረፋ ላይ',
      'queue_empty':
          'በወረፋ ላይ ሰው የለም',
      'queue_fits':
          'ከ{seats} መቀመጫዎችዎ {people} ይይዛሉ።',
      'queue_more_than_full':
          'ተሽከርካሪዎን ይሞላል ({seats} መቀመጫዎች)፣ ሌሎች {left} ሰዎች አሁንም መቀመጫ ይፈልጋሉ።',
      'queue_booked':
          '{people} ሰዎች መቀመጫ ይዘዋል።',
      'error_wrong_current_pin':
          'የአሁኑ ፒን ትክክል አይደለም።',
      'error_pin_unchanged':
          'አዲሱ ፒን ከአሁኑ ፒን የተለየ መሆን አለበት።',
      'earnings_title':
          'ገቢ',
      'earnings_open_btn':
          'ገቢን በቀን፣ በሳምንት እና በወር ይመልከቱ',
      'earnings_received':
          'ወደ ሂሳብዎ የተላከ',
      'period_today':
          'ዛሬ',
      'period_week':
          'በዚህ ሳምንት',
      'period_month':
          'በዚህ ወር',
      'earnings_payments':
          'ዝውውሮች',
      'earnings_none':
          'በዚህ ጊዜ ውስጥ የተላከ ገንዘብ የለም።',
      'help_title':
          'እገዛ',
      'help_announce_q':
          'ጉዞ እንዴት አሳውቃለሁ?',
      'help_announce_a':
          '+ አሳውቅ የሚለውን ይጫኑ። መስመር፣ ቀን፣ ሰዓት እና ተሽከርካሪ ይምረጡና ያሳውቁ። የመልስ ጉዞም መጨመር ይችላሉ። እስከ 60 ቀን ድረስ አስቀድመው ማሳወቅ ይችላሉ።',
      'help_delay_q':
          'መዘግየት ወይም መሰረዝ እንዴት አሳውቃለሁ?',
      'help_delay_a':
          'ጉዞዎች ውስጥ ጉዞውን ይክፈቱ፣ ከዚያ መዘግየት አሳውቅ ወይም ጉዞ ሰርዝ ይጫኑ። ጉዞው እስኪነሳ ድረስ ይህን ማድረግ ይችላሉ። የያዙ ተሳፋሪዎች በSMS ይነገራቸዋል።',
      'help_offline_q':
          'ኢንተርኔት ከሌለኝስ?',
      'help_offline_a':
          'መተግበሪያው መጨረሻ የተቀመጠውን መረጃ ያሳያል። ያለ ኢንተርኔት ለማሳወቅ፣ ለማዘግየት ወይም ለመሰረዝ ከተመዘገበው ስልክዎ *842# ይደውሉ።',
      'help_ussd_q':
          '*842# እንዴት እጠቀማለሁ?',
      'help_ussd_a':
          'ቋንቋ ይምረጡ፣ ከዚያ ለአሽከርካሪ ምናሌ 4 ይጫኑ። የምርጫዎን ቁጥር ይጻፉ። 0 ወደ ኋላ ይመልሳል፣ 00 ወደ ምናሌ ይመልሳል፣ 99 ተጨማሪ ያሳያል።',
      'help_money_q':
          'ገንዘቤን መቼ አገኛለሁ?',
      'help_money_a':
          'ተሳፋሪዎች ከጉዞው በፊት ይከፍላሉ፣ ጣቢያውም ገንዘቡን በጥንቃቄ ይይዛል። እርስዎ እና ተሽከርካሪዎ ለመነሳት ከጸደቃችሁ በኋላ ጣቢያው ወደ ሂሳብዎ ይልከዋል። እያንዳንዱን ጉዞ በ“ክፍያ”፣ ሁሉንም ዝውውሮች በ“ገቢ” ውስጥ ይመልከቱ።',
      'help_pin_q':
          'ፒኔን ረሳሁት',
      'help_pin_a':
          'በብሔራዊ መታወቂያዎ እና በመንጃ ፈቃድዎ ወደ ጣቢያ ኦፕሬተር ይሂዱ። ፒንዎን ይቀይሩልዎታል። ከ5 የተሳሳቱ ፒኖች በኋላ መግባት ለ15 ደቂቃ ይቆለፋል።',
      'change_pin_title':
          'ፒን ቀይር',
      'current_pin_label':
          'የአሁኑ ፒን',
      'new_pin_label':
          'አዲስ ፒን (6 አሃዝ)',
      'repeat_pin_label':
          'አዲሱን ፒን ይድገሙ',
      'pin_must_be_six':
          'አዲሱ ፒን 6 አሃዝ መሆን አለበት።',
      'pin_no_match':
          'ሁለቱ አዲስ ፒኖች አንድ አይደሉም።',
      'pin_changed':
          'ፒንዎ ተቀይሯል።',
      'pin_rules':
          'ሌሎች የማይገምቱት ፒን ይምረጡ፣ ለማንም አይንገሩ። 5 የተሳሳቱ ፒኖች መለያዎን ለ15 ደቂቃ ይቆልፋሉ።',
    },
    'AO': {
      'cancel_reason_driver_unavailable':
          'Konkolaachisaan argamuu hin dandeenye',
      'nid_hidden_offline': 'Yeroo interneetiin jiru mul\'ata',
      'add_return_trip':
          'Imala deebii dabali',
      'return_optional_hint':
          'Dirqama miti. Imaltoonni achi jiran dursanii isin argatu.',
      'return_waiting_hint':
          'Imaltoonni {count} {city} keessatti eegaa jiru · {day}',
      'starting_from': '{city} irraa',
      'going_trip_title':
          'Imala deemsaa',
      'return_date_label':
          'Guyyaa deebii',
      'return_time_label':
          'Sa\'aatii deebii',
      'arrives_about':
          'Tilmaamaan {time} ni ga\'a',
      'return_after_arrival':
          'Imalli deebii erga geessanii booda ta\'uu qaba, tilmaamaan {time}.',
      'both_trips_announced':
          'Imalli lamaanuu beeksifameera',
      'error_return_too_early':
          'Imalli deebii erga geessanii booda ta\'uu qaba.',
      'error_return_route_not_found':
          'Karaa kanaaf daandiin deebii ammaaf hin jiru. Buufata keessan gaafadhaa.',
      'seats_page_title':
          'Teessoo',
      'view_seats':
          'Teessoo ilaali',
      'seat_booked':
          'Qabame',
      'seat_held':
          'Kaffalaa jira',
      'seat_free':
          'Banaa',
      'seat_number':
          'Teessoo {n}',
      'seat_driver':
          'Konkolaachisaa',
      'seat_tap_hint':
          'Eenyu akka qabate ilaaluuf teessoo tuqi',
      'seat_not_on_vehicle':
          'Lakkoofsa teessoo konkolaataan kun hin qabneen kan qabaman: {list}',
      'next_trip_label': 'Imala Itti Aanu',
      'other_trips_label': 'Imala Biroo',
      'demand_road_label': 'Imaltoonni {a} {from} keessatti, {b} immoo {to} keessatti eegaa jiru',
      'seat_plan_label': 'Teessuma konkolaataa: teessoo {count}',
      'money_road_label':
          'ETB {total} keessaa ETB {paid} isiniif ergameera',
      'announce_short': 'Beeksisi',
      'from_label': 'Irraa',
      'to_label': 'Gara',
      'app_title': 'SAFAR KONKOLAACHISAA',
      'welcome_driver': 'Baga Nagaan Deebitan',
      'mol_subtitle': 'Geejjiba Biyya Keessaa MoL To\'atamu',
      'driver_sign_in': 'Seensa Konkolaachisaa',
      'temp_lock_title': 'Cufiinsa Nageenyaa Yeroo',
      'phone_label': 'Lakkoofsa Bilbilaa Galmaa\'e',
      'pin_label': 'PIN / Jecha Darbii',
      'pin_hint': 'PIN dijiitii 6 galchi',
      'keep_shift': 'Turtii banaa godhi',
      'sign_in_btn': 'Gara Hojiitti Seeni',
      'nid_notice_title': 'Galmeen Opareetaraan Qofa',
      'nid_notice_body':
          'Ofiin galmaa\'uun hin danda\'amu. Herregni Waraqaa Eenyummaatiin buufatatti kennama.',
      'landing_slide_1_title': "Osoo hin ka'in dura eenyu akka eegaa jiru beeki",
      'landing_slide_1_body':
          'Fedhii ilaali, imala kee beeksisi, kaffaltii kee hordofi.',
      'landing_map_label':
          'Minibaasii karaa Finfinnee irraa gara Hawaasaa irra jiru',
      'landing_slide_2_title': 'Imala APR Mirkanaa\'ee fi Tarree Qulqulluu',
      'landing_slide_2_body':
          'Hayyama konkolaataa hordofaa, tarree imaltootaa sakatta\'aa, maallaqni keessan yoom akka ergame ilaalaa.',
      'landing_slide_3_title': 'Intarneeta Malee *842# USSD\'n Tajaajilamaa',
      'landing_slide_3_body':
          'Kuusaa yeroo itti fayyadamaa akkasumas simulatorii *842# keessatti bilbilaa.',
      'get_started_btn': 'Jalqabi',
      'account_locked_title': 'Herregni Cufameera (15:00)',
      'disabled_cooldown': 'Yeroo cufiinsaa keessatti cufame',
      'contact_operator': 'Opareetara Buufataa Keessan Quunnami',
      'tab_demand': 'Fedhii',
      'tab_trips': 'Imala',
      'tab_settle': 'Kaffaltii',
      'tab_vehicle': 'Konkolaataa',
      'corridor_demand_today': 'FEDHII IMALTOOTAA · HAR\'A',
      'outbound': 'BA\'UMSA',
      'return_dir': 'DEEBII',
      'waiting': 'eegaa jiru',
      'info_only_notice': 'Odeeffannoo qofa — yoom akka oofatan isintu murteessa',
      'announce_trip_btn': '+ Imala Karoorfame Beeksisi',
      'announce_sheet_title': 'Imala Karoorfame Beeksisi',
      'official_mol_fare': 'Gatii Dhaabbataa MoL',
      'publish_trip_btn': 'Imala Maxxansi',
      'trip_announced_title': 'Imalli Beeksisameera!',
      'open_manifest_btn': 'Tarree Imaltootaa Bani',
      'back_to_demand_btn': 'Gara Fedhiitti Deebi\'i',
      'empty_demand_title': 'Yeroo kanaaf fedhiin hin galmoofne',
      'empty_demand_body': 'Yeroo ammaa sarara kanarratti gaaffiin imalaa hin jiru.',
      'my_trips_manifest': 'Imala Koo & Tarree',
      'passenger_manifest': 'TARREE IMALTOOTAA',
      'report_delay': 'Turtii Gabaasi',
      'cancel_trip': 'Imala Haqi',
      'delay_cancel_title': 'Beeksisa Turtii & Haquu',
      'send_delay_alert': 'Beeksisa Turtii Ergi',
      'request_cancellation': 'Haquu Imalaa Gaafadhu',
      'cash_settlement':
          'Kaffaltii Imalaa',
      'net_driver_payout':
          'MAALLAQA KEESSAN IMALA KANAAF',
      'settlement_ledger':
          'TARREE KAFFALTII',
      'vehicle_apr_status': 'Haala Konkolaataa & APR',
      'compliance_blocked': 'Hayyamni Cufameera',
      'apr_capability_slip': 'WARAQAA MIRKANEESSA APR',
      'offline_banner_title': 'Offline — Kuusaa Yeroo',
      'reconnected_snackbar': 'Deebi\'ee walqunname — odeeffannoon haaromfame',
      'launch_ussd_btn': 'Simulatorii *842# Bani',
      'ussd_simulator_title': 'Bilbila *842#',
      'sign_out': 'Ba\'i',
      'profile_title': 'Eenyummaa Konkolaachisaa',
      'login_empty_fields': 'Lakkoofsa bilbilaa galmaa\'ee fi PIN keessan galchaa.',
      'operator_desk_title': 'Waajjira Opareetara Buufataa',
      'operator_desk_body':
          'Konkolaachistoonni ofiin galmaa\'uu ykn cufiinsa banuu hin danda\'an. PIN haaromsuuf Waraqaa Eenyummaa (FAN/NID) fi hayyama konkolaachisummaa Opareetara Buufataatti dhiyeessaa.',
      'close_btn': 'Cufi',
      'lockout_audit_note': 'Cufiinsi galmee odiitii keessatti galmaa\'eera (FR-13).',
      'sign_in_locked_prefix': 'Seensi Cufameera',
      'left_suffix': 'hafe',
      'lockout_body_prefix': 'Yaaliin PIN dogoggoraa 5 walitti aanee kan',
      'lockout_body_suffix': 'Yeroo eegaa ykn waajjira buufata keessaniitti NID mirkaneessaa.',
      'next_peak_window': 'YEROO FEDHII OL\'AANAA ITTI AANU',
      'high_demand': 'Fedhii Ol\'aanaa',
      'moderate_demand': 'Fedhii Giddugaleessaa',
      'seats_word': 'Teessoo',
      'seats_lower': 'teessoo',
      'departure_time_label': 'Sa\'aatii Ka\'umsaa',
      'offered_seats_label': 'Teessoo Dhiyaatu',
      'station_label': 'Buufata',
      'refresh_demand_btn': 'Fedhii Haaromsi',
      'switch_to_prefix': 'Gara',
      'no_vehicle': 'Konkolaataan Hin Jiru',
      'flagged_status': 'Mallattoo Qaba',
      'reserved_word': 'qabame',
      'open_word': 'banaa',
      'per_seat': 'teessoo tokkoof',
      'today_word': 'Har\'a',
      'filter_all': 'Hunda',
      'filter_announced': 'Beeksisame',
      'filter_boarding': 'Imaltoonni Seenaa Jiru',
      'filter_approved': 'Mirkanaa\'e',
      'filter_delayed': 'Turfame',
      'filter_cancelled': 'Haqame',
      'filter_flagged': 'Mallattoo Qaba',
      'dep_short': 'Ka\'umsa',
      'scheduled_word': 'Karoorfame',
      'operator_note_prefix': 'Yaada opareetaraa',
      'no_trips_filter_prefix': 'Imalli hin jiru haala',
      'no_trips_filter_suffix': 'keessatti.',
      'confirmed_word': 'Mirkanaa\'e',
      'no_passengers_yet': 'Imala kanarratti imaltoonni hin qabanne.',
      'delay_reason_label': 'SABABA TURTII',
      'estimated_delay_label': 'TILMAAMA TURTII',
      'delay_alerts_channels': 'Ergaa SMS, *842# fi Push yeruma san EN / AM / AO\'n erga.',
      'need_cancel_trip': 'Imala kana haquu barbaadduu?',
      'cancel_refund_note': 'Kaffaltii deebii Telebirr / CBE Birr (FR-08) ofumaan jalqabsiisa.',
      'cancel_reason_hint': 'Sababa haquu (dirqama, qubee 2–300)',
      'min_short': 'daq',
      'booked_notify_suffix': 'imaltoonni galmaa\'an ni beeksisamu',
      'settled_status':
          'Ergameera',
      'pending_status':
          'Hin ergamne',
      'no_settlements_yet':
          'Kaffaltiin imalaa hin jiru.',
      'passengers_paid_label': 'Kan imaltoonni kaffalan',
      'tax_label': 'Gibira ({percent}%)',
      'you_receive_label': 'Kan isin fudhattan',
      'after_tax_note': 'Gibira {percent}% booda',
      'gross_fares_label':
          'Waliigala',
      'mobile_money_label':
          'Dijitaalaan kaffalame',
      'walk_in_cash_label':
          'Callaa buufatatti kaffalame',
      'confirmed_by_prefix': 'Kan mirkaneesse',
      'transfer_title':
          'MAALLAQNI KEESSAN EESSA JIRA',
      'transfer_held':
          'Imaltoonni ETB {amount} kaffalaniiru',
      'transfer_held_detail':
          'Buufata biratti nagaan qabameera',
      'transfer_no_money':
          'Hanga ammaatti imaltuun kaffale hin jiru',
      'transfer_approved':
          'Isinii fi konkolaataan keessan ka\'uuf mirkaneeffamtaniittu',
      'transfer_waiting_approval':
          'Mirkaneessa ka\'umsaa eegaa jira',
      'transfer_next':
          'Achiin booda buufanni maallaqicha herrega keessanitti erga',
      'transfer_sent':
          'ETB {amount} herrega keessanitti ergameera',
      'transfer_partly':
          'ETB {total} keessaa ETB {paid} herrega keessanitti ergameera',
      'transfer_badge_approved':
          'Mirkanaa\'eera, hin ergamne',
      'transfer_none':
          'Imala kanaaf maallaqni isiniif ergamu hin jiru. Imaltoonni kaffalan maallaqni isaanii ni deebi\'aaf.',
      'paid_digital':
          'Dijitaalaan kaffale',
      'paid_cash':
          'Callaan kaffale',
      'et_time_morning':
          'ganama sa\'aatii {from}–{to}',
      'et_time_afternoon':
          'waaree booda sa\'aatii {from}–{to}',
      'et_time_evening':
          'galgala sa\'aatii {from}–{to}',
      'et_time_night':
          'halkan sa\'aatii {from}–{to}',
      'receipt_summary_title':
          'Cuunfaa Kaffaltii',
      'download_receipt_btn':
          'Cuunfaa Kaffaltii Ilaali',
      'done_btn': 'Cufi',
      'total_net_payout_label':
          'GIBIRA BOODA KAN FUDHATTAN',
      'loading_settlements_msg':
          'Kaffaltii imalaa fe\'aa jira...',
      'loading_vehicle_msg': 'Haala konkolaataa & APR fe\'aa jira...',
      'verified_status': 'Mirkanaa\'e',
      'blocked_status': 'Cufame',
      'apr_check_failed': 'Sakatta\'iinsi APR Kufeera',
      'blocked_rules_title': 'SEEROTA CUFAMAN (FR-02 / FR-03)',
      'pending_renewal': 'Haaromsa Eegaa Jira',
      'seat_limit_check': 'Sakatta\'iinsa Daangaa Teessoo',
      'verification_status': 'Haala Mirkaneessaa',
      'pending_operator': 'Opareetara Eegaa Jira',
      'request_reinspection_btn': 'Sakatta\'iinsa Irra Deebii Gaafadhu',
      'blocked_publish_btn': 'Imala Karoorfame Maxxansi (Cufame)',
      'contact_prefix': 'Quunnami',
      'station_operator_suffix': 'Opareetara Buufataa',
      'reinspection_dialog_body':
          'Sakatta\'iinsi irra deebii fi haaromsi hayyamaa qaamaan Opareetara Buufataatiin Waraqaa Eenyummaa fi hayyama konkolaataatiin mirkanaa\'uu qaba.',
      'active_status': 'Hojii Irra',
      'expired_status': 'Yeroon Darbe',
      'nid_field_label': 'Waraqaa Eenyummaa (NID)',
      'license_field_label': 'Hayyama Konkolaachisummaa',
      'license_expiry_label': 'Guyyaa Dhumaa Hayyamaa',
      'preferred_lang_label': 'Afaan Filatame',
      'ussd_badge_title': 'Simulatorii USSD Keessaa',
      'ussd_live_gateway': 'Daandii Safar USSD',
      'ussd_connection_failed':
          'Walqunnamtiin hin jiru. Gaaffiin keessan hin mirkanoofne. Irra deebi\'anii yaaluun dura yeroo toora irra deebitan Imala Koo mirkaneeffadhaa.',
      'ussd_main_chip': '*842# Ijoo',
      'ussd_driver_chip': '*842*4# Konkolaachisaa',
      'ussd_reply_hint': 'Filannoo baafataa galchi (fkn. 1)',
      'cancel_btn': 'Haqi',
      'send_btn': 'Ergi',
      'sending_btn': 'Ergaa jira...',
      'ok_btn': 'Tole',
      'pax_short': 'Imal.',
      'trip_word': 'Imala',
      'filter_departed': 'Ka\'eera',
      'filter_arrived': 'Gaheera',
      'tomorrow_word': 'Boru',
      'pick_date_label': 'Guyyaa Filadhu',
      'retry_btn': 'Irra Deebi\'i',
      'loading_demand_msg': 'Fedhii imaltootaa fe\'aa jira...',
      'route_permit_label': 'Hayyama Daandii',
      'driver_license_label': 'Hayyama Konkolaachisaa',
      'last_station_check_label': 'Sakatta\'iinsa buufataa isa dhumaa',
      'valid_status': 'Sirrii',
      'passed_status': 'Darbeera',
      'failed_status': 'Kufeera',
      'not_inspected_status': 'Hin sakatta\'amne',
      'blocked_default_msg':
          'Beeksisni imalaa fi ka\'umsi hanga Opareetara Buufataa keessaniin haaromfamutti cufamaniiru.',
      'max_prefix': 'Ol\'aanaan',
      'demand_unavailable_msg': 'Odeeffannoon fedhii imaltootaa yeroo ammaa hin argamu.',
      'announce_service_unavailable':
          'Imala beeksisuun yeroo ammaa hin danda\'amu. Yeroo walqunnamtan irra deebi\'aa yaalaa.',
      'announce_no_vehicle':
          'Herrega keessaniif konkolaataan hin ramadamne. Opareetara Buufataa keessan quunnamaa.',
      'announce_unknown_capacity':
          'Baay\'inni teessoo konkolaataa hin argamu. Opareetara Buufataa keessan quunnamaa.',
      'direction_unavailable_error': 'Kallattiin kun imala beeksisuuf hin argamu.',
      'config_error_title': 'Dogoggora Qindaa\'ina Appii',
      'config_error_body':
          'Appiin kun sirriitti hin qindeeffamne. Mee Opareetara Buufataa keessan quunnamaa.',
      'saved_data_notice': 'Kuusaa yeroo. Kan dhumaa haaromfame {time}',
      'saved_data_notice_no_time':
          'Kuusaa yeroo. Garagalcha dhumaa kuufame agarsiisaa jira.',
      'offline_banner_subtitle_no_sync':
          'Kuusaa yeroo agarsiisaa jira • Mallattoon yoo hir\'ate *842# yaalaa',
      'offline_banner_subtitle_synced':
          'Kan dhumaa haaromfame {time} • Mallattoon yoo hir\'ate *842# yaalaa',
      'action_disabled_offline':
          'Yeroo offline hin argamu. Deebitanii yoo walqunnamtan haaromsaa.',
      'action_disabled_saved_data':
          'Kuusaa yeroo irratti hin argamu. Dura haaromsaa.',
      'refresh_btn': 'Haaromsi',
      'network_error_message':
          'Sarvarii waliin walqunnamuun hin danda\'amne. Walqunnamtii keessan mirkaneeffadhaa irra deebi\'aa yaalaa.',
      'session_expired_message':
          'Yeroon seensa keessanii xumurameera. Mee irra deebi\'aa seenaa.',
      'cancel_reason_validation_error':
          'Sababa haquu galchaa (qubee 2 hanga 300).',
      'cancel_confirm_title': 'Imalli kun haqamuu?',
      'cancel_confirm_body':
          'Imala {route} kan {departure} ka\'u haquu barbaadduu? Imaltoonni {count} galmaa\'an ni beeksisamu. Kun deebi\'ee hin sirreeffamu.',
      'keep_trip_btn': 'Imala Tursiisi',
      'confirm_cancel_btn': 'Haquu Mirkaneessi',
      'trip_action_service_unavailable':
          'Fooyya\'iinsi imalaa yeroo ammaa hin argamu. Mee irra deebi\'aa yaalaa.',
      'trip_cancelled_result':
          'Imalli haqameera. {notified} beeksisamaniiru, kaffaltiin deebii {refunds} jalqabameera.',
      'delay_alert_sent_result':
          'Beeksisni turtii imaltoota {notified}tti ergameera.',
      'language_update_failed': 'Qindaa\'ina afaanii olkaa\'uun hin danda\'amne.',
      'can_announce_trips': 'Imala beeksisuu danda\'a',
      'rejected_inspection_note':
          'Sakatta\'iinsi inni dhumaa kufeera. Ammas imala haaraa beeksisuu dandeessu; garuu imalli hundi ka\'uun dura mirkaneessa buufataa mataa isaa barbaada.',
      'ethiopian_time_label': 'Sa\'aatii Itoophiyaa',
      'vehicle_select_label': 'Konkolaataa',
      'announce_no_valid_permit_vehicle':
          'Konkolaataan hayyama hojii sirrii qabu hin jiru. Opareetara Buufataa keessan quunnamaa.',
      'announce_past_time_error':
          'Sa\'aatiin ka\'umsaa yeroo darbe ta\'uu hin danda\'u.',
      'error_license_expires_before_departure':
          'Hayyamni konkolaachisummaa keessanii sa\'aatii ka\'umsaa filatame dura xumurama.',
      'error_permit_expires_before_departure':
          'Hayyamni hojii konkolaataa kanaa sa\'aatii ka\'umsaa filatame dura xumurama.',
      'error_trip_overlap':
          'Isin ykn konkolaataan kun naannoo sa\'aatii ka\'umsaa filatameetti imala biraa qaba.',
      'total_delay_label': 'Turtii waliigalaa',
      'new_departure_label': 'Ka\'umsa haaraa',
      'original_departure_label': 'Isa duraa',
      'delay_additive_note':
          'Daqiiqaan turtii turtii duraanii kamiyyuu irratti dabalama.',
      'current_total_delay_label': 'Turtii waliigalaa ammaa',
      'delay_alert_sent_details_result':
          'Beeksisni turtii imaltoota {notified}tti ergameera. Turtii waliigalaa: +{delay} daq. Isa duraa: {original}, ka\'umsa haaraa: {estimated}.',
      'partly_settled_status':
          'Gartokkeen ergame',
      'already_received_label':
          'Herrega keessanitti ergame',
      'still_to_be_paid_label':
          'Buufata bira kan jiru',
      'total_outstanding_label':
          'BUUFATA BIRA KAN JIRU',
      'unpaid_passengers_notice':
          'Imaltoonni mirkanaa\'an {count} hin kaffalle; maallaqa kana keessattis hin dabalamne.',
      'status_announced': 'Beeksisame',
      'status_boarding': 'Seenaa Jira',
      'status_approved': 'Mirkanaa\'e',
      'status_departed': 'Ka\'eera',
      'status_arrived': 'Gaheera',
      'status_delayed': 'Turfame',
      'status_cancelled': 'Haqame',
      'status_rejected': 'Didame',
      'status_flagged': 'Mallattoo Qaba',
      'status_confirmed': 'Mirkanaa\'e',
      'status_locked': 'Cufame',
      'status_boarded': 'Seeneera',
      'status_expired': 'Yeroon Darbe',
      'status_released': 'Gadhiifame',
      'status_unknown': 'Hin beekamne',
      'channel_ussd': '*842# USSD',
      'channel_walk_in':
          'Buufatatti',
      'channel_web_mobile_money':
          'Marsariitii',
      'channel_mobile_money':
          'Appii moobaayilaa',
      'delay_reason_traffic': 'Tiraafika / Daandii Guddaa',
      'delay_reason_mechanical': 'Sakatta\'iinsa Makaanikaa',
      'delay_reason_weather': 'Haala Daandii / Qilleensaa',
      'ussd_delay_reason_traffic': 'Turtii Tiraafika / Daandii Guddaa (*842#)',
      'ussd_cancel_reason_driver': 'Konkolaachisaan haqame (*842#)',
      'month_short_1': 'Ama',
      'month_short_2': 'Gur',
      'month_short_3': 'Bit',
      'month_short_4': 'Elb',
      'month_short_5': 'Caa',
      'month_short_6': 'Wax',
      'month_short_7': 'Ado',
      'month_short_8': 'Hag',
      'month_short_9': 'Fuu',
      'month_short_10': 'Onk',
      'month_short_11': 'Sad',
      'month_short_12': 'Mud',
      'error_invalid_credentials':
          'Lakkoofsa bilbilaa ykn PIN dogoggoraa. Odeeffannoo keessan mirkaneeffadhaa irra deebi\'aa yaalaa.',
      'error_account_locked':
          'Sababa yaalii seensaa dogoggoraatiin herregni keessan yeroof cufameera.',
      'error_account_disabled':
          'Herregni kun dhorkameera. Opareetara Buufataa keessan quunnamaa.',
      'error_driver_inactive':
          'Herregni konkolaachisaa keessanii hojii irra hin jiru. Opareetara Buufataa keessan quunnamaa.',
      'error_rate_limited':
          'Yaalii baay\'ee ta\'eera. Xiqqoo eegaa irra deebi\'aa yaalaa.',
      'error_auth_required': 'Itti fufuuf mee seenaa.',
      'error_auth_token_invalid':
          'Hayyamni seensa keessanii sirrii miti. Mee irra deebi\'aa seenaa.',
      'error_auth_token_missing':
          'Mirkaneessi barbaachisaadha. Mee irra deebi\'aa seenaa.',
      'error_role_forbidden': 'Gochoon kun herrega keessaniif hin hayyamamne.',
      'error_trip_forbidden': 'Imala kana to\'achuuf hayyama hin qabdan.',
      'error_license_expired':
          'Hayyamni konkolaachisummaa keessanii yeroon irra darbeera. Opareetara Buufataa keessan quunnamaa.',
      'error_permit_expired':
          'Hayyamni hojii konkolaataa kanaa yeroon irra darbeera. Opareetara Buufataa keessan quunnamaa.',
      'error_trip_not_found': 'Imalli kun argamuu hin dandeenye.',
      'error_vehicle_not_found': 'Konkolaataan filatame argamuu hin dandeenye.',
      'error_no_registered_vehicle':
          'Konkolaataan herrega keessaniin galmaa\'e hin jiru. Opareetara Buufataa keessan quunnamaa.',
      'no_route_title': 'Sararri galmaa\'e hin jiru',
      'error_route_not_assigned': 'Sararri isiniif galmaa\'e hin jiru. Opareetara buufataa qunnamaa.',
      'error_route_not_allowed': 'Sarara irratti galmooftan qofa irratti hojjechuu dandeessu.',
      'registered_route_label': 'Sarara galmaa\'e',
      'vehicle_type_standard': 'Minibaasii idilee',
      'vehicle_type_high_roof': 'Minibaasii baaxii ol ka\'aa',
      'vehicle_type_coaster': 'Minibaasii Koostar',
      'vehicle_type_bus': 'Baasii',
      'vehicle_type_car': 'Konkolaataa',
      'error_route_not_found': 'Daandiin kun argamuu hin dandeenye.',
      'error_invalid_trip_state':
          'Imalli kun haala amma irra jiruun fooyya\'uu hin danda\'u.',
      'error_invalid_departure_time':
          'Mee sa\'aatii ka\'umsaa gara fuulduraa sirrii ta\'e filadhaa.',
      'error_capacity_exceeded':
          'Teessoon dhiyaate humna teessoo konkolaataa caala.',
      'error_station_route_mismatch':
          'Daandiin kun buufata isiniif ramadame waliin hin walsimu.',
      'error_validation_error':
          'Odeeffannoon galche tokko tokko sirrii miti. Mirkaneeffadhaa irra deebi\'aa yaalaa.',
      'error_generic':
          'Gaaffichi xumuramuu hin dandeenye. Mee irra deebi\'aa yaalaa.',
      'channel_web_badge': '✓ Weebii',
      'channel_mobile_badge': '✓ Moobaayilaa',
      'ussd_invalid_code_hint':
          'Mee *842# (Ijoo) ykn *842*4# (Baafata Konkolaachisaa) bilbilaa.',
      'ussd_subtitle': 'USSD Magaalota Gidduu Safar · EN / AM / AO',
      'ussd_call_btn_label': 'Koodii USSD bilbili',
      'ussd_delete_btn_label': 'Dijiitii haqi',
      'passenger_word': 'Imalaa',
      'alerts_title': 'Beeksisoota',
      'alerts_empty': 'Ammatti beeksisni hin jiru. Mirkaneessi, kaffaltii fi sararoonni imaltoota baay\'ee qaban asitti mul\'atu.',
      'alert_approved': 'Imalli keessan {route} kan {date} mirkanaa\'eera.',
      'alert_rejected': 'Imalli keessan {route} kan {date} kuffifameera.',
      'alert_reason': 'Sababa: {reason}',
      'alert_paid':
          'Buufanni {route}f ETB {amount} herrega keessanitti ergeera.',
      'alert_demand': '{route}f guyyaa {date} teessoo {seats} gaafatameera.',
      'nobody_waiting': 'Namni eegu hin jiru',
      'trips_coming': 'Dhufan',
      'trips_history': 'Seenaa',
      'no_coming_trips': 'Imalli dhufu hin jiru.',
      'no_past_trips': 'Imalli darbe hin jiru.',
      'queue_ask_btn':
          'Hiriira kana gaafadhu',
      'queue_ask_note':
          'Dura opareetarri buufataa mirkaneessuu qaba. Imalli keessan kan beeksifamu, imaltoonnis teessoo kan qabatan, sana booda qofa.',
      'queue_send_btn':
          'Gaaffii ergi',
      'queue_sent':
          'Gaaffiin ergameera. Opareetara buufataa eegaa jira.',
      'queue_already_asked':
          'Hiriira kana gaafattaniittu. Opareetara eegaa jira.',
      'queue_my_requests':
          'Gaaffiiwwan hiriiraa koo',
      'queue_status_pending':
          'Opareetara eegaa jira',
      'queue_status_expired':
          'Yeroon deebiin hin kennamne',
      'queue_cancel_btn':
          'Gaaffii haqi',
      'queue_cancel_confirm':
          'Gaaffiin kun haqamuu?',
      'queue_keep_btn':
          'Gaaffii tursiisi',
      'alert_queue_approved':
          'Gaaffiin hiriira {route} kan {date} mirkanaa\'eera. Imalichi beeksifameera.',
      'alert_queue_rejected':
          'Gaaffiin hiriira {route} kan {date} kuffifameera.',
      'error_queue_empty':
          'Guyyaa sana sarara kana irratti namni eeggatu kana booda hin jiru. Imala idilee beeksisuu dandeessu.',
      'error_queue_overlap':
          'Sa\'aatii sanaaf hiriira biraa duraan gaafattaniittu.',
      'error_queue_closed':
          'Gaaffiin kun duraan deebi\'eera, haqameera yookiin yeroon isaa darbeera.',
      'queue_title':
          'Hiriira: namoota teessoo barbaadan',
      'queue_people':
          'Namoota {people} hiriira irra',
      'queue_empty':
          'Namni hiriira irra jiru hin jiru',
      'queue_fits':
          'Teessoo keessan {seats} keessaa {people} qabatu.',
      'queue_more_than_full':
          'Konkolaataa keessan ni guuta (teessoo {seats}), namoonni {left} dabalataa ammas teessoo barbaadu.',
      'queue_booked':
          'Namoonni {people} duraan teessoo qabu.',
      'error_wrong_current_pin':
          'PIN ammaa sirrii miti.',
      'error_pin_unchanged':
          'PIN haaraan PIN ammaa irraa adda ta\'uu qaba.',
      'earnings_title':
          'Galii',
      'earnings_open_btn':
          'Galii guyyaan, torbanii fi ji\'aan ilaali',
      'earnings_received':
          'Herrega keessanitti ergame',
      'period_today':
          'Har\'a',
      'period_week':
          'Torban kana',
      'period_month':
          'Ji\'a kana',
      'earnings_payments':
          'Dabarsa maallaqaa',
      'earnings_none':
          'Yeroo kana keessatti maallaqni ergame hin jiru.',
      'help_title':
          'Gargaarsa',
      'help_announce_q':
          'Imala akkamittin beeksisa?',
      'help_announce_a':
          '+ Beeksisi tuqaa. Sarara, guyyaa, sa\'aatii fi konkolaataa filadhaa, achiis beeksisaa. Imala deebii dabaluu dandeessu. Hanga guyyoota 60 dursitanii beeksisuu dandeessu.',
      'help_delay_q':
          'Turtii ykn haquu akkamittin gabaasa?',
      'help_delay_a':
          'Imala keessatti imala sana banaa, achiis Turtii Gabaasi ykn Imala Haqi tuqaa. Hanga imalli ka\'utti kana gochuu dandeessu. Imaltoonni qabatan SMS\'n beeksifamu.',
      'help_offline_q':
          'Yoo interneetii hin qabaanne hoo?',
      'help_offline_a':
          'Appiin odeeffannoo dhuma olkaa\'ame agarsiisa. Interneetii malee beeksisuuf, tursuuf ykn haquuf bilbila galmaa\'e irraa *842# bilbilaa.',
      'help_ussd_q':
          '*842# akkamittin fayyadama?',
      'help_ussd_a':
          'Afaan filadhaa, achiis baafata konkolaachisaaf 4 tuqaa. Lakkoofsa filannoo keessanii barreessaa. 0 duubatti deebisa, 00 gara baafataatti deebisa, 99 dabalata agarsiisa.',
      'help_money_q':
          'Maallaqa koo yoom argadha?',
      'help_money_a':
          'Imaltoonni imala dura kaffalu, buufanni maallaqicha nagaan qaba. Erga isinii fi konkolaataan keessan ka\'uuf mirkaneeffamtanii booda, buufanni herrega keessanitti erga. Imala tokkoon tokkoon Kaffaltii keessatti, dabarsa hunda Galii keessatti ilaalaa.',
      'help_pin_q':
          'PIN koo irraanfadheera',
      'help_pin_a':
          'Waraqaa Eenyummaa Biyyaalessaa fi hayyama konkolaachisummaa qabadhaatii gara Opareetara Buufataa dhaqaa. PIN keessan isiniif haaromsu. PIN dogoggoraa 5 booda seenuun daqiiqaa 15f ni cufama.',
      'change_pin_title':
          'PIN Jijjiiri',
      'current_pin_label':
          'PIN ammaa',
      'new_pin_label':
          'PIN haaraa (dijiitii 6)',
      'repeat_pin_label':
          'PIN haaraa irra deebi\'i',
      'pin_must_be_six':
          'PIN haaraan dijiitii 6 ta\'uu qaba.',
      'pin_no_match':
          'PINoonni haaraan lamaan wal hin fakkaatan.',
      'pin_changed':
          'PIN keessan jijjiirameera.',
      'pin_rules':
          'PIN namni biraa tilmaamuu hin dandeenye filadhaa, eenyuttuu hin himinaa. PIN dogoggoraa 5 herrega keessan daqiiqaa 15f cufa.',
    },
  };
}
