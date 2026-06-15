import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final int _selectedIndex = 3;

  String fullName = "Memuat...";
  String officialEmail = "Memuat...";
  String partnerId = "Memuat...";
  String imageUrl = "https://i.pravatar.cc/150?img=68";
  bool isUploading = false;

  String companyName = "Memuat...";
  String certificationNumber = "Memuat...";
  String companyAddress = "Memuat...";
  String phoneNumber = "Memuat...";

  double partnerRating = 0.0;

  // --- STATE BARU UNTUK FAVORIT & ULASAN ---
  int totalFavorites = 0;
  List<RecordModel> favoriteUsers = [];
  int totalReviewsCount = 0;
  int repliedReviewsCount = 0;

  List<RecordModel> registeredSchools = [];
  bool isLoadingSchools = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final pb = PocketBaseService().pb;

    if (pb.authStore.isValid) {
      final record = pb.authStore.record;

      if (record != null) {
        setState(() {
          fullName = record.getStringValue('full_name');
          if (fullName.isEmpty) fullName = "Mitra Tanpa Nama";

          officialEmail = record.getStringValue('email');
          partnerId = record.id;

          final avatarFilename = record.getStringValue('avatar');
          if (avatarFilename.isNotEmpty) {
            imageUrl =
                '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$avatarFilename';
          }
        });

        RecordModel? partnerRecord;
        try {
          partnerRecord = await pb
              .collection('partners')
              .getFirstListItem('user_id="${record.id}"');

          try {
            final favResult = await pb
                .collection('favorite_partners')
                .getFullList(
                  filter: 'partner_id="${partnerRecord.id}"',
                  expand: 'user_id',
                );
            if (mounted) {
              setState(() {
                favoriteUsers = favResult;
                totalFavorites = favResult.length;
              });
            }
          } catch (_) {}

          if (mounted) {
            setState(() {
              companyName = partnerRecord!.getStringValue('pemilik_mitra');
              certificationNumber = partnerRecord.getStringValue(
                'certification_number',
              );
              companyAddress = partnerRecord.getStringValue('address');
              phoneNumber = partnerRecord.getStringValue('phone');
              partnerRating = partnerRecord.getDoubleValue('rating_avg');
            });
          }
        } catch (e) {
          if (mounted) {
            setState(() {
              companyName = "Belum Diatur";
              certificationNumber = "Belum Ada";
              companyAddress = "Belum Ada";
              phoneNumber = "Belum Ada";
              partnerRating = 0.0;
              totalFavorites = 0;
            });
          }
        }

        if (partnerRecord != null) {
          try {
            final schoolsRecords = await pb
                .collection('partner_schools')
                .getFullList(
                  filter: 'partner_id="${partnerRecord.id}"',
                  expand: 'school_id',
                );

            if (mounted) {
              setState(() {
                registeredSchools = schoolsRecords;
                isLoadingSchools = false;
              });
            }

            // --- KUNCI PERBAIKAN: HITUNG TOTAL ULASAN DAN YANG SUDAH DIBALAS ---
            if (schoolsRecords.isNotEmpty) {
              List<String> schoolIds = schoolsRecords
                  .map((s) => s.getStringValue('school_id'))
                  .toList();
              String schoolFilter = schoolIds
                  .map((id) => 'school_id="$id"')
                  .join(' || ');
              final menus = await pb
                  .collection('menus')
                  .getFullList(filter: schoolFilter);

              if (menus.isNotEmpty) {
                List<String> menuIds = menus.map((m) => m.id).toList();
                String menuFilter = menuIds
                    .map((id) => 'menu_id="$id"')
                    .join(' || ');
                final reviews = await pb
                    .collection('reviews')
                    .getFullList(filter: menuFilter);

                // Hitung yang sudah dibalas
                int replied = reviews
                    .where(
                      (r) =>
                          r.getStringValue('reply_text').isNotEmpty ||
                          r.getStringValue('reply_photo').isNotEmpty,
                    )
                    .length;

                if (mounted) {
                  setState(() {
                    totalReviewsCount = reviews.length;
                    repliedReviewsCount = replied;
                  });
                }
              }
            }
          } catch (e) {
            if (mounted) setState(() => isLoadingSchools = false);
          }
        } else {
          if (mounted) setState(() => isLoadingSchools = false);
        }
      }
    }
  }

  Future<void> _changeProfilePicture() async {
    final picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (pickedFile != null) {
      setState(() => isUploading = true);
      try {
        final pb = PocketBaseService().pb;
        final record = pb.authStore.record;

        if (record != null) {
          final bytes = await pickedFile.readAsBytes();
          final multipartFile = http.MultipartFile.fromBytes(
            'avatar',
            bytes,
            filename: pickedFile.name,
          );
          final updatedRecord = await pb
              .collection('users')
              .update(record.id, files: [multipartFile]);
          pb.authStore.save(pb.authStore.token, updatedRecord);
          _loadUserData();

          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Foto Profil Berhasil Diperbarui!'),
                backgroundColor: Colors.green,
              ),
            );
        }
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal Upload: $e'),
              backgroundColor: Colors.red,
            ),
          );
      } finally {
        setState(() => isUploading = false);
      }
    }
  }

  // --- POP-UP (MODAL) DAFTAR FAVORIT ---
  void _showFavoritesModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Difavoritkan Oleh',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F685B),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(),
              if (favoriteUsers.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Belum ada masyarakat yang menfavoritkan.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: favoriteUsers.length,
                    itemBuilder: (context, index) {
                      final fav = favoriteUsers[index];
                      final expandUser = fav.expand['user_id'];

                      if (expandUser == null || expandUser.isEmpty)
                        return const SizedBox();

                      final user = expandUser.first;
                      String userName = user.getStringValue('full_name');
                      if (userName.isEmpty)
                        userName = user.getStringValue('name');
                      if (userName.isEmpty) userName = "Masyarakat Anonim";

                      String userEmail = user.getStringValue('email');
                      if (userEmail.isEmpty) userEmail = "Email diprivasi";

                      String avatarFile = user.getStringValue('avatar');
                      String avatarUrl = "";
                      if (avatarFile.isNotEmpty) {
                        avatarUrl =
                            '${PocketBaseService().baseUrl}/api/files/${user.collectionId}/${user.id}/$avatarFile';
                      }

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0xFFE8F4F1),
                          backgroundImage: avatarUrl.isNotEmpty
                              ? NetworkImage(avatarUrl)
                              : null,
                          child: avatarUrl.isEmpty
                              ? Text(
                                  userName[0].toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F685B),
                                  ),
                                )
                              : null,
                        ),
                        title: Text(
                          userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          userEmail,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _handleLogout() {
    PocketBaseService().pb.authStore.clear();
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    List<Color> qaColors;
    String qaGrade;
    String qaText;

    if (partnerRating == 0.0) {
      qaColors = [Colors.grey.shade500, Colors.grey.shade700];
      qaGrade = "Pending";
      qaText =
          "Kualitas dapur akan dianalisis setelah mendapatkan ulasan dari masyarakat.";
    } else if (partnerRating >= 3.5) {
      qaColors = [const Color(0xFF10B981), const Color(0xFF0F685B)];
      qaGrade = "A+";
      qaText =
          "Dapur Anda menjaga standar gizi dan pelayanan yang sangat tinggi.";
    } else if (partnerRating >= 2.0) {
      qaColors = [const Color(0xFFF59E0B), const Color(0xFFD97706)];
      qaGrade = "B";
      qaText =
          "Kualitas Anda cukup baik, namun masih ada ruang untuk peningkatan.";
    } else {
      qaColors = [const Color(0xFFEF4444), const Color(0xFFB91C1C)];
      qaGrade = "C-";
      qaText =
          "PERINGATAN: Kualitas dapur dan menu perlu segera dievaluasi ulang!";
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                      backgroundColor: Colors.grey.shade300,
                      backgroundImage: NetworkImage(imageUrl),
                    ),
                  ],
                ),
              ),

              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF0F685B),
                              width: 4,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.grey.shade200,
                            backgroundImage: NetworkImage(imageUrl),
                            child: isUploading
                                ? const CircularProgressIndicator(
                                    color: Color(0xFF0F685B),
                                  )
                                : null,
                          ),
                        ),
                        GestureDetector(
                          onTap: isUploading ? null : _changeProfilePicture,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F685B),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A1A1A),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text(
                          'Certified Health-Tech Provider',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F685B),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.verified, color: Colors.blue, size: 16),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatBox(
                            isLoadingSchools
                                ? '-'
                                : registeredSchools.length.toString(),
                            'SCHOOLS',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatBox(
                            partnerRating > 0
                                ? partnerRating.toStringAsFixed(1)
                                : '-',
                            'RATING',
                          ),
                        ),
                        const SizedBox(width: 12),

                        // --- KOTAK ULASAN DENGAN INFO BALASAN ---
                        Expanded(
                          child: InkWell(
                            onTap: () => context.push('/partner-reviews'),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4F6F6),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        totalReviewsCount > 0
                                            ? totalReviewsCount.toString()
                                            : 'Lihat',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F685B),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'RIWAYAT ULASAN',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // --- KOTAK FAVORIT BISA DIKLIK MUNCULKAN POP-UP ---
                    InkWell(
                      onTap: _showFavoritesModal,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F6F6),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Text(
                              totalFavorites.toString(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F685B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'FAVORIT',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              _buildSectionTitle('INFORMASI BISNIS'),
              const SizedBox(height: 12),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildBusinessInfoRow(
                      Icons.person_outline,
                      'PEMILIK MITRA',
                      companyName,
                    ),
                    _buildDivider(),
                    _buildBusinessInfoRow(
                      Icons.badge_outlined,
                      'NOMOR SERTIFIKASI / IZIN',
                      certificationNumber,
                    ),
                    _buildDivider(),
                    _buildBusinessInfoRow(
                      Icons.email_outlined,
                      'EMAIL',
                      officialEmail,
                    ),
                    _buildDivider(),
                    _buildBusinessInfoRow(
                      Icons.location_on_outlined,
                      'ALAMAT PERUSAHAAN',
                      companyAddress,
                    ),
                    _buildDivider(),
                    _buildBusinessInfoRow(
                      Icons.phone_outlined,
                      'NOMOR TELEPON',
                      phoneNumber,
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildSectionTitle(
                      'REGISTERED SCHOOLS',
                      padding: EdgeInsets.zero,
                    ),
                    const Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F685B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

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
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        "Belum ada sekolah yang didaftarkan.",
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: registeredSchools.map((partnerSchoolRecord) {
                          final portion = partnerSchoolRecord.getStringValue(
                            'daily_portion',
                          );
                          final dailyInfo = portion.isNotEmpty
                              ? '$portion Daily'
                              : '0 Daily';

                          String targetSchoolId = "";
                          String name = "Sekolah Tidak Diketahui";
                          String location = "-";
                          String schoolImageUrl =
                              'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=300';

                          final expandData =
                              partnerSchoolRecord.expand['school_id'];
                          if (expandData != null && expandData.isNotEmpty) {
                            final school = expandData.first;
                            targetSchoolId = school.id;
                            name = school.getStringValue('name');
                            location = school.getStringValue('address');
                            final imageFilename = school.getStringValue(
                              'photo',
                            );
                            if (imageFilename.isNotEmpty)
                              schoolImageUrl =
                                  '${PocketBaseService().baseUrl}/api/files/${school.collectionId}/${school.id}/$imageFilename';
                          }

                          return Padding(
                            padding: const EdgeInsets.only(right: 16.0),
                            child: _buildSchoolCard(
                              image: schoolImageUrl,
                              location: location,
                              name: name,
                              dailyInfo: dailyInfo,
                              onTap: () {
                                if (targetSchoolId.isEmpty) return;

                                context.push(
                                  '/school-detail',
                                  extra: {
                                    'id': targetSchoolId,
                                    'name': name,
                                    'location': location,
                                    'image': schoolImageUrl,
                                    'portion': portion,
                                  },
                                );
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
              const SizedBox(height: 30),

              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: qaColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'QUALITY ASSURANCE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.7),
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Nutrition Grade: $qaGrade',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      qaText,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.9),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'View Lab Reports',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: OutlinedButton.icon(
                    onPressed: _handleLogout,
                    icon: const Icon(Icons.logout, color: Colors.redAccent),
                    label: const Text(
                      'Keluar dari Aplikasi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: Colors.redAccent,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      backgroundColor: const Color(0xFFFFF5F5),
                    ),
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
              icon: Icons.home_filled,
              label: 'HOME',
              index: 0,
              context: context,
            ),
            _buildNavItem(
              icon: Icons.cloud_upload_outlined,
              label: 'UPLOAD',
              index: 1,
              context: context,
            ),
            _buildNavItem(
              icon: Icons.history,
              label: 'HISTORY',
              index: 2,
              context: context,
            ),
            _buildNavItem(
              icon: Icons.person,
              label: 'PROFILE',
              index: 3,
              context: context,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F685B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    String title, {
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 20),
  }) {
    return Padding(
      padding: padding,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildBusinessInfoRow(
    IconData icon,
    String label,
    String value, {
    bool isLast = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Color(0xFFE8F4F1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF0F685B), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 70, right: 20),
      child: Divider(color: Colors.grey.shade100, height: 1, thickness: 1),
    );
  }

  Widget _buildSchoolCard({
    required String image,
    required String location,
    required String name,
    required String dailyInfo,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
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
            Stack(
              alignment: Alignment.bottomLeft,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                  child: Image.network(
                    image,
                    height: 100,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withOpacity(0.6),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          location,
                          style: const TextStyle(
                            fontSize: 9,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1A1A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEDD5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          dailyInfo,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB87B1E),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward,
                        color: Color(0xFF0F685B),
                        size: 14,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () {
        if (index == 0)
          context.go('/dashboard-mitra');
        else if (index == 1)
          context.go('/upload-menu');
        else if (index == 2)
          context.go('/history');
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
