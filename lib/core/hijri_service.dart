import 'package:hijri/hijri_calendar.dart';
import 'util.dart';

const hijriMonths = [
  'المحرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

class HijriDay {
  final int year, month, day;
  const HijriDay(this.year, this.month, this.day);
  String get monthName => hijriMonths[month - 1];
  String get text => '${ar(day)} $monthName ${ar(year)} هـ';
}

/// Hijri date for a Gregorian date. [offset] moves the Hijri date by whole
/// days (to follow the Dar al-Ifta moon sighting when it differs).
HijriDay hijriFor(DateTime d, int offset) {
  final x = addDays(d, offset);
  final h = HijriCalendar.fromDate(x);
  return HijriDay(h.hYear, h.hMonth, h.hDay);
}

class Occasion {
  final int month, day;
  final String title;
  const Occasion(this.month, this.day, this.title);
}

const occasions = <Occasion>[
  Occasion(1, 1, 'رأس السنة الهجرية'),
  Occasion(1, 9, 'تاسوعاء وعاشوراء: صيام التاسع والعاشر من المحرم'),
  Occasion(3, 12, 'ذكرى المولد النبوي الشريف'),
  Occasion(7, 27, 'ذكرى الإسراء والمعراج'),
  Occasion(9, 1, 'أول رمضان المبارك'),
  Occasion(9, 21, 'بداية العشر الأواخر من رمضان'),
  Occasion(10, 1, 'عيد الفطر المبارك'),
  Occasion(10, 2, 'ستة أيام من شوال: وقت الصيام'),
  Occasion(12, 1, 'بداية العشر الأوائل من ذي الحجة'),
  Occasion(12, 9, 'يوم عرفة'),
  Occasion(12, 10, 'عيد الأضحى المبارك'),
];

const whiteDaysTitle = 'الأيام البيض: صيام الثالث عشر والرابع عشر والخامس عشر';

class OccasionHit {
  final DateTime date; // Gregorian day of the occasion
  final String title;
  final bool isWhiteDays;
  const OccasionHit(this.date, this.title, this.isWhiteDays);
}

/// Occasions starting on days from [from] (inclusive) over the next [days] days.
List<OccasionHit> upcomingOccasions(DateTime from, int days, int offset,
    {bool whiteDays = true}) {
  final out = <OccasionHit>[];
  for (var i = 0; i < days; i++) {
    final g = addDays(dayOnly(from), i);
    final h = hijriFor(g, offset);
    for (final o in occasions) {
      if (o.month == h.month && o.day == h.day) {
        out.add(OccasionHit(g, o.title, false));
      }
    }
    // Fasting on 13 Dhul Hijja is not allowed (days of tashreeq), skip it.
    if (whiteDays && h.day == 13 && h.month != 12) {
      out.add(OccasionHit(g, whiteDaysTitle, true));
    }
  }
  return out;
}
