import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';
// KUNCI: Import halaman balasan yang baru kita buat
import 'reply_review_screen.dart';

class MenuDetailScreen extends StatefulWidget {
  final String menuId;
  const MenuDetailScreen({super.key, required this.menuId});

  @override
  State<MenuDetailScreen> createState() => _MenuDetailScreenState();
}

class _MenuDetailScreenState extends State<MenuDetailScreen> {
  bool isLoading = true;
  RecordModel? menuRecord;

  List<RecordModel> _reviews = [];
  bool isLoadingReviews = true;

  @override
  void initState() {
    super.initState();
    _loadMenuDetail();
    _loadReviews();
  }

  Future<void> _loadMenuDetail() async {
    try {
      final pb = PocketBaseService().pb;
      final record = await pb
          .collection('menus')
          .getOne(widget.menuId, expand: 'school_id, menu_items_via_menu_id');

      if (mounted) {
        setState(() {
          menuRecord = record;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memuat detail menu.'),
            backgroundColor: Colors.red,
          ),
        );
        context.pop();
      }
    }
  }

  Future<void> _loadReviews() async {
    if (mounted) setState(() => isLoadingReviews = true);
    try {
      final pb = PocketBaseService().pb;
      final records = await pb
          .collection('reviews')
          .getFullList(
            filter: 'menu_id="${widget.menuId}"',
            expand: 'user_id',
            sort: '-created',
          );

      if (mounted) {
        setState(() {
          _reviews = records;
          isLoadingReviews = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => isLoadingReviews = false);
    }
  }

  // --- KUNCI NAVIGASI INSTAN KE HALAMAN BALASAN ---
  Future<void> _navigateToReplyScreen(
    String reviewId,
    String userName,
    String comment,
  ) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReplyReviewScreen(
          reviewId: reviewId,
          userName: userName,
          comment: comment,
        ),
      ),
    );

    // Jika sinyal result == true (berhasil balas), tarik ulang ulasan agar langsung update!
    if (result == true) {
      _loadReviews();
    }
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

  String _formatReviewDate(String isoString) {
    if (isoString.isEmpty) return "";
    try {
      DateTime dt = DateTime.parse(isoString).toLocal();
      return "${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return "";
    }
  }

