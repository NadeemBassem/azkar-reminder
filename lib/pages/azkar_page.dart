import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../core/azkar_repo.dart';
import '../core/util.dart';
import '../main.dart';
import '../theme.dart';

class AzkarPage extends StatefulWidget {
  const AzkarPage({super.key});
  @override
  State<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends State<AzkarPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        const SizedBox(height: 12),
        const Text('أذكاري', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kForeground)),
        const TabBar(
          tabs: [Tab(text: 'كل الأذكار'), Tab(text: 'المفضلة')],
          labelStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, fontFamily: kFontSans),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => TabBarView(children: [_all(), _favs()]),
          ),
        ),
      ]),
    );
  }

  Widget _all() {
    final q = stripDiacritics(_q.trim());
    final cats = repo.categories.where((c) => q.isEmpty || c.searchKey.contains(q)).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        child: TextField(
          onChanged: (v) => setState(() => _q = v),
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: 'ابحث عن ذكر أو دعاء',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 20),
          itemCount: cats.length,
          itemBuilder: (_, i) => _catTile(cats[i]),
        ),
      ),
    ]);
  }

  Widget _catTile(AzkarCategory c) {
    final fav = store.isFavCat(c.index);
    final pos = store.position(c.index);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(c.title, style: const TextStyle(fontFamily: kFontNaskh, fontSize: 22, fontWeight: FontWeight.bold)),
        subtitle: Text(
          store.hasProgress(c.index)
              ? 'وقفت عند ${ar(pos + 1)} من ${ar(c.items.length)}'
              : '${ar(c.items.length)} ${c.items.length > 2 && c.items.length < 11 ? 'أذكار' : 'ذكر'}',
          style: TextStyle(fontSize: 15, color: store.hasProgress(c.index) ? kAccent : kMutedText),
        ),
        trailing: IconButton(
          tooltip: fav ? 'شيل من المفضلة' : 'ضيف للمفضلة',
          iconSize: 30,
          icon: Icon(fav ? Icons.star : Icons.star_border, color: fav ? kAccent : kMutedText),
          onPressed: () => store.toggleCat(c.index),
        ),
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AzkarDetailPage(category: c))),
      ),
    );
  }

  Widget _favs() {
    final cats = store.favCats.toList()..sort();
    final items = store.favItems.map((k) {
      final p = k.split(':');
      return (int.parse(p[0]), int.parse(p[1]));
    }).where((t) => t.$1 < repo.categories.length && t.$2 < repo.categories[t.$1].items.length).toList()
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    if (cats.isEmpty && items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text('لسه مفيش مفضلة.\nاضغط على النجمة جنب أي قسم أو ذكر عشان يظهر هنا.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.6)),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.only(top: 8, bottom: 20), children: [
      for (final c in cats) _catTile(repo.categories[c]),
      for (final t in items)
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            title: Text(repo.categories[t.$1].items[t.$2].text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: kFontNaskh, fontSize: 21, height: 1.8)),
            subtitle: Text(repo.categories[t.$1].title, style: const TextStyle(fontSize: 15)),
            trailing: IconButton(
              tooltip: 'شيل من المفضلة',
              icon: const Icon(Icons.star, color: kAccent),
              onPressed: () => store.toggleItem(t.$1, t.$2),
            ),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AzkarDetailPage(category: repo.categories[t.$1], startAt: t.$2))),
          ),
        ),
    ]);
  }
}

class AzkarDetailPage extends StatefulWidget {
  final AzkarCategory category;
  final int? startAt;
  const AzkarDetailPage({super.key, required this.category, this.startAt});
  @override
  State<AzkarDetailPage> createState() => _AzkarDetailPageState();
}

class _AzkarDetailPageState extends State<AzkarDetailPage> {
  late final PageController _pc;
  late int _page;

  AzkarCategory get c => widget.category;

  @override
  void initState() {
    super.initState();
    _page = (widget.startAt ?? store.position(c.index)).clamp(0, c.items.length - 1);
    _pc = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _tap(int i) {
    final d = c.items[i];
    final cur = store.counter(c.index, i);
    if (cur >= d.count) return;
    final n = cur + 1;
    store.setCounter(c.index, i, n);
    if (n >= d.count) {
      HapticFeedback.mediumImpact();
      if (i < c.items.length - 1) {
        Future.delayed(const Duration(milliseconds: 450), () {
          if (mounted && _page == i) {
            _pc.nextPage(duration: motion(context, const Duration(milliseconds: 350)), curve: Curves.easeOut);
          }
        });
      }
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(c.title, style: const TextStyle(fontFamily: kFontNaskh, fontSize: 20, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'ابدأ من جديد',
            icon: const Icon(Icons.restart_alt),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('البدء من جديد؟'),
                  content: const Text('هتتصفر العدادات ويرجع القسم للذكر الأول.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لأ')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('أيوه')),
                  ],
                ),
              );
              if (ok == true) {
                store.reset(c.index);
                _pc.jumpToPage(0);
                setState(() => _page = 0);
              }
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(children: [
              Text('${ar(_page + 1)} من ${ar(c.items.length)}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: kForeground)),
              const SizedBox(width: 12),
              Expanded(
                child: LinearProgressIndicator(
                  value: (_page + 1) / c.items.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: kPrimary.withValues(alpha: 0.12),
                ),
              ),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: c.items.length,
              onPageChanged: (v) {
                setState(() => _page = v);
                store.setPosition(c.index, v);
              },
              itemBuilder: (_, i) => _card(i),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _card(int i) {
    final d = c.items[i];
    final cur = store.counter(c.index, i);
    final done = cur >= d.count;
    final fav = store.isFavItem(c.index, i);
    return Column(children: [
      Expanded(
        child: Card(
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  tooltip: fav ? 'شيل من المفضلة' : 'ضيف للمفضلة',
                  iconSize: 30,
                  icon: Icon(fav ? Icons.star : Icons.star_border, color: fav ? kAccent : kMutedText),
                  onPressed: () => store.toggleItem(c.index, i),
                ),
              ),
              Text(d.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: kFontNaskh, fontSize: 27, height: 2.0)),
              if (d.reference.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(d.reference,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: kMutedText, height: 1.5)),
              ],
            ]),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Row(children: [
          IconButton.outlined(
            tooltip: 'الذكر اللي قبله',
            iconSize: 28,
            onPressed: i > 0
                ? () => _pc.previousPage(duration: motion(context, const Duration(milliseconds: 300)), curve: Curves.easeOut)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 72,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: done ? Colors.green.shade700 : kPrimary,
                ),
                onPressed: () => _tap(i),
                child: AnimatedSwitcher(
                  duration: motion(context, const Duration(milliseconds: 200)),
                  child: Text(
                    done
                        ? 'تم ✓'
                        : d.count == 1
                            ? 'اضغط عند الانتهاء'
                            : '${ar(cur)} / ${ar(d.count)}',
                    key: ValueKey(cur),
                    style: const TextStyle(fontSize: 24),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.outlined(
            tooltip: 'الذكر اللي بعده',
            iconSize: 28,
            onPressed: i < c.items.length - 1
                ? () => _pc.nextPage(duration: motion(context, const Duration(milliseconds: 300)), curve: Curves.easeOut)
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
        ]),
      ),
    ]);
  }
}
