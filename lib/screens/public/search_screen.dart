import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';
import '../../data/app_state.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final int _currentIndex = 1;

  String _selectedTab = 'Sekolah';
  String _selectedFilter = 'Semua';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  int _displayLimit = 5;
  bool isLoading = true;
  List<Map<String, dynamic>> schoolList = [];
  List<Map<String, dynamic>> partnerList = [];

  Set<String> favoritePartnerIds = {};
  Map<String, String> favoriteRecordIds = {};

  String userAvatar = "https://i.pravatar.cc/150?img=47";

  List<String> get _currentFilters {
    if (_selectedTab == 'Sekolah') {
      return ['Semua', 'Ada Menu', 'Belum Update', 'A - Z'];
    } else {
      return ['Semua', 'Rating Tertinggi', 'Paling Populer', 'A - Z'];
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSearchData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSearchData() async {
    final pb = PocketBaseService().pb;

    try {
      final userId = pb.authStore.model?.id;
      if (pb.authStore.isValid && userId != null) {
        final record = pb.authStore.record!;
        final avatarFile = record.getStringValue('avatar');
        if (avatarFile.isNotEmpty) {
          userAvatar =
              '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$avatarFile';
        }

        try {
          final favs = await pb
              .collection('favorite_partners')
              .getFullList(filter: 'user_id="$userId"');
          for (var fav in favs) {
            String pId = fav.getStringValue('partner_id');
            favoritePartnerIds.add(pId);
            favoriteRecordIds[pId] = fav.id;
          }
        } catch (e) {
          print("Gagal menarik data favorit: $e");
        }
      }

      String cityFilter = '';
      if (AppState.selectedCity != 'Semua Kota') {
        cityFilter = 'city="${AppState.selectedCity}"';
      }

      final publishedMenus = await pb
          .collection('menus')
          .getFullList(filter: 'status="published"');
      Set<String> schoolsWithPublishedMenu = {};
      for (var menu in publishedMenus) {
        schoolsWithPublishedMenu.add(menu.getStringValue('school_id'));
      }

      final schools = await pb
          .collection('schools')
          .getFullList(filter: cityFilter.isNotEmpty ? cityFilter : null);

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
          'hasMenuToday': schoolsWithPublishedMenu.contains(s.id),
        });
      }

      final partners = await pb
          .collection('partners')
          .getFullList(
            filter: cityFilter.isNotEmpty ? cityFilter : null,
            expand: 'user_id',
          );

      // KUNCI: Tarik semua data favorit global untuk menghitung Popularitas
      List<RecordModel> allGlobalFavs = [];
      try {
        allGlobalFavs = await pb.collection('favorite_partners').getFullList();
      } catch (_) {}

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
        } else {
          partnerName = p.getStringValue('company_name');
          if (partnerName.isEmpty)
            partnerName = p.getStringValue('pemilik_mitra');
          if (partnerName.isEmpty) partnerName = "Mitra Katering";
        }

        // Hitung berapa user yang menjadikan mitra ini favorit
        int globalFavCount = allGlobalFavs
            .where((fav) => fav.getStringValue('partner_id') == p.id)
            .length;

        formattedPartners.add({
          'id': p.id,
          'name': partnerName,
          'image': photoUrl,
          'address': p.getStringValue('address'),
          'rating': p.getDoubleValue('rating_avg'),
          'fav_count': globalFavCount, // Disimpan untuk algoritma sorting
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

  Future<void> _toggleFavorite(String partnerId) async {
    final pb = PocketBaseService().pb;
    final userId = pb.authStore.model?.id;

    if (!pb.authStore.isValid || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Anda harus login.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    bool isCurrentlyFav = favoritePartnerIds.contains(partnerId);
    setState(() {
      if (isCurrentlyFav)
        favoritePartnerIds.remove(partnerId);
      else
        favoritePartnerIds.add(partnerId);
    });

    try {
      if (isCurrentlyFav) {
        String? recordId = favoriteRecordIds[partnerId];
        if (recordId != null) {
          await pb.collection('favorite_partners').delete(recordId);
          favoriteRecordIds.remove(partnerId);
        }
      } else {
        final record = await pb
            .collection('favorite_partners')
            .create(body: {'user_id': userId, 'partner_id': partnerId});
        favoriteRecordIds[partnerId] = record.id;
      }
    } catch (e) {
      setState(() {
        if (isCurrentlyFav)
          favoritePartnerIds.add(partnerId);
        else
          favoritePartnerIds.remove(partnerId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memperbarui favorit.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  List<Map<String, dynamic>> get _filteredSchools {
    var filtered = List<Map<String, dynamic>>.from(schoolList);
    if (_searchQuery.isNotEmpty) {
      filtered = filtered
          .where(
            (s) => s['name'].toLowerCase().contains(_searchQuery.toLowerCase()),
          )
          .toList();
    }
    if (_selectedFilter == 'Ada Menu') {
      filtered = filtered.where((s) => s['hasMenuToday'] == true).toList();
    } else if (_selectedFilter == 'Belum Update') {
      filtered = filtered.where((s) => s['hasMenuToday'] == false).toList();
    } else if (_selectedFilter == 'A - Z') {
      filtered.sort(
        (a, b) => a['name'].toString().compareTo(b['name'].toString()),
      );
    }
    return filtered;
  }

  List<Map<String, dynamic>> get _filteredPartners {
    var filtered = List<Map<String, dynamic>>.from(partnerList);
    if (_searchQuery.isNotEmpty) {
      filtered = filtered
          .where(
            (p) => p['name'].toLowerCase().contains(_searchQuery.toLowerCase()),
          )
          .toList();
    }

    // KUNCI ALGORITMA SORTING MITRA
    if (_selectedFilter == 'Rating Tertinggi') {
      filtered.sort(
        (a, b) => (b['rating'] as double).compareTo(a['rating'] as double),
      );
    } else if (_selectedFilter == 'Paling Populer') {
      // Algoritma: Rating diutamakan, ditambah bonus poin dari jumlah favorit
      filtered.sort((a, b) {
        double scoreA =
            (a['rating'] as double) + ((a['fav_count'] as int) * 0.5);
        double scoreB =
            (b['rating'] as double) + ((b['fav_count'] as int) * 0.5);
        return scoreB.compareTo(scoreA); // Terbesar ke terkecil
      });
    } else if (_selectedFilter == 'A - Z') {
      filtered.sort(
        (a, b) => a['name'].toString().compareTo(b['name'].toString()),
      );
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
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
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pencarian',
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
                  onChanged: (value) => setState(() {
                    _searchQuery = value;
                    _displayLimit = 5;
                  }),
                  decoration: const InputDecoration(
                    icon: Icon(Icons.search, color: Colors.grey),
                    hintText: 'Cari nama sekolah atau mitra...',
                    hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: const Color(0xFF0FA981),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    _buildTabButton('Sekolah'),
                    _buildTabButton('Mitra'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: _currentFilters.map((filter) {
                  final isSelected = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _selectedFilter = filter;
                        _displayLimit = 5;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF0F685B)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: isSelected
                              ? null
                              : Border.all(color: Colors.grey.shade300),
                        ),
                        child: Text(
                          filter,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF0FA981),
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          if (_selectedTab == 'Sekolah') ...[
                            if (_filteredSchools.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  "Sekolah tidak ditemukan.",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            else ...[
                              ..._filteredSchools
                                  .take(_displayLimit)
                                  .map((school) => _buildSchoolCard(school))
                                  .toList(),
                              if (_filteredSchools.length > _displayLimit)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _displayLimit += 5),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 20,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F3F5),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Text(
                                          'Tampilkan Lebih Banyak',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F685B),
                                            fontSize: 12,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(
                                          Icons.keyboard_arrow_down,
                                          color: Color(0xFF0F685B),
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ] else ...[
                            if (_filteredPartners.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  "Mitra tidak ditemukan.",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            else ...[
                              ..._filteredPartners
                                  .take(_displayLimit)
                                  .map((partner) => _buildMitraCard(partner))
                                  .toList(),
                              if (_filteredPartners.length > _displayLimit)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _displayLimit += 5),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 20,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F3F5),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Text(
                                          'Tampilkan Lebih Banyak',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F685B),
                                            fontSize: 12,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(
                                          Icons.keyboard_arrow_down,
                                          color: Color(0xFF0F685B),
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ],
                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
            ),
          ],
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

  Widget _buildTabButton(String title) {
    bool isSelected = _selectedTab == title;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedTab = title;
          _selectedFilter = 'Semua';
          _searchController.clear();
          _searchQuery = '';
          _displayLimit = 5;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0FA981) : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                color: isSelected ? Colors.white : const Color(0xFF0F685B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSchoolCard(Map<String, dynamic> school) {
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
                  right: 16,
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
                  top: 16,
                  right: 16,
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
                    GestureDetector(
                      onTap: () =>
                          context.push('/detail-sekolah', extra: school['id']),
                      child: Row(
                        children: const [
                          Text(
                            'Lihat Detail',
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

  Widget _buildMitraCard(Map<String, dynamic> mitra) {
    bool isFav = favoritePartnerIds.contains(mitra['id']);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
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
        children: [
          Row(
            children: [
              ClipOval(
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
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mitra['name'],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          mitra['rating'] > 0 ? Icons.star : Icons.star_border,
                          color: mitra['rating'] > 0
                              ? Colors.orange
                              : Colors.grey,
                          size: 14,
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.school_outlined, color: Colors.grey, size: 16),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Sekolah dilayani',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _toggleFavorite(mitra['id']),
                child: Icon(
                  isFav ? Icons.favorite : Icons.favorite_border,
                  color: isFav ? const Color(0xFFE74C3C) : Colors.grey.shade400,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                onPressed: () =>
                    context.push('/detail-mitra', extra: mitra['id']),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F685B),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                ),
                child: const Text(
                  'Detail',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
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
}
