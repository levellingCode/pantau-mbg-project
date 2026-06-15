import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class DashboardMitraScreen extends StatefulWidget {
  const DashboardMitraScreen({super.key});

  @override
  State<DashboardMitraScreen> createState() => _DashboardMitraScreenState();
}

class _DashboardMitraScreenState extends State<DashboardMitraScreen> {
  final int _selectedIndex = 0;

  // --- DATA STATE ---
  String shortName = "Mitra";
  String imageUrl = "https://i.pravatar.cc/150?img=68";

  List<RecordModel> registeredSchools = [];
  bool isLoadingSchools = true;

  // --- STATE BARU ---
  int totalPublishedMenus = 0;
  double partnerRating = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    final pb = PocketBaseService().pb;

    if (pb.authStore.isValid) {
      final record = pb.authStore.record;

      if (record != null) {
        setState(() {
          final namaPendek = record.getStringValue('name');
          if (namaPendek.isNotEmpty) {
            shortName = namaPendek;
          }

          final avatarFilename = record.getStringValue('avatar');
          if (avatarFilename.isNotEmpty) {
            imageUrl =
                '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$avatarFilename';
          }
        });

        try {
          final partnerRecord = await pb
              .collection('partners')
              .getFirstListItem('user_id="${record.id}"');

          final publishedMenusResult = await pb
              .collection('menus')
              .getList(
                page: 1,
                perPage: 1,
                filter:
                    'partner_id="${partnerRecord.id}" && status="published"',
              );

          final schoolsRecords = await pb
              .collection('partner_schools')
              .getFullList(
                filter: 'partner_id="${partnerRecord.id}"',
                expand: 'school_id',
              );

          if (mounted) {
            setState(() {
              totalPublishedMenus = publishedMenusResult.totalItems;
              registeredSchools = schoolsRecords;
              partnerRating = partnerRecord.getDoubleValue('rating_avg');
              isLoadingSchools = false;
            });
          }
        } catch (e) {
          if (mounted) {
            setState(() => isLoadingSchools = false);
          }
        }
      }
    } else {
      if (mounted) setState(() => isLoadingSchools = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            'assets/images/logo_pantau_mbg.png',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.medical_services,
                                  color: Color(0xFF0F685B),
                                  size: 24,
                                ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'PantauMBG',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F685B),
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => context.go('/profile'),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF0F685B),
                          width: 1.5,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundImage: NetworkImage(imageUrl),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              const Text(
                'PARTNER DASHBOARD',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF55A69C),
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Halo, $shortName!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF202020),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Kelola program Makan Bergizi Gratis untuk sekolah\nmitra Anda hari ini.',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 24),

              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 1,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8F4F1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.school_outlined,
                                color: Color(0xFF0F685B),
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isLoadingSchools
                                      ? '-'
                                      : registeredSchools.length.toString(),
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1A1A),
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'SEKOLAH\nTERDAFTAR',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    Expanded(
                      flex: 1,
                      child: Column(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.03),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        isLoadingSchools
                                            ? '-'
                                            : totalPublishedMenus.toString(),
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1A1A1A),
                                        ),
                                      ),
                                      const Text(
                                        'MENU DIUPLOAD',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Icon(
                                    Icons.cloud_upload_outlined,
                                    color: Color(0xFF0F685B),
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF8FD),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Row(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            partnerRating > 0
                                                ? partnerRating.toStringAsFixed(
                                                    1,
                                                  )
                                                : '-',
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F685B),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.star,
                                            color: Colors.orange,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                      const Text(
                                        'RATING PUBLIK',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF55A69C),
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              Container(
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0F685B),
                      Color.fromARGB(255, 29, 187, 155),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F685B).withOpacity(0.4),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () => context.push('/upload-menu'),
                  icon: const Icon(Icons.restaurant_menu, color: Colors.white),
                  label: const Text(
                    "Upload Today's Menu",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Sekolah Terdaftar',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: const Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F685B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              isLoadingSchools
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20.0),
                        child: CircularProgressIndicator(
                          color: Color(0xFF0F685B),
                        ),
                      ),
                    )
                  : registeredSchools.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        "Belum ada sekolah yang didaftarkan.",
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    )
                  : Column(
                      children: registeredSchools.map((partnerSchoolRecord) {
                        const status = 'Updated Today';
                        const statusColor = Color(0xFF0F685B);

                        // --- KUNCI SOLUSI NULL SAFETY ---
                        String targetSchoolId = "";
                        String name = "Sekolah Tidak Diketahui";
                        String location = "-";
                        String schoolImageUrl =
                            'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=200&auto=format&fit=crop';

                        final expandData =
                            partnerSchoolRecord.expand['school_id'];
                        if (expandData != null && expandData.isNotEmpty) {
                          final school = expandData.first;
                          targetSchoolId =
                              school.id; // SIMPAN ID DI SINI DENGAN AMAN!
                          name = school.getStringValue('name');
                          location = school.getStringValue('address');

                          final imageFilename = school.getStringValue('photo');
                          if (imageFilename.isNotEmpty) {
                            schoolImageUrl =
                                '${PocketBaseService().baseUrl}/api/files/${school.collectionId}/${school.id}/$imageFilename';
                          }
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: _buildSchoolCard(
                            name: name,
                            status: status,
                            statusColor: statusColor,
                            imageUrl: schoolImageUrl,
                            onTap: () {
                              // Pastikan tidak pindah halaman kalau ID belum dapat (Aman dari Crash)
                              if (targetSchoolId.isEmpty) return;

                              context.push(
                                '/school-detail',
                                extra: {
                                  'id':
                                      targetSchoolId, // MASUKKAN ID YANG SUDAH AMAN
                                  'name': name,
                                  'location': location,
                                  'image': schoolImageUrl,
                                  'portion': partnerSchoolRecord.getStringValue(
                                    'daily_portion',
                                  ),
                                },
                              );
                            },
                          ),
                        );
                      }).toList(),
                    ),

              const SizedBox(height: 100),
            ],
          ),
        ),
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(icon: Icons.home_filled, label: 'HOME', index: 0),
            _buildNavItem(
              icon: Icons.cloud_upload_outlined,
              label: 'UPLOAD',
              index: 1,
            ),
            _buildNavItem(icon: Icons.history, label: 'HISTORY', index: 2),
            _buildNavItem(
              icon: Icons.person_outline,
              label: 'PROFILE',
              index: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSchoolCard({
    required String name,
    required String status,
    required Color statusColor,
    required String imageUrl,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(radius: 24, backgroundImage: NetworkImage(imageUrl)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () {
        if (index == 0 && _selectedIndex != 0)
          context.go('/dashboard-mitra');
        else if (index == 1 && _selectedIndex != 1)
          context.go('/upload-menu');
        else if (index == 2 && _selectedIndex != 2)
          context.go('/history');
        else if (index == 3)
          context.go('/profile');
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F4F1) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? const Color(0xFF0F685B)
                  : Colors.grey.shade400,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? const Color(0xFF0F685B)
                    : Colors.grey.shade400,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
