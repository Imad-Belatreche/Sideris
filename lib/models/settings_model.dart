import 'package:equatable/equatable.dart';
import 'package:sideris/models/notification_rule/notification_rule_model.dart';
import 'package:sideris/themes/day_light_theme.dart';
import 'package:sideris/themes/night_blue_theme.dart';

enum UiLanguage {
  english(value: 'en', label: 'English'),
  arabic(value: 'ar', label: 'العربية'),
  french(value: 'fr', label: 'Français');

  final String value;
  final String label;

  static UiLanguage? fromString(String? name) {
    if (name == null) return null;
    for (var lang in UiLanguage.values) {
      if (lang.value == name) return lang;
    }

    return null;
  }

  const UiLanguage({required this.value, required this.label});
}

enum ApplicationTheme {
  //TODO: Add new themes here
  nightBlue(NightBlueTheme),
  dayLight(DayLightTheme);

  final Type theme;

  static ApplicationTheme? fromString(String? name) {
    if (name == null) return null;
    try {
      return ApplicationTheme.values.byName(name);
    } on ArgumentError {
      return null;
    }
  }

  const ApplicationTheme(this.theme);
}

//TODO: Add time settings later too.
class SettingsModel extends Equatable {
  final ApplicationTheme theme;
  final UiLanguage uiLanguage;
  final String defaultTitle;
  final String defaultDescription;
  final RepetitionType repetitionType;
  final RecurrenceType recurrenceType;

  final ScheduleUnit scheduleUnit;

  final DurationOption durationOption;
  final ColorTag? colorTag;
  final bool bypassDND;

  const SettingsModel({
    required this.theme,
    required this.uiLanguage,
    required this.defaultTitle,
    required this.defaultDescription,
    required this.repetitionType,
    required this.recurrenceType,
    required this.colorTag,
    required this.bypassDND,
    required this.scheduleUnit,
    required this.durationOption,
  });

  factory SettingsModel.initial() {
    return const SettingsModel(
      theme: ApplicationTheme.nightBlue,
      uiLanguage: UiLanguage.english,
      defaultTitle: "Remind me",
      defaultDescription: "",
      repetitionType: RepetitionType.oneTime,
      recurrenceType: RecurrenceType.specific,
      colorTag: null,
      bypassDND: false,
      scheduleUnit: ScheduleUnit.daily,
      durationOption: DurationOption.forever,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "theme": theme.name,
      "uiLanguage": uiLanguage.value,
      "defaultTitle": defaultTitle,
      "defaultDescription": defaultDescription,
      "repetitionType": repetitionType.name,
      "recurrenceType": recurrenceType.name,
      "scheduleUnit": scheduleUnit.name,

      "colorTag": colorTag?.name ?? "none",
      "bypassDND": bypassDND,
      "durationOption": durationOption.name,
    };
  }

  factory SettingsModel.fromMap(Map<String, dynamic> map) {
    final defaultSettings = SettingsModel.initial();

    return SettingsModel(
      theme: ApplicationTheme.fromString(map["theme"]) ?? defaultSettings.theme,
      uiLanguage:
          UiLanguage.fromString(map["uiLanguage"]) ??
          defaultSettings.uiLanguage,
      defaultTitle: map["defaultTitle"] ?? defaultSettings.defaultTitle,
      defaultDescription:
          map["defaultDescription"] ?? defaultSettings.defaultDescription,
      repetitionType:
          RepetitionType.fromString(map["repetitionType"]) ??
          defaultSettings.repetitionType,
      recurrenceType:
          RecurrenceType.fromString(map["recurrenceType"]) ??
          defaultSettings.recurrenceType,
      scheduleUnit:
          ScheduleUnit.fromString(map["scheduleUnit"]) ??
          defaultSettings.scheduleUnit,

      durationOption:
          DurationOption.fromString(map["durationOption"]) ??
          defaultSettings.durationOption,
      colorTag:
          ColorTag.fromString(map["colorTag"]) ?? defaultSettings.colorTag,
      bypassDND: map["bypassDND"] ?? defaultSettings.bypassDND,
    );
  }

  @override
  List<Object?> get props => [
    theme,
    uiLanguage,
    defaultTitle,
    defaultDescription,
    repetitionType,
    recurrenceType,
    colorTag,
    bypassDND,
    scheduleUnit,
    durationOption,
  ];

  @override
  bool get stringify => true;
}
