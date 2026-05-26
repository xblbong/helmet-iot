import 'telemetry_data.dart';
import 'user_profile.dart';

class TripSession {
  final String id;
  final DateTime startTime;
  DateTime? endTime;
  final List<TelemetryData> telemetryPoints;
  double malasseziaRiskScore; // 0-100
  String? aiRecommendation;
  int alertCount;

  TripSession({
    required this.id,
    required this.startTime,
    this.endTime,
    required this.telemetryPoints,
    this.malasseziaRiskScore = 0.0,
    this.aiRecommendation,
    this.alertCount = 0,
  });

  // Calculate metrics
  double get durationInMinutes {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime).inSeconds / 60.0;
  }

  double get maxHeatIndex {
    if (telemetryPoints.isEmpty) return 0.0;
    return telemetryPoints.map((p) => p.heatIndex).reduce((a, b) => a > b ? a : b);
  }

  double get avgHeatIndex {
    if (telemetryPoints.isEmpty) return 0.0;
    return telemetryPoints.map((p) => p.heatIndex).reduce((a, b) => a + b) / telemetryPoints.length;
  }

  double get avgTemperature {
    if (telemetryPoints.isEmpty) return 0.0;
    return telemetryPoints.map((p) => p.temperature).reduce((a, b) => a + b) / telemetryPoints.length;
  }

  double get avgHumidity {
    if (telemetryPoints.isEmpty) return 0.0;
    return telemetryPoints.map((p) => p.humidity).reduce((a, b) => a + b) / telemetryPoints.length;
  }

  // Calculate Malassezia Risk Score (0 - 100)
  void calculateRiskScore(UserProfile profile) {
    if (telemetryPoints.isEmpty) {
      malasseziaRiskScore = 0.0;
      return;
    }

    double avgHum = avgHumidity;
    double avgTemp = avgTemperature;
    double durationMins = durationInMinutes;

    // 1. Humidity weight (0 - 100): Direct percentage
    double humWeight = avgHum;

    // 2. Duration weight (0 - 100): Clamped at 120 minutes (2 hours) as max exposure
    double durWeight = (durationMins / 120.0 * 100).clamp(0.0, 100.0);

    // 3. Temperature weight (0 - 100): Mapped from 25C to 45C
    double tempWeight = (((avgTemp - 25.0) / 20.0) * 100).clamp(0.0, 100.0);

    // 4. Skin type modifier (0 - 100)
    double skinModifier = 50.0;
    switch (profile.scalpType.toLowerCase()) {
      case 'berminyak':
      case 'oily':
        skinModifier = 100.0;
        break;
      case 'normal':
        skinModifier = 50.0;
        break;
      case 'sensitif':
        skinModifier = 70.0;
        break;
      case 'kombinasi':
        skinModifier = 65.0;
        break;
      case 'kering':
      case 'dry':
        skinModifier = 30.0;
        break;
    }

    // Formula: (avg_humidity_weight × 0.4) + (duration_weight × 0.35) + (avg_temp_weight × 0.15) + (skin_type_modifier × 0.10)
    malasseziaRiskScore = (humWeight * 0.40) +
        (durWeight * 0.35) +
        (tempWeight * 0.15) +
        (skinModifier * 0.10);

    malasseziaRiskScore = malasseziaRiskScore.clamp(0.0, 100.0);
  }

  String get riskLabel {
    if (malasseziaRiskScore <= 30) return 'Rendah';
    if (malasseziaRiskScore <= 60) return 'Sedang';
    if (malasseziaRiskScore <= 80) return 'Tinggi';
    return 'Sangat Tinggi';
  }

  factory TripSession.fromJson(Map<String, dynamic> json) {
    var pointsList = json['points'] as List? ?? [];
    return TripSession(
      id: json['id'],
      startTime: DateTime.parse(json['startTime']),
      endTime: json['endTime'] != null ? DateTime.parse(json['endTime']) : null,
      telemetryPoints: pointsList.map((p) => TelemetryData.fromJson(p)).toList(),
      malasseziaRiskScore: (json['riskScore'] as num?)?.toDouble() ?? 0.0,
      aiRecommendation: json['recommendation'],
      alertCount: json['alertCount'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'points': telemetryPoints.map((p) => p.toJson()).toList(),
      'riskScore': malasseziaRiskScore,
      'recommendation': aiRecommendation,
      'alertCount': alertCount,
    };
  }
}
