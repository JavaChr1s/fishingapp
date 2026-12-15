import 'package:intl/intl.dart';

class Fmt {
  static final _date = DateFormat('dd.MM.yyyy', 'de_DE');
  static final _dateShort = DateFormat('d. MMM', 'de_DE');
  static final _dayLong = DateFormat('EEEE, d. MMMM', 'de_DE');
  static final _weekdayShort = DateFormat('EE', 'de_DE');
  static final _time = DateFormat('HH:mm', 'de_DE');
  static final _monthYear = DateFormat('MMMM yyyy', 'de_DE');

  static String date(DateTime d) => _date.format(d);
  static String dateShort(DateTime d) => _dateShort.format(d);
  static String dayLong(DateTime d) => _dayLong.format(d);
  static String weekdayShort(DateTime d) => _weekdayShort.format(d);
  static String time(DateTime? d) => d == null ? '–' : _time.format(d);
  static String dateTime(DateTime d) => '${date(d)}, ${time(d)}';
  static String monthYear(DateTime d) => _monthYear.format(d);

  static String cm(double? v) {
    if (v == null) return '–';
    return '${_num(v)} cm';
  }

  static String weight(double? grams) {
    if (grams == null) return '–';
    if (grams >= 1000) return '${(grams / 1000).toStringAsFixed(grams >= 10000 ? 1 : 2).replaceAll('.', ',')} kg';
    return '${grams.round()} g';
  }

  static String _num(double v) =>
      (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)).replaceAll('.', ',');

  static String number(double v, {int digits = 1}) => v.toStringAsFixed(digits).replaceAll('.', ',');

  static String relativeDays(int days) {
    if (days == 0) return 'heute';
    if (days == 1) return 'morgen';
    if (days == -1) return 'gestern';
    if (days > 0) return 'in $days Tagen';
    return 'vor ${-days} Tagen';
  }

  static String greeting(DateTime now) {
    final h = now.hour;
    if (h < 5) return 'Gute Nacht';
    if (h < 11) return 'Guten Morgen';
    if (h < 17) return 'Petri Heil';
    if (h < 22) return 'Guten Abend';
    return 'Gute Nacht';
  }

  static const months = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];
}
