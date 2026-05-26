import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../models/user_profile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  
  String _selectedGender = 'Laki-laki';
  String _selectedScalpType = 'Berminyak';
  String _selectedHairType = 'Lurus';
  String _selectedFrequency = 'Harian';
  double _avgDuration = 4.0;

  @override
  void initState() {
    super.initState();
    final appState = Provider.of<AppState>(context, listen: false);
    final profile = appState.profile ?? UserProfile.defaultProfile();

    _nameController = TextEditingController(text: profile.name);
    _ageController = TextEditingController(text: profile.age.toString());
    _selectedGender = profile.gender;
    _selectedScalpType = profile.scalpType;
    _selectedHairType = profile.hairType;
    _selectedFrequency = profile.ridingFrequency;
    _avgDuration = profile.avgDurationHours;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _save() async {
    if (!_formKey.currentState!.validate()) return;

    final appState = Provider.of<AppState>(context, listen: false);
    final updatedProfile = UserProfile(
      name: _nameController.text.trim(),
      age: int.tryParse(_ageController.text) ?? 25,
      gender: _selectedGender,
      scalpType: _selectedScalpType,
      hairType: _selectedHairType,
      ridingFrequency: _selectedFrequency,
      avgDurationHours: _avgDuration,
    );

    await appState.updateProfile(updatedProfile);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Profil berhasil diperbarui!"),
          backgroundColor: const Color(0xFF06B6D4),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Slate 900
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: const Text(
          "Profil Pengendara",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              // User info header card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFF06B6D4).withOpacity(0.15), const Color(0xFF3B82F6).withOpacity(0.05)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF06B6D4).withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Color(0xFF06B6D4),
                      child: Icon(Icons.person, size: 36, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameController.text.isNotEmpty ? _nameController.text : "Rider COOLIRA",
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            "Data profil digunakan untuk menghitung Malassezia Risk Score dan personalisasi saran kesehatan.",
                            style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              
              // Personal Data Card
              _sectionTitle("Informasi Pribadi"),
              _cardWrapper([
                TextFormField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration("Nama Lengkap", Icons.person_outline),
                  validator: (val) => val == null || val.isEmpty ? "Nama harus diisi" : null,
                  onChanged: (val) => setState(() {}),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ageController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration("Usia (Tahun)", Icons.calendar_today_outlined),
                        validator: (val) => val == null || val.isEmpty ? "Usia wajib diisi" : null,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildDropdown(
                        label: "Jenis Kelamin",
                        value: _selectedGender,
                        items: ['Laki-laki', 'Perempuan'],
                        onChanged: (val) => setState(() => _selectedGender = val!),
                      ),
                    ),
                  ],
                ),
              ]),
              const SizedBox(height: 20),

              // Hair & Scalp Type Card
              _sectionTitle("Karakteristik Rambut & Kulit Kepala"),
              _cardWrapper([
                _buildDropdown(
                  label: "Tipe Kulit Kepala",
                  value: _selectedScalpType,
                  items: ['Normal', 'Berminyak', 'Kering', 'Kombinasi', 'Sensitif'],
                  onChanged: (val) => setState(() => _selectedScalpType = val!),
                ),
                const SizedBox(height: 16),
                _buildDropdown(
                  label: "Tipe Rambut",
                  value: _selectedHairType,
                  items: ['Lurus', 'Bergelombang', 'Keriting', 'Sangat Keriting'],
                  onChanged: (val) => setState(() => _selectedHairType = val!),
                ),
              ]),
              const SizedBox(height: 20),

              // Riding habits Card
              _sectionTitle("Kebiasaan Berkendara"),
              _cardWrapper([
                _buildDropdown(
                  label: "Frekuensi Berkendara",
                  value: _selectedFrequency,
                  items: ['Harian', 'Beberapa kali seminggu', 'Sesekali'],
                  onChanged: (val) => setState(() => _selectedFrequency = val!),
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.between,
                      children: [
                        const Text(
                          "Durasi Berkendara Harian",
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        ),
                        Text(
                          "${_avgDuration.toStringAsFixed(1)} Jam / hari",
                          style: const TextStyle(color: Color(0xFF06B6D4), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    Slider(
                      value: _avgDuration,
                      min: 0.5,
                      max: 12.0,
                      divisions: 23,
                      activeColor: const Color(0xFF06B6D4),
                      inactiveColor: const Color(0xFF1E293B),
                      onChanged: (val) => setState(() => _avgDuration = val),
                    ),
                  ],
                ),
              ]),
              const SizedBox(height: 32),

              // Save button
              ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF06B6D4),
                  foregroundColor: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
                  elevation: 0,
                ),
                child: const Text(
                  "SIMPAN PERUBAHAN PROFIL",
                  style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.0),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
          color: Color(0xFF06B6D4),
        ),
      ),
    );
  }

  Widget _cardWrapper(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B), // Slate 800
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      dropdownColor: const Color(0xFF1E293B),
      style: const TextStyle(color: Colors.white),
      decoration: _inputDecoration(label, Icons.arrow_drop_down_circle_outlined),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(item),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
      prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 20),
      filled: true,
      fillColor: Colors.white.withOpacity(0.01),
      contentPadding: const EdgeInsets.symmetric(vertical: 14.0, horizontal: 16.0),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.0),
        borderSide: const BorderSide(color: Color(0xFF06B6D4)),
      ),
    );
  }
}
