import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';
import '../../data/app_state.dart'; // KUNCI: Import Memori Global

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final int _currentIndex = 2; // Index 2 untuk Tab Reviews

  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  bool isLoading = true;
  List<Map<String, dynamic>> schoolList = [];

  // Variabel untuk Foto Profil
  String userAvatar = "https://i.pravatar.cc/150?img=47";

  @override
  void initState() {
    super.initState();
    _loadReviewData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReviewData() async {
    final pb = PocketBaseService().pb;

    try {
      // 1. Ambil Foto Profil User
      if (pb.authStore.isValid && pb.authStore.record != null) {
        final record = pb.authStore.record!;
        final avatarFile = record.getStringValue('avatar');
        if (avatarFile.isNotEmpty) {
          userAvatar =
              '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$avatarFile';
        }
      }

      // 2. KUNCI: Filter Berdasarkan Kota dari AppState
      String cityFilter = '';
      if (AppState.selectedCity != 'Semua Kota') {
        cityFilter = 'city="${AppState.selectedCity}"';
      }

      // 3. Ambil Data Sekolah (Tersaring berdasarkan kota)
      final schools = await pb
          .collection('schools')
          .getFullList(filter: cityFilter.isNotEmpty ? cityFilter : null);

      // 4. KUNCI PERBAIKAN LOGIKA MENU TERBIT
      final publishedMenus = await pb
          .collection('menus')
          .getFullList(filter: 'status="published"');

      Set<String> schoolsWithPublishedMenu = {};
      for (var menu in publishedMenus) {
        // Kita masukkan semua sekolah yang punya menu 'published' (tanpa peduli tanggal)
        schoolsWithPublishedMenu.add(menu.getStringValue('school_id'));
      }

      // 5. Format Data Sekolah
      List<Map<String, dynamic>> formattedSchools = [];
      for (var s in schools) {
        String photoUrl =
            'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=400&fit=crop';
        final photoFile = s.getStringValue('photo');
        if (photoFile.isNotEmpty) {
          photoUrl =
              '${PocketBaseService().baseUrl}/api/files/${s.collectionId}/${s.id}/$photoFile';
        }

        formattedSchools.add({
          'id': s.id,
          'name': s.getStringValue('name'),
          'address': s.getStringValue('address').isNotEmpty
              ? s.getStringValue('address')
              : 'Alamat Tidak Tersedia',
          'image': photoUrl,
          'hasMenuToday': schoolsWithPublishedMenu.contains(
            s.id,
          ), // Menggunakan logika baru yang anti-crash
        });
      }

      if (mounted) {
        setState(() {
          schoolList = formattedSchools;
          isLoading = false;
        });
      }
    } catch (e) {
      print("Error loading review data: $e");
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Logika Filter Pencarian
  List<Map<String, dynamic>> get _filteredSchools {
    if (_searchQuery.isEmpty) return schoolList;
    return schoolList
        .where(
          (s) => s['name'].toLowerCase().contains(_searchQuery.toLowerCase()),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            // --- HEADER (KONSISTEN DENGAN DASHBOARD & SEARCH) ---
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      // Logo Pantau MBG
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
                            errorBuilder: (c, e, s) => const Icon(
                              Icons.medical_services,
                              color: Color(0xFF0F685B),
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Teks Ulasan & Lokasi
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ulasan Menu',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
                            ),
                          ),
                          Text(
                            'Lokasi: ${AppState.selectedCity}',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // Foto Profil
                  GestureDetector(
                    onTap: () => context.go('/profile-masyarakat'),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF0FA981),
                          width: 1.5,
                        ),
                        color: Colors.grey[200],
                      ),
                      child: ClipOval(
                        child: Image.network(
                          userAvatar,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => const Icon(
                            Icons.person,
                            size: 20,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // --- SEARCH BAR ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    icon: Icon(Icons.search, color: Colors.grey),
                    hintText: 'Cari nama sekolah...',
                    hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // --- TOMBOL FULL WIDTH (SEKOLAH) ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0FA981),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Center(
                  child: Text(
                    'Sekolah',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- LIST KONTEN KARTU ULASAN ---
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF0FA981),
                      ),
                    )
                  : _filteredSchools.isEmpty
                  ? Center(
                      child: Text(
                        "Sekolah di ${AppState.selectedCity} tidak ditemukan.",
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: _filteredSchools.length,
                      itemBuilder: (context, index) {
                        return _buildReviewSchoolCard(_filteredSchools[index]);
                      },
                    ),
            ),
          ],
        ),
      ),

      // --- BOTTOM NAVIGATION ---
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
            _buildNavItem(
              inactiveIcon: Icons.home_outlined,
              activeIcon: Icons.home,
              label: 'HOME',
              index: 0,
            ),
            _buildNavItem(
              inactiveIcon: Icons.search,
              activeIcon: Icons.search,
              label: 'SEARCH',
              index: 1,
            ),
            _buildNavItem(
              inactiveIcon: Icons.rate_review_outlined,
              activeIcon: Icons.rate_review,
              label: 'REVIEWS',
              index: 2,
            ),
            _buildNavItem(
              inactiveIcon: Icons.person_outline,
              activeIcon: Icons.person,
              label: 'PROFILE',
              index: 3,
            ),
          ],
        ),
      ),
    );
  }

  // WIDGET: Kartu Sekolah khusus Ulasan
  Widget _buildReviewSchoolCard(Map<String, dynamic> school) {
    bool hasMenu = school['hasMenuToday'] ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: Image.network(
                  school['image'],
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => Container(
                    height: 160,
                    color: Colors.grey[200],
                    child: const Icon(
                      Icons.school,
                      size: 50,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
              if (hasMenu)
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF39C12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'MENU TERBIT',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  school['name'],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  school['address'],
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'STATUS: AKTIF',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0FA981),
                        letterSpacing: 0.5,
                      ),
                    ),

                    // KUNCI PERBAIKAN ALUR: Arahkan ke Detail Sekolah Dulu
                    GestureDetector(
                      onTap: () {
                        context.push('/detail-sekolah', extra: school['id']);
                      },
                      child: Row(
                        children: const [
                          Text(
                            'Beri Ulasan',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward,
                            color: Color(0xFF0F685B),
                            size: 14,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // WIDGET: Bottom Nav Item
  Widget _buildNavItem({
    required IconData inactiveIcon,
    required IconData activeIcon,
    required String label,
    required int index,
  }) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () {
        if (index == 0)
          context.go('/dashboard-masyarakat');
        else if (index == 1)
          context.go('/search');
        else if (index == 2)
          context.go('/reviews');
        else if (index == 3)
          context.go('/profile-masyarakat');
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 70,
        height: 44,
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFD5F5E3) : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : inactiveIcon,
              color: isSelected
                  ? const Color(0xFF0F685B)
                  : Colors.grey.shade400,
              size: 22,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFF0F685B)
                    : Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
