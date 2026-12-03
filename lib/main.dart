import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';

void main() => runApp(const App());

dynamic _dec(String s) => jsonDecode(s);

Future<dynamic> cachedJson(String name, String url) async {
  final dir = await getApplicationSupportDirectory();
  final f = File('${dir.path}/$name');
  if (await f.exists()) {
    try {
      return await compute(_dec, await f.readAsString());
    } catch (_) {
      await f.delete();
    }
  }
  final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 90));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  final body = utf8.decode(r.bodyBytes);
  final parsed = await compute(_dec, body);
  await f.writeAsString(body);
  return parsed;
}

final _tashkeel = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
String strip(String s) =>
    s.replaceAll(_tashkeel, '').replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

String arNum(int n) => n.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join();

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        title: 'أذكار المسلم',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF0B6E4F)),
        darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: const Color(0xFF0B6E4F)),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) build;
  const Loader({super.key, required this.load, required this.build});
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> f = widget.load();
  @override
  Widget build(BuildContext c) => FutureBuilder<T>(
        future: f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 12), Text('جارٍ التحميل...')]));
          }
          if (s.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.wifi_off, size: 48),
                  const SizedBox(height: 12),
                  const Text('تعذّر التحميل. تأكد من اتصالك بالإنترنت (يحتاج التحميل الأول فقط، وبعده يعمل بدون إنترنت).', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => setState(() => f = widget.load()), child: const Text('إعادة المحاولة')),
                ]),
              ),
            );
          }
          return widget.build(c, s.data as T);
        },
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0;
  @override
  Widget build(BuildContext c) {
    final pages = <Widget>[const AdhkarTab(), const TasbihTab(), const QuranTab(), const HadithTab(), const PrayerTab()];
    return Scaffold(
      body: pages[i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.auto_stories), label: 'الأذكار'),
          NavigationDestination(icon: Icon(Icons.touch_app), label: 'التسبيح'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
          NavigationDestination(icon: Icon(Icons.format_quote), label: 'الأحاديث'),
          NavigationDestination(icon: Icon(Icons.access_time), label: 'المواقيت'),
        ],
      ),
    );
  }
}

// ---------- الأذكار ----------
class AdhkarTab extends StatelessWidget {
  const AdhkarTab({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('أذكار المسلم')),
        body: ListView(children: [
          for (final e in adhkar.entries)
            ListTile(
              leading: const Icon(Icons.favorite_border),
              title: Text(e.key),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => DhikrList(e.key, e.value))),
            ),
        ]),
      );
}

class DhikrList extends StatelessWidget {
  final String title;
  final List<Dhikr> items;
  const DhikrList(this.title, this.items, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView.builder(padding: const EdgeInsets.all(8), itemCount: items.length, itemBuilder: (_, i) => DhikrCard(items[i])),
      );
}

class DhikrCard extends StatefulWidget {
  final Dhikr d;
  const DhikrCard(this.d, {super.key});
  @override
  State<DhikrCard> createState() => _DhikrCardState();
}

class _DhikrCardState extends State<DhikrCard> {
  late int left = widget.d.c;
  @override
  Widget build(BuildContext c) {
    final d = widget.d;
    return Card(
      child: InkWell(
        onTap: left > 0
            ? () {
                HapticFeedback.selectionClick();
                setState(() => left--);
                if (left == 0) HapticFeedback.heavyImpact();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            if (d.n != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(d.n!, style: TextStyle(color: Theme.of(c).colorScheme.primary))),
            Text(d.t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, height: 2)),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Chip(label: Text(left == 0 ? 'تم ✓' : 'المتبقي: $left من ${d.c}')),
              IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() => left = d.c)),
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: d.t));
                  ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تم النسخ'), duration: Duration(seconds: 1)));
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ---------- التسبيح ----------
class TasbihTab extends StatefulWidget {
  const TasbihTab({super.key});
  @override
  State<TasbihTab> createState() => _TasbihState();
}

