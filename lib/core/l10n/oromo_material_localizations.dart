import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Material localizations for Afaan Oromo (`om`), built on
/// [DefaultMaterialLocalizations] without relying on `intl` `om` data.
class OromoMaterialLocalizations extends DefaultMaterialLocalizations {
  const OromoMaterialLocalizations();

  static const List<String> months = <String>[
    'Amajjii',
    'Guraandhala',
    'Bitooteessa',
    'Elba',
    'Caamsa',
    'Waxabajjii',
    'Adooleessa',
    'Hagayya',
    'Fuulbana',
    'Onkololeessa',
    'Sadaasa',
    'Muddee',
  ];

  static const List<String> shortMonths = <String>[
    'Ama',
    'Gur',
    'Bit',
    'Elb',
    'Caa',
    'Wax',
    'Ado',
    'Hag',
    'Fuu',
    'Onk',
    'Sad',
    'Mud',
  ];

  static const List<String> weekdays = <String>[
    'Dilbata',
    'Wiixata',
    'Kibxata',
    'Roobii',
    'Kamisa',
    'Jimaata',
    'Sanbata',
  ];

  static const List<String> shortWeekdays = <String>[
    'Dil',
    'Wii',
    'Kib',
    'Roo',
    'Kam',
    'Jim',
    'San',
  ];

  static const List<String> _narrowWeekdays = <String>[
    'D',
    'W',
    'K',
    'R',
    'K',
    'J',
    'S',
  ];

  @override
  int get firstDayOfWeekIndex => 0;

  @override
  List<String> get narrowWeekdays => _narrowWeekdays;

  @override
  String formatYear(DateTime date) => date.year.toString();

  @override
  String formatMediumDate(DateTime date) {
    final dayName = shortWeekdays[date.weekday % 7];
    final monthName = shortMonths[date.month - 1];
    return '$dayName, $monthName ${date.day}';
  }

  @override
  String formatFullDate(DateTime date) {
    final dayName = weekdays[date.weekday % 7];
    final monthName = months[date.month - 1];
    return '$dayName, $monthName ${date.day}, ${date.year}';
  }

  @override
  String formatMonthYear(DateTime date) =>
      '${months[date.month - 1]} ${date.year}';

  @override
  String formatShortDate(DateTime date) =>
      '${shortMonths[date.month - 1]} ${date.day}, ${date.year}';

  @override
  String formatShortMonthDay(DateTime date) =>
      '${shortMonths[date.month - 1]} ${date.day}';

  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) =>
      TimeOfDayFormat.HH_colon_mm;

  @override
  String formatHour(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) =>
      super.formatHour(timeOfDay, alwaysUse24HourFormat: true);

  @override
  String formatTimeOfDay(
    TimeOfDay timeOfDay, {
    bool alwaysUse24HourFormat = false,
  }) =>
      super.formatTimeOfDay(timeOfDay, alwaysUse24HourFormat: true);

  @override
  String get openAppDrawerTooltip => 'Baafata bani';

  @override
  String get backButtonTooltip => 'Deebi\'i';

  @override
  String get closeButtonTooltip => 'Cufi';

  @override
  String get deleteButtonTooltip => 'Haqi';

  @override
  String get nextMonthTooltip => 'Ji\'a itti aanu';

  @override
  String get previousMonthTooltip => 'Ji\'a darbe';

  @override
  String get moreButtonTooltip => 'Dabalata';

  @override
  String get dialogLabel => 'Qaaqa';

  @override
  String get alertDialogLabel => 'Beeksisa';

  @override
  String get modalBarrierDismissLabel => 'Cufi';

  @override
  String get okButtonLabel => 'Tole';

  @override
  String get cancelButtonLabel => 'Haqi';

  @override
  String get closeButtonLabel => 'Cufi';

  @override
  String get continueButtonLabel => 'Itti fufi';

  @override
  String get copyButtonLabel => 'Garagalchi';

  @override
  String get cutButtonLabel => 'Muri';

  @override
  String get pasteButtonLabel => 'Maxxansi';

  @override
  String get selectAllButtonLabel => 'Hunda filadhu';

  @override
  String get searchFieldLabel => 'Barbaadi';

  @override
  String get dateInputLabel => 'Guyyaa galchi';

  @override
  String get datePickerHelpText => 'Guyyaa filadhu';

  @override
  String get calendarModeButtonLabel => 'Gara kaaleendariitti jijjiiri';

  @override
  String get inputDateModeButtonLabel => 'Gara barreessuutti jijjiiri';

  @override
  String get invalidDateFormatLabel => 'Akkaataa sirrii miti.';

  @override
  String get invalidDateRangeLabel => 'Daangaa ala.';

  @override
  String get dateOutOfRangeLabel => 'Daangaa ala.';

  @override
  String get unspecifiedDate => 'Guyyaa';

  @override
  String get unspecifiedDateRange => 'Daangaa guyyaa';

  @override
  String get dateRangeStartLabel => 'Guyyaa jalqabaa';

  @override
  String get dateRangeEndLabel => 'Guyyaa dhumaa';

  @override
  String get dateRangePickerHelpText => 'Daangaa filadhu';

  @override
  String get saveButtonLabel => 'Olkaa\'i';

  @override
  String get selectYearSemanticsLabel => 'Waggaa filadhu';

  @override
  String get timePickerDialHelpText => 'Sa\'aatii filadhu';

  @override
  String get timePickerInputHelpText => 'Sa\'aatii galchi';

  @override
  String get timePickerHourLabel => 'Sa\'aatii';

  @override
  String get timePickerMinuteLabel => 'Daqiiqaa';

  @override
  String get timePickerHourModeAnnouncement => 'Sa\'aatii filadhu';

  @override
  String get timePickerMinuteModeAnnouncement => 'Daqiiqaa filadhu';

  @override
  String get invalidTimeLabel => 'Sa\'aatii sirrii galchi';

  @override
  String get dialModeButtonLabel => 'Gara sa\'aatii naannootti jijjiiri';

  @override
  String get inputTimeModeButtonLabel => 'Gara barreessuutti jijjiiri';

  @override
  String get anteMeridiemAbbreviation => 'WD';

  @override
  String get postMeridiemAbbreviation => 'WB';
}

