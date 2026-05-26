import 'dart:math';

enum FanSpeed { off, low, medium, high }

class TelemetryData {
  final double temperature; // in Celsius
  final double humidity;    // in %
  final double heatIndex;   // in Celsius
  final FanSpeed fanSpeed;
  final int batteryPercent; // 0-100
  final bool isCharging;
  final DateTime timestamp;

  TelemetryData({
    required this.temperature,
    required this.humidity,
    required this.heatIndex,
    required this.fanSpeed,
    required this.batteryPercent,
    required this.isCharging,
    required this.timestamp,
  });

  // Calculate Heat Index using Rothfusz formula
  // T in Celsius, R in percent humidity
  static double calculateHeatIndex(double T, double R) {
    // Convert Celsius to Fahrenheit
    double tf = T * 9.0 / 5.0 + 32.0;

    // Simple formula for low heat index
    double hi = 0.5 * (tf + 61.0 + ((tf - 68.0) * 1.2) + (R * 0.094));

    if (hi >= 80.0) {
      // Full Rothfusz regression formula
      hi = -42.379 +
          2.04901523 * tf +
          10.14333127 * R -
          0.22475541 * tf * R -
          0.00683783 * tf * tf -
          0.05481717 * R * R +
          0.00122874 * tf * tf * R +
          0.00085282 * tf * R * R -
          0.00000199 * tf * tf * R * R;

      // Adjustments
      if (R < 13 && tf >= 80 && tf <= 112) {
        double adjustment = ((13 - R) / 4) * sqrt((17 - (tf - 95).abs()) / 17);
        hi -= adjustment;
      } else if (R > 85 && tf >= 80 && tf <= 87) {
        double adjustment = ((R - 85) / 10) * ((87 - tf) / 5);
        hi += adjustment;
      }
    }

    // Convert back to Celsius
    return (hi - 32.0) * 5.0 / 9.0;
  }

  String get heatIndexCategory {
    double hi = heatIndex;
    if (hi < 27) return 'Aman';
    if (hi < 32) return 'Perhatian';
    if (hi < 41) return 'Bahaya';
    return 'Bahaya Ekstrem';
  }

  factory TelemetryData.fromJson(Map<String, dynamic> json) {
    return TelemetryData(
      temperature: (json['t'] as num).toDouble(),
      humidity: (json['h'] as num).toDouble(),
      heatIndex: (json['hi'] as num?)?.toDouble() ?? 
          calculateHeatIndex((json['t'] as num).toDouble(), (json['h'] as num).toDouble()),
      fanSpeed: FanSpeed.values[(json['fan'] as int?) ?? 0],
      batteryPercent: json['bat'] as int? ?? 100,
      isCharging: json['chg'] as bool? ?? false,
      timestamp: json['ts'] != null ? DateTime.parse(json['ts']) : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      't': temperature,
      'h': humidity,
      'hi': heatIndex,
      'fan': fanSpeed.index,
      'bat': batteryPercent,
      'chg': isCharging,
      'ts': timestamp.toIso8601String(),
    };
  }
}
