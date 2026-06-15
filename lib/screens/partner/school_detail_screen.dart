import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/pocketbase_service.dart';

class SchoolDetailScreen extends StatefulWidget {
  final Map<String, dynamic> schoolData;

  const SchoolDetailScreen({super.key, required this.schoolData});

  @override
  State<SchoolDetailScreen> createState() => _SchoolDetailScreenState();
}

class _SchoolDetailScreenState extends State<SchoolDetailScreen> {
  String currentAllergies = "Memuat...";
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    // Default jika belum ada data
    currentAllergies =
        widget.schoolData['allergies'] ?? 'Belum ada data alergi';
    _fetchAllergiesFromDB(); // Coba tarik dari DB jika ID sekolah tersedia
  }

  Future<void> _fetchAllergiesFromDB() async {
    final schoolId = widget.schoolData['id'];
    if (schoolId != null) {
      try {
        final pb = PocketBaseService().pb;
        final record = await pb.collection('schools').getOne(schoolId);
        final dbAllergies = record.getStringValue('common_allergies');

        if (mounted) {
          setState(() {
            currentAllergies = dbAllergies.isNotEmpty
                ? dbAllergies
                : 'Belum ada data alergi';
          });
        }
      } catch (e) {
        print("Gagal menarik data alergi: $e");
      }
    }
  }

  // --- FUNGSI MENGEDIT ALERGI ---
  Future<void> _showEditAllergyDialog() async {
    TextEditingController allergyController = TextEditingController(
      text: currentAllergies == 'Belum ada data alergi' ? '' : currentAllergies,
    );

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Ubah Data Alergi',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F685B),
            ),
          ),
          content: TextField(
            controller: allergyController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Contoh: Kacang (3 Anak), Susu (1 Anak)',
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // Tutup dialog
                _saveAllergyToDB(allergyController.text.trim());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0FA981),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Simpan',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveAllergyToDB(String newAllergy) async {
    final schoolId = widget.schoolData['id'];

    // Update UI Sementara
    setState(
      () => currentAllergies = newAllergy.isEmpty
          ? 'Belum ada data alergi'
          : newAllergy,
    );

    if (schoolId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data ID Sekolah tidak ditemukan. Ubah Router Anda.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => isSaving = true);
    try {
      final pb = PocketBaseService().pb;
      await pb
          .collection('schools')
          .update(schoolId, body: {'common_allergies': newAllergy});

      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data Alergi Berhasil Disimpan! ✅'),
            backgroundColor: Color(0xFF0FA981),
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan ke database: $e'),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.schoolData['name'] ?? 'Nama Sekolah';
    final location = widget.schoolData['location'] ?? 'Lokasi tidak diketahui';
    final image =
        widget.schoolData['image'] ??
        'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=400';
    final portion = widget.schoolData['portion'] ?? '0';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 300.0,
            pinned: true,
            backgroundColor: const Color(0xFF0F685B),
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black38,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: 20,
                  ),
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(image, fit: BoxFit.cover),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.4),
                          Colors.transparent,
                          Colors.black.withOpacity(0.8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF8F9FA),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
              ),
              transform: Matrix4.translationValues(0.0, -32.0, 0.0),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24.0, 40.0, 24.0, 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F4F1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PARTNER INSTITUTION',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F685B),
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A1A1A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Colors.grey,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        // --- KUNCI PERBAIKAN ERROR OVERFLOW ---
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: _buildInfoCard(
                            'Porsi Harian',
                            '$portion Box',
                            Icons.lunch_dining,
                            const Color(0xFFE67E22),
                            const Color(0xFFFFF3E0),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildInfoCard(
                            'Status',
                            'Aktif',
                            Icons.check_circle,
                            const Color(0xFF27AE60),
                            const Color(0xFFE8F8F5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 36),
                    const Text(
                      'Informasi Gizi & Jadwal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A1A1A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          _buildScheduleRow(
                            'Waktu Pengiriman',
                            '09:30 - 10:30 WIB',
                            Icons.access_time,
                            const Color(0xFF3498DB),
                            const Color(0xFFEAF2F8),
                          ),
                          _buildDivider(),
                          _buildScheduleRow(
                            'Target Kalori / Anak',
                            '450 - 500 Kkal',
                            Icons.local_fire_department,
                            const Color(0xFFE74C3C),
                            const Color(0xFFFDEDEC),
                          ),
                          _buildDivider(),
                          // --- KUNCI PERBAIKAN: BARIS ALERGI SEKARANG BISA DIEDIT ---
                          _buildScheduleRow(
                            'Alergi Umum',
                            currentAllergies,
                            Icons.warning_amber_rounded,
                            const Color(0xFFF39C12),
                            const Color(0xFFFEF9E7),
                            isLast: true,
                            onEdit:
                                _showEditAllergyDialog, // Memanggil fungsi Pop-Up
                            isLoading: isSaving,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(
    String title,
    String value,
    IconData icon,
    Color iconColor,
    Color bgColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleRow(
    String label,
    String value,
    IconData icon,
    Color iconColor,
    Color bgColor, {
    bool isLast = false,
    VoidCallback? onEdit,
    bool isLoading = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16, top: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ],
            ),
          ),
          if (onEdit != null)
            isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF0FA981),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.edit_note, color: Color(0xFF0FA981)),
                    onPressed: onEdit,
                  ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 60, bottom: 16),
      child: Divider(color: Colors.grey.shade100, height: 1, thickness: 1.5),
    );
  }
}
