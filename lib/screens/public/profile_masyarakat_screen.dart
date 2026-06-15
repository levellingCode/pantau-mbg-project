import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class ProfileMasyarakatScreen extends StatefulWidget {
  const ProfileMasyarakatScreen({super.key});

  @override
  State<ProfileMasyarakatScreen> createState() =>
      _ProfileMasyarakatScreenState();
}

class _ProfileMasyarakatScreenState extends State<ProfileMasyarakatScreen> {
  int _currentIndex = 3;

  String userName = "Nama Pengguna";
  String userEmail = "email@domain.com";
  String avatarUrl = "https://i.pravatar.cc/150?img=47";

  // State untuk Data Dinamis
  int totalReviews = 0;
  int totalFavorites = 0;
  List<Map<String, dynamic>> favoriteList = [];

  // Variabel untuk menyimpan riwayat ulasan user
  List<Map<String, dynamic>> userReviewsList = [];

  bool isLoading = true;
  bool isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadUserProfileAndStats();
  }

  // Helper Formatter Tanggal
  String _formatReviewDate(String dateStr) {
    if (dateStr.isEmpty) return "";
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return "${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return "";
    }
  }

  Future<void> _loadUserProfileAndStats() async {
    final pb = PocketBaseService().pb;
    if (pb.authStore.isValid && pb.authStore.record != null) {
      final record = pb.authStore.record!;

      String currentAvatar = "https://i.pravatar.cc/150?img=47";
      if (record.getStringValue('avatar').isNotEmpty) {
        currentAvatar =
            '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/${record.getStringValue('avatar')}';
      }

      String displayName = record.getStringValue('full_name');
      if (displayName.isEmpty) displayName = record.getStringValue('name');
      if (displayName.isEmpty) displayName = "User";

      setState(() {
        userName = displayName;
        userEmail = record.getStringValue('email');
        avatarUrl = currentAvatar;
      });

      try {
        // 1. TARIK DATA RIWAYAT ULASAN (Expand ke Menu dan Sekolah)
        final reviews = await pb
            .collection('reviews')
            .getFullList(
              filter: 'user_id="${record.id}"',
              expand: 'menu_id.school_id',
              sort: '-created',
            );

        List<Map<String, dynamic>> formattedReviews = [];
        for (var rev in reviews) {
          String menuName = "Paket Menu Sehat";
          String targetSchool = "Sekolah Tidak Diketahui";
          // KUNCI PERBAIKAN: Default gambar sekolah
          String schoolImage =
              'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=400&fit=crop';

          // Tarik nama menu dan data sekolah
          final expandMenu = rev.expand['menu_id'];
          if (expandMenu != null && expandMenu.isNotEmpty) {
            final menuRec = expandMenu.first;
            if (menuRec.getStringValue('menu_name').isNotEmpty) {
              menuName = menuRec.getStringValue('menu_name');
            }

            final expandSchool = menuRec.expand['school_id'];
            if (expandSchool != null && expandSchool.isNotEmpty) {
              final schoolRec = expandSchool.first;
              targetSchool = schoolRec.getStringValue('name');

              // KUNCI PERBAIKAN: Tarik Foto Sekolah
              final photoFile = schoolRec.getStringValue('photo');
              if (photoFile.isNotEmpty) {
                schoolImage =
                    '${PocketBaseService().baseUrl}/api/files/${schoolRec.collectionId}/${schoolRec.id}/$photoFile';
              }
            }
          }

          // Tarik foto bukti ulasan
          String photoProofName = "";
          final photoList = rev.getListValue<String>('photo_proof');
          if (photoList.isNotEmpty) {
            photoProofName = photoList.first;
          } else {
            String rawString = rev.getStringValue('photo_proof');
            if (rawString.startsWith('[')) {
              rawString = rawString
                  .replaceAll('[', '')
                  .replaceAll(']', '')
                  .replaceAll('"', '')
                  .replaceAll("'", "")
                  .trim();
              if (rawString.isNotEmpty)
                photoProofName = rawString.split(',').first.trim();
            } else {
              photoProofName = rawString;
            }
          }

          String reviewImage = "";
          if (photoProofName.isNotEmpty && photoProofName != '[]') {
            reviewImage =
                '${PocketBaseService().baseUrl}/api/files/${rev.collectionId}/${rev.id}/$photoProofName';
          }

          formattedReviews.add({
            'id': rev.id,
            'rating': rev.getDoubleValue('rating'),
            'comment': rev.getStringValue('comment'),
            'tags': rev.getStringValue('tags'),
            'image': reviewImage,
            'menu_name': menuName,
            'school_name': targetSchool,
            'school_image': schoolImage, // KUNCI: Simpan foto sekolah ke list
            'date': _formatReviewDate(rev.getStringValue('created')),
          });
        }

        // 2. TARIK DATA FAVORIT MITRA
        final favorites = await pb
            .collection('favorite_partners')
            .getFullList(
              filter: 'user_id="${record.id}"',
              expand: 'partner_id.user_id',
            );

        List<Map<String, dynamic>> formattedFavs = [];
        for (var fav in favorites) {
          final expandPartner = fav.expand['partner_id'];
          if (expandPartner != null && expandPartner.isNotEmpty) {
            final partner = expandPartner.first;
            String partnerImage =
                'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?q=80&w=200&fit=crop';
            String partnerName = "Mitra Katering";

            final expandUser = partner.expand['user_id'];
            if (expandUser != null && expandUser.isNotEmpty) {
              final userRecord = expandUser.first;
              partnerName = userRecord.getStringValue('full_name');
              if (partnerName.isEmpty)
                partnerName = userRecord.getStringValue('name');
              final avatarFile = userRecord.getStringValue('avatar');
              if (avatarFile.isNotEmpty)
                partnerImage =
                    '${PocketBaseService().baseUrl}/api/files/${userRecord.collectionId}/${userRecord.id}/$avatarFile';
            }
            if (partnerName.isEmpty)
              partnerName = partner.getStringValue('company_name');
            if (partnerName.isEmpty)
              partnerName = partner.getStringValue('pemilik_mitra');

            formattedFavs.add({
              'id': partner.id,
              'name': partnerName,
              'address': partner.getStringValue('address').isNotEmpty
                  ? partner.getStringValue('address')
                  : 'Alamat tidak tersedia',
              'image': partnerImage,
            });
          }
        }

        if (mounted) {
          setState(() {
            totalReviews = reviews.length;
            totalFavorites = favorites.length;
            favoriteList = formattedFavs;
            userReviewsList = formattedReviews;
            isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) setState(() => isLoading = false);
      }
    }
  }

  Future<void> _showEditNameDialog() async {
    TextEditingController nameController = TextEditingController(
      text: userName,
    );
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Ubah Nama',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F685B),
            ),
          ),
          content: TextField(
            controller: nameController,
            decoration: InputDecoration(
              hintText: 'Masukkan nama lengkapmu...',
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
                Navigator.pop(context);
                final newName = nameController.text.trim();
                if (newName.isNotEmpty && newName != userName)
                  _updateNameInDatabase(newName);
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

  Future<void> _updateNameInDatabase(String newName) async {
    setState(() => isLoading = true);
    try {
      final pb = PocketBaseService().pb;
      final recordId = pb.authStore.record!.id;
      final updatedRecord = await pb
          .collection('users')
          .update(recordId, body: {'name': newName, 'full_name': newName});
      pb.authStore.save(pb.authStore.token, updatedRecord);
      setState(() {
        userName = newName;
        isLoading = false;
      });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nama berhasil diperbarui! ✅'),
            backgroundColor: Color(0xFF0FA981),
          ),
        );
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengubah nama.'),
            backgroundColor: Colors.red,
          ),
        );
    }
  }

  Future<void> _updateProfilePicture() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedFile != null) {
      setState(() => isUploading = true);
      try {
        final pb = PocketBaseService().pb;
        final recordId = pb.authStore.record!.id;
        final bytes = await pickedFile.readAsBytes();
        final multipartFile = http.MultipartFile.fromBytes(
          'avatar',
          bytes,
          filename: pickedFile.name,
        );
        final updatedRecord = await pb
            .collection('users')
            .update(recordId, files: [multipartFile]);
        pb.authStore.save(pb.authStore.token, updatedRecord);
        _loadUserProfileAndStats();
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Foto Profil Berhasil Diperbarui! ✅'),
              backgroundColor: Color(0xFF0FA981),
            ),
          );
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gagal mengupload foto.'),
              backgroundColor: Colors.red,
            ),
          );
      } finally {
        setState(() => isUploading = false);
      }
    }
  }

  void _showReviewHistoryBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.85,
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const Text(
                'Riwayat Ulasan Anda',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F685B),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: userReviewsList.isEmpty
                    ? const Center(
                        child: Text(
                          "Belum ada riwayat ulasan.",
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        itemCount: userReviewsList.length,
                        itemBuilder: (context, index) {
                          final review = userReviewsList[index];

                          String emojiIcon = '😐';
                          String emojiText = 'CUKUP';
                          if (review['rating'] == 5) {
                            emojiIcon = '😍';
                            emojiText = 'MANTAP';
                          } else if (review['rating'] >= 4) {
                            emojiIcon = '😊';
                            emojiText = 'ENAK';
                          } else if (review['rating'] >= 3) {
                            emojiIcon = '😐';
                            emojiText = 'CUKUP';
                          } else if (review['rating'] >= 2) {
                            emojiIcon = '🙁';
                            emojiText = 'KURANG';
                          } else {
                            emojiIcon = '😞';
                            emojiText = 'BURUK';
                          }

                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.grey.shade200),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // KUNCI PERBAIKAN: Menampilkan Foto Sekolah Berbentuk Lingkaran
                                    ClipOval(
                                      child: Image.network(
                                        review['school_image'],
                                        width: 38,
                                        height: 38,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Container(
                                                  width: 38,
                                                  height: 38,
                                                  color: const Color(
                                                    0xFFE8F4F1,
                                                  ),
                                                  child: const Icon(
                                                    Icons.school,
                                                    color: Color(0xFF0F685B),
                                                    size: 20,
                                                  ),
                                                ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            review['menu_name'],
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                          Text(
                                            review['school_name'],
                                            style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      review['date'],
                                      style: TextStyle(
                                        color: Colors.grey.shade400,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Row(
                                      children: List.generate(
                                        5,
                                        (idx) => Icon(
                                          Icons.star,
                                          color: idx < review['rating'].toInt()
                                              ? Colors.amber
                                              : Colors.grey.shade300,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F4F1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            emojiIcon,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            emojiText,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F685B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '"${review['comment']}"',
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    height: 1.5,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                if (review['tags'] != null &&
                                    review['tags'].toString().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12.0),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: review['tags']
                                          .toString()
                                          .split(',')
                                          .map<Widget>((tag) {
                                            if (tag.trim().isEmpty)
                                              return const SizedBox();
                                            return Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0FA981),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                tag.trim(),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            );
                                          })
                                          .toList(),
                                    ),
                                  ),
                                if (review['image'] != "")
                                  Padding(
                                    padding: const EdgeInsets.only(top: 16.0),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(
                                        review['image'],
                                        height: 120,
                                        width: 120,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                              ],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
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
                              const Text(
                                'Profil Saya',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F685B),
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: () => context.push('/settings'),
                            child: const Icon(
                              Icons.settings_outlined,
                              color: Color(0xFF0F685B),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _updateProfilePicture,
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFE8F4F1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: isUploading
                                      ? const SizedBox(
                                          width: 100,
                                          height: 100,
                                          child: Center(
                                            child: CircularProgressIndicator(
                                              color: Color(0xFF0FA981),
                                            ),
                                          ),
                                        )
                                      : ClipOval(
                                          child: Image.network(
                                            avatarUrl,
                                            width: 100,
                                            height: 100,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    Container(
                                                      width: 100,
                                                      height: 100,
                                                      color:
                                                          Colors.grey.shade200,
                                                      child: const Icon(
                                                        Icons.person,
                                                        size: 50,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                          ),
                                        ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF0FA981),
                                    shape: BoxShape.circle,
                                    border: Border.fromBorderSide(
                                      BorderSide(color: Colors.white, width: 2),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          GestureDetector(
                            onTap: _showEditNameDialog,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  userName,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit,
                                    size: 14,
                                    color: Color(0xFF0FA981),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            userEmail,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        children: [
                          _buildStatCard(
                            totalReviews.toString(),
                            'ULASAN',
                            const Color(0xFF0FA981),
                          ),
                          _buildStatCard(
                            totalReviews.toString(),
                            'RIWAYAT\nULASAN',
                            const Color(0xFF00B4D8),
                            onTap: _showReviewHistoryBottomSheet,
                          ),
                          _buildStatCard(
                            totalFavorites.toString(),
                            'MITRA\nFAVORIT',
                            const Color(0xFFF39C12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Text(
                            'Mitra Favorit',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          Icon(Icons.favorite, color: Color(0xFFF39C12)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    favoriteList.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20.0),
                            child: Text(
                              'Belum ada mitra favorit. ❤️',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20.0,
                            ),
                            child: Column(
                              children: favoriteList
                                  .map(
                                    (fav) => _buildMitraFavoritCard(
                                      fav['id'],
                                      fav['name'] ?? 'Mitra Catering',
                                      fav['address'] ?? 'Alamat tidak tersedia',
                                      fav['image'],
                                    ),
                                  )
                                  .toList(),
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

  Widget _buildStatCard(
    String value,
    String label,
    Color color, {
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height:
              90, // <--- KUNCI: Kunci tingginya agar 100% sejajar dan seragam!
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  height: 1.2,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMitraFavoritCard(
    String partnerId,
    String name,
    String desc,
    String imgUrl,
  ) {
    return GestureDetector(
      onTap: () => context.push('/detail-mitra', extra: partnerId),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            ClipOval(
              child: Image.network(
                imgUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 48,
                  height: 48,
                  color: Colors.grey.shade200,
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
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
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
