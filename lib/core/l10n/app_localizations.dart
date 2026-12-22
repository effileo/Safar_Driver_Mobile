import 'package:flutter/material.dart';
import '../config/app_config.dart';

/// Reactive language state holding EN / AM / AO selection.
class LanguageController extends ChangeNotifier {
  String _lang;

  LanguageController([String initialLang = AppConfig.defaultLanguage])
      : _lang = AppConfig.supportedLanguages.contains(initialLang)
            ? initialLang
            : AppConfig.defaultLanguage;

  String get lang => _lang;

  void setLanguage(String newLang) {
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

  static String translate(String lang, String key) {
    final map = _strings[lang] ?? _strings['EN']!;
    return map[key] ?? _strings['EN']![key] ?? key;
  }

  static const Map<String, Map<String, String>> _strings = {
    'EN': {
      'app_title': 'SAFAR DRIVER',
      'welcome_driver': 'Welcome Back, Driver',
      'mol_subtitle': 'MoL Regulated Intercity Transit',
      'driver_sign_in': 'Driver Sign In',
      'temp_lock_title': 'Temporary Security Lock',
      'phone_label': 'Registered Phone Number',
      'pin_label': 'Driver PIN / Password',
      'pin_hint': 'Enter 6-digit PIN',
      'keep_shift': 'Keep shift active',
      'reset_operator': 'Reset via Operator',
      'sign_in_btn': 'Sign In to Shift',
      'nid_notice_title': 'Operator NID Onboarding Only',
      'nid_notice_body':
          'No self-registration. Accounts are issued by a Station Operator using FAN/NID & vehicle plate.',
      'offline_dial_link': 'Offline? Open *842# Dial Simulator',
      'account_locked_title': 'Account Locked (15:00)',
      'disabled_cooldown': 'Disabled during cooldown',
      'contact_operator': 'Contact Mercato Operator',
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
      'cash_settlement': 'Cash Settlement',
      'net_driver_payout': 'NET DRIVER PAYOUT',
      'settlement_ledger': 'SETTLEMENT LEDGER',
      'cash_handover': 'Cash Handover',
      'vehicle_apr_status': 'Vehicle & APR Status',
      'compliance_blocked': 'Compliance Blocked',
      'apr_capability_slip': 'APR CAPABILITY SLIP',
      'offline_banner_title': 'Offline Mode — Cached Data',
      'reconnected_snackbar': 'Reconnected — data refreshed',
      'launch_ussd_btn': 'Launch *842# USSD Simulator',
      'ussd_simulator_title': '*842# Dial Simulator',
      'sign_out': 'Sign Out',
      'profile_title': 'Driver Profile',
    },
    'AM': {
      'app_title': 'ሳፋር አሽከርካሪ',
      'welcome_driver': 'እንኳን ደህና መጡ አሽከርካሪ',
      'mol_subtitle': 'በትራንስፖርት ሚኒስቴር የተፈቀደ ጉዞ',
      'driver_sign_in': 'የአሽከርካሪ መግቢያ',
      'temp_lock_title': 'ጊዜያዊ የደህንነት መቆለፊያ',
      'phone_label': 'የተመዘገበ ስልክ ቁጥር',
      'pin_label': 'የአሽከርካሪ ፒን / የይለፍ ቃል',
      'pin_hint': 'ባለ 6 አሃዝ ፒን ያስገቡ',
      'keep_shift': 'ፈረቃዬን ክፍት አድርግ',
      'reset_operator': 'በኦፕሬተር ቀይር',
      'sign_in_btn': 'ወደ ፈረቃ ግባ',
      'nid_notice_title': 'ምዝገባ በጣቢያ ኦፕሬተር ብቻ',
      'nid_notice_body':
          'በራስ መመዝገብ አይቻልም። መለያዎች በጣቢያ ኦፕሬተር በመታወቂያ እና በሰሌዳ ቁጥር ይሰጣሉ።',
      'offline_dial_link': 'ኢንተርኔት የለም? *842# መደወያ ይክፈቱ',
      'account_locked_title': 'መለያ ተቆልፏል (15:00)',
      'disabled_cooldown': 'በመቆለፊያ ጊዜ ተሰናክሏል',
      'contact_operator': 'የጣቢያ ኦፕሬተርን ያግኙ',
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
      'cash_settlement': 'የገንዘብ ሂሳብ ማወራረጃ',
      'net_driver_payout': 'የተጣራ የአሽከርካሪ ክፍያ',
      'settlement_ledger': 'የሂሳብ ዝርዝር',
      'cash_handover': 'የጥሬ ገንዘብ ርክክብ',
      'vehicle_apr_status': 'ተሽከርካሪ እና APR ሁኔታ',
      'compliance_blocked': 'ህጋዊ ፈቃድ ታግዷል',
      'apr_capability_slip': 'የAPR ብቃት ማረጋገጫ',
      'offline_banner_title': 'ከመስመር ውጭ — የተቀመጠ መረጃ',
      'reconnected_snackbar': 'ዳግም ተገናኝተዋል — መረጃ ተዘመነ',
      'launch_ussd_btn': '*842# USSD መሞከሪያ ክፈት',
      'ussd_simulator_title': '*842# መደወያ',
      'sign_out': 'ውጣ',
      'profile_title': 'የአሽከርካሪ መገለጫ',
    },
    'AO': {
      'app_title': 'SAFAR KONKOLAACHISAA',
      'welcome_driver': 'Baga Nagaan Deebitan',
      'mol_subtitle': 'Geejjiba Biyya Keessaa MoL To\'atamu',
      'driver_sign_in': 'Seensa Konkolaachisaa',
      'temp_lock_title': 'Cufiinsa Nageenyaa Yeroo',
      'phone_label': 'Lakkoofsa Bilbilaa Galmaa\'e',
      'pin_label': 'PIN / Jecha Darbii',
      'pin_hint': 'PIN dijiitii 6 galchi',
      'keep_shift': 'Turtii banaa godhi',
      'reset_operator': 'Karaa Opareetaraa Haaromsi',
      'sign_in_btn': 'Gara Hojiitti Seeni',
      'nid_notice_title': 'Galmeen Opareetaraan Qofa',
      'nid_notice_body':
          'Ofiin galmaa\'uun hin danda\'amu. Herregni Waraqaa Eenyummaatiin buufatatti kennama.',
      'offline_dial_link': 'Intarneetiin hin jiruu? *842# Bani',
      'account_locked_title': 'Herregni Cufameera (15:00)',
      'disabled_cooldown': 'Yeroo cufiinsaa keessatti cufame',
      'contact_operator': 'Opareetara Buufataa Quunnami',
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
      'cash_settlement': 'Herrega Maallaqaa',
      'net_driver_payout': 'KAFFALTII QULQULLUU',
      'settlement_ledger': 'TARREE HERREGAA',
      'cash_handover': 'Wal-harkaa Fuudhinsa',
      'vehicle_apr_status': 'Haala Konkolaataa & APR',
      'compliance_blocked': 'Hayyamni Cufameera',
      'apr_capability_slip': 'WARAQAA MIRKANEESSA APR',
      'offline_banner_title': 'Offline — Kuusaa Yeroo',
      'reconnected_snackbar': 'Deebi\'ee walqunname — odeeffannoon haaromfame',
      'launch_ussd_btn': 'Simulatorii *842# Bani',
      'ussd_simulator_title': 'Bilbila *842#',
      'sign_out': 'Ba\'i',
      'profile_title': 'Eenyummaa Konkolaachisaa',
    },
  };
}