class _TasbihState extends State<TasbihTab> {
  int i = 0, count = 0, target = 33;
  SharedPreferences? p;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((x) {
      p = x;
      if (mounted) setState(() => count = x.getInt('tc0') ?? 0);
    });
  }

  void tap() {
    setState(() => count++);
    p?.setInt('tc$i', count);
    if (target > 0 && count % target == 0) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('التسبيح والتهليل والاستغفار')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          DropdownButton<int>(
            isExpanded: true,
            value: i,
            items: [for (var k = 0; k < tasbihPhrases.length; k++) DropdownMenuItem(value: k, child: Text(tasbihPhrases[k], overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() {
              i = v!;
              count = p?.getInt('tc$i') ?? 0;
            }),
          ),
          const SizedBox(height: 12),
          Text(tasbihPhrases[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, height: 1.8)),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [ButtonSegment(value: 33, label: Text('٣٣')), ButtonSegment(value: 100, label: Text('١٠٠')), ButtonSegment(value: 0, label: Text('مفتوح'))],
            selected: {target},
            onSelectionChanged: (s) => setState(() => target = s.first),
          ),
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: tap,
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox(width: 240, height: 240, child: CircularProgressIndicator(value: target > 0 ? (count % target) / target : 0, strokeWidth: 10)),
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primaryContainer),
                      alignment: Alignment.center,
                      child: Text('$count', style: TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (target > 0) Text('الدورات المكتملة: ${count ~/ target}'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              setState(() => count = 0);
              p?.setInt('tc$i', 0);
            },
            icon: const Icon(Icons.refresh),
            label: const Text('تصفير العداد'),
          ),
        ]),
      ),
    );
  }
}

// ---------- القرآن ----------
class QuranTab extends StatefulWidget {
  const QuranTab({super.key});
  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  String q = '';
  @override
  Widget build(BuildContext c) {
    final nq = strip(q);
    final idx = [for (var k = 0; k < surahs.length; k++) if (q.isEmpty || strip(surahs[k]).contains(nq) || '${k + 1}' == q) k];
    return Scaffold(
      appBar: AppBar(title: const Text('القرآن الكريم')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث عن سورة', border: OutlineInputBorder()), onChanged: (v) => setState(() => q = v)),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: idx.length,
            itemBuilder: (_, k) {
              final n = idx[k];
              return ListTile(
                leading: CircleAvatar(child: Text('${n + 1}')),
                title: Text('سورة ${surahs[n]}'),
                onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => SurahPage(n + 1))),
              );
            },
          ),
        ),
      ]),
    );
  }
}

final _tj = RegExp(r'\[([a-z])(?::\d+)?\[([^\]]*)\]');
const tjColors = <String, int>{
  'h': 0xFF9E9E9E, 's': 0xFF9E9E9E, 'l': 0xFF9E9E9E,
  'n': 0xFFFB8C00, 'p': 0xFFFB8C00,
  'm': 0xFFE53935, 'o': 0xFFE53935,
  'q': 0xFF1E88E5,
  'c': 0xFF43A047, 'f': 0xFF43A047, 'w': 0xFF43A047,
  'i': 0xFF8E24AA, 'u': 0xFF8E24AA, 'a': 0xFF8E24AA, 'd': 0xFF8E24AA, 'b': 0xFF8E24AA,
  'g': 0xFFEC407A,
};

List<InlineSpan> tjSpans(String s) {
  final out = <InlineSpan>[];
  var last = 0;
  for (final m in _tj.allMatches(s)) {
    if (m.start > last) out.add(TextSpan(text: s.substring(last, m.start)));
    final col = tjColors[m[1]];
    out.add(TextSpan(text: m[2], style: col == null ? null : TextStyle(color: Color(col))));
    last = m.end;
  }
  if (last < s.length) out.add(TextSpan(text: s.substring(last)));
  return out;
}

class SurahPage extends StatefulWidget {
  final int n;
  const SurahPage(this.n, {super.key});
  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  bool tj = true, tf = false;
  double size = 26;

