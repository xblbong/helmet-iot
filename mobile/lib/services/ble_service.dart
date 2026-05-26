import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import '../models/telemetry_data.dart';

class BleService extends ChangeNotifier {
  final _ble = FlutterReactiveBle();

  // BLE State variables
  bool _isConnecting = false;
  bool _isConnected = false;
  String? _connectedDeviceId;
  String _statusMessage = "Terputus";
  List<DiscoveredDevice> _discoveredDevices = [];
  bool _isScanning = false;

  // Telemetry stream
  TelemetryData? _currentTelemetry;
  StreamSubscription? _telemetrySubscription;
  StreamSubscription? _scanSubscription;

  // Simulation mode
  bool _isSimulationMode = false;
  Timer? _simulationTimer;
  double _simTemp = 28.0;
  double _simHum = 65.0;
  int _simBattery = 85;
  bool _simIsCharging = true;
  FanSpeed _simFanSpeed = FanSpeed.off;
  bool _simFanAutoMode = true;

  // Getters
  bool get isConnecting => _isConnecting;
  bool get isConnected => _isConnected;
  String get statusMessage => _statusMessage;
  List<DiscoveredDevice> get discoveredDevices => _discoveredDevices;
  bool get isScanning => _isScanning;
  TelemetryData? get currentTelemetry => _currentTelemetry;
  bool get isSimulationMode => _isSimulationMode;

  // UUID definitions for COOLIRA BLE
  final Uuid _serviceUuid = Uuid.parse("0000ffe0-0000-1000-8000-00805f9b34fb");
  final Uuid _charUuid = Uuid.parse("0000ffe1-0000-1000-8000-00805f9b34fb");

  // Toggle Simulation Mode
  void setSimulationMode(bool enabled) {
    _isSimulationMode = enabled;
    if (_isSimulationMode) {
      _disconnectRealBle();
      _startSimulation();
    } else {
      _stopSimulation();
      _isConnected = false;
      _statusMessage = "Terputus";
      _currentTelemetry = null;
    }
    notifyListeners();
  }

  // --- Real BLE Implementation ---

  void startScan() {
    if (_isSimulationMode) return;
    _discoveredDevices.clear();
    _isScanning = true;
    _statusMessage = "Mencari helm...";
    notifyListeners();

    _scanSubscription?.cancel();
    _scanSubscription = _ble.scanForDevices(
      withServices: [], // scan all
      scanMode: ScanMode.lowLatency,
    ).listen((device) {
      if (device.name.isNotEmpty && 
          (device.name.toUpperCase().contains("COOLIRA") || device.name.toUpperCase().contains("HELMET"))) {
        final index = _discoveredDevices.indexWhere((d) => d.id == device.id);
        if (index == -1) {
          _discoveredDevices.add(device);
          notifyListeners();
        }
      }
    }, onError: (e) {
      _statusMessage = "Scan error: $e";
      _isScanning = false;
      notifyListeners();
    });

    // Auto stop scan after 10 seconds
    Timer(const Duration(seconds: 10), () {
      stopScan();
    });
  }

  void stopScan() {
    _scanSubscription?.cancel();
    _isScanning = false;
    if (!_isConnected && !_isConnecting) {
      _statusMessage = "Scan selesai. Pilih perangkat.";
    }
    notifyListeners();
  }

  void connectToDevice(String deviceId) {
    if (_isSimulationMode) return;
    stopScan();
    _isConnecting = true;
    _statusMessage = "Menghubungkan...";
    notifyListeners();

    _telemetrySubscription?.cancel();
    _telemetrySubscription = _ble.connectToDevice(
      id: deviceId,
      connectionTimeout: const Duration(seconds: 10),
    ).listen((state) {
      if (state.connectionState == DeviceConnectionState.connected) {
        _isConnected = true;
        _isConnecting = false;
        _connectedDeviceId = deviceId;
        _statusMessage = "Terhubung";
        _subscribeToTelemetry(deviceId);
        notifyListeners();
      } else if (state.connectionState == DeviceConnectionState.disconnected) {
        _isConnected = false;
        _isConnecting = false;
        _connectedDeviceId = null;
        _statusMessage = "Terputus";
        _currentTelemetry = null;
        notifyListeners();
      }
    }, onError: (e) {
      _isConnecting = false;
      _isConnected = false;
      _statusMessage = "Gagal menghubungkan: $e";
      notifyListeners();
    });
  }

  void disconnectDevice() {
    if (_isSimulationMode) {
      setSimulationMode(false);
      return;
    }
    _disconnectRealBle();
  }

  void _disconnectRealBle() {
    _telemetrySubscription?.cancel();
    _scanSubscription?.cancel();
    _isConnected = false;
    _isConnecting = false;
    _connectedDeviceId = null;
    _currentTelemetry = null;
    _statusMessage = "Terputus";
    notifyListeners();
  }

