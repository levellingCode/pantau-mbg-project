import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';
import 'reply_review_screen.dart'; // Pastikan memanggil modal balasan yang kemarin kita buat

class PartnerReviewsScreen extends StatefulWidget {
  const PartnerReviewsScreen({super.key});

  @override
  State<PartnerReviewsScreen> createState() => _PartnerReviewsScreenState();
}

class _PartnerReviewsScreenState extends State<PartnerReviewsScreen> {
  bool _isLoading = true;
  List<RecordModel> _reviews = [];

  @override
  void initState() {
    super.initState();
    _loadAllMitraReviews();
  }

  Future<void> _loadAllMitraReviews() async {
    setState(() => _isLoading = true);
    try {
      final pb = PocketBaseService().pb;
      final user = pb.authStore.record;
      if (user == null) return;

      // 1. Cari Partner Record
      final partnerRecord = await pb
          .collection('partners')
          .getFirstListItem('user_id="${user.id}"');

      // 2. Cari semua Sekolah yang dipegang Partner ini
      final schools = await pb
          .collection('partner_schools')
          .getFullList(filter: 'partner_id="${partnerRecord.id}"');

      if (schools.isEmpty) {
        if (mounted)
          setState(() {
            _reviews = [];
            _isLoading = false;
          });
        return;
      }

      // 3. Ekstrak ID sekolah, lalu cari Menunya
      List<String> schoolIds = schools
          .map((s) => s.getStringValue('school_id'))
          .toList();
      String schoolFilter = schoolIds
          .map((id) => 'school_id="$id"')
          .join(' || ');

      final menus = await pb
          .collection('menus')
          .getFullList(filter: schoolFilter);
      if (menus.isEmpty) {
        if (mounted)
          setState(() {
            _reviews = [];
            _isLoading = false;
          });
        return;
      }

      // 4. Ekstrak ID Menu, lalu cari Ulasannya
      List<String> menuIds = menus.map((m) => m.id).toList();
      String menuFilter = menuIds.map((id) => 'menu_id="$id"').join(' || ');

      final records = await pb
          .collection('reviews')
          .getFullList(
            filter: menuFilter,
            expand:
                'user_id, menu_id, menu_id.school_id', // Expand sekalian untuk tahu menu apa & sekolah mana
            sort: '-created', // Urutkan dari terbaru
          );

      if (mounted) {
        setState(() {
          _reviews = records;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat ulasan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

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

    // Jika balasan sukses terkirim, refresh daftar
    if (result == true) {
      _loadAllMitraReviews();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1A1A1A)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Riwayat Ulasan',
          style: TextStyle(
            color: Color(0xFF1A1A1A),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF0F685B)),
            )
          : _reviews.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.rate_review_outlined,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada ulasan yang masuk',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              itemCount: _reviews.length,
              itemBuilder: (context, index) {
                final review = _reviews[index];
                return _buildReviewCard(review);
              },
            ),
    );
  }

  Widget _buildReviewCard(RecordModel review) {
    // --- Ekstrak Data User ---
    String userName = "Anonim";
    String userEmail = "Email diprivasi";
    String userAvatar = "";

    final expandUser = review.expand['user_id'];
    if (expandUser != null && expandUser.isNotEmpty) {
      final user = expandUser.first;
      userName = user.getStringValue('full_name');
      if (userName.isEmpty) userName = user.getStringValue('name');

      String fetchedEmail = user.getStringValue('email');
      if (fetchedEmail.isNotEmpty) userEmail = fetchedEmail;

      final avatarFile = user.getStringValue('avatar');
      if (avatarFile.isNotEmpty) {
        userAvatar =
            '${PocketBaseService().baseUrl}/api/files/${user.collectionId}/${user.id}/$avatarFile';
      }
    }

    // --- Ekstrak Data Menu & Tanggal Makan ---
    String menuDate = "Menu Tidak Diketahui";
    final expandMenu = review.expand['menu_id'];
    if (expandMenu != null && expandMenu.isNotEmpty) {
      final menu = expandMenu.first;
      try {
        DateTime dt = DateTime.parse(menu.getStringValue('date')).toLocal();
        menuDate = "Ulasan untuk Menu: ${dt.day}/${dt.month}/${dt.year}";
      } catch (_) {}
    }

    final rating = review.getDoubleValue('rating');
    final comment = review.getStringValue('comment');
    final tagsString = review.getStringValue('tags');
    final date = _formatReviewDate(review.getStringValue('created'));

    // --- Ekstrak Balasan Mitra ---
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
        if (rawReplyPhoto.isNotEmpty)
          replyImageUrl =
              '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/${rawReplyPhoto.split(',').first.trim()}';
      } else if (rawReplyPhoto.isNotEmpty) {
        replyImageUrl =
            '${PocketBaseService().baseUrl}/api/files/${review.collectionId}/${review.id}/$rawReplyPhoto';
      }
    }

    // --- Ekstrak Foto Bukti Review ---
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
          // INFO MENU DI ATAS
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              menuDate,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFFB87B1E),
              ),
            ),
          ),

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

          // AREA BALASAN / TOMBOL BALAS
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
                onPressed: () =>
                    _navigateToReplyScreen(review.id, userName, comment),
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
}
