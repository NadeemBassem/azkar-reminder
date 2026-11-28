import 'package:adhan_dart/adhan_dart.dart';

class DayPrayers {
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha;
  const DayPrayers(this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha);

  List<MapEntry<String, DateTime>> get all => [
        MapEntry('fajr', fajr),
        MapEntry('sunrise', sunrise),
        MapEntry('dhuhr', dhuhr),
        MapEntry('asr', asr),
        MapEntry('maghrib', maghrib),
        MapEntry('isha', isha),
      ];
}

const prayerNames = {
  'fajr': 'الفجر',
  'sunrise': 'الشروق',
  'dhuhr': 'الظهر',
  'asr': 'العصر',
  'maghrib': 'المغرب',
  'isha': 'العشاء',
};

/// Prayer times calculated on the phone with the Egyptian General Authority
/// of Survey method. No internet needed.
DayPrayers prayersFor(DateTime day, double lat, double lon) {
  final params = CalculationMethodParameters.egyptian();
  final pt = PrayerTimes(
    date: DateTime(day.year, day.month, day.day),
    coordinates: Coordinates(lat, lon),
    calculationParameters: params,
  );
  return DayPrayers(
    pt.fajr.toLocal(),
    pt.sunrise.toLocal(),
    pt.dhuhr.toLocal(),
    pt.asr.toLocal(),
    pt.maghrib.toLocal(),
    pt.isha.toLocal(),
  );
}
