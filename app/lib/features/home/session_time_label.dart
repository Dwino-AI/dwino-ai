import 'package:dwino_ai/features/home/session_list_logic.dart';
import 'package:dwino_ai/generated/i18n/translations.g.dart';
import 'package:intl/intl.dart';

/// "Today 14:05", "Yesterday 09:30" or "Nov 3, 2026", in the selected locale and the device's time zone.
String formatSessionTime(DateTime time, DateTime now, Translations t, String locale) {
  String hm() {
    try {
      return DateFormat.jm(locale).format(time.toLocal());
    } catch (_) {
      return DateFormat.Hm().format(time.toLocal());
    }
  }

  switch (dayLabelOf(time, now)) {
    case DayLabel.today:
      return t.home.today(time: hm());
    case DayLabel.yesterday:
      return t.home.yesterday(time: hm());
    case DayLabel.other:
      try {
        return DateFormat.yMMMd(locale).format(time.toLocal());
      } catch (_) {
        return DateFormat.yMd().format(time.toLocal());
      }
  }
}
