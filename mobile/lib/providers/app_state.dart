import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';
import '../models/telemetry_data.dart';
import '../models/trip_session.dart';
import '../services/ble_service.dart';

class AppState extends ChangeNotifier {
  bool _isLoggedIn = false;
  String? _userEmail;
  UserProfile? _profile;
  List<TripSession> _history = [];
  TripSession? _activeSession;
  
  // Active warnings state
  String? _activeAlert;
  int _lastAlertLevel = 0; // 0=none, 1=attention, 2=danger, 3=extreme
  DateTime? _lastAlertTime;

  // Getters
  bool get isLoggedIn => _isLoggedIn;
  String? get userEmail => _userEmail;
  UserProfile? get profile => _profile;
  List<TripSession> get history => _history;
  TripSession? get activeSession => _activeSession;
  String? get activeAlert => _activeAlert;
  int get lastAlertLevel => _lastAlertLevel;

  static const String _keyProfile = 'coolira_profile';
  static const String _keyHistory = 'coolira_history';
  static const String _keyUserEmail = 'coolira_user_email';
  static const String _keyIsLoggedIn = 'coolira_logged_in';

  AppState() {
    loadSavedData();
  }

  // --- Auth Flow ---
  Future<bool> login(String email, String password) async {
    // Simulated authentication success
    _isLoggedIn = true;
    _userEmail = email;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, true);
    await prefs.setString(_keyUserEmail, email);
    
    // Set default profile if none exists
    if (_profile == null) {
      _profile = UserProfile.defaultProfile();
      await saveProfile();
    }
    
