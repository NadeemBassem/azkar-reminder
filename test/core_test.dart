import 'dart:convert';
import 'dart:io';
import 'package:azkar_reminder/core/hijri_service.dart';
import 'package:azkar_reminder/core/util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hijri conversion and offset', () {
    final d = DateTime(2027, 2, 8);
    expect(hijriFor(d, 0).month, 9);
    expect(hijriFor(d, 0).day, 1);
    expect(hijriFor(d, 1).day, 2);
    expect(hijriFor(d, -1).month, 8);
  });

  test('occasions include Arafa and Ramadan', () {
    final o = upcomingOccasions(DateTime(2026, 11, 28), 400, 0);
    expect(o.any((e) => e.title.contains('عرفة')), true);
    expect(o.any((e) => e.title.contains('رمضان')), true);
  });

  test('Arabic digits and time', () {
    expect(ar(2026), '٢٠٢٦');
    expect(fmtTime(6 * 60 + 5), '٦:٠٥ ص');
    expect(fmtTime(17 * 60), '٥:٠٠ م');
  });

  test('azkar dataset has morning and evening', () {
    final m = jsonDecode(File('assets/data/hisn.json').readAsStringSync()) as Map;
    final k = m.keys.toList();
    expect(stripDiacritics(k[26]), contains('الصباح'));
    expect(stripDiacritics(k[27]), contains('المساء'));
  });
}