  void legend() => showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('ألوان التجويد'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in const [
              ['رمادي', 0xFF9E9E9E, 'همزة الوصل / حرف لا يُنطق / لام شمسية'],
              ['برتقالي', 0xFFFB8C00, 'مد طبيعي / مد جائز'],
              ['أحمر', 0xFFE53935, 'مد لازم / واجب'],
              ['أزرق', 0xFF1E88E5, 'قلقلة'],
              ['أخضر', 0xFF43A047, 'إخفاء / إقلاب'],
              ['بنفسجي', 0xFF8E24AA, 'إدغام'],
              ['وردي', 0xFFEC407A, 'غنة'],
            ])
              Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Icon(Icons.circle, color: Color(e[1] as int), size: 16), const SizedBox(width: 8), Expanded(child: Text('${e[0]}: ${e[2]}'))])),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسنًا'))],
        ),
      );

  @override
  Widget build(BuildContext c) {
    final n = widget.n;
    return Scaffold(
      appBar: AppBar(title: Text('سورة ${surahs[n - 1]}'), actions: [
        IconButton(icon: const Icon(Icons.text_decrease), onPressed: () => setState(() => size = (size - 2).clamp(18, 44))),
        IconButton(icon: const Icon(Icons.text_increase), onPressed: () => setState(() => size = (size + 2).clamp(18, 44))),
        IconButton(icon: const Icon(Icons.palette_outlined), onPressed: legend),
      ]),
      body: Column(children: [
        Row(children: [
          Expanded(child: SwitchListTile(dense: true, title: const Text('التجويد'), value: tj, onChanged: (v) => setState(() => tj = v))),
          Expanded(child: SwitchListTile(dense: true, title: const Text('التفسير'), value: tf, onChanged: (v) => setState(() => tf = v))),
        ]),
        Expanded(
          child: Loader<List>(
            key: ValueKey(n),
            load: () async => (await cachedJson('surah_$n.json', 'https://api.alquran.cloud/v1/surah/$n/editions/quran-uthmani,quran-tajweed,ar.muyassar'))['data'] as List,
            build: (c, data) {
              final plain = data[0]['ayahs'] as List;
              final taj = data[1]['ayahs'] as List;
              final tafs = data[2]['ayahs'] as List;
              final base = TextStyle(fontSize: size, height: 2.1, color: Theme.of(c).colorScheme.onSurface);
              return ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: plain.length,
                itemBuilder: (_, k) {
                  final num = plain[k]['numberInSurah'] as int;
                  final mark = TextSpan(text: ' ﴿${arNum(num)}﴾ ', style: TextStyle(color: Theme.of(c).colorScheme.primary));
                  return Card(
                    child: InkWell(
                      onLongPress: () {
                        Clipboard.setData(ClipboardData(text: '${plain[k]['text']} ﴿${arNum(num)}﴾\n${tafs[k]['text']}'));
                        ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تم نسخ الآية'), duration: Duration(seconds: 1)));
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: double.infinity,
                            child: RichText(
                              textAlign: TextAlign.justify,
                              textDirection: TextDirection.rtl,
                              text: TextSpan(style: base, children: [if (tj) ...tjSpans(taj[k]['text'] as String) else TextSpan(text: plain[k]['text'] as String), mark]),
                            ),
                          ),
                          if (tf) ...[
                            const Divider(),
                            Text(tafs[k]['text'] as String, style: TextStyle(fontSize: 16, height: 1.8, color: Theme.of(c).colorScheme.secondary)),
                            const Text('التفسير الميسر', style: TextStyle(fontSize: 11)),
                          ],
                        ]),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ---------- الأحاديث ----------
class HadithTab extends StatelessWidget {
  const HadithTab({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('الأحاديث النبوية')),
        body: ListView(children: [
          for (final b in hadithBooks)
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(b[0]),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => HadithPage(b[0], b[1]))),
            ),
        ]),
      );
}

class HadithPage extends StatefulWidget {
  final String title, ed;
  const HadithPage(this.title, this.ed, {super.key});
  @override
  State<HadithPage> createState() => _HadithPageState();
}

class _HadithPageState extends State<HadithPage> {
  String q = '';
  List<String> norm = [];

  Future<List> load() async {
    final j = await cachedJson('${widget.ed}.json', 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/${widget.ed}.min.json');
    final l = (j['hadiths'] as List).where((h) => (h['text'] ?? '').toString().trim().isNotEmpty).toList();
    norm = l.map((h) => strip(h['text'].toString())).toList();
    return l;
  }

  @override
  Widget build(BuildContext c) {
    final nq = strip(q.trim());
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث في نص الحديث', border: OutlineInputBorder()), onChanged: (v) => setState(() => q = v)),
        ),
        Expanded(
          child: Loader<List>(
            load: load,
            build: (c, l) {
              final idx = [for (var k = 0; k < l.length; k++) if (nq.isEmpty || norm[k].contains(nq)) k];
              if (idx.isEmpty) return const Center(child: Text('لا توجد نتائج'));
              return ListView.builder(
                itemCount: idx.length,
                itemBuilder: (_, k) {
                  final h = l[idx[k]];
                  final gr = (h['grades'] as List?) ?? const [];
                  final g = gr.isNotEmpty ? '${gr.first['name']}: ${gr.first['grade']}' : null;
                  return Card(
                    child: InkWell(
                      onLongPress: () {
                        Clipboard.setData(ClipboardData(text: '${h['text']}\n(${widget.title} - ${h['hadithnumber']})'));
                        ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('تم نسخ الحديث'), duration: Duration(seconds: 1)));
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('حديث رقم ${h['hadithnumber']}', style: TextStyle(color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(h['text'].toString().trim(), style: const TextStyle(fontSize: 18, height: 1.9)),
                          if (g != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(g, style: const TextStyle(fontSize: 12))),
                        ]),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}

// ---------- مواقيت الصلاة ----------
class PrayerTab extends StatefulWidget {
  const PrayerTab({super.key});
  @override
  State<PrayerTab> createState() => _PrayerState();
}

class _PrayerState extends State<PrayerTab> {
  static const names = {'Fajr': 'الفجر', 'Sunrise': 'الشروق', 'Dhuhr': 'الظهر', 'Asr': 'العصر', 'Maghrib': 'المغرب', 'Isha': 'العشاء'};
  static const methods = {4: 'أم القرى (مكة)', 5: 'الهيئة المصرية', 3: 'رابطة العالم الإسلامي', 2: 'أمريكا الشمالية', 1: 'جامعة كراتشي', 8: 'منطقة الخليج'};
  Map<String, String>? t;
  String? err;
  bool loading = true;
  int method = 4;
  double? lat, lng;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<List<double>> locate(SharedPreferences p) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw 'خدمة الموقع مغلقة';
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) throw 'صلاحية الموقع مرفوضة';
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.low, timeLimit: const Duration(seconds: 20));
      await p.setDouble('lat', pos.latitude);
      await p.setDouble('lng', pos.longitude);
      return [pos.latitude, pos.longitude];
    } catch (e) {
      final la = p.getDouble('lat'), ln = p.getDouble('lng');
      if (la != null && ln != null) return [la, ln];
      rethrow;
    }
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      err = null;
    });
    final p = await SharedPreferences.getInstance();
    method = p.getInt('method') ?? 4;
    try {
      final pos = await locate(p);
      lat = pos[0];
      lng = pos[1];
      final now = DateTime.now();
      final key = 'pt_${now.year}${now.month}${now.day}_${method}_${lat!.toStringAsFixed(1)}_${lng!.toStringAsFixed(1)}';
      var body = p.getString(key);
      if (body == null) {
        final d = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
        final r = await http.get(Uri.parse('https://api.aladhan.com/v1/timings/$d?latitude=$lat&longitude=$lng&method=$method')).timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) throw 'تعذّر جلب المواقيت (${r.statusCode})';
        body = utf8.decode(r.bodyBytes);
        await p.setString(key, body);
      }
      final tm = (jsonDecode(body)['data']['timings'] as Map);
      t = {for (final k in names.keys) k: tm[k].toString().substring(0, 5)};
    } catch (e) {
      err = e is String ? e : 'تعذّر تحديد الموقع أو جلب المواقيت. تأكد من الإنترنت والموقع ثم أعد المحاولة.';
    }
    if (mounted) setState(() => loading = false);
  }

  String fmt(String s) {
    final h = int.parse(s.substring(0, 2));
    final m = s.substring(3, 5);
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m ${h >= 12 ? 'م' : 'ص'}';
  }

  DateTime at(String s, [int addDays = 0]) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + addDays, int.parse(s.substring(0, 2)), int.parse(s.substring(3, 5)));
  }

  @override
  Widget build(BuildContext c) {
    Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (t == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(err ?? 'خطأ', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: load, child: const Text('إعادة المحاولة')),
            TextButton(
              onPressed: () async {
                final p = await SharedPreferences.getInstance();
                await p.setDouble('lat', 21.4225);
                await p.setDouble('lng', 39.8262);
                load();
              },
              child: const Text('استخدام مكة المكرمة مؤقتًا'),
            ),
          ]),
        ),
      );
    } else {
      final now = DateTime.now();
      String? next;
      DateTime? nextAt;
      for (final k in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        final d = at(t![k]!);
        if (d.isAfter(now)) {
          next = k;
          nextAt = d;
          break;
        }
      }
      if (next == null) {
        next = 'Fajr';
        nextAt = at(t!['Fajr']!, 1);
      }
      final diff = nextAt!.difference(now);
      body = ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          color: Theme.of(c).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text('الصلاة القادمة: ${names[next]}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('بعد ${diff.inHours} ساعة و ${diff.inMinutes % 60} دقيقة', style: const TextStyle(fontSize: 16)),
            ]),
          ),
        ),
        for (final e in names.entries)
          Card(
            shape: e.key == next ? RoundedRectangleBorder(side: BorderSide(color: Theme.of(c).colorScheme.primary, width: 2), borderRadius: BorderRadius.circular(12)) : null,
            child: ListTile(title: Text(e.value, style: const TextStyle(fontSize: 18)), trailing: Text(fmt(t![e.key]!), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
          ),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'طريقة الحساب', border: OutlineInputBorder()),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              isDense: true,
              value: method,
              items: [for (final e in methods.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) async {
                final p = await SharedPreferences.getInstance();
                await p.setInt('method', v!);
                load();
              },
            ),
          ),
        ),
        if (lat != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('الموقع: ${lat!.toStringAsFixed(2)}, ${lng!.toStringAsFixed(2)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
      ]);
    }
    return Scaffold(appBar: AppBar(title: const Text('مواقيت الصلاة'), actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: load)]), body: body);
  }
}
