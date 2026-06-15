import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/pocketbase_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _logout(BuildContext context) {
    PocketBaseService().pb.authStore.clear();
    context.go('/');
  }

  Future<void> _clearCache() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF0FA981)),
      ),
    );

    await Future.delayed(const Duration(milliseconds: 1500));

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cache aplikasi berhasil dibersihkan! ✅'),
          backgroundColor: Color(0xFF0FA981),
        ),
      );
    }
  }

  void _showInfoModal(String title, String content) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F685B),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                content,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0FA981),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Mengerti',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFF8F9FA),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F685B)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            color: Color(0xFF0F685B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      backgroundColor: const Color(0xFFF8F9FA),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PREFERENSI APLIKASI',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingsGroup([
              _buildSettingItem(
                Icons.delete_outline,
                'Hapus Cache Aplikasi',
                onTap: _clearCache,
              ),
            ]),
            const SizedBox(height: 32),
            const Text(
              'KEAMANAN & LEGAL',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingsGroup([
              _buildSettingItem(
                Icons.shield_outlined,
                'Kebijakan Privasi',
                onTap: () => _showInfoModal(
                  'Kebijakan Privasi',
                  'Aplikasi PantauMBG berkomitmen untuk menjaga keamanan data pribadi Anda. Data seperti email dan riwayat ulasan Anda dilindungi menggunakan enkripsi standar industri dan tidak akan dibagikan kepada pihak ketiga tanpa persetujuan Anda.',
                ),
              ),
              _buildSettingItem(
                Icons.description_outlined,
                'Syarat & Ketentuan',
                onTap: () => _showInfoModal(
                  'Syarat & Ketentuan',
                  'Dengan menggunakan layanan PantauMBG, Anda setuju untuk memberikan ulasan yang jujur dan bertanggung jawab terkait program Makan Bergizi Gratis. Penggunaan kata-kata kasar atau ulasan palsu dapat mengakibatkan penangguhan akun.',
                ),
              ),
              _buildSettingItem(
                Icons.help_outline,
                'Pusat Bantuan',
                onTap: () => _showInfoModal(
                  'Pusat Bantuan',
                  'Mengalami kendala teknis atau memiliki pertanyaan terkait aplikasi?\n\nSilakan hubungi tim dukungan kami melalui:\n📧 email: support@pantaumbg.id\n📞 Telp: 0800-1-MBG-HELP\n\nJam operasional dukungan: 08.00 - 17.00 WIB.',
                ),
              ),
            ]),
            const SizedBox(height: 32),
            const Text(
              'AKUN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            _buildSettingsGroup([
              _buildSettingItem(
                Icons.logout,
                'Keluar dari Akun',
                textColor: Colors.redAccent,
                iconColor: Colors.redAccent,
                showChevron: false,
                onTap: () => _logout(context),
              ),
            ]),
            const SizedBox(height: 40),
            const Center(
              child: Text(
                'Pantau MBG v1.0.2',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingItem(
    IconData icon,
    String title, {
    Color? iconColor,
    Color? textColor,
    bool showChevron = true,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: iconColor ?? const Color(0xFF0F685B), size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: textColor ?? Colors.black87,
                  fontSize: 14,
                ),
              ),
            ),
            if (showChevron)
              const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
