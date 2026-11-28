import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'util.dart';

class Dhikr {
  final String text;
  final int count;
  final String reference;
  const Dhikr(this.text, this.count, this.reference);
}

class AzkarCategory {
  final int index;
  final String title;
  final String searchKey;
  final List<Dhikr> items;
  AzkarCategory(this.index, this.title, this.items) : searchKey = stripDiacritics(title);
}

/// Category numbers in the Hisn al-Muslim file used for the scheduled reminders.
const morningCategory = 26; // أذكار الصباح
const eveningCategory = 27; // أذكار المساء

class AzkarRepo {
  final List<AzkarCategory> categories;
  AzkarRepo(this.categories);

  static Future<AzkarRepo> load() async {
    final raw = await rootBundle.loadString('assets/data/hisn.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final cats = <AzkarCategory>[];
    var i = 0;
    for (final e in map.entries) {
      final list = (e.value['Adhkar'] as List)
          .map((d) => Dhikr(
                (d['Text'] as String).trim(),
                (d['Count'] is int) ? d['Count'] as int : int.tryParse('${d['Count']}') ?? 1,
                ((d['Reference'] ?? '') as String).trim(),
              ))
          .toList();
      cats.add(AzkarCategory(i, e.key.trim(), list));
      i++;
    }
    return AzkarRepo(cats);
  }
}

/// Favorites, the position the user stopped at, and counters. Saved on the phone.
class AzkarStore extends ChangeNotifier {
  final SharedPreferences _p;
  AzkarStore._(this._p);
  static Future<AzkarStore> load() async => AzkarStore._(await SharedPreferences.getInstance());

  Set<int> get favCats => (_p.getStringList('favCats') ?? []).map(int.parse).toSet();
  Set<String> get favItems => (_p.getStringList('favItems') ?? []).toSet();

  bool isFavCat(int c) => favCats.contains(c);
  bool isFavItem(int c, int i) => favItems.contains('$c:$i');

  void toggleCat(int c) {
    final s = favCats;
    s.contains(c) ? s.remove(c) : s.add(c);
    _p.setStringList('favCats', s.map((e) => '$e').toList());
    notifyListeners();
  }

  void toggleItem(int c, int i) {
    final s = favItems;
    s.contains('$c:$i') ? s.remove('$c:$i') : s.add('$c:$i');
    _p.setStringList('favItems', s.toList());
    notifyListeners();
  }

  int position(int c) => _p.getInt('pos_$c') ?? 0;
  void setPosition(int c, int i) {
    _p.setInt('pos_$c', i);
    notifyListeners();
  }

  int counter(int c, int i) => _p.getInt('cnt_${c}_$i') ?? 0;
  void setCounter(int c, int i, int v) {
    _p.setInt('cnt_${c}_$i', v);
    notifyListeners();
  }

  bool hasProgress(int c) => position(c) > 0 || (_p.getKeys().any((k) => k.startsWith('cnt_${c}_') && (_p.getInt(k) ?? 0) > 0));

  void reset(int c) {
    _p.remove('pos_$c');
    for (final k in _p.getKeys().where((k) => k.startsWith('cnt_${c}_')).toList()) {
      _p.remove(k);
    }
    notifyListeners();
  }
}
