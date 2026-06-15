import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/pocketbase_service.dart';
import '../../data/app_state.dart';

class DashboardMasyarakatScreen extends StatefulWidget {
  const DashboardMasyarakatScreen({super.key});

  @override
  State<DashboardMasyarakatScreen> createState() =>
      _DashboardMasyarakatScreenState();
}

class _DashboardMasyarakatScreenState extends State<DashboardMasyarakatScreen> {
  final int _currentIndex = 0;

  String userName = "User";
  int userReviewCount = 0;
  int unreadNotifCount = 0;
  bool isLoading = true;

  final List<String> availableCities = [
    'Sidoarjo',
    'Surabaya',
    'Jakarta Selatan',
    'Semua Kota',
  ];

  List<Map<String, dynamic>> schoolList = [];
  List<Map<String, dynamic>> partnerList = [];

  @override
  void initState() {
    super.initState();
    _loadPublicData();
  }

  Future<void> _loadPublicData() async {
    final pb = PocketBaseService().pb;

    if (pb.authStore.isValid && pb.authStore.record != null) {
      final record = pb.authStore.record!;
      String displayName = record.getStringValue('full_name');
      if (displayName.isEmpty) displayName = record.getStringValue('name');
      if (displayName.isEmpty) displayName = "User";

      int reviewCount = 0;
      int unread = 0;

      try {
        final prefs = await SharedPreferences.getInstance();
        // KUNCI: Tarik memori yang SPESIFIK ke user ini dan ubah ke List aman (.toList())
        List<String> readNotifs =
            (prefs.getStringList('read_notifs_${record.id}') ?? []).toList();

        final reviews = await pb
            .collection('reviews')
            .getFullList(filter: 'user_id="${record.id}"');

        reviewCount = reviews.length;

        for (var r in reviews) {
          if (!readNotifs.contains('${r.id}_created')) unread++;

          final replyText = r.getStringValue('reply_text');
          final replyPhoto = r.getStringValue('reply_photo');
          if (replyText.isNotEmpty ||
              (replyPhoto.isNotEmpty && replyPhoto != '[]')) {
            if (!readNotifs.contains('${r.id}_replied')) unread++;
          }
        }

        // Hitung juga menu harian baru yang terbit dan belum dibaca
        final publishedMenus = await pb
            .collection('menus')
            .getFullList(filter: 'status="published"');

        for (var menu in publishedMenus) {
          if (!readNotifs.contains('${menu.id}_published')) {
            unread++;
          }
        }
      } catch (e) {}

      if (mounted) {
        setState(() {
          userName = displayName;
          userReviewCount = reviewCount;
          unreadNotifCount = unread;
        });
      }
    }

    String filterQuery = '';
    if (AppState.selectedCity != 'Semua Kota') {
      filterQuery = 'city="${AppState.selectedCity}"';
    }

    try {
      final schools = await pb
          .collection('schools')
          .getFullList(filter: filterQuery.isNotEmpty ? filterQuery : null);

      final partners = await pb
          .collection('partners')
          .getFullList(
            filter: filterQuery.isNotEmpty ? filterQuery : null,
            expand: 'user_id',
          );

      final publishedMenus = await pb
          .collection('menus')
          .getFullList(filter: 'status="published"');

      Set<String> schoolsWithPublishedMenu = {};
      for (var menu in publishedMenus) {
        schoolsWithPublishedMenu.add(menu.getStringValue('school_id'));
      }

      List<Map<String, dynamic>> formattedSchools = [];
      for (var s in schools) {
        String photoUrl =
            'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=400&fit=crop';
        final photoFile = s.getStringValue('photo');
        if (photoFile.isNotEmpty)
          photoUrl =
              '${PocketBaseService().baseUrl}/api/files/${s.collectionId}/${s.id}/$photoFile';

        formattedSchools.add({
          'id': s.id,
          'name': s.getStringValue('name'),
          'address': s.getStringValue('address').isNotEmpty
              ? s.getStringValue('address')
              : 'Alamat tidak tersedia',
          'image': photoUrl,
          'hasMenuToday': schoolsWithPublishedMenu.contains(s.id),
        });
      }

      List<Map<String, dynamic>> formattedPartners = [];
      for (var p in partners) {
        String photoUrl =
            'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?q=80&w=200&fit=crop';
        String partnerName = 'Mitra';

        final expandUser = p.expand['user_id'];
        if (expandUser != null && expandUser.isNotEmpty) {
          final userRecord = expandUser.first;

          partnerName = userRecord.getStringValue('full_name');
          if (partnerName.isEmpty)
            partnerName = userRecord.getStringValue('name');
          if (partnerName.isEmpty) partnerName = 'Mitra';

          final avatarFile = userRecord.getStringValue('avatar');
          if (avatarFile.isNotEmpty) {
            photoUrl =
                '${PocketBaseService().baseUrl}/api/files/${userRecord.collectionId}/${userRecord.id}/$avatarFile';
          }
        }

        formattedPartners.add({
          'id': p.id,
          'name': partnerName,
          'address': p.getStringValue('address').isNotEmpty
              ? p.getStringValue('address')
              : 'Alamat tidak tersedia',
          'image': photoUrl,
          'rating': p.getDoubleValue('rating_avg'),
        });
      }

      if (mounted) {
        setState(() {
          schoolList = formattedSchools;
          partnerList = formattedPartners;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showCitySelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Pilih Lokasi Anda',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ...availableCities.map((city) {
                  final isSelected = AppState.selectedCity == city;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    title: Text(
                      city,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: isSelected
                            ? const Color(0xFF0FA981)
                            : Colors.black87,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle,
                            color: Color(0xFF0FA981),
                          )
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      if (AppState.selectedCity != city) {
                        setState(() {
                          AppState.selectedCity = city;
                          isLoading = true;
                        });
                        _loadPublicData();
                      }
                    },
                  );
                }).toList(),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0FA981)),
              )
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- HEADER ---
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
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
                                        errorBuilder: (c, e, s) => const Icon(
                                          Icons.medical_services,
                                          color: Color(0xFF0F685B),
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  GestureDetector(
                                    onTap: _showCitySelector,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F4F1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on,
                                            color: Color(0xFF0FA981),
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            AppState.selectedCity,
                                            style: const TextStyle(
                                              color: Color(0xFF0F685B),
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.keyboard_arrow_down,
                                            color: Color(0xFF0F685B),
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              GestureDetector(
                                onTap: () async {
                                  await context.push('/notifications');
                                  _loadPublicData();
                                },
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Icon(
                                      Icons.notifications_outlined,
                                      color: Colors.grey[700],
                                      size: 28,
                                    ),
                                    if (unreadNotifCount > 0)
                                      Positioned(
                                        right: -4,
                                        top: -4,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: Colors.red,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Text(
                                            unreadNotifCount > 9
                                                ? '9+'
                                                : unreadNotifCount.toString(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Halo, $userName!',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pantau menu sekolah anak hari ini',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: TextField(
                              readOnly: true,
                              onTap: () => context.go('/search'),
                              decoration: const InputDecoration(
                                icon: Icon(Icons.search, color: Colors.grey),
                                hintText: 'Cari sekolah atau mitra...',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // --- STATS CARDS ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        children: [
                          _buildStatCard(
                            'SEKOLAH LOKAL',
                            schoolList.length.toString(),
                            const Color(0xFF2ECC71),
                          ),
                          _buildStatCard(
                            'TOTAL MITRA',
                            partnerList.length.toString(),
                            const Color(0xFF3498DB),
                          ),
                          _buildStatCard(
                            'ULASAN ANDA',
                            userReviewCount.toString(),
                            const Color(0xFFF39C12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- SECTION SEKOLAH ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Sekolah',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.go('/search'),
                            child: const Text(
                              'Lihat Semua',
                              style: TextStyle(color: Colors.teal),
                            ),
                          ),
                        ],
                      ),
                    ),

                    schoolList.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
                              child: Column(
                                children: [
                                  const SizedBox(height: 20),
                                  Icon(
                                    Icons.location_off_outlined,
                                    size: 48,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Belum ada sekolah terdaftar di ${AppState.selectedCity}.",
                                    style: const TextStyle(color: Colors.grey),
                                  ),
                                  const SizedBox(height: 20),
                                ],
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: SizedBox(
                              height: 275,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.hardEdge,
                                physics: const BouncingScrollPhysics(),
                                itemCount: schoolList.length,
                                itemBuilder: (context, index) {
                                  return _buildDynamicSchoolCard(
                                    schoolList[index],
                                  );
                                },
                              ),
                            ),
                          ),

                    const SizedBox(height: 12),

                    // --- SECTION MITRA ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Mitra',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.go('/search'),
                            child: const Text(
                              'Lihat Semua',
                              style: TextStyle(color: Colors.teal),
                            ),
                          ),
                        ],
                      ),
                    ),

                    partnerList.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
                              child: Column(
                                children: [
                                  const SizedBox(height: 20),
                                  Icon(
                                    Icons.storefront_outlined,
                                    size: 48,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Belum ada mitra katering di ${AppState.selectedCity}.",
                                    style: const TextStyle(color: Colors.grey),
                                  ),
                                  const SizedBox(height: 20),
                                ],
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: SizedBox(
                              height: 135,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.hardEdge,
                                physics: const BouncingScrollPhysics(),
                                itemCount: partnerList.length,
                                itemBuilder: (context, index) {
                                  return _buildDynamicMitraCard(
                                    partnerList[index],
                                  );
                                },
                              ),
                            ),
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

  Widget _buildStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicSchoolCard(Map<String, dynamic> school) {
    bool hasMenu = school['hasMenuToday'] ?? false;
    return Container(
      width: 280,
      margin: const EdgeInsets.only(right: 20, bottom: 20, top: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 15,
            spreadRadius: 1,
            offset: const Offset(0, 4),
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
                  top: Radius.circular(16),
                ),
                child: Image.network(
                  school['image'],
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => Container(
                    height: 130,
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
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2ECC71),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Menu Terbit',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                )
              else
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Belum Ada Menu',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  school['name'],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  school['address'],
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.grey[100],
                          child: const Icon(
                            Icons.rice_bowl,
                            size: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(width: 4),
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.grey[100],
                          child: const Icon(
                            Icons.set_meal,
                            size: 12,
                            color: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 4),
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.grey[100],
                          child: const Text(
                            '+3',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () =>
                          context.push('/detail-sekolah', extra: school['id']),
                      child: Row(
                        children: const [
                          Text(
                            'Detail',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
                            ),
                          ),
                          SizedBox(width: 2),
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

  Widget _buildDynamicMitraCard(Map<String, dynamic> mitra) {
    return Container(
      width: 260,
      margin: const EdgeInsets.only(right: 20, bottom: 20, top: 1),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 25,
            spreadRadius: 5,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              mitra['image'],
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (c, e, s) => Container(
                width: 70,
                height: 70,
                color: Colors.grey[200],
                child: const Icon(Icons.storefront, color: Colors.grey),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(
                      mitra['rating'] > 0 ? Icons.star : Icons.star_border,
                      color: mitra['rating'] > 0 ? Colors.orange : Colors.grey,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      mitra['rating'] > 0
                          ? '${mitra['rating']}'
                          : 'Belum dinilai',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: mitra['rating'] > 0
                            ? Colors.black87
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  mitra['name'],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  mitra['address'],
                  style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
