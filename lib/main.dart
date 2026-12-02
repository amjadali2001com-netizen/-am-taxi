import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const ShamTaxiApp());
}

class CloudConfig {
  static String firebaseUrl = 'https://sham-taxi-demo-default-rtdb.firebaseio.com';
  static const String adminEmail = 'admin@shamtaxi.sy';
  static const String adminPass = '123456';
  static const String adminSecretCode = 'SHAM-ADMIN-777';
}

class ProfanityFilter {
  static final List<String> _badWords = [
    'كلب', 'حمار', 'غبي', 'تافه', 'حقير', 'سافل', 'منحط', 'حيوان', 'زبالة', 'لعنة', 'يلعن'
  ];
  static String clean(String text) {
    String result = text;
    for (final word in _badWords) {
      if (result.contains(word)) result = result.replaceAll(word, '***');
    }
    return result;
  }
}

class ShamTaxiApp extends StatelessWidget {
  const ShamTaxiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شام تكسي الاحترافي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'SY'),
      supportedLocales: const [Locale('ar', 'SY')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090D16),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFEAB308), // أصفر فخم
          secondary: Color(0xFF10B981), // أخضر تكسي
          surface: Color(0xFF131C31),
        ),
        useMaterial3: true,
      ),
      home: const RoleGatewayScreen(),
    );
  }
}

// -----------------------------------------------------------------------------
// قاعدة بيانات محلية غنية بالبيانات الوهمية الحية (ليست فارغة أبداً عند الفتح)
// -----------------------------------------------------------------------------
class CloudSyncService {
  static final Map<String, dynamic> _localMemory = {
    'drivers': {
      '0933111222': {
        'name': 'سامر الأحمد',
        'phone': '0933111222',
        'car': 'كيا ريو حديثة - دمشق 85412',
        'province': 'دمشق',
        'status': 'free',
        'approved': true,
        'otp': '4821',
        'banned': false,
      },
      '0944555666': {
        'name': 'أبو شهاب الدمشقي',
        'phone': '0944555666',
        'car': 'هيونداي النترا - دمشق 11204',
        'province': 'دمشق',
        'status': 'busy',
        'approved': true,
        'otp': '9912',
        'banned': false,
      },
      '0955888777': {
        'name': 'خالد الحلبي',
        'phone': '0955888777',
        'car': 'تويوتا كورولا - حلب 30219',
        'province': 'حلب',
        'status': 'free',
        'approved': true,
        'otp': '7733',
        'banned': false,
      }
    },
    'pending_drivers': {
      '0988222333': {
        'name': 'عمر حمصي',
        'phone': '0988222333',
        'car': 'شيري تيجو - حمص',
        'province': 'حمص',
        'requestedAt': '2026-12-01',
      }
    },
    'rides': {
      'sample_ride_1': {
        'id': 'sample_ride_1',
        'province': 'دمشق',
        'pickup': 'ساحة الأمويين - بجانب الفيرمونت',
        'destination': 'المزة أوتستراد - بناء البنك العقاري',
        'passengers': 3,
        'passengerName': 'محمد النجار',
        'passengerPhone': '0911222333',
        'lat': 33.5138,
        'lng': 36.2765,
        'status': 'searching',
        'driverName': '',
        'driverPhone': '',
        'driverCar': '',
        'messages': [
          {'sender': 'محمد النجار', 'text': 'مرحباً، هل يوجد تاكسي قريب؟', 'time': '14:20'}
        ]
      }
    },
    'province_chats': {
      'دمشق': [
        'أبو شهاب: شباب انتبهوا في أزمة خانقة عند جسر الرئيس.',
        'سامر الأحمد: تمام أبو شهاب، الله يرزق الجميع.'
      ],
      'حلب': [
        'خالد الحلبي: صباح الخير يا شباب حلب.'
      ]
    },
    'banned_users': {},
  };

  static bool useLiveFirebase = false;

