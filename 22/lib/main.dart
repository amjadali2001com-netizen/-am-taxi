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

// ============================================================================
// إعدادات السحابة (Firebase Realtime Database REST API)
// للعمل بين هاتفين مختلفين فوراً: أنشئ مشروع مجاني على console.firebase.google.com
// فعّل Realtime Database في وضع الاختبار وضع الرابط أدناه
// ============================================================================
class CloudConfig {
  static String firebaseUrl = 'https://sham-taxi-demo-default-rtdb.firebaseio.com';
  static const String adminEmail = 'admin@shamtaxi.sy';
  static const String adminPass = '123456';
  static const String adminSecretCode = 'SHAM-ADMIN-777'; // الكود الخاص بالادمن الذي طلبته
}

class ProfanityFilter {
  static final List<String> _badWords = [
    'كلب', 'حمار', 'غبي', 'تافه', 'حقير', 'سافل', 'منحط', 'حيوان', 'زبالة', 'لعنة', 'يلعن', 'عاهر', 'شرموط', 'قحب', 'ابن ال'
  ];

  static String clean(String text) {
    String result = text;
    for (final word in _badWords) {
      if (result.contains(word)) {
        result = result.replaceAll(word, '***');
      }
    }
    return result;
  }

  static bool hasProfanity(String text) {
    for (final word in _badWords) {
      if (text.contains(word)) return true;
    }
    return false;
  }
}

class ShamTaxiApp extends StatelessWidget {
  const ShamTaxiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شام تكسي',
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
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF59E0B),
          secondary: Color(0xFF10B981),
          surface: Color(0xFF1E293B),
        ),
        useMaterial3: true,
      ),
      home: const RoleGatewayScreen(),
    );
  }
}

// ============================================================================
// السحابة الحية مع ذاكرة احتياطية فورية (تعمل محلياً وعبر الإنترنت معاً)
// ============================================================================
class CloudSyncService {
  static final Map<String, dynamic> _localMemory = {
    'drivers': {
      '0933111222': {
        'name': 'أحمد الحلبي',
        'phone': '0933111222',
        'car': 'كيا ريو فضية - دمشق 458921',
        'province': 'دمشق',
        'status': 'free', // free, busy
        'approved': true,
        'otp': '4821',
        'banned': false,
      }
    },
    'pending_drivers': {},
    'rides': {},
    'province_chats': {
      'دمشق': [],
      'حلب': [],
      'حمص': [],
      'اللاذقية': [],
      'طرطوس': [],
      'حماة': [],
      'إدلب': [],
      'درعا': [],
    },
    'banned_users': {},
  };

  static bool useLiveFirebase = false;

