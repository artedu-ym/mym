import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const blue = Color(0xFF2458BD);
const caption = 'AI와 함께 다시 만나는 미술관';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MuseumApp(state: MuseumState(prefs)));
}

class Artwork {
  const Artwork(this.id, this.title, this.artist, this.year, this.question);
  final String id, title, artist, year, question;
  String get asset => 'assets/art/$id.jpg';
}

const artworks = [
  Artwork('bedroom', '아를의 침실', '빈센트 반 고흐', '1889', '방 안의 색과 원근은 어떤 분위기를 만들고 있나요?'),
  Artwork('water_lilies', '수련', '클로드 모네', '1906', '빛과 색의 변화에서 어떤 시간과 공간이 느껴지나요?'),
];

class MuseumState extends ChangeNotifier {
  MuseumState(this.prefs);
  final SharedPreferences prefs;
  ThemeMode get theme => switch (prefs.getString('theme')) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  List<Map<String, dynamic>> get records {
    try {
      return (jsonDecode(prefs.getString('records') ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) { return []; }
  }
  Future<void> save(Map<String, dynamic> entry) async {
    final items = [entry, ...records];
    if (!await prefs.setString('records', jsonEncode(items))) {
      throw StateError('감상 기록 저장에 실패했습니다.');
    }
    notifyListeners();
  }
  Future<void> remove(String id) async {
    final items = records;
    final deleted = items.where((r) => r['id'] == id).toList();
    if (!await prefs.setString('records', jsonEncode(items.where((r) => r['id'] != id).toList()))) {
      throw StateError('삭제 실패');
    }
    for (final r in deleted) {
      final path = r['photo'];
      if (path is String) {
        final directory = await getApplicationDocumentsDirectory();
        final file = File('${directory.path}/${path.split('/').last}');
        if (await file.exists()) await file.delete();
      }
    }
    notifyListeners();
  }
  Future<void> setTheme(ThemeMode mode) async {
    await prefs.setString('theme', mode.name);
    notifyListeners();
  }
}

class MuseumApp extends StatelessWidget {
  const MuseumApp({super.key, required this.state});
  final MuseumState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => MaterialApp(
      title: 'MUSEUM_ym', debugShowCheckedModeBanner: false,
      themeMode: state.theme,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: blue), useMaterial3: true),
      darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark), useMaterial3: true),
      home: MuseumHome(state: state),
    ),
  );
}

class MuseumHome extends StatefulWidget {
  const MuseumHome({super.key, required this.state});
  final MuseumState state;
  @override
  State<MuseumHome> createState() => _MuseumHomeState();
}

class _MuseumHomeState extends State<MuseumHome> {
  int selected = 0;
  bool takingPhoto = false;

  Future<void> capture() async {
    if (takingPhoto) return;
    setState(() => takingPhoto = true);
    File? copied;
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 1600);
      if (photo == null || !mounted) return;
      final dir = await getApplicationDocumentsDirectory();
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final filename = 'photo_$id.jpg';
      copied = await File(photo.path).copy('${dir.path}/$filename');
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => ReflectionPage(state: widget.state, photo: copied!, photoName: filename),
      ));
      if (saved != true && await copied.exists()) await copied.delete();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('카메라를 사용할 수 없습니다. 권한과 기기 상태를 확인해 주세요.')));
    } finally {
      if (mounted) setState(() => takingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [
        Icon(Icons.location_on_rounded, color: blue),
        SizedBox(width: 8),
        Text('MUSEUM_ym', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
      ]),
      actions: [IconButton(tooltip: '카메라', onPressed: takingPhoto ? null : capture, icon: const Icon(Icons.camera_alt_outlined))],
    ),
    body: SafeArea(child: IndexedStack(index: selected, children: [
      Gallery(onOpen: (art) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ReflectionPage(state: widget.state, artwork: art),
      )), onCamera: takingPhoto ? null : capture),
      Journal(state: widget.state),
      Settings(state: widget.state),
    ])),
    bottomNavigationBar: NavigationBar(
      selectedIndex: selected, onDestinationSelected: (i) => setState(() => selected = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.museum_outlined), selectedIcon: Icon(Icons.museum), label: '미술관'),
        NavigationDestination(icon: Icon(Icons.bookmark_border), selectedIcon: Icon(Icons.bookmark), label: '감상 기록'),
        NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: '설정'),
      ],
    ),
  );
}