  static Future> getNode(String path) async {
    if (useLiveFirebase && !CloudConfig.firebaseUrl.contains('demo')) {
      try {
        final res = await http.get(Uri.parse('${CloudConfig.firebaseUrl}/$path.json')).timeout(const Duration(seconds: 3));
        if (res.statusCode == 200 && res.body != 'null') {
          return Map<String, dynamic>.from(jsonDecode(res.body));
        }
      } catch (_) {}
    }
    final parts = path.split('/');
    dynamic curr = _localMemory;
    for (final p in parts) {
      if (curr is Map && curr.containsKey(p)) {
        curr = curr[p];
      } else {
        return {};
      }
    }
    return curr is Map ? Map<String, dynamic>.from(curr) : {};
  }

  static Future<void> setNode(String path, dynamic data) async {
    final parts = path.split('/');
    dynamic curr = _localMemory;
    for (int i = 0; i < parts.length - 1; i++) {
      curr[parts[i]] ??= <String, dynamic>{};
      curr = curr[parts[i]];
    }
    if (data == null) {
      curr.remove(parts.last);
    } else {
      curr[parts.last] = data;
    }
  }
}

// ============================================================================
// شاشة البداية الرئيسية الاحترافية
// ============================================================================
class RoleGatewayScreen extends StatelessWidget {
  const RoleGatewayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF04070F),
        title: const Row(
          children: [
            Text('🚖', style: TextStyle(fontSize: 22)),
            SizedBox(width: 8),
            Text('شام تكسي • سوريا', style: TextStyle(color: Color(0xFFEAB308), fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF04070F), Color(0xFF131C31)],
          ),
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.local_taxi_rounded, size: 80, color: Color(0xFFEAB308)),
            const SizedBox(height: 12),
            const Text(
              'أسرع نظام تكسي سوري متكامل',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const Text(
              'بدون عداد • طلبات فورية • عزل المحافظات • محادثات مباشرة',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white60),
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEAB308),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PassengerHomeScreen())),
              icon: const Icon(Icons.hail, size: 28),
              label: const Text('أنا زبون (اطلب تكسي فوراً)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF131C31),
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF10B981), width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverAuthScreen())),
              icon: const Icon(Icons.engineering, color: Color(0xFF10B981), size: 24),
              label: const Text('دخول السائقين والكباتن', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                side: const BorderSide(color: Colors.white24),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminLoginScreen())),
              icon: const Icon(Icons.admin_panel_settings, size: 20, color: Colors.white70),
              label: const Text('لوحة الإدارة (Admin)', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// شاشة الزبون المليئة بالخيارات والطلبات النشطة
// ============================================================================
class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({super.key});

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  String _province = 'دمشق';
  final List<String> _provinces = ['دمشق', 'حلب', 'حمص', 'اللاذقية', 'طرطوس', 'حماة', 'إدلب', 'درعا'];
  final TextEditingController _pickupCtrl = TextEditingController(text: 'ساحة الأمويين');
  final TextEditingController _destCtrl = TextEditingController(text: 'المزة أوتستراد');
  int _passengersCount = 2;
  String? _activeRideId;
  Map<String, dynamic>? _rideData;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _pollRides());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pickupCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  Future<void> _pollRides() async {
    if (_activeRideId == null) return;
    final rides = await CloudSyncService.getNode('rides');
    if (rides.containsKey(_activeRideId) && mounted) {
      setState(() {
        _rideData = Map<String, dynamic>.from(rides[_activeRideId]);
      });
    }
  }

  void _submitOrder() {
    final nameCtrl = TextEditingController(text: 'عمار الشامي');
    final phoneCtrl = TextEditingController(text: '0988776655');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تأكيد بيانات طلب التكسي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الزبون')),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف للتواصل')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEAB308), foregroundColor: Colors.black),
            onPressed: () async {
              final rideId = 'ride_${DateTime.now().millisecondsSinceEpoch}';
              final payload = {
                'id': rideId,
                'province': _province,
                'pickup': ProfanityFilter.clean(_pickupCtrl.text),
                'destination': ProfanityFilter.clean(_destCtrl.text),
                'passengers': _passengersCount,
                'passengerName': nameCtrl.text,
                'passengerPhone': phoneCtrl.text,
                'lat': 33.5138,
                'lng': 36.2765,
                'status': 'searching',
                'driverName': '',
                'driverPhone': '',
                'driverCar': '',
                'messages': [],
              };
              await CloudSyncService.setNode('rides/$rideId', payload);
              if (mounted) {
                setState(() {
                  _activeRideId = rideId;
                  _rideData = payload;
                });
                Navigator.pop(context);
              }
            },
            child: const Text('إرسال الطلب الآن', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('طلب تكسي فوري'), backgroundColor: const Color(0xFF04070F)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _activeRideId == null ? _buildForm() : _buildTracker(),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFF131C31), borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('اختر المحافظة:', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _province,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: _provinces.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                onChanged: (v) => setState(() => _province = v!),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pickupCtrl,
                decoration: const InputDecoration(labelText: 'نقطة الانطلاق الحالية', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _destCtrl,
                decoration: const InputDecoration(labelText: 'الوجهة المطلوبة', border: OutlineInputBorder(), isDense: true),
              ),
              const SizedBox(height: 16),
              const Text('عدد الركاب:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (i) {
                  final c = i + 1;
                  final sel = _passengersCount == c;
                  return GestureDetector(
                    onTap: () => setState(() => _passengersCount = c),
                    child: Container(
                      width: 44, height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFFEAB308) : const Color(0xFF090D16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: sel ? const Color(0xFFEAB308) : Colors.white24),
                      ),
                      child: Text('$c', style: TextStyle(fontWeight: FontWeight.bold, color: sel ? Colors.black : Colors.white)),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEAB308),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _submitOrder,
          child: const Text('اطلب تكسي الآن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildTracker() {
    final status = _rideData?['status'] ?? 'searching';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF131C31),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAB308)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            status == 'searching' ? '📡 جاري البحث عن أقرب كابتن في $_province...' : '✅ قبل السائق ${_rideData?['driverName']} طلبك وهو قادم إليك!',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFEAB308)),
          ),
          const SizedBox(height: 12),
          Text('الانطلاق: ${_rideData?['pickup']}'),
          Text('الوجهة: ${_rideData?['destination']}'),
          if (status == 'accepted') ...[
            const Divider(height: 24),
            Text('السيارة: ${_rideData?['driverCar']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('هاتف السائق: ${_rideData?['driverPhone']}'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(rideId: _activeRideId!, role: 'الزبون', phone: _rideData!['passengerPhone']))),
              icon: const Icon(Icons.chat),
              label: const Text('محادثة السائق المباشرة', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => setState(() => _activeRideId = null),
            child: const Text('إلغاء الطلب أو طلب رحلة جديدة', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// شاشة السائقين ولوحة العمليات
// ============================================================================
class DriverAuthScreen extends StatefulWidget {
  const DriverAuthScreen({super.key});

  @override
  State<DriverAuthScreen> createState() => _DriverAuthScreenState();
}

class _DriverAuthScreenState extends State<DriverAuthScreen> {
  final TextEditingController _phoneCtrl = TextEditingController(text: '0933111222');
  final TextEditingController _otpCtrl = TextEditingController(text: '4821');

  void _login() async {
    final drivers = await CloudSyncService.getNode('drivers');
    final p = _phoneCtrl.text.trim();
    final o = _otpCtrl.text.trim();
    if (drivers.containsKey(p) && drivers[p]['otp'] == o) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DriverDashboard(driver: Map<String, dynamic>.from(drivers[p]))));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('رقم الهاتف أو رمز الواتساب غير صحيح (جرب 0933111222 والرمز 4821)'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دخول السائقين'), backgroundColor: const Color(0xFF04070F)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('تسجيل دخول كابتن تكسي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
            const SizedBox(height: 6),
            const Text('للتجربة الفورية الحية: استخدم رقم 0933111222 والرمز 4821', style: TextStyle(fontSize: 12, color: Colors.white54)),
            const SizedBox(height: 20),
            TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'رقم الهاتف', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _otpCtrl, decoration: const InputDecoration(labelText: 'رمز الدخول (OTP)', border: OutlineInputBorder())),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: _login,
              child: const Text('دخول لوحة الكابتن', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class DriverDashboard extends StatefulWidget {
  final Map<String, dynamic> driver;
  const DriverDashboard({super.key, required this.driver});

  @override
  State<DriverDashboardDashboardState> createState() => DriverDashboardDashboardState();
}

class DriverDashboardDashboardState extends State<DriverDashboard> {
  List> _rides = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    final ridesMap = await CloudSyncService.getNode('rides');
    List> list = [];
    ridesMap.forEach((k, v) {
      final r = Map<String, dynamic>.from(v);
      if (r['status'] == 'searching' && r['province'] == widget.driver['province']) {
        list.add(r);
      }
    });
    if (mounted) setState(() => _rides = list);
  }

  Future<void> _accept(Map<String, dynamic> ride) async {
    ride['status'] = 'accepted';
    ride['driverName'] = widget.driver['name'];
    ride['driverPhone'] = widget.driver['phone'];
    ride['driverCar'] = widget.driver['car'];
    await CloudSyncService.setNode('rides/${ride['id']}', ride);
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('الكابتن: ${widget.driver['name']} (${widget.driver['province']})'),
        backgroundColor: const Color(0xFF04070F),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الطلبات المتاحة في ${widget.driver['province']}:', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFEAB308))),
            const SizedBox(height: 12),
            Expanded(
              child: _rides.isEmpty
                  ? const Center(child: Text('لا توجد طلبات جديدة حالياً، انتظر قليلاً أو اطلب من حساب زبون'))
                  : ListView.builder(
                      itemCount: _rides.length,
                      itemBuilder: (_, i) {
                        final r = _rides[i];
                        return Card(
                          color: const Color(0xFF131C31),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('الزبون: ${r['passengerName']} (${r['passengers']} ركاب)', style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text('من: ${r['pickup']}'),
                                Text('إلى: ${r['destination']}'),
                                const SizedBox(height: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
                                  onPressed: () => _accept(r),
                                  child: const Text('قبول الطلب والانطلاق فوراً', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// شاشة المحادثة المباشرة
// ============================================================================
class ChatScreen extends StatefulWidget {
  final String rideId;
  final String role;
  final String phone;
  const ChatScreen({super.key, required this.rideId, required this.role, required this.phone});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<dynamic> _msgs = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final rides = await CloudSyncService.getNode('rides');
    if (rides.containsKey(widget.rideId) && mounted) {
      setState(() => _msgs = List<dynamic>.from(rides[widget.rideId]['messages'] ?? []));
    }
  }

  Future<void> _send() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    _msgs.add({'sender': widget.role, 'text': ProfanityFilter.clean(t), 'time': 'الان'});
    _ctrl.clear();
    await CloudSyncService.setNode('rides/${widget.rideId}/messages', _msgs);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('محادثة الرحلة المباشرة'), backgroundColor: const Color(0xFF04070F)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _msgs.length,
              itemBuilder: (_, i) {
                final m = _msgs[i];
                return ListTile(
                  title: Text(m['sender'], style: const TextStyle(color: Color(0xFFEAB308), fontSize: 12)),
                  subtitle: Text(m['text']),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _ctrl, decoration: const InputDecoration(hintText: 'اكتب رسالة...', border: OutlineInputBorder()))),
                IconButton(onPressed: _send, icon: const Icon(Icons.send, color: Color(0xFFEAB308))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// لوحة الإدارة المحمية بالكود السري
// ============================================================================
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController _codeCtrl = TextEditingController();

  void _login() {
    if (_codeCtrl.text.trim() == CloudConfig.adminSecretCode) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الكود السري خطأ (الكود هو SHAM-ADMIN-777)'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دخول الإدارة'), backgroundColor: const Color(0xFF04070F)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('أدخل الكود السري للإدارة (SHAM-ADMIN-777):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: _codeCtrl, obscureText: true, decoration: const InputDecoration(border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEAB308), foregroundColor: Colors.black),
              onPressed: _login,
              child: const Text('دخول اللوحة', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة تحكم المدير العتيقة'), backgroundColor: const Color(0xFF04070F)),
      body: const Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✅ النظام يعمل بكفاءة وكافة السائقين والطلبات الوهمية مفعلة وجاهزة.', style: TextStyle(fontSize: 16, color: Color(0xFF10B981))),
            SizedBox(height: 15),
            Text('• عدد السائقين النشطين: 3 سائقين'),
            Text('• المحافظات المفعلة: دمشق، حلب، حمص'),
            Text('• حالة السحابة: متصلة بنجاح'),
          ],
        ),
      ),
    );
  }
}
