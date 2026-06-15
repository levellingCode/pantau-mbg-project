import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final int _selectedIndex = 2;
  String _selectedFilter = 'Semua';
  final List<String> _filters = ['Semua', 'Published', 'Pending', 'Rejected'];

  // --- STATE DATA ---
  String imageUrl = "https://i.pravatar.cc/150?img=68";
  String partnerId = "";
  List<RecordModel> allHistoryRecords = [];
  bool isLoading = true;

  // State untuk Pencarian
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadHistoryData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistoryData() async {
    final pb = PocketBaseService().pb;
    if (pb.authStore.isValid) {
      final userRecord = pb.authStore.record;
      if (userRecord != null) {
        final avatarFilename = userRecord.getStringValue('avatar');
        if (avatarFilename.isNotEmpty) {
          imageUrl =
              '${PocketBaseService().baseUrl}/api/files/${userRecord.collectionId}/${userRecord.id}/$avatarFilename';
        }

        try {
          final partnerRecord = await pb
              .collection('partners')
              .getFirstListItem('user_id="${userRecord.id}"');
          partnerId = partnerRecord.id;

          final records = await pb
              .collection('menus')
              .getFullList(
                filter: 'partner_id="$partnerId"',
                sort: '-date',
                expand: 'school_id, menu_items_via_menu_id',
              );

          if (mounted) {
            setState(() {
              allHistoryRecords = records;
              isLoading = false;
            });
          }
        } catch (e) {
          if (mounted) setState(() => isLoading = false);
        }
      }
    } else {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // --- FUNGSI FILTER & SEARCH ---
  List<RecordModel> get _filteredRecords {
    return allHistoryRecords.where((record) {
      final status = record.getStringValue('status').toLowerCase();
      bool passFilter = true;
      if (_selectedFilter != 'Semua') {
        passFilter = status == _selectedFilter.toLowerCase();
      }

      bool passSearch = true;
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();

        String schoolName = "";
        final expandSchool = record.expand['school_id'];
        if (expandSchool != null && expandSchool.isNotEmpty) {
          schoolName = expandSchool.first.getStringValue('name').toLowerCase();
        }

        // KUNCI PENCARIAN BARU: Cari berdasarkan Nama Menu Utama juga!
        String mainMenuName = record.getStringValue('menu_name').toLowerCase();

        String menuNames = "";
        final expandItems = record.expand['menu_items_via_menu_id'];
        if (expandItems != null) {
          menuNames = expandItems
              .map((item) => item.getStringValue('item_name'))
              .join(', ')
              .toLowerCase();
        }

        passSearch =
            schoolName.contains(query) ||
            menuNames.contains(query) ||
            mainMenuName.contains(query);
      }

      return passFilter && passSearch;
    }).toList();
  }

  String _formatDate(String isoString) {
    if (isoString.isEmpty) return "-";
    try {
      DateTime dt = DateTime.parse(isoString).toLocal();
      const monthNames = [
        "Jan",
        "Feb",
        "Mar",
        "Apr",
        "Mei",
        "Jun",
        "Jul",
        "Ags",
        "Sep",
        "Okt",
        "Nov",
        "Des",
      ];
      return "${dt.day.toString().padLeft(2, '0')} ${monthNames[dt.month - 1]} ${dt.year}";
    } catch (e) {
      return isoString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredRecords;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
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
                      CircleAvatar(
                        radius: 18,
                        backgroundImage: NetworkImage(imageUrl),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),

                  const Text(
                    'Riwayat Upload',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF1A1A1A),
                      letterSpacing: -1.0,
                    ),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBEBEB),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        icon: Icon(Icons.search, color: Colors.grey.shade600),
                        hintText: 'Cari sekolah atau menu...',
                        hintStyle: TextStyle(color: Colors.grey.shade500),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _filters.map((filter) {
                        final isSelected = _selectedFilter == filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 12.0),
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedFilter = filter),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF0F685B)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: isSelected
                                    ? null
                                    : Border.all(color: Colors.grey.shade300),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF0F685B,
                                          ).withOpacity(0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : [],
                              ),
                              child: Text(
                                filter,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF0F685B),
                      ),
                    )
                  : filteredList.isEmpty
                  ? Center(
                      child: Text(
                        'Tidak ada riwayat ditemukan.',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          ...filteredList.map((record) {
                            String schoolName = "Sekolah Tidak Diketahui";
                            final expandSchool = record.expand['school_id'];
                            if (expandSchool != null &&
                                expandSchool.isNotEmpty) {
                              schoolName = expandSchool.first.getStringValue(
                                'name',
                              );
                            }

                            // --- AMBIL NAMA MENU UTAMA ---
                            String mainMenuName = record.getStringValue(
                              'menu_name',
                            );
                            if (mainMenuName.trim().isEmpty) {
                              mainMenuName = "Paket Menu (Tanpa Nama)";
                            }

                            // --- AMBIL DAFTAR LAUK TAMBAHAN ---
                            String sideItems = "Tidak ada lauk tambahan";
                            final expandItems =
                                record.expand['menu_items_via_menu_id'];
                            if (expandItems != null && expandItems.isNotEmpty) {
                              sideItems = expandItems
                                  .map((i) => i.getStringValue('item_name'))
                                  .join(', ');
                            }

                            String photoUrl =
                                'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?q=80&w=200&auto=format&fit=crop';
                            final photoFile = record.getStringValue('photo');
                            if (photoFile.isNotEmpty) {
                              photoUrl =
                                  '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$photoFile';
                            }

                            int cal = record.getIntValue('calories');
                            String caloriesText = '$cal kkal • Detail nutrisi';

                            String statusStr = record
                                .getStringValue('status')
                                .toUpperCase();
                            String? rejectReason;
                            if (statusStr == 'REJECTED') {
                              rejectReason = record.getStringValue(
                                'rejection_reason',
                              );
                              if (rejectReason.isEmpty)
                                rejectReason = "Ditolak oleh admin.";
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16.0),
                              child: _buildHistoryCard(
                                date: _formatDate(
                                  record.getStringValue('date'),
                                ),
                                status: statusStr,
                                schoolName: schoolName,
                                mainMenuName: mainMenuName, // Passing nama menu
                                sideItems: sideItems, // Passing lauk pauk
                                caloriesText:
                                    caloriesText, // Passing teks kalori
                                imageUrl: photoUrl,
                                rejectedReason: rejectReason,
                                onDetailTap: () {
                                  context.push(
                                    '/menu-detail',
                                    extra: record.id,
                                  );
                                },
                                onActionTap: () {
                                  context.go('/upload-menu', extra: record.id);
                                },
                              ),
                            );
                          }).toList(),

                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.grey.shade300,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.cloud_done_outlined,
                                  color: Colors.grey.shade400,
                                  size: 32,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Riwayat lainnya akan muncul di sini',
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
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

  // --- PERUBAHAN PARAMETER: Menerima 3 baris informasi ---
  Widget _buildHistoryCard({
    required String date,
    required String status,
    required String schoolName,
    required String mainMenuName,
    required String sideItems,
    required String caloriesText,
    required String imageUrl,
    String? rejectedReason,
    VoidCallback? onDetailTap,
    VoidCallback? onActionTap,
  }) {
    Color badgeBgColor = const Color(0xFFFEF0D7);
    Color badgeTextColor = const Color(0xFFB87B1E);
    if (status == 'PUBLISHED') {
      badgeBgColor = const Color(0xFFE8F4F1);
      badgeTextColor = const Color(0xFF0F685B);
    } else if (status == 'REJECTED') {
      badgeBgColor = const Color(0xFFFCE8E8);
      badgeTextColor = const Color(0xFFD32F2F);
    }

    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                date,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.0,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: badgeTextColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            schoolName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(radius: 28, backgroundImage: NetworkImage(imageUrl)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // BARIS 1: NAMA MENU UTAMA
                    Text(
                      mainMenuName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1A1A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    // BARIS 2: DAFTAR LAUK PAUK (Kecil Sedikit)
                    Text(
                      sideItems,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // BARIS 3: KALORI & INFO NUTRISI
                    Text(
                      caloriesText,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (status == 'PUBLISHED') ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onDetailTap,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Detail',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F685B),
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward,
                      color: Color(0xFF0F685B),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ] else if (status == 'PENDING') ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: onActionTap,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF0F685B), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Lanjutkan Draft & Publish',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F685B),
                  ),
                ),
              ),
            ),
          ] else if (status == 'REJECTED') ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.info_outline,
                        color: Color(0xFFD32F2F),
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'ALASAN PENOLAKAN',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD32F2F),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rejectedReason ?? "Alasan tidak tersedia.",
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD32F2F),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              height: 50,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F685B), Color(0xFF1A9C83)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: ElevatedButton(
                onPressed: onActionTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Upload Ulang Menu',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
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