/// Widgets localizations for Afaan Oromo (`om`).
class OromoWidgetsLocalizations extends DefaultWidgetsLocalizations {
  const OromoWidgetsLocalizations();

  @override
  TextDirection get textDirection => TextDirection.ltr;

  @override
  String get reorderItemUp => 'Ol siqsi';

  @override
  String get reorderItemDown => 'Gadi siqsi';

  @override
  String get reorderItemLeft => 'Bitaatti siqsi';

  @override
  String get reorderItemRight => 'Mirgaatti siqsi';

  @override
  String get reorderItemToStart => 'Jalqabatti siqsi';

  @override
  String get reorderItemToEnd => 'Dhumatti siqsi';

  @override
  String get copyButtonLabel => 'Garagalchi';

  @override
  String get cutButtonLabel => 'Muri';

  @override
  String get pasteButtonLabel => 'Maxxansi';

  @override
  String get selectAllButtonLabel => 'Hunda filadhu';
}

/// Cupertino localizations for Afaan Oromo (`om`).
class OromoCupertinoLocalizations extends DefaultCupertinoLocalizations {
  const OromoCupertinoLocalizations();

  @override
  DatePickerDateOrder get datePickerDateOrder => DatePickerDateOrder.dmy;

  @override
  String get alertDialogLabel => 'Beeksisa';

  @override
  String get copyButtonLabel => 'Garagalchi';

  @override
  String get cutButtonLabel => 'Muri';

  @override
  String get pasteButtonLabel => 'Maxxansi';

  @override
  String get selectAllButtonLabel => 'Hunda filadhu';

  @override
  String get modalBarrierDismissLabel => 'Cufi';

  @override
  String get todayLabel => 'Har\'a';

  @override
  String get searchTextFieldPlaceholderLabel => 'Barbaadi';

  @override
  String datePickerMonth(int monthIndex) =>
      OromoMaterialLocalizations.months[(monthIndex - 1).clamp(0, 11)];

  @override
  String datePickerDayOfMonth(int dayIndex, [int? weekDay]) => weekDay != null
      ? '${OromoMaterialLocalizations.shortWeekdays[weekDay % 7]} $dayIndex'
      : dayIndex.toString();

  @override
  String datePickerHour(int hour) => hour.toString();

  @override
  String datePickerHourSemanticsLabel(int hour) => '$hour sa\'aatii';

  @override
  String datePickerMinute(int minute) => minute.toString().padLeft(2, '0');

  @override
  String datePickerMinuteSemanticsLabel(int minute) => '$minute daqiiqaa';

  @override
  String datePickerMediumDate(DateTime date) {
    final dayName = OromoMaterialLocalizations.shortWeekdays[date.weekday % 7];
    final monthName = OromoMaterialLocalizations.shortMonths[date.month - 1];
    return '$dayName $monthName ${date.day}';
  }

  @override
  String datePickerYear(int yearIndex) => yearIndex.toString();

  @override
  String get anteMeridiemAbbreviation => 'WD';

  @override
  String get postMeridiemAbbreviation => 'WB';

  @override
  String get backButtonLabel => 'Deebi\'i';

  @override
  String get cancelButtonLabel => 'Haqi';

  @override
  String tabSemanticsLabel({required int tabIndex, required int tabCount}) =>
      'Caayaa ${tabIndex + 1} / $tabCount';
}

class OromoMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const OromoMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'om';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const OromoMaterialLocalizations(),
      );

  @override
  bool shouldReload(OromoMaterialLocalizationsDelegate old) => false;
}

class OromoWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const OromoWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'om';

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture<WidgetsLocalizations>(
        const OromoWidgetsLocalizations(),
      );

  @override
  bool shouldReload(OromoWidgetsLocalizationsDelegate old) => false;
}

class OromoCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const OromoCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'om';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(
        const OromoCupertinoLocalizations(),
      );

  @override
  bool shouldReload(OromoCupertinoLocalizationsDelegate old) => false;
}