class Gallery extends StatelessWidget {
  const Gallery({super.key, required this.onOpen, required this.onCamera});
  final ValueChanged<Artwork> onOpen;
  final VoidCallback? onCamera;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final wide = constraints.maxWidth >= 690;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1050), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity, padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [Color(0xFF133F94), Color(0xFF3572DA)])),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.auto_awesome, color: Colors.white70, size: 32),
              SizedBox(height: 18),
              Text(caption, style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.bold)),
              SizedBox(height: 10),
              Text('천천히 바라보고, 나만의 해석을 기록해 보세요.', style: TextStyle(color: Colors.white, fontSize: 15)),
            ]),
          ),
          const SizedBox(height: 30),
          Text('오늘의 작품', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('시카고 미술관 소장품'),
          const SizedBox(height: 16),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (int i = 0; i < artworks.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: ArtCard(art: artworks[i], onTap: () => onOpen(artworks[i]))),
              ],
            ])
          else
            for (final art in artworks) Padding(padding: const EdgeInsets.only(bottom: 16), child: ArtCard(art: art, onTap: () => onOpen(art))),
          const SizedBox(height: 18),
          OutlinedButton.icon(onPressed: onCamera, icon: const Icon(Icons.camera_alt_outlined), label: const Text('직접 촬영하고 감상하기'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52))),
        ],
      ))),
    );
  });
}

class ArtCard extends StatelessWidget {
  const ArtCard({super.key, required this.art, required this.onTap});
  final Artwork art;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias, elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
    child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AspectRatio(aspectRatio: 1.5, child: Image.asset(art.asset, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_not_supported_outlined, size: 50)))),
      Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(art.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text('${art.artist} · ${art.year}'),
        ])),
        const Icon(Icons.arrow_forward_ios_rounded, size: 18),
      ])),
    ])),
  );
}

class ReflectionPage extends StatefulWidget {
  const ReflectionPage({super.key, required this.state, this.artwork, this.photo, this.photoName});
  final MuseumState state;
  final Artwork? artwork;
  final File? photo;
  final String? photoName;
  @override
  State<ReflectionPage> createState() => _ReflectionPageState();
}

class _ReflectionPageState extends State<ReflectionPage> {
  final observation = TextEditingController();
  final evidence = TextEditingController();
  final interpretation = TextEditingController();
  final form = GlobalKey<FormState>();
  bool saving = false;
  @override
  void dispose() { observation.dispose(); evidence.dispose(); interpretation.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      final now = DateTime.now();
      await widget.state.save({
        'id': now.microsecondsSinceEpoch.toString(), 'date': now.toIso8601String(),
        'title': widget.artwork?.title ?? '나의 촬영 작품', 'art': widget.artwork?.id, 'photo': widget.photoName,
        'observation': observation.text.trim(), 'evidence': evidence.text.trim(), 'interpretation': interpretation.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('저장하지 못했습니다. 다시 시도해 주세요.')));
    } finally { if (mounted) setState(() => saving = false); }
  }
  Widget field(String label, String prompt, TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6), Text(prompt), const SizedBox(height: 10),
      TextFormField(controller: controller, minLines: 2, maxLines: 6, maxLength: 2000,
        decoration: const InputDecoration(hintText: '나의 생각을 적어 보세요', border: OutlineInputBorder()),
        validator: (v) => v == null || v.trim().isEmpty ? '감상 내용을 입력해 주세요.' : null),
    ]),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('작품 감상')),
    body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: widget.photo != null ? Image.file(widget.photo!, fit: BoxFit.contain) : Image.asset(widget.artwork!.asset, fit: BoxFit.contain),
        ))),
        const SizedBox(height: 14),
        Text(widget.artwork?.title ?? '나의 촬영 작품', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        if (widget.artwork != null) Text('${widget.artwork!.artist} · ${widget.artwork!.year} · 시카고 미술관 (CC0)'),
        const SizedBox(height: 28),
        Text('감상 가이드', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const Text('고정 질문형 실습이며, 실제 AI 대화는 아직 연결되지 않았습니다.'),
        const SizedBox(height: 22),
        field('1. 관찰하기', '눈에 보이는 색, 선, 형태, 인물을 자세히 기록해 보세요.', observation),
        field('2. 근거 찾기', '어떤 시각적 요소를 보고 그렇게 생각했나요?', evidence),
        field('3. 해석하기', widget.artwork?.question ?? '이 이미지가 나에게 어떤 의미로 다가오나요?', interpretation),
        FilledButton.icon(onPressed: saving ? null : submit, icon: const Icon(Icons.save_outlined), label: Text(saving ? '저장 중' : '감상 기록 저장'), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52))),
      ]))),
    ))),
  );
}