  void _subscribeToTelemetry(String deviceId) {
    final characteristic = QualifiedCharacteristic(
      characteristicId: _charUuid,
      serviceId: _serviceUuid,
      deviceId: deviceId,
    );

    _ble.subscribeToCharacteristic(characteristic).listen((data) {
      try {
        final rawString = utf8.decode(data);
        final decoded = json.decode(rawString);
        _currentTelemetry = TelemetryData.fromJson(decoded);
        notifyListeners();
      } catch (e) {
        debugPrint("Error parsing BLE characteristic data: $e");
      }
    }, onError: (e) {
      debugPrint("Subscription error: $e");
    });
  }

  Future<void> sendFanCommand(FanSpeed speed, bool autoMode) async {
    if (_isSimulationMode) {
      _simFanSpeed = speed;
      _simFanAutoMode = autoMode;
      notifyListeners();
      return;
    }

    if (!_isConnected || _connectedDeviceId == null) return;

    final characteristic = QualifiedCharacteristic(
      characteristicId: _charUuid,
      serviceId: _serviceUuid,
      deviceId: _connectedDeviceId!,
    );

    final commandJson = json.encode({
      "fan": speed.index,
      "auto": autoMode ? 1 : 0,
    });
    
    try {
      await _ble.writeCharacteristicWithResponse(characteristic, value: utf8.encode(commandJson));
    } catch (e) {
      debugPrint("Error writing command to BLE: $e");
    }
  }

  // --- Simulation Implementation (Dynamic Thermal Loop) ---

  void _startSimulation() {
    _isConnected = true;
    _statusMessage = "Terhubung (Simulasi)";
    _simTemp = 28.0;
    _simHum = 65.0;
    _simBattery = 85;
    _simIsCharging = true;
    _simFanSpeed = FanSpeed.off;
    _simFanAutoMode = true;

    _updateSimulatedTelemetry();

    // Simulation loop updating every 4 seconds
    _simulationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      // 1. Simulating charging & battery levels
      if (_simIsCharging) {
        _simBattery += 1;
        if (_simBattery >= 100) {
          _simBattery = 100;
          _simIsCharging = false; // Full
        }
      } else {
        _simBattery -= 1;
        if (_simBattery <= 20) {
          _simIsCharging = true; // Auto plug to solar panel simulation
        }
      }

      // 2. Heat accumulation simulation based on fan speed
      double heatDelta = 0.4; // constant ambient heat accumulation
      double humDelta = 0.8;  // humidity accumulation from sweat

      if (_simFanSpeed == FanSpeed.low) {
        heatDelta = 0.1;
        humDelta = 0.1;
      } else if (_simFanSpeed == FanSpeed.medium) {
        heatDelta = -0.2;
        humDelta = -0.4;
      } else if (_simFanSpeed == FanSpeed.high) {
        heatDelta = -0.6;
        humDelta = -1.2;
      }

      // Ambient temperature fluctuation limit
      _simTemp += heatDelta + (Random().nextDouble() * 0.2 - 0.1);
      _simHum += humDelta + (Random().nextDouble() * 0.4 - 0.2);

      // Clamp conditions to realistic boundaries
      _simTemp = _simTemp.clamp(26.0, 43.0);
      _simHum = _simHum.clamp(45.0, 95.0);

      // Calculate Heat Index
      double hi = TelemetryData.calculateHeatIndex(_simTemp, _simHum);

      // 3. Auto fan mode logic based on Heat Index (Simulation of ESP32 local fallback logic)
      if (_simFanAutoMode) {
        if (hi < 32) {
          _simFanSpeed = FanSpeed.off;
        } else if (hi < 38) {
          _simFanSpeed = FanSpeed.low;
        } else if (hi < 42) {
          _simFanSpeed = FanSpeed.medium;
        } else {
          _simFanSpeed = FanSpeed.high;
        }
      }

      _updateSimulatedTelemetry();
    });
  }

  void _updateSimulatedTelemetry() {
    double hi = TelemetryData.calculateHeatIndex(_simTemp, _simHum);
    _currentTelemetry = TelemetryData(
      temperature: double.parse(_simTemp.toStringAsFixed(1)),
      humidity: double.parse(_simHum.toStringAsFixed(1)),
      heatIndex: double.parse(hi.toStringAsFixed(1)),
      fanSpeed: _simFanSpeed,
      batteryPercent: _simBattery,
      isCharging: _simIsCharging,
      timestamp: DateTime.now(),
    );
    notifyListeners();
  }

  void _stopSimulation() {
    _simulationTimer?.cancel();
  }

  @override
  void dispose() {
    _disconnectRealBle();
    _stopSimulation();
    super.dispose();
  }
}
