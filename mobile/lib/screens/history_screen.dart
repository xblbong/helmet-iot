import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/app_state.dart';
import '../models/trip_session.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final history = appState.history;

    // Calculate aggregations
    double avgRisk = 0.0;
    int totalAlerts = 0;
    double totalHours = 0.0;

    if (history.isNotEmpty) {
      avgRisk = history.map((s) => s.malasseziaRiskScore).reduce((a, b) => a + b) / history.length;
      totalAlerts = history.map((s) => s.alertCount).reduce((a, b) => a + b);
      totalHours = history.map((s) => s.durationInMinutes / 60.0).reduce((a, b) => a + b);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Slate 900
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: const Text(
          "Riwayat Perjalanan",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),
              onPressed: () => _confirmClear(context, appState),
              tooltip: "Hapus Semua Riwayat",
            )
        ],
      ),
      body: Column(
        children: [
          // Aggregates Analytics Header
          _buildAnalyticsHeader(history.length, avgRisk, totalAlerts, totalHours),

          // History List
          Expanded(
            child: history.isEmpty
                ? _buildEmptyHistoryState()
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      final session = history[index];
                      return _buildSessionCard(context, session);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsHeader(int count, double avgRisk, int alerts, double hours) {
    Color riskColor = Colors.greenAccent;
    if (avgRisk > 30) riskColor = const Color(0xFFEAB308);
    if (avgRisk > 60) riskColor = const Color(0xFFF97316);
    if (avgRisk > 80) riskColor = const Color(0xFFEF4444);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF1E293B),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildHeaderStat("TOTAL TRIP", "$count"),
              _buildHeaderStat("DURASI", "${hours.toStringAsFixed(1)} Jam"),
              _buildHeaderStat("WARNINGS", "$alerts"),
            ],
          ),
          const Divider(color: Color(0xFF334155), height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "RATA-RATA RISK SCORE:",
                style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold, fontSize: 12),
              ),
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: riskColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "${avgRisk.toStringAsFixed(0)} / 100",
                    style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              )
            ],
          )
        ],
      ),
    );
  }

  Widget _buildHeaderStat(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildSessionCard(BuildContext context, TripSession session) {
    Color labelColor = Colors.greenAccent;
    if (session.malasseziaRiskScore > 30) labelColor = const Color(0xFFEAB308);
    if (session.malasseziaRiskScore > 60) labelColor = const Color(0xFFF97316);
    if (session.malasseziaRiskScore > 80) labelColor = const Color(0xFFEF4444);

    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(session.startTime);

    return Card(
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        title: Text(
          dateStr,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6.0),
          child: Row(
            children: [
              Icon(Icons.timer_outlined, size: 14, color: const Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                "${session.durationInMinutes.toStringAsFixed(0)} Menit",
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
              const SizedBox(width: 16),
              Icon(Icons.warning_amber_rounded, size: 14, color: session.alertCount > 0 ? Colors.orangeAccent : const Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                "${session.alertCount} Alert",
                style: TextStyle(color: session.alertCount > 0 ? Colors.orangeAccent : const Color(0xFF64748B), fontSize: 12),
              ),
            ],
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: labelColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: labelColor.withOpacity(0.2)),
          ),
          child: Text(
            "${session.malasseziaRiskScore.toStringAsFixed(0)} Risk",
            style: TextStyle(color: labelColor, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => SessionDetailScreen(session: session),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyHistoryState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_toggle_off, color: Color(0xFF64748B), size: 48),
          const SizedBox(height: 16),
          Text(
            "Belum ada perjalanan",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            "Mulai merekam perjalanan Anda untuk melihat data dan analisis AI disini.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          ),
        ],
      ),
    );
  }

  void _confirmClear(BuildContext context, AppState appState) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text("Hapus Semua Riwayat?", style: TextStyle(color: Colors.white)),
        content: const Text("Tindakan ini akan menghapus permanen seluruh riwayat perjalanan Anda.", style: TextStyle(color: Color(0xFF94A3B8))),
        actions: [
          TextButton(
            child: const Text("Batal", style: TextStyle(color: Color(0xFF06B6D4))),
            onPressed: () => Navigator.of(context).pop(),
          ),
          TextButton(
            child: const Text("Hapus", style: TextStyle(color: Colors.redAccent)),
            onPressed: () {
              appState.clearHistory();
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}

// Detailed Session screen inside history
class SessionDetailScreen extends StatelessWidget {
  final TripSession session;

  const SessionDetailScreen({Key? key, required this.session}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color riskColor = Colors.greenAccent;
    if (session.malasseziaRiskScore > 30) riskColor = const Color(0xFFEAB308);
    if (session.malasseziaRiskScore > 60) riskColor = const Color(0xFFF97316);
    if (session.malasseziaRiskScore > 80) riskColor = const Color(0xFFEF4444);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: const Text("Analisis Sesi Perjalanan", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Session Overview
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.04)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("MALASSEZIA RISK SCORE", style: TextStyle(color: Color(0xFF64748B), fontSize: 10, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(
                            "${session.malasseziaRiskScore.toStringAsFixed(0)} / 100",
                            style: TextStyle(color: riskColor, fontSize: 32, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: riskColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: riskColor.withOpacity(0.3)),
                        ),
                        child: Text(
                          session.riskLabel.toUpperCase(),
                          style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      )
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Statistics Grid
            const Padding(
              padding: EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                "TELEMETRI AGREGAT",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF06B6D4), letterSpacing: 1.0),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  _buildStatRow("Durasi Sesi", "${session.durationInMinutes.toStringAsFixed(1)} Menit", Icons.access_time),
                  const Divider(color: Color(0xFF334155)),
                  _buildStatRow("Suhu Rata-rata", "${session.avgTemperature.toStringAsFixed(1)}°C", Icons.thermostat),
                  const Divider(color: Color(0xFF334155)),
                  _buildStatRow("Kelembapan Rata-rata", "${session.avgHumidity.toStringAsFixed(0)}%", Icons.water_drop),
                  const Divider(color: Color(0xFF334155)),
                  _buildStatRow("Peak Heat Index", "${session.maxHeatIndex.toStringAsFixed(1)}°C", Icons.wb_sunny),
                  const Divider(color: Color(0xFF334155)),
                  _buildStatRow("Peringatan Terpicu", "${session.alertCount} Alert", Icons.warning_amber),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // AI Recommendations Card
            const Padding(
              padding: EdgeInsets.only(left: 4.0, bottom: 8.0),
              child: Text(
                "REKOMENDASI KESEHATAN AI",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF06B6D4), letterSpacing: 1.0),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFF06B6D4).withOpacity(0.08), const Color(0xFF3B82F6).withOpacity(0.02)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF06B6D4).withOpacity(0.15)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.psychology, color: Color(0xFF06B6D4)),
                      const SizedBox(width: 10),
                      const Text(
                        "Advisory Agent",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                  const Divider(color: Color(0xFF334155), height: 24),
                  Text(
                    session.aiRecommendation ?? "Memuat rekomendasi AI...",
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1), // Slate 300
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.between,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF64748B), size: 18),
              const SizedBox(width: 10),
              Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
            ],
          ),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }
}