class Journal extends StatelessWidget {
  const Journal({super.key, required this.state});
  final MuseumState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: state, builder: (context, _) {
    final items = state.records;
    if (items.isEmpty) return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.bookmark_outline, size: 52), SizedBox(height: 14), Text('아직 저장한 감상 기록이 없습니다.'), Text('작품을 감상하고 생각을 남겨 보세요.'),
    ]));
    return ListView.separated(padding: const EdgeInsets.all(20), itemCount: items.length, separatorBuilder: (_, __) => const SizedBox(height: 12), itemBuilder: (context, index) {
      final r = items[index];
      final date = DateTime.tryParse(r['date'] as String? ?? '');
      final dateText = date == null ? '' : '${date.year}.${date.month}.${date.day}';
      return Card(elevation: 0, child: ExpansionTile(
        leading: const Icon(Icons.bookmark_outline),
        title: Text(r['title'] as String? ?? '감상 기록', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(dateText),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (r['photo'] is String)
            FutureBuilder<Directory>(future: getApplicationDocumentsDirectory(), builder: (context, snapshot) =>
              snapshot.hasData ? Image.file(File('${snapshot.data!.path}/${r['photo']}'), height: 160, errorBuilder: (_, __, ___) => const Text('촬영 사진이 없습니다.')) : const SizedBox.shrink()),
          for (final entry in {'observation': '관찰', 'evidence': '근거', 'interpretation': '해석'}.entries) ...[
            Text(entry.value, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(r[entry.key] as String? ?? ''), const SizedBox(height: 10),
          ],
          Align(alignment: Alignment.centerRight, child: TextButton.icon(icon: const Icon(Icons.delete_outline), label: const Text('삭제'), onPressed: () async {
            final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('감상 기록 삭제'), content: const Text('이 기록과 촬영 사진을 삭제할까요?'), actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
            ]));
            if (confirmed == true) {
              try { await state.remove(r['id'] as String); }
              catch (_) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('삭제하지 못했습니다.'))); }
            }
          })),
        ],
      ));
    });
  });
}

class Settings extends StatefulWidget {
  const Settings({super.key, required this.state});
  final MuseumState state;
  @override
  State<Settings> createState() => _SettingsState();
}
class _SettingsState extends State<Settings> {
  final notifications = FlutterLocalNotificationsPlugin();
  bool initialized = false, busy = false;
  Future<void> testNotification() async {
    if (busy) return;
    setState(() => busy = true);
    String message = '알림을 보냈습니다.';
    try {
      if (!initialized) {
        await notifications.initialize(const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ));
        initialized = true;
      }
      bool? allowed;
      if (Platform.isAndroid) {
        allowed = await notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        allowed = await notifications.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
      }
      if (allowed == false) {
        message = '알림이 허용되지 않았습니다. 기기 설정에서 알림을 허용해 주세요.';
      } else {
        await notifications.show(1, 'MUSEUM_ym', '오늘도 작품을 천천히 감상해 보세요.', const NotificationDetails(
          android: AndroidNotificationDetails('museum_reminders', '미술 감상 알림', importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ));
      }
    } catch (_) { message = '알림을 보내지 못했습니다. 기기 설정을 확인해 주세요.'; }
    if (mounted) { setState(() => busy = false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message))); }
  }
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.state, builder: (context, _) => ListView(padding: const EdgeInsets.all(20), children: [
    Text('설정', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
    const SizedBox(height: 20),
    const Text('화면 모드'),
    const SizedBox(height: 8),
    DropdownButtonFormField<ThemeMode>(initialValue: widget.state.theme, decoration: const InputDecoration(border: OutlineInputBorder()), items: const [
      DropdownMenuItem(value: ThemeMode.system, child: Text('기기 설정 따르기')),
      DropdownMenuItem(value: ThemeMode.light, child: Text('라이트 모드')),
      DropdownMenuItem(value: ThemeMode.dark, child: Text('다크 모드')),
    ], onChanged: (mode) { if (mode != null) widget.state.setTheme(mode); }),
    const SizedBox(height: 24),
    ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.notifications_outlined), title: const Text('감상 알림 테스트'), subtitle: const Text('지금 기기에 알림을 보냅니다.'), trailing: FilledButton(onPressed: busy ? null : testNotification, child: const Text('보내기'))),
    const Divider(),
    const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.storage_outlined), title: Text('기기 내 저장'), subtitle: Text('감상 기록은 이 기기에만 저장됩니다. 앱 삭제 시 기록도 삭제될 수 있습니다.')),
    const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.info_outline), title: Text('MUSEUM_ym 1.0.0'), subtitle: Text('연수 실습용 · 작품 이미지: Art Institute of Chicago (CC0)')),
  ]));
}
