import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/ble_service.dart';
import '../models/telemetry_data.dart';
import 'profile_screen.dart';
import 'history_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with SingleTickerProviderStateMixin {
  late AnimationController _fanAnimationController;
  Timer? _sessionTimer;
  Duration _sessionDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _fanAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _fanAnimationController.dispose();
    _sessionTimer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _sessionTimer?.cancel();
    _sessionDuration = Duration.zero;
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _sessionDuration = Duration(seconds: _sessionDuration.inSeconds + 1);
      });
    });
  }

  void _stopTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = null;
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    final hours = duration.inHours > 0 ? "${twoDigits(duration.inHours)}:" : "";
    return "$hours$minutes:$seconds";
  }

  void _updateFanAnimationSpeed(FanSpeed speed) {
    if (speed == FanSpeed.off) {
      if (_fanAnimationController.isAnimating) {
        _fanAnimationController.stop();
      }
    } else {
      if (!_fanAnimationController.isAnimating) {
        _fanAnimationController.repeat();
      }
      // Speed adjustments
      switch (speed) {
        case FanSpeed.low:
          _fanAnimationController.duration = const Duration(seconds: 3);
          break;
        case FanSpeed.medium:
          _fanAnimationController.duration = const Duration(seconds: 1);
          break;
        case FanSpeed.high:
          _fanAnimationController.duration = const Duration(milliseconds: 300);
          break;
        default:
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final bleService = Provider.of<BleService>(context);
    final telemetry = bleService.currentTelemetry;

    // Direct listener for telemetry to record into active session
    if (appState.activeSession != null && telemetry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Only append if it's a new reading (different timestamp)
        final points = appState.activeSession!.telemetryPoints;
        if (points.isEmpty || points.last.timestamp != telemetry.timestamp) {
          appState.updateTelemetryPoint(telemetry, bleService);
        }
      });
    }

    // Update Fan Animation based on telemetry
    if (telemetry != null) {
      _updateFanAnimationSpeed(telemetry.fanSpeed);
    } else {
      _updateFanAnimationSpeed(FanSpeed.off);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Slate 900
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.legend_toggle, color: Color(0xFF06B6D4)),
            const SizedBox(width: 8),
            const Text(
              "COOLIRA",
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.white, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_outlined, color: Colors.white),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const HistoryScreen()),
            ),
            tooltip: "Riwayat Perjalanan",
          ),
          IconButton(
            icon: const Icon(Icons.person_outline, color: Colors.white),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            ),
            tooltip: "Profil",
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () {
              appState.logout();
              Navigator.of(context).pushReplacementNamed('/login');
            },
            tooltip: "Logout",
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background Gradient Orbs
          Positioned(
            top: 40,
            right: -60,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF06B6D4).withOpacity(0.08),
                blurRadius: 80,
              ),
            ),
          ),

          Column(
            children: [
              // Heat Stress Alert Banner
              if (appState.activeAlert != null)
                Container(
                  width: double.infinity,
                  color: appState.lastAlertLevel == 3 
                      ? const Color(0xFFEF4444) // Red
                      : appState.lastAlertLevel == 2 
                          ? const Color(0xFFF97316) // Orange
                          : const Color(0xFFEAB308), // Yellow
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          appState.activeAlert!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white, size: 20),
                        onPressed: () => appState.clearAlert(),
                      )
                    ],
                  ),
                ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // BLE Status & Connection Card
                      _buildBleCard(bleService),
                      const SizedBox(height: 20),

                      // Session Controls Card
                      _buildSessionControlsCard(appState, bleService),
                      const SizedBox(height: 20),

                      // Main Metrics Panel (Temperature / Humidity / Heat Index)
                      if (telemetry != null) ...[
                        _buildTelemetryMetrics(telemetry),
                        const SizedBox(height: 20),
                        _buildFanAndSolarMetrics(telemetry, bleService),
                      ] else ...[
                        _buildEmptyTelemetryPrompt(),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBleCard(BleService bleService) {
    Color statusColor = Colors.redAccent;
    if (bleService.isConnected) {
      statusColor = bleService.isSimulationMode ? const Color(0xFF06B6D4) : Colors.greenAccent;
    } else if (bleService.isConnecting) {
      statusColor = Colors.yellowAccent;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.between,
            children: [
              Row(
                children: [
                  Icon(
                    bleService.isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                    color: statusColor,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Status Perangkat",
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        bleService.statusMessage,
                        style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  const Text("Mode Demo", style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
                  Switch(
                    value: bleService.isSimulationMode,
                    activeColor: const Color(0xFF06B6D4),
                    onChanged: (val) {
                      bleService.setSimulationMode(val);
                    },
                  )
                ],
              )
            ],
          ),
          
          if (!bleService.isConnected && !bleService.isSimulationMode) ...[
            const Divider(color: Color(0xFF334155), height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "Hubungkan ke modul ESP32 helm Anda.",
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: bleService.isScanning ? null : () => bleService.startScan(),
                  icon: bleService.isScanning 
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.search, size: 16),
                  label: Text(bleService.isScanning ? "Mencari..." : "Pindai Helm"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF06B6D4),
                    foregroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            
            if (bleService.discoveredDevices.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                maxHeight: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: bleService.discoveredDevices.length,
                  itemBuilder: (context, idx) {
                    final device = bleService.discoveredDevices[idx];
                    return ListTile(
                      dense: true,
                      title: Text(device.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: Text(device.id, style: const TextStyle(color: Color(0xFF64748B))),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 12, color: Color(0xFF06B6D4)),
                      onTap: () => bleService.connectToDevice(device.id),
                    );
                  },
                ),
              )
            ]
          ] else if (bleService.isConnected && !bleService.isSimulationMode) ...[
            const Divider(color: Color(0xFF334155), height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Terhubung ke modul fisik.", style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
                TextButton(
                  onPressed: () => bleService.disconnectDevice(),
                  child: const Text("Putuskan", style: TextStyle(color: Colors.redAccent)),
                )
              ],
            )
          ]
        ],
      ),
    );
  }

  Widget _buildSessionControlsCard(AppState appState, BleService bleService) {
    bool hasActive = appState.activeSession != null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.between,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasActive ? "SEDANG BERKENDARA" : "PERJALANAN SELESAI",
                style: TextStyle(
                  color: hasActive ? const Color(0xFF06B6D4) : const Color(0xFF64748B),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 1.0
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hasActive ? "Durasi: ${_formatDuration(_sessionDuration)}" : "Siap untuk perjalanan baru",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: () {
              if (hasActive) {
                _stopTimer();
                appState.stopSession(bleService);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text("Perjalanan disimpan! Saran AI telah ditambahkan ke Riwayat."),
                    backgroundColor: const Color(0xFF06B6D4),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              } else {
                if (!bleService.isConnected) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text("Hubungkan ke helm atau aktifkan Mode Demo terlebih dahulu."),
                      backgroundColor: const Color(0xFFEF4444),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                  return;
                }
                _startTimer();
                appState.startSession();
              }
            },
            icon: Icon(hasActive ? Icons.stop : Icons.play_arrow),
            label: Text(hasActive ? "Akhiri" : "Mulai"),
            style: ElevatedButton.styleFrom(
              backgroundColor: hasActive ? const Color(0xFFEF4444) : const Color(0xFF06B6D4),
              foregroundColor: hasActive ? Colors.white : const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTelemetryMetrics(TelemetryData data) {
    Color hiColor = Colors.greenAccent;
    switch (data.heatIndexCategory) {
      case 'Perhatian':
        hiColor = const Color(0xFFEAB308);
        break;
      case 'Bahaya':
        hiColor = const Color(0xFFF97316);
        break;
      case 'Bahaya Ekstrem':
        hiColor = const Color(0xFFEF4444);
        break;
    }

    return Column(
      children: [
        // Huge circular ring for Heat Index
        Container(
          height: 200,
          width: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1E293B),
            border: Border.all(color: hiColor.withOpacity(0.3), width: 6),
            boxShadow: [
              BoxShadow(
                color: hiColor.withOpacity(0.1),
                blurRadius: 24,
                spreadRadius: 4,
              )
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "HEAT INDEX",
                style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1.0),
              ),
              const SizedBox(height: 8),
              Text(
                "${data.heatIndex.toStringAsFixed(1)}°C",
                style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: hiColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: hiColor.withOpacity(0.3)),
                ),
                child: Text(
                  data.heatIndexCategory.toUpperCase(),
                  style: TextStyle(color: hiColor, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Grid for Temp and Humidity
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                "SUHU DALAM HELM",
                "${data.temperature.toStringAsFixed(1)}°C",
                Icons.thermostat_outlined,
                const Color(0xFF3B82F6), // Blue
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildMetricCard(
                "KELEMBAPAN",
                "${data.humidity.toStringAsFixed(0)}%",
                Icons.water_drop_outlined,
                const Color(0xFF06B6D4), // Cyan
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.between,
            children: [
              Text(title, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10, fontWeight: FontWeight.bold)),
              Icon(icon, color: color, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildFanAndSolarMetrics(TelemetryData data, BleService bleService) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fan Controller Section
          Row(
            mainAxisAlignment: MainAxisAlignment.between,
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _fanAnimationController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _fanAnimationController.value * 2.0 * 3.14159,
                        child: child,
                      );
                    },
                    child: const Icon(Icons.ac_unit, color: Color(0xFF06B6D4), size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Text("Sirkulasi Kipas Pendingin", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  data.fanSpeed.name.toUpperCase(),
                  style: const TextStyle(color: Color(0xFF06B6D4), fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Fan manual controls
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildFanControlBtn(bleService, data, FanSpeed.off, "OFF"),
              _buildFanControlBtn(bleService, data, FanSpeed.low, "LOW"),
              _buildFanControlBtn(bleService, data, FanSpeed.medium, "MID"),
              _buildFanControlBtn(bleService, data, FanSpeed.high, "HIGH"),
            ],
          ),
          const Divider(color: Color(0xFF334155), height: 32),

          // Solar battery section
          Row(
            mainAxisAlignment: MainAxisAlignment.between,
            children: [
              Row(
                children: [
                  Icon(
                    data.isCharging ? Icons.solar_power_outlined : Icons.battery_std_outlined,
                    color: data.isCharging ? Colors.orangeAccent : const Color(0xFF06B6D4),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Energi Mandiri Surya", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      Text(
                        "Panel Surya CIGS Fleksibel",
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "${data.batteryPercent}%",
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  Text(
                    data.isCharging ? "MENGISI DAYA..." : "BATERAI SAJA",
                    style: TextStyle(
                      color: data.isCharging ? Colors.orangeAccent : const Color(0xFF64748B),
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFanControlBtn(BleService bleService, TelemetryData data, FanSpeed target, String label) {
    bool isSelected = data.fanSpeed == target;
    return GestureDetector(
      onTap: () {
        // Change fan command
        bleService.sendFanCommand(target, false); // disables auto mode
      },
      child: Container(
        width: 65,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF06B6D4) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF06B6D4) : Colors.white.withOpacity(0.04),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyTelemetryPrompt() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: const Column(
        children: [
          Icon(Icons.sensors_off_outlined, color: Color(0xFF64748B), size: 48),
          const SizedBox(height: 16),
          Text(
            "Belum ada data sensor",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            "Aktifkan 'Mode Demo' atau pasangkan helm Anda untuk mulai menerima data telemetri real-time.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