    notifyListeners();
    return true;
  }

  Future<bool> register(String name, String email, String password) async {
    _isLoggedIn = true;
    _userEmail = email;
    _profile = UserProfile.defaultProfile()..name = name;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, true);
    await prefs.setString(_keyUserEmail, email);
    await saveProfile();
    
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    _isLoggedIn = false;
    _userEmail = null;
    _activeSession = null;
    _activeAlert = null;
    _lastAlertLevel = 0;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, false);
    await prefs.remove(_keyUserEmail);
    notifyListeners();
  }

  // --- Profile Management ---
  Future<void> saveProfile() async {
    if (_profile == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProfile, json.encode(_profile!.toJson()));
    notifyListeners();
  }

  Future<void> updateProfile(UserProfile newProfile) async {
    _profile = newProfile;
    await saveProfile();
  }

  // --- Persistence ---
  Future<void> loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    _isLoggedIn = prefs.getBool(_keyIsLoggedIn) ?? false;
    _userEmail = prefs.getString(_keyUserEmail);

    final profileString = prefs.getString(_keyProfile);
    if (profileString != null) {
      _profile = UserProfile.fromJson(json.decode(profileString));
    }

    final historyString = prefs.getString(_keyHistory);
    if (historyString != null) {
      final List decoded = json.decode(historyString);
      _history = decoded.map((item) => TripSession.fromJson(item)).toList();
    }
    
    notifyListeners();
  }

  Future<void> saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = json.encode(_history.map((s) => s.toJson()).toList());
    await prefs.setString(_keyHistory, jsonString);
  }

  // --- Session Telemetry Logs ---
  void startSession() {
    if (_activeSession != null) return;
    _activeSession = TripSession(
      id: 'session_${DateTime.now().millisecondsSinceEpoch}',
      startTime: DateTime.now(),
      telemetryPoints: [],
    );
    _activeAlert = null;
    _lastAlertLevel = 0;
    _lastAlertTime = null;
    notifyListeners();
  }

  void updateTelemetryPoint(TelemetryData data, BleService bleService) {
    if (_activeSession == null) return;
    _activeSession!.telemetryPoints.add(data);

    // Calculate dynamic risk indices as the session evolves
    if (_profile != null) {
      _activeSession!.calculateRiskScore(_profile!);
    }

    // Check for alerts and eskalasi
    _checkHeatStressAlert(data, bleService);
    notifyListeners();
  }

  void clearAlert() {
    _activeAlert = null;
    notifyListeners();
  }

  void _checkHeatStressAlert(TelemetryData data, BleService bleService) {
    double hi = data.heatIndex;
    int currentLevel = 0;
    String? alertMsg;

    if (hi >= 41.0) {
      currentLevel = 3;
      alertMsg = "🚨 BAHAYA EKSTREM: Suhu helm mencapai ${hi.toStringAsFixed(1)}°C! Kipas diaktifkan 100%. Segera menepi dan istirahat!";
    } else if (hi >= 38.0) {
      currentLevel = 2;
      alertMsg = "🔶 BAHAYA: Heat Index tinggi (${hi.toStringAsFixed(1)}°C). Disarankan mencari tempat teduh.";
    } else if (hi >= 32.0) {
      currentLevel = 1;
      alertMsg = "⚠️ PERHATIAN: Suhu di dalam helm hangat (${hi.toStringAsFixed(1)}°C). Pastikan terhidrasi.";
    }

    // Trigger alerts if the level increased, or if 5 minutes cooled down
    if (currentLevel > 0 && 
        (currentLevel > _lastAlertLevel || 
         _lastAlertTime == null || 
         DateTime.now().difference(_lastAlertTime!).inMinutes >= 5)) {
      
      _activeAlert = alertMsg;
      _lastAlertLevel = currentLevel;
      _lastAlertTime = DateTime.now();
      _activeSession!.alertCount += 1;

      // Automated fan triggers for level 3
      if (currentLevel == 3 && bleService.isSimulationMode) {
        bleService.sendFanCommand(FanSpeed.high, false); // force high manual override
      }
    } else if (currentLevel == 0 && _lastAlertLevel > 0) {
      // Clear alert when temperature drops down
      _activeAlert = null;
      _lastAlertLevel = 0;
    }
  }

  Future<void> stopSession(BleService bleService) async {
    if (_activeSession == null) return;
    _activeSession!.endTime = DateTime.now();

    if (_profile != null) {
      _activeSession!.calculateRiskScore(_profile!);
    }

    // Generate recommendations
    _activeSession!.aiRecommendation = await _fetchAiRecommendation(_activeSession!);

    _history.insert(0, _activeSession!);
    _activeSession = null;
    _activeAlert = null;
    _lastAlertLevel = 0;

    await saveHistory();
    notifyListeners();
  }

  Future<String> _fetchAiRecommendation(TripSession session) async {
    // Try to reach Node.js local backend, fallback to local rule-based engine if unavailable
    const String backendUrl = 'http://localhost:3000/api/recommendation';
    try {
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'profile': _profile?.toJson(),
          'session': {
            'durationInMinutes': session.durationInMinutes,
            'avgTemperature': session.avgTemperature,
            'avgHumidity': session.avgHumidity,
            'riskScore': session.malasseziaRiskScore,
            'alertCount': session.alertCount,
          }
        }),
      ).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['recommendation'] ?? "Saran AI tidak ditemukan.";
      }
    } catch (e) {
      debugPrint("Backend request failed, using local offline AI recommendation engine: $e");
    }

    // Offline AI Recommendation Generator (Local fallback)
    return _generateLocalRecommendation(session);
  }

  String _generateLocalRecommendation(TripSession session) {
    double risk = session.malasseziaRiskScore;
    String name = _profile?.name ?? 'Pengendara';
    String scalp = _profile?.scalpType ?? 'Normal';

    String introduction = "Halo $name, berdasarkan data sensor helm selama perjalanan sepanjang ${session.durationInMinutes.toStringAsFixed(0)} menit, ";
    String analysis = "";
    List<String> advice = [];

    if (risk <= 30) {
      analysis = "tingkat risiko infeksi kulit kepala (Malassezia) Anda adalah **Rendah** (${risk.toStringAsFixed(0)}/100). Lingkungan mikro helm Anda cukup terjaga dengan kelembapan rata-rata ${session.avgHumidity.toStringAsFixed(0)}%.";
      advice.add("Keramas rutin seperti biasa 2-3 kali seminggu.");
      advice.add("Pastikan helm dijemur di area ber-ventilasi baik setelah digunakan.");
      advice.add("Liner helm cukup dicuci 1 kali setiap bulan.");
    } else if (risk <= 60) {
      analysis = "tingkat risiko infeksi kulit kepala (Malassezia) Anda berada di kategori **Sedang** (${risk.toStringAsFixed(0)}/100). Paparan kelembapan (${session.avgHumidity.toStringAsFixed(0)}%) dan keringat mulai memicu proliferasi jamur.";
      advice.add("Disarankan keramas minimal 1 kali sehari atau setiap setelah perjalanan panjang menggunakan sampo lembut.");
      advice.add("Jangan langsung memakai helm saat rambut masih basah setelah keramas.");
      advice.add("Gunakan pelapis dalam (helmet liner) sekali pakai atau cuci liner kain Anda setiap 2 minggu.");
    } else if (risk <= 80) {
      analysis = "tingkat risiko infeksi kulit kepala (Malassezia) Anda adalah **Tinggi** (${risk.toStringAsFixed(0)}/100). Suhu rata-rata helm mencapai ${session.avgTemperature.toStringAsFixed(1)}°C dan kelembapan sangat lembap (${session.avgHumidity.toStringAsFixed(0)}%), kondisi optimal bagi jamur dermatitis seboroik.";
      advice.add("Gunakan sampo anti-jamur yang mengandung Zinc Pyrithione (ZPT), Ketoconazole 1%, atau Selenium Sulfida 2-3 kali seminggu.");
      advice.add("Biarkan ventilasi helm terbuka dan aktifkan kipas pada kecepatan MEDIUM/HIGH selama perjalanan.");
      advice.add("Cuci helm bagian dalam secara menyeluruh seminggu sekali.");
      advice.add("Batasi pemakaian helm kontinu maksimal 1.5 jam, luangkan waktu 10 menit untuk membuka helm dan menganginkan kepala.");
    } else {
      analysis = "tingkat risiko infeksi kulit kepala (Malassezia) Anda **SANGAT TINGGI** (${risk.toStringAsFixed(0)}/100). Lingkungan dalam helm Anda sangat oklusif, lembap, dan panas. Kepala Anda rentan terkena dermatitis seboroik, ketombe parah, dan ketidaknyamanan termal.";
      advice.add("🚨 WAJIB: Gunakan sampo medis Ketoconazole 2% (tersedia di apotek) selama 2 minggu berturut-turut.");
      advice.add("🚨 Batasi perjalanan tanpa jeda. Istirahatkan kepala setiap 45 menit berkendara.");
      advice.add("🚨 Ganti liner helm kain Anda dengan yang bersih setiap 2-3 hari sekali.");
      advice.add("🚨 Jika muncul ruam kemerahan, kerak kekuningan, dan gatal hebat di kulit kepala, segera konsultasikan ke dokter kulit (dermatologis).");
    }

    String suggestions = "\n\n**Rekomendasi Tindakan:**\n" + advice.map((a) => "- $a").join("\n");
    return "$introduction $analysis $suggestions";
  }

  // Clear session history
  Future<void> clearHistory() async {
    _history.clear();
    await saveHistory();
    notifyListeners();
  }
}