  String _formatRupiah(int number) {
    return 'Rp ${number.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading || menuRecord == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8F9FA),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF0F685B)),
        ),
      );
    }

    String photoUrl =
        'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?q=80&w=400&auto=format&fit=crop';
    final photoFile = menuRecord!.getStringValue('photo');
    if (photoFile.isNotEmpty) {
      photoUrl =
          '${PocketBaseService().baseUrl}/api/files/${menuRecord!.collectionId}/${menuRecord!.id}/$photoFile';
    }

    String schoolName = "Sekolah Tidak Diketahui";
    final expandSchool = menuRecord!.expand['school_id'];
    if (expandSchool != null && expandSchool.isNotEmpty) {
      schoolName = expandSchool.first.getStringValue('name');
    }

    List<RecordModel> menuItems = [];
    final expandItems = menuRecord!.expand['menu_items_via_menu_id'];
    if (expandItems != null) {
      menuItems = expandItems;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: const Color(0xFF0F685B),
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.white.withOpacity(0.8),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFF1A1A1A)),
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(photoUrl, fit: BoxFit.cover),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.5),
                          Colors.transparent,
                          Colors.black.withOpacity(0.3),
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
              transform: Matrix4.translationValues(0.0, -20.0, 0.0),
              decoration: const BoxDecoration(
                color: Color(0xFFF8F9FA),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Padding(
                padding: const EdgeInsets.only(
                  top: 36.0,
                  left: 24.0,
                  right: 24.0,
                  bottom: 24.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatDate(menuRecord!.getStringValue('date')),
                          style: const TextStyle(
                            fontSize: 12,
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
                            color: const Color(0xFFE8F4F1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'PUBLISHED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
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
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A1A1A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Total Porsi: ${_formatRupiah(menuRecord!.getIntValue('total_budget'))}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB87B1E),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Divider(color: Color(0xFFEBEBEB), thickness: 1.5),
                    const SizedBox(height: 20),
                    const Text(
                      'Ringkasan Nutrisi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNutrisiBox(
                            'Kalori',
                            '${menuRecord!.getIntValue('calories')} kcal',
                            Icons.local_fire_department,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildNutrisiBox(
                            'Protein',
                            '${menuRecord!.getIntValue('protein')} g',
                            Icons.fitness_center,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildNutrisiBox(
                            'Karbo',
                            '${menuRecord!.getIntValue('carbs')} g',
                            Icons.grain,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildNutrisiBox(
                            'Lemak',
                            '${menuRecord!.getIntValue('fat')} g',
                            Icons.water_drop,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'Daftar Menu (Per Porsi)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...menuItems.map((item) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFEBEBEB)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.restaurant_menu,
                                  color: Color(0xFF0F685B),
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  item.getStringValue('item_name'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A1A1A),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              _formatRupiah(item.getIntValue('price')),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F685B),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 30),
                    const Divider(color: Color(0xFFEBEBEB), thickness: 1.5),
                    const SizedBox(height: 20),
                    const Text(
                      'Ulasan Masyarakat',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isLoadingReviews)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.0),
                          child: CircularProgressIndicator(
                            color: Color(0xFF0F685B),
                          ),
                        ),
                      )
                    else if (_reviews.isEmpty)
                      Center(
                        child: Column(
                          children: [
                            const SizedBox(height: 20),
                            Icon(
                              Icons.rate_review_outlined,
                              size: 48,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Belum ada ulasan untuk menu ini.',
                              style: TextStyle(color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._reviews
                          .map((review) => _buildReviewCard(review))
                          .toList(),
                    const SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(RecordModel review) {
    String userName = "Anonim";
    String userEmail = "Email diprivasi";
    String userAvatar = "";

    final expandUser = review.expand['user_id'];
    if (expandUser != null && expandUser.isNotEmpty) {
      final user = expandUser.first;
      userName = user.getStringValue('full_name');
      if (userName.isEmpty) userName = user.getStringValue('name');

      String fetchedEmail = user.getStringValue('email');
      if (fetchedEmail.isNotEmpty)
        userEmail = fetchedEmail;
      else
        userEmail = "Email diprivasi oleh sistem";

      final avatarFile = user.getStringValue('avatar');
      if (avatarFile.isNotEmpty) {
        userAvatar =
            '${PocketBaseService().baseUrl}/api/files/${user.collectionId}/${user.id}/$avatarFile';
      }
    }

    final rating = review.getDoubleValue('rating');
    final comment = review.getStringValue('comment');
    final tagsString = review.getStringValue('tags');
    final date = _formatReviewDate(review.getStringValue('created'));

    final replyText = review.getStringValue('reply_text');
    String replyImageUrl = "";

    final replyPhotoList = review.getListValue<String>('reply_photo');
    if (replyPhotoList.isNotEmpty) {
      replyImageUrl =
          '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/${replyPhotoList.first}';
    } else {
      String rawReplyPhoto = review.getStringValue('reply_photo');
      if (rawReplyPhoto.startsWith('[')) {
        rawReplyPhoto = rawReplyPhoto
            .replaceAll('[', '')
            .replaceAll(']', '')
            .replaceAll('"', '')
            .replaceAll("'", "")
            .trim();
        if (rawReplyPhoto.isNotEmpty) {
          replyImageUrl =
              '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/${rawReplyPhoto.split(',').first.trim()}';
        }
      } else if (rawReplyPhoto.isNotEmpty) {
        replyImageUrl =
            '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/$rawReplyPhoto';
      }
    }

    String reviewImage = "";
    final photoList = review.getListValue<String>('photo_proof');
    if (photoList.isNotEmpty) {
      reviewImage =
          '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/${photoList.first}';
    } else {
      String rawString = review.getStringValue('photo_proof');
      if (rawString.startsWith('[')) {
        rawString = rawString
            .replaceAll('[', '')
            .replaceAll(']', '')
            .replaceAll('"', '')
            .replaceAll("'", "")
            .trim();
        if (rawString.isNotEmpty)
          reviewImage =
              '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/${rawString.split(',').first.trim()}';
      } else if (rawString.isNotEmpty) {
        reviewImage =
            '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/$rawString';
      }
    }

    String emojiIcon = '😐';
    String emojiText = 'CUKUP';
    if (rating == 5) {
      emojiIcon = '😍';
      emojiText = 'MANTAP';
    } else if (rating >= 4) {
      emojiIcon = '😊';
      emojiText = 'ENAK';
    } else if (rating >= 3) {
      emojiIcon = '😐';
      emojiText = 'CUKUP';
    } else if (rating >= 2) {
      emojiIcon = '🙁';
      emojiText = 'KURANG';
    } else {
      emojiIcon = '😞';
      emojiText = 'BURUK';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFE8F4F1),
                backgroundImage: userAvatar.isNotEmpty
                    ? NetworkImage(userAvatar)
                    : null,
                child: userAvatar.isEmpty
                    ? Text(
                        userName.isNotEmpty
                            ? userName.substring(0, 1).toUpperCase()
                            : '?',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F685B),
                          fontSize: 18,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF1A1A1A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userEmail,
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                date,
                style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Row(
                children: List.generate(
                  5,
                  (idx) => Icon(
                    Icons.star,
                    color: idx < rating.toInt()
                        ? Colors.amber
                        : Colors.grey.shade300,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F4F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(emojiIcon, style: const TextStyle(fontSize: 12)),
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
          const SizedBox(height: 16),

          Text(
            '"$comment"',
            style: const TextStyle(
              color: Colors.black87,
              height: 1.5,
              fontStyle: FontStyle.italic,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),

          if (tagsString.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tagsString.split(',').map((tag) {
                if (tag.trim().isEmpty) return const SizedBox();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0FA981),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tag.trim(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }).toList(),
            ),

          if (reviewImage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  reviewImage,
                  height: 120,
                  width: 120,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 120,
                    width: 120,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                ),
              ),
            ),

          const SizedBox(height: 20),

          // TAMPILAN BALASAN MITRA / TOMBOL NAVIGASI KE HALAMAN BARU
          if (replyText.isNotEmpty || replyImageUrl.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFB2DFDB).withOpacity(0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.reply_all_rounded,
                        color: Color(0xFF00695C),
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Balasan Mitra:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF00695C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (replyText.isNotEmpty)
                    Text(
                      replyText,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                    ),
                  if (replyImageUrl.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          replyImageUrl,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                height: 150,
                                width: double.infinity,
                                color: Colors.grey.shade200,
                                child: const Icon(
                                  Icons.broken_image,
                                  color: Colors.grey,
                                ),
                              ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _navigateToReplyScreen(
                  review.id,
                  userName,
                  comment,
                ), // <--- TOMBOL INI MEMANGGIL HALAMAN BARU
                icon: const Icon(Icons.reply_rounded, size: 18),
                label: const Text('Balas Ulasan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F685B),
                  side: const BorderSide(color: Color(0xFF0F685B)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNutrisiBox(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEBEBEB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFB87B1E), size: 20),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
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
}