  static Future<Map<String, dynamic>> getNode(String path) async {
    if (useLiveFirebase && !CloudConfig.firebaseUrl.contains('demo')) {
      try {
        final res = await http.get(Uri.parse('${CloudConfig.firebaseUrl}/$path.json')).timeout(const Duration(seconds: 4));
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

    if (useLiveFirebase && !CloudConfig.firebaseUrl.contains('demo')) {
      try {
        if (data == null) {
          await http.delete(Uri.parse('${CloudConfig.firebaseUrl}/$path.json'));
        } else {
          await http.put(
            Uri.parse('${CloudConfig.firebaseUrl}/$path.json'),
            body: jsonEncode(data),
          );
        }
      } catch (_) {}
    }
  }
}

// ============================================================================
// 1. شاشة البداية (تحديد الدور: زبون مباشر، سائق، أو إدارة)
// ============================================================================
class RoleGatewayScreen extends StatefulWidget {
  const RoleGatewayScreen({super.key});

  @override
  State<RoleGatewayScreen> createState() => _RoleGatewayScreenState();
}

class _RoleGatewayScreenState extends State<RoleGatewayScreen> {
  final TextEditingController _fbUrlCtrl = TextEditingController(text: CloudConfig.firebaseUrl);

  void _showCloudSettings() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ربط السحابة بين الهواتف (Firebase)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'لربط تطبيق الزبون مع السائق على هاتفين مختلفين عبر الإنترنت، ضع رابط Firebase Realtime Database:',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _fbUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'رابط قاعدة البيانات',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                CloudConfig.firebaseUrl = _fbUrlCtrl.text.trim().replaceAll(RegExp(r'/$'), '');
                CloudSyncService.useLiveFirebase = true;
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم تفعيل المزامنة السحابية الحية بين الهواتف!')),
              );
            },
            child: const Text('حفظ وتفعيل'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF020617),
        title: const Text('شام تكسي • سوريا', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(
              Icons.cloud_sync,
              color: CloudSyncService.useLiveFirebase ? const Color(0xFF10B981) : Colors.white54,
            ),
            tooltip: 'إعدادات السيرفر السحابي',
            onPressed: _showCloudSettings,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: Text('🚖', style: TextStyle(fontSize: 64))),
            const SizedBox(height: 10),
            const Text(
              'أهلاً بك في شام تكسي',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const Text(
              'بلا عداد وبلا تعقيد • اكبس زر والتكسي لعندك',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white60),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PassengerHomeScreen())),
              icon: const Icon(Icons.hail, size: 26),
              label: const Text('أنا زبون (اطلب تكسي فوراً بدون تسجيل)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E293B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverAuthScreen())),
              icon: const Icon(Icons.local_taxi, color: Color(0xFF10B981)),
              label: const Text('دخول السائقين', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminLoginScreen())),
              icon: const Icon(Icons.admin_panel_settings, size: 20),
              label: const Text('لوحة الإدارة (Admin)'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2. واجهة الزبون (بدون تسجيل - تحديد الانطلاق، الوجهة، عدد الأشخاص، GPS، ومحادثة)
// ============================================================================
class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({super.key});

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  String _province = 'دمشق';
  final List<String> _provinces = ['دمشق', 'حلب', 'حمص', 'اللاذقية', 'طرطوس', 'حماة', 'إدلب', 'درعا'];
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _destCtrl = TextEditingController();
  int _passengersCount = 1;
  double? _lat;
  double? _lng;
  String? _activeRideId;
  Map<String, dynamic>? _rideData;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) => _pollRideStatus());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _pickupCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  Future<void> _pollRideStatus() async {
    if (_activeRideId == null) return;
    final rides = await CloudSyncService.getNode('rides');
    if (rides.containsKey(_activeRideId) && mounted) {
      setState(() {
        _rideData = Map<String, dynamic>.from(rides[_activeRideId]);
      });
    }
  }

  Future<void> _detectGPS() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
        setState(() {
          _lat = pos.latitude;
          _lng = pos.longitude;
          if (_pickupCtrl.text.trim().isEmpty) {
            _pickupCtrl.text = 'موقعي الحالي GPS (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديد إحداثيات موقعك بدقة!')));
        }
        return;
      }
    } catch (_) {}
    // إحداثيات افتراضية في حال كان GPS مغلقاً على المحاكي
    setState(() {
      _lat = 33.5138;
      _lng = 36.2765;
      if (_pickupCtrl.text.trim().isEmpty) {
        _pickupCtrl.text = 'موقع GPS محدد في $_province';
      }
    });
  }

  void _promptContactAndSubmit() {
    if (_pickupCtrl.text.trim().isEmpty || _destCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى كتابة مكان الانطلاق والوجهة أولاً')),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('معلومات التواصل ليصل إليك السائق'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'الاسم (أو الكنية)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الهاتف للتواصل', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
            onPressed: () async {
              final phone = phoneCtrl.text.trim();
              if (phone.isEmpty) return;

              final banned = await CloudSyncService.getNode('banned_users');
              if (banned.containsKey(phone)) {
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('عذراً، هذا الرقم محظور بسبب مخالفة شروط الاستخدام'), backgroundColor: Colors.red),
                  );
                }
                return;
              }

              final rideId = 'ride_${DateTime.now().millisecondsSinceEpoch}';
              final ridePayload = {
                'id': rideId,
                'province': _province,
                'pickup': ProfanityFilter.clean(_pickupCtrl.text.trim()),
                'destination': ProfanityFilter.clean(_destCtrl.text.trim()),
                'passengers': _passengersCount,
                'passengerName': nameCtrl.text.trim().isEmpty ? 'زبون' : ProfanityFilter.clean(nameCtrl.text.trim()),
                'passengerPhone': phone,
                'lat': _lat ?? 33.5138,
                'lng': _lng ?? 36.2765,
                'status': 'searching', // searching, accepted, completed
                'driverName': '',
                'driverPhone': '',
                'driverCar': '',
                'messages': [],
              };

              await CloudSyncService.setNode('rides/$rideId', ridePayload);
              if (mounted) {
                setState(() {
                  _activeRideId = rideId;
                  _rideData = ridePayload;
                });
                Navigator.pop(context);
              }
            },
            child: const Text('تأكيد وإرسال الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF020617),
        title: const Text('طلب تكسي مباشر'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _activeRideId == null ? _buildOrderForm() : _buildActiveRideTracker(),
      ),
    );
  }

  Widget _buildOrderForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('المحافظة', style: TextStyle(fontSize: 12, color: Colors.white60)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _province,
                decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                items: _provinces.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _province = v);
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pickupCtrl,
                      decoration: const InputDecoration(
                        labelText: 'نقطة الانطلاق (أو نقطة علام)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B).withOpacity(0.2),
                      foregroundColor: const Color(0xFFF59E0B),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    ),
                    onPressed: _detectGPS,
                    icon: const Icon(Icons.my_location, size: 18),
                    label: const Text('موقعي', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _destCtrl,
                decoration: const InputDecoration(
                  labelText: 'الوجهة المطلوبة',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 16),
              const Text('عدد الأشخاص الركاب:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  final count = index + 1;
                  final selected = _passengersCount == count;
                  return GestureDetector(
                    onTap: () => setState(() => _passengersCount = count),
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? const Color(0xFFF59E0B) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: selected ? const Color(0xFFF59E0B) : Colors.white24),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: selected ? Colors.black : Colors.white,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFF59E0B),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: _promptContactAndSubmit,
          child: const Text('اطلب تكسي الآن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildActiveRideTracker() {
    final status = _rideData?['status'] ?? 'searching';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            status == 'searching'
                ? '📡 جاري إرسال طلبك لسائقي $_province...'
                : status == 'accepted'
                    ? '✅ الكابتن ${_rideData?['driverName']} قبل طلبك وهو في الطريق إليك!'
                    : '🏁 انتهت الرحلة، نتمنى لك السلامة!',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
          ),
          const SizedBox(height: 12),
          Text('من: ${_rideData?['pickup']}'),
          Text('إلى: ${_rideData?['destination']}'),
          Text('عدد الركاب: ${_rideData?['passengers']} أشخاص'),
          if (status == 'accepted') ...[
            const Divider(height: 24),
            Text('السيارة: ${_rideData?['driverCar']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('هاتف السائق: ${_rideData?['driverPhone']}'),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RideChatScreen(
                      rideId: _activeRideId!,
                      senderRole: 'الزبون',
                      senderPhone: _rideData?['passengerPhone'] ?? '',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.chat),
              label: const Text('محادثة السائق مباشرة', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
          const SizedBox(height: 12),
          TextButton(
            onPressed: () async {
              await CloudSyncService.setNode('rides/$_activeRideId', null);
              setState(() {
                _activeRideId = null;
                _rideData = null;
              });
            },
            child: Text(
              status == 'completed' ? 'طلب رحلة جديدة' : 'إلغاء الطلب',
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. شاشة تسجيل ودخول السائقين (اختيار المحافظة + إرسال طلب رمز دخول للادمن)
// ============================================================================
class DriverAuthScreen extends StatefulWidget {
  const DriverAuthScreen({super.key});

  @override
  State<DriverAuthScreen> createState() => _DriverAuthScreenState();
}

class _DriverAuthScreenState extends State<DriverAuthScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _carCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  String _selectedProvince = 'دمشق';
  final List<String> _provinces = ['دمشق', 'حلب', 'حمص', 'اللاذقية', 'طرطوس', 'حماة', 'إدلب', 'درعا'];
  bool _codeRequested = false;

  Future<void> _requestCodeFromAdmin() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty || _nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل الاسم ورقم الهاتف أولاً')));
      return;
    }

    final drivers = await CloudSyncService.getNode('drivers');
    if (drivers.containsKey(phone)) {
      if (drivers[phone]['banned'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('حسابك محظور من قبل الإدارة'), backgroundColor: Colors.red),
          );
        }
        return;
      }
      setState(() => _codeRequested = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أنت مسجل مسبقاً، أدخل رمز الدخول المرسل لك عبر واتساب')),
        );
      }
      return;
    }

    await CloudSyncService.setNode('pending_drivers/$phone', {
      'name': ProfanityFilter.clean(_nameCtrl.text.trim()),
      'phone': phone,
      'car': ProfanityFilter.clean(_carCtrl.text.trim()),
      'province': _selectedProvince,
      'requestedAt': DateTime.now().toIso8601String(),
    });

    setState(() => _codeRequested = true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إرسال طلبك للإدارة! سيصلك رمز الدخول عبر واتساب على رقمك فور التفعيل.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  Future<void> _verifyAndLogin() async {
    final phone = _phoneCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    final drivers = await CloudSyncService.getNode('drivers');

    if (drivers.containsKey(phone)) {
      final d = Map<String, dynamic>.from(drivers[phone]);
      if (d['banned'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حظر هذا الحساب'), backgroundColor: Colors.red));
        }
        return;
      }
      if (d['otp'] == otp) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => DriverDashboardScreen(driverData: d)),
          );
        }
        return;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رمز الدخول غير صحيح أو لم يتم تفعيل حسابك من الإدارة بعد'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بوابة السائقين'), backgroundColor: const Color(0xFF020617)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تسجيل / دخول السائق',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
            ),
            const SizedBox(height: 6),
            const Text(
              'ملاحظة: للتجربة السريعة يمكنك الدخول برقم 0933111222 والرمز 4821',
              style: TextStyle(fontSize: 11, color: Colors.white54),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم السائق الكامل', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الهاتف (واتساب)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _carCtrl,
              decoration: const InputDecoration(labelText: 'نوع السيارة ورقم اللوحة', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedProvince,
              decoration: const InputDecoration(labelText: 'محافظة العمل (لعزل الغروبات والطلبات)', border: OutlineInputBorder()),
              items: _provinces.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedProvince = v);
              },
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E293B), padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _requestCodeFromAdmin,
              child: const Text('طلب رمز دخول من الإدارة (عبر واتساب)'),
            ),
            const Divider(height: 32),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'أدخل رمز الدخول المرسل إليك عبر واتساب',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: _verifyAndLogin,
              child: const Text('دخول إلى لوحة السائق', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 4. لوحة السائق (استلام الطلب، خريطة رسم الطريق للزبون، إنهاء الرحلة، وغروب المحافظة)
// ============================================================================
class DriverDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> driverData;
  const DriverDashboardScreen({super.key, required this.driverData});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen> {
  List<Map<String, dynamic>> _availableRides = [];
  Map<String, dynamic>? _currentRide;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refreshRides();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refreshRides());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshRides() async {
    final ridesMap = await CloudSyncService.getNode('rides');
    final myProv = widget.driverData['province'];
    final myPhone = widget.driverData['phone'];

    List<Map<String, dynamic>> searching = [];
    Map<String, dynamic>? activeForMe;

    ridesMap.forEach((key, val) {
      final r = Map<String, dynamic>.from(val);
      if (r['status'] == 'accepted' && r['driverPhone'] == myPhone) {
        activeForMe = r;
      } else if (r['status'] == 'searching' && r['province'] == myProv) {
        searching.add(r);
      }
    });

    if (mounted) {
      setState(() {
        _availableRides = searching;
        _currentRide = activeForMe;
      });
    }
  }

  Future<void> _acceptRide(Map<String, dynamic> ride) async {
    final rideId = ride['id'];
    ride['status'] = 'accepted';
    ride['driverName'] = widget.driverData['name'];
    ride['driverPhone'] = widget.driverData['phone'];
    ride['driverCar'] = widget.driverData['car'];

    await CloudSyncService.setNode('rides/$rideId', ride);
    await CloudSyncService.setNode('drivers/${widget.driverData['phone']}/status', 'busy');
    _refreshRides();
  }

  Future<void> _completeRide() async {
    if (_currentRide == null) return;
    final rideId = _currentRide!['id'];
    _currentRide!['status'] = 'completed';
    await CloudSyncService.setNode('rides/$rideId', _currentRide);
    await CloudSyncService.setNode('drivers/${widget.driverData['phone']}/status', 'free');
    setState(() => _currentRide = null);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إنهاء الرحلة وحالتك الآن: فاضي ومتاح لطلبات جديدة')),
      );
    }
  }

  Future<void> _openNavigationMap(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prov = widget.driverData['province'];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF020617),
        title: Text('كابتن ${widget.driverData['name']} ($prov)', style: const TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            icon: const Icon(Icons.forum, color: Color(0xFFF59E0B)),
            tooltip: 'غروب سائقي $prov',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProvinceGroupChatScreen(
                    province: prov,
                    driverName: widget.driverData['name'],
                    driverPhone: widget.driverData['phone'],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _currentRide != null ? _buildCurrentRidePanel() : _buildIncomingRidesList(),
      ),
    );
  }

  Widget _buildCurrentRidePanel() {
    final lat = (_currentRide!['lat'] ?? 33.5138).toDouble();
    final lng = (_currentRide!['lng'] ?? 36.2765).toDouble();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF10B981), width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('🚖 أنت في رحلة حالياً', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                const SizedBox(height: 10),
                Text('الزبون: ${_currentRide!['passengerName']} (${_currentRide!['passengerPhone']})'),
                Text('نقطة الانطلاق: ${_currentRide!['pickup']}', style: const TextStyle(color: Color(0xFFF59E0B))),
                Text('الوجهة: ${_currentRide!['destination']}'),
                Text('عدد الركاب: ${_currentRide!['passengers']} أشخاص'),
                const SizedBox(height: 16),
                // خريطة بصرية مرسومة للمسار + زر الملاحة الحية
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: CustomPaint(
                    painter: RouteSketchPainter(),
                    child: const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 95),
                        child: Text('مسار السير المرسوم نحو موقع الزبون', style: TextStyle(fontSize: 11, color: Colors.white60)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent, foregroundColor: Colors.white),
                  onPressed: () => _openNavigationMap(lat, lng),
                  icon: const Icon(Icons.navigation),
                  label: const Text('فتح الخريطة ورسم الطريق الحي (GPS)'),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RideChatScreen(
                          rideId: _currentRide!['id'],
                          senderRole: 'السائق (${widget.driverData['name']})',
                          senderPhone: widget.driverData['phone'],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat),
                  label: const Text('محادثة الزبون', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: _completeRide,
                  child: const Text('🏁 انتهت الرحلة (تغيير حالتي إلى فاضي)', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingRidesList() {
    if (_availableRides.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📡', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 10),
            Text('حالتك: فاضي • بانتظار طلبات في ${widget.driverData['province']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('اضغط على أيقونة المحادثة في الأعلى لدخول غروب سائقي محافظتك', style: TextStyle(fontSize: 12, color: Colors.white54)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _availableRides.length,
      itemBuilder: (_, i) {
        final r = _availableRides[i];
        return Card(
          color: const Color(0xFF1E293B),
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('طلب في ${r['province']}', style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold)),
                    Chip(label: Text('${r['passengers']} ركاب', style: const TextStyle(fontSize: 11))),
                  ],
                ),
                Text('الانطلاق: ${r['pickup']}'),
                Text('الوجهة: ${r['destination']}'),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
                  onPressed: () => _acceptRide(r),
                  child: const Text('قبول الطلب والانطلاق للزبون', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class RouteSketchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white12
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke;

    final pathPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(40, size.height - 30)
      ..quadraticBezierTo(size.width * 0.4, size.height * 0.2, size.width - 45, 35);

    canvas.drawPath(path, roadPaint);
    canvas.drawPath(path, pathPaint);

    canvas.drawCircle(Offset(40, size.height - 30), 7, Paint()..color = const Color(0xFF10B981));
    canvas.drawCircle(Offset(size.width - 45, 35), 7, Paint()..color = Colors.redAccent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// 5. شاشة المحادثة بين السائق والزبون (مع تشفير الكلمات البذيئة والحظر)
// ============================================================================
class RideChatScreen extends StatefulWidget {
  final String rideId;
  final String senderRole;
  final String senderPhone;
  const RideChatScreen({super.key, required this.rideId, required this.senderRole, required this.senderPhone});

  @override
  State<RideChatScreen> createState() => _RideChatScreenState();
}

class _RideChatScreenState extends State<RideChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  List<dynamic> _messages = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadMsgs();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _loadMsgs());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMsgs() async {
    final rides = await CloudSyncService.getNode('rides');
    if (rides.containsKey(widget.rideId) && mounted) {
      setState(() {
        _messages = List<dynamic>.from(rides[widget.rideId]['messages'] ?? []);
      });
    }
  }

  Future<void> _sendMsg() async {
    final raw = _msgCtrl.text.trim();
    if (raw.isEmpty) return;

    final cleaned = ProfanityFilter.clean(raw);
    if (ProfanityFilter.hasProfanity(raw)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تشفير الكلمات غير اللائقة تلقائياً. التكرار يعرضك للحظر!'), backgroundColor: Colors.orange),
      );
    }

    _messages.add({
      'sender': widget.senderRole,
      'phone': widget.senderPhone,
      'text': cleaned,
      'time': '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
    });
    _msgCtrl.clear();
    await CloudSyncService.setNode('rides/${widget.rideId}/messages', _messages);
    setState(() {});
  }

  Future<void> _banUser(String phone) async {
    if (phone.isEmpty) return;
    await CloudSyncService.setNode('banned_users/$phone', true);
    await CloudSyncService.setNode('drivers/$phone/banned', true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حظر المستخدم المسيء من النظام نهائياً'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('محادثة الرحلة المباشرة'), backgroundColor: const Color(0xFF020617)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                final isMe = m['sender'] == widget.senderRole;
                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMe ? const Color(0xFFF59E0B).withOpacity(0.25) : const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${m['sender']} • ${m['time']}', style: const TextStyle(fontSize: 10, color: Colors.white54)),
                            if (!isMe) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => _banUser(m['phone'] ?? ''),
                                child: const Text('🚫 حظر المسيء', style: TextStyle(fontSize: 10, color: Colors.redAccent)),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(m['text'] ?? '', style: const TextStyle(fontSize: 14)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    decoration: const InputDecoration(hintText: 'اكتب رسالتك هنا...', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
                  icon: const Icon(Icons.send),
                  onPressed: _sendMsg,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 6. غروب مراسلة السائقين المعزول حسب المحافظة
// ============================================================================
class ProvinceGroupChatScreen extends StatefulWidget {
  final String province;
  final String driverName;
  final String driverPhone;
  const ProvinceGroupChatScreen({super.key, required this.province, required this.driverName, required this.driverPhone});

  @override
  State<ProvinceGroupChatScreen> createState() => _ProvinceGroupChatScreenState();
}

class _ProvinceGroupChatScreenState extends State<ProvinceGroupChatScreen> {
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
    final chats = await CloudSyncService.getNode('province_chats');
    if (mounted) {
      setState(() {
        _msgs = List<dynamic>.from(chats[widget.province] ?? []);
      });
    }
  }

  Future<void> _send() async {
    final raw = _ctrl.text.trim();
    if (raw.isEmpty) return;
    final cleanText = ProfanityFilter.clean(raw);
    _msgs.add({
      'name': widget.driverName,
      'phone': widget.driverPhone,
      'text': cleanText,
    });
    _ctrl.clear();
    await CloudSyncService.setNode('province_chats/${widget.province}', _msgs);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('غروب سائقي محافظة ${widget.province}'), backgroundColor: const Color(0xFF020617)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _msgs.length,
              itemBuilder: (_, i) {
                final m = _msgs[i];
                return Card(
                  color: const Color(0xFF1E293B),
                  child: ListTile(
                    title: Text(m['name'] ?? '', style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 12, fontWeight: FontWeight.bold)),
                    subtitle: Text(m['text'] ?? '', style: const TextStyle(color: Colors.white)),
                    trailing: IconButton(
                      icon: const Icon(Icons.block, color: Colors.redAccent, size: 18),
                      tooltip: 'حظر السائق المسيء',
                      onPressed: () async {
                        await CloudSyncService.setNode('drivers/${m['phone']}/banned', true);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حظر السائق المسيء')));
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    decoration: InputDecoration(hintText: 'راسل سائقي ${widget.province}...', border: const OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
                  icon: const Icon(Icons.send),
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 7. لوحة الإدارة (تسجيل بالإيميل، توليد رمز دخول واتساب للسائقين، مراقبة الفاضي والمشغول، إضافة وحذف)
// ============================================================================
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController _emailCtrl = TextEditingController(text: CloudConfig.adminEmail);
  final TextEditingController _passCtrl = TextEditingController(text: CloudConfig.adminPass);
  final TextEditingController _secretCodeCtrl = TextEditingController();

  void _login() {
    if (_emailCtrl.text.trim() == CloudConfig.adminEmail && 
        _passCtrl.text.trim() == CloudConfig.adminPass && 
        _secretCodeCtrl.text.trim() == CloudConfig.adminSecretCode) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen()));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('بيانات الدخول أو الكود الخاص بالادمن غير صحيح'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دخول الإدارة المحمي'), backgroundColor: const Color(0xFF020617)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('تسجيل دخول المدير (Admin)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B))),
              const SizedBox(height: 6),
              const Text('ملاحظة للتجربة: الكود السري للادمن هو SHAM-ADMIN-777', style: TextStyle(fontSize: 11, color: Colors.white54)),
              const SizedBox(height: 16),
              TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'البريد الإلكتروني', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _secretCodeCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'الكود الخاص بالادمن (Secret Code)', border: OutlineInputBorder())),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: _login,
                child: const Text('دخول لوحة الإدارة', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Map<String, dynamic> _drivers = {};
  Map<String, dynamic> _pending = {};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _loadData());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    final d = await CloudSyncService.getNode('drivers');
    final p = await CloudSyncService.getNode('pending_drivers');
    if (mounted) {
      setState(() {
        _drivers = d;
        _pending = p;
      });
    }
  }

  Future<void> _approveAndSendWhatsApp(Map<String, dynamic> req) async {
    final phone = req['phone'];
    final code = (1000 + (DateTime.now().millisecondsSinceEpoch % 8999)).toString();

    await CloudSyncService.setNode('drivers/$phone', {
      'name': req['name'],
      'phone': phone,
      'car': req['car'],
      'province': req['province'],
      'status': 'free',
      'approved': true,
      'otp': code,
      'banned': false,
    });
    await CloudSyncService.setNode('pending_drivers/$phone', null);
    _loadData();

    // فتح واتساب لإرسال الرمز مباشرة لرقم السائق
    String intlPhone = phone.startsWith('0') ? '963${phone.substring(1)}' : phone;
    final msg = Uri.encodeComponent('مرحباً كابتن ${req['name']}، تم تفعيل حسابك في شام تكسي (${req['province']}). رمز الدخول الخاص بك هو: $code');
    final waUrl = Uri.parse('https://wa.me/$intlPhone?text=$msg');
    if (await canLaunchUrl(waUrl)) {
      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم توليد الرمز $code للسائق $phone')),
      );
    }
  }

  void _showAddDriverDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final carCtrl = TextEditingController();
    String prov = 'دمشق';

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة سائق جديد يدوياً'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم السائق')),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
            TextField(controller: carCtrl, decoration: const InputDecoration(labelText: 'السيارة واللوحة')),
            DropdownButtonFormField<String>(
              value: prov,
              items: ['دمشق', 'حلب', 'حمص', 'اللاذقية', 'طرطوس', 'حماة', 'إدلب', 'درعا']
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: (v) {
                if (v != null) prov = v;
              },
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (phoneCtrl.text.trim().isEmpty) return;
              await _approveAndSendWhatsApp({
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'car': carCtrl.text.trim(),
                'province': prov,
              });
              if (mounted) Navigator.pop(context);
            },
            child: const Text('إضافة وإرسال الرمز واتساب'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final freeCount = _drivers.values.where((d) => d['status'] == 'free' && d['banned'] != true).length;
    final busyCount = _drivers.values.where((d) => d['status'] == 'busy').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الإدارة • السائقين'),
        backgroundColor: const Color(0xFF020617),
        actions: [
          IconButton(icon: const Icon(Icons.person_add, color: Color(0xFF10B981)), onPressed: _showAddDriverDialog),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      Text('$freeCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                      const Text('سائق فاضي الآن', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFF59E0B).withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      Text('$busyCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B))),
                      const Text('سائق في رحلة', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_pending.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('طلبات تسجيل سائقين جدد (بانتظار رمز الواتساب):', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF59E0B))),
            const SizedBox(height: 8),
            ..._pending.values.map((req) => Card(
                  color: const Color(0xFF1E293B),
                  child: ListTile(
                    title: Text('${req['name']} (${req['province']})'),
                    subtitle: Text('${req['phone']} • ${req['car']}'),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.black),
                      onPressed: () => _approveAndSendWhatsApp(Map<String, dynamic>.from(req)),
                      child: const Text('توليد وإرسال واتساب', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ),
                )),
          ],
          const SizedBox(height: 20),
          const Text('قائمة السائقين المعتمدين:', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._drivers.entries.map((e) {
            final d = Map<String, dynamic>.from(e.value);
            final isBusy = d['status'] == 'busy';
            final isBanned = d['banned'] == true;
            return Card(
              color: const Color(0xFF1E293B),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isBanned ? Colors.red : (isBusy ? const Color(0xFFF59E0B) : const Color(0xFF10B981)),
                  child: Text(isBanned ? '🚫' : (isBusy ? '🚖' : '✅')),
                ),
                title: Text('${d['name']} (${d['province']})'),
                subtitle: Text('${d['phone']} • الرمز: ${d['otp']} • ${isBusy ? "في رحلة" : "فاضي"}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                  tooltip: 'إزالة السائق',
                  onPressed: () async {
                    await CloudSyncService.setNode('drivers/${e.key}', null);
                    _loadData();
                  },
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
