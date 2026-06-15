import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class DetailSekolahScreen extends StatefulWidget {
  final String schoolId;
  const DetailSekolahScreen({super.key, required this.schoolId});

  @override
  State<DetailSekolahScreen> createState() => _DetailSekolahScreenState();
}

class _DetailSekolahScreenState extends State<DetailSekolahScreen> {
  bool isLoading = true;
  bool isLoadingReviews = false;

  Map<String, dynamic> schoolData = {};

  List<RecordModel> allMenus = [];
  RecordModel? selectedMenu;

  List<Map<String, dynamic>> latestReviews = [];
  int totalUlasan = 0;

  String selectedFilter = 'Terbaru';
  final List<String> reviewFilters = ['Terbaru', 'Terlama', 'Foto'];

  String partnerName = "Belum Ada Mitra";
  double partnerRating = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDetailData();
  }

  String _formatDbDate(String dateStr) {
    if (dateStr.isEmpty) return "";
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      const days = [
        "Minggu",
        "Senin",
        "Selasa",
        "Rabu",
        "Kamis",
        "Jumat",
        "Sabtu",
      ];
      const months = [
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
      int dayIndex = dt.weekday == 7 ? 0 : dt.weekday;
      return "${days[dayIndex]}, ${dt.day} ${months[dt.month - 1]}";
    } catch (e) {
      return "Tanggal Tidak Valid";
    }
  }

  String _formatReviewDate(String dateStr) {
    if (dateStr.isEmpty) return "";
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return "${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return "";
    }
  }

  String _getDayOnly(String dateStr) {
    if (dateStr.isEmpty) return "";
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      const days = [
        "MINGGU",
        "SENIN",
        "SELASA",
        "RABU",
        "KAMIS",
        "JUMAT",
        "SABTU",
      ];
      int dayIndex = dt.weekday == 7 ? 0 : dt.weekday;
      return days[dayIndex];
    } catch (e) {
      return "";
    }
  }

  bool _isToday(String dateStr) {
    if (dateStr.isEmpty) return false;
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      final now = DateTime.now();
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    } catch (e) {
      return false;
    }
  }

  String _formatRupiah(int number) {
    return 'Rp ${number.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
  }

  Map<String, dynamic> _getMenuSummary(RecordModel menu) {
    String title = menu.getStringValue('menu_name');
    if (title.isEmpty) {
      title = "Paket Menu Sehat";
    }

    int totalPrice = 0;
    final expandItems = menu.expand['menu_items_via_menu_id'];
    if (expandItems != null && expandItems.isNotEmpty) {
      for (var item in expandItems) {
        totalPrice += item.getIntValue('price');
      }
    }

    return {'title': title, 'price': totalPrice};
  }

  Future<void> _loadDetailData() async {
    final pb = PocketBaseService().pb;
    try {
      final schoolRecord = await pb
          .collection('schools')
          .getOne(widget.schoolId);
      String schoolImage =
          'https://images.unsplash.com/photo-1580582932707-520aed937b7b?q=80&w=600&fit=crop';
      if (schoolRecord.getStringValue('photo').isNotEmpty) {
        schoolImage =
            '${PocketBaseService().baseUrl}/api/files/${schoolRecord.collectionId}/${schoolRecord.id}/${schoolRecord.getStringValue('photo')}';
      }

      schoolData = {
        'name': schoolRecord.getStringValue('name'),
        'image': schoolImage,
      };

      try {
        final partnerSchoolRecord = await pb
            .collection('partner_schools')
            .getFirstListItem(
              'school_id="${widget.schoolId}"',
              expand: 'partner_id.user_id',
            );

        final expandPartner = partnerSchoolRecord.expand['partner_id'];
        if (expandPartner != null && expandPartner.isNotEmpty) {
          final p = expandPartner.first;
          partnerRating = p.getDoubleValue('rating_avg');

          final expandUser = p.expand['user_id'];
          if (expandUser != null && expandUser.isNotEmpty) {
            final u = expandUser.first;
            partnerName = u.getStringValue('full_name');
            if (partnerName.isEmpty) partnerName = u.getStringValue('name');
          }
          if (partnerName.isEmpty)
            partnerName = p.getStringValue('pemilik_mitra');
          if (partnerName.isEmpty) partnerName = "Mitra Katering";
        }
      } catch (e) {
        print("Mitra belum terhubung.");
      }

      final menuRecords = await pb
          .collection('menus')
          .getFullList(
            filter: 'school_id="${widget.schoolId}" && status="published"',
            sort: '+date',
            expand: 'menu_items_via_menu_id',
          );

      allMenus = menuRecords;

      if (allMenus.isNotEmpty) {
        if (selectedMenu == null) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          int targetIndex = allMenus.indexWhere((m) {
            final d = DateTime.parse(m.getStringValue('date')).toLocal();
            final menuDate = DateTime(d.year, d.month, d.day);
            return menuDate.isAtSameMomentAs(today) || menuDate.isAfter(today);
          });

          if (targetIndex != -1)
            selectedMenu = allMenus[targetIndex];
          else
            selectedMenu = allMenus.last;
        } else {
          selectedMenu = allMenus.firstWhere(
            (m) => m.id == selectedMenu!.id,
            orElse: () => allMenus.last,
          );
        }
      }

      await _fetchReviews();

      if (mounted) setState(() => isLoading = false);
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _fetchReviews() async {
    if (!mounted) return;
    setState(() => isLoadingReviews = true);
    final pb = PocketBaseService().pb;

    try {
      String sortQuery = '-created';

      String filterQuery = selectedMenu != null
          ? 'menu_id="${selectedMenu!.id}"'
          : 'menu_id.school_id="${widget.schoolId}"';

      if (selectedFilter == 'Terlama') sortQuery = '+created';

      try {
        final totalRev = await pb
            .collection('reviews')
            .getList(page: 1, perPage: 1, filter: filterQuery);
        totalUlasan = totalRev.totalItems;
      } catch (_) {
        totalUlasan = 0;
      }

      final reviewRecords = await pb
          .collection('reviews')
          .getList(
            page: 1,
            perPage: selectedFilter == 'Foto' ? 50 : 10,
            filter: filterQuery,
            expand: 'user_id',
            sort: sortQuery,
          );

      var itemsToProcess = reviewRecords.items;

      if (selectedFilter == 'Foto') {
        itemsToProcess = itemsToProcess.where((rev) {
          final pList = rev.getListValue<String>('photo_proof');
          if (pList.isNotEmpty) return true;
          final pStr = rev.getStringValue('photo_proof');
          return pStr.isNotEmpty && pStr != '[]';
        }).toList();
      }

      latestReviews = itemsToProcess.take(10).map((rev) {
        String userName = "Anonim";
        String userEmail = "Tidak ada email";
        String userPhoto = "https://i.pravatar.cc/150?img=11";
        String reviewImage = "";

        final expandUser = rev.expand['user_id'];
        if (expandUser != null && expandUser.isNotEmpty) {
          final user = expandUser.first;
          userName = user.getStringValue('full_name');
          if (userName.isEmpty) userName = user.getStringValue('name');

          userEmail = user.getStringValue('email');
          if (userEmail.isEmpty) userEmail = "Wali Murid";

          final avatarStr = user.getStringValue('avatar');
          if (avatarStr.isNotEmpty) {
            userPhoto =
                '${PocketBaseService().baseUrl}/api/files/${user.collectionId}/${user.id}/$avatarStr';
          }
        }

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
            if (rawString.isNotEmpty) {
              photoProofName = rawString.split(',').first.trim();
            }
          } else {
            photoProofName = rawString;
          }
        }

        if (photoProofName.isNotEmpty && photoProofName != '[]') {
          reviewImage =
              '${PocketBaseService().baseUrl}/api/files/${rev.collectionId}/${rev.id}/$photoProofName';
        }

        // --- KUNCI PERBAIKAN: TARIK DATA BALASAN MITRA ---
        String replyText = rev.getStringValue('reply_text');
        String replyImage = "";

        final replyPhotoList = rev.getListValue<String>('reply_photo');
        if (replyPhotoList.isNotEmpty) {
          replyImage =
              '${PocketBaseService().baseUrl}/api/files/${rev.collectionId}/${rev.id}/${replyPhotoList.first}';
        } else {
          String rawReplyPhoto = rev.getStringValue('reply_photo');
          if (rawReplyPhoto.startsWith('[')) {
            rawReplyPhoto = rawReplyPhoto
                .replaceAll('[', '')
                .replaceAll(']', '')
                .replaceAll('"', '')
                .replaceAll("'", "")
                .trim();
            if (rawReplyPhoto.isNotEmpty) {
              replyImage =
                  '${PocketBaseService().baseUrl}/api/files/${rev.collectionId}/${rev.id}/${rawReplyPhoto.split(',').first.trim()}';
            }
          } else if (rawReplyPhoto.isNotEmpty) {
            replyImage =
                '${PocketBaseService().baseUrl}/api/files/${rev.collectionId}/${rev.id}/$rawReplyPhoto';
          }
        }

        return {
          'id': rev.id,
          'name': userName,
          'email': userEmail,
          'photo': userPhoto,
          'reviewImage': reviewImage,
          'rating': rev.getDoubleValue('rating'),
          'comment': rev.getStringValue('comment'),
          'tags': rev.getStringValue('tags'),
          'date': _formatReviewDate(rev.getStringValue('created')),
          'replyText': replyText, // <--- SIMPAN TEKS BALASAN
          'replyImage': replyImage, // <--- SIMPAN FOTO BALASAN
        };
      }).toList();
    } catch (e) {
      print("Gagal muat ulasan: $e");
    }

    if (mounted) setState(() => isLoadingReviews = false);
  }

  Map<String, dynamic>? get _currentMenuData {
    if (selectedMenu == null) return null;
    String img =
        'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?q=80&w=400&fit=crop';
    if (selectedMenu!.getStringValue('photo').isNotEmpty) {
      img =
          '${PocketBaseService().baseUrl}/api/files/${selectedMenu!.collectionId}/${selectedMenu!.id}/${selectedMenu!.getStringValue('photo')}';
    }
    return {
      'id': selectedMenu!.id,
      'date': selectedMenu!.getStringValue('date'),
      'image': img,
      'calories': selectedMenu!.getIntValue('calories'),
      'protein': selectedMenu!.getIntValue('protein'),
      'carbs': selectedMenu!.getIntValue('carbs'),
      'fat': selectedMenu!.getIntValue('fat'),
      'menu_name': selectedMenu!.getStringValue('menu_name'),
    };
  }

  List<Map<String, dynamic>> get _currentMenuItems {
    if (selectedMenu == null) return [];
    final expandItems = selectedMenu!.expand['menu_items_via_menu_id'];
    if (expandItems == null) return [];
    return expandItems
        .map(
          (item) => {
            'name': item.getStringValue('item_name'),
            'price': item.getIntValue('price'),
          },
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final currentMenu = _currentMenuData;
    final currentItems = _currentMenuItems;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),

      floatingActionButton: GestureDetector(
        onTap: () async {
          if (selectedMenu == null) return;
          await context.push(
            '/write-review',
            extra: '${widget.schoolId}|${selectedMenu!.id}',
          );
          _loadDetailData();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0FA981), Color(0xFF00B4D8)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.edit, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text(
                'Tulis Ulasan',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 768),
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF0FA981)),
                )
              : CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverAppBar(
                      expandedHeight: 280,
                      pinned: true,
                      backgroundColor: const Color(0xFF0FA981),
                      leading: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => context.pop(),
                      ),
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              schoolData['image'] ?? '',
                              fit: BoxFit.cover,
                            ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withOpacity(0.8),
                                  ],
                                  stops: const [0.5, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 30,
                              left: 20,
                              right: 20,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2ECC71),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'CERTIFIED',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    schoolData['name'] ?? 'Nama Sekolah',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.star,
                                        color: Colors.amber,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        partnerRating > 0
                                            ? partnerRating.toStringAsFixed(1)
                                            : '-',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      const Icon(
                                        Icons.verified,
                                        color: Colors.white70,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          partnerName,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Builder(
                                  builder: (context) {
                                    String judulBesar = 'Detail Menu';
                                    if (currentMenu != null &&
                                        _isToday(currentMenu['date']))
                                      judulBesar = 'Menu Hari Ini';
                                    return Text(
                                      judulBesar,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                    );
                                  },
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Builder(
                                      builder: (context) {
                                        String statusText = 'TIDAK ADA DATA';
                                        Color statusColor = Colors.grey;
                                        if (currentMenu != null) {
                                          final menuDate = DateTime.parse(
                                            currentMenu['date'],
                                          ).toLocal();
                                          final now = DateTime.now();
                                          final today = DateTime(
                                            now.year,
                                            now.month,
                                            now.day,
                                          );
                                          final dateToCompare = DateTime(
                                            menuDate.year,
                                            menuDate.month,
                                            menuDate.day,
                                          );
                                          if (dateToCompare.isAtSameMomentAs(
                                            today,
                                          )) {
                                            statusText = 'AVAILABLE NOW';
                                            statusColor = const Color(
                                              0xFF0FA981,
                                            );
                                          } else if (dateToCompare.isBefore(
                                            today,
                                          )) {
                                            statusText = 'PREVIOUS MENU';
                                            statusColor = Colors.grey.shade600;
                                          } else {
                                            statusText = 'UPCOMING';
                                            statusColor = Colors.orange;
                                          }
                                        }
                                        return Text(
                                          statusText,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: statusColor,
                                            letterSpacing: 0.5,
                                          ),
                                        );
                                      },
                                    ),
                                    Text(
                                      currentMenu != null
                                          ? _formatDbDate(currentMenu['date'])
                                          : '',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0FA981),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            if (currentMenu != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                currentMenu['menu_name'].toString().isNotEmpty
                                    ? currentMenu['menu_name']
                                    : "Paket Menu Sehat",
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF0F685B),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),

                            if (currentMenu == null)
                              Container(
                                padding: const EdgeInsets.all(30),
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(
                                      Icons.restaurant_menu,
                                      size: 48,
                                      color: Colors.grey,
                                    ),
                                    SizedBox(height: 16),
                                    Text(
                                      'Belum ada jadwal menu.',
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(32),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.04),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          child: Image.network(
                                            currentMenu['image'],
                                            height: 200,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: 16,
                                          right: 16,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withOpacity(0.1),
                                                  blurRadius: 5,
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.local_fire_department,
                                                  color: Color(0xFFE74C3C),
                                                  size: 16,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${currentMenu['calories']} kCal',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),
                                    ...currentItems
                                        .map(
                                          (item) => Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 16.0,
                                            ),
                                            child: Row(
                                              children: [
                                                const CircleAvatar(
                                                  radius: 4,
                                                  backgroundColor: Color(
                                                    0xFF0FA981,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    item['name'],
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 6,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFE8F8F5,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    _formatRupiah(
                                                      item['price'],
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF0FA981),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 8.0,
                                      ),
                                      child: Divider(
                                        color: Color(0xFFF1F3F5),
                                        thickness: 1.5,
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _buildNutriCircle(
                                          '${currentMenu['protein']}g',
                                          'PROT',
                                          Icons.fitness_center,
                                          const Color(0xFF8E44AD),
                                        ),
                                        _buildNutriCircle(
                                          '${currentMenu['carbs']}g',
                                          'CARB',
                                          Icons.grain,
                                          const Color(0xFFF39C12),
                                        ),
                                        _buildNutriCircle(
                                          '${currentMenu['fat']}g',
                                          'FAT',
                                          Icons.water_drop,
                                          const Color(0xFF3498DB),
                                        ),
                                        _buildNutriCircle(
                                          '${currentMenu['calories']}',
                                          'KCAL',
                                          Icons.bolt,
                                          const Color(0xFFE74C3C),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 32),

                            if (allMenus.isNotEmpty) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Jadwal Menu',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {},
                                    child: const Text(
                                      'See all',
                                      style: TextStyle(
                                        color: Color(0xFF0FA981),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 180,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: allMenus.length,
                                  itemBuilder: (context, index) {
                                    final menu = allMenus[index];
                                    final isSelected =
                                        selectedMenu?.id == menu.id;
                                    return _buildNewMenuCard(menu, isSelected);
                                  },
                                ),
                              ),
                              const SizedBox(height: 32),
                            ],

                            _buildLaporanKonsumsi(),
                            const SizedBox(height: 32),

                            const Text(
                              'Ulasan Terbaru',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildReviewFilters(),
                            const SizedBox(height: 16),

                            if (isLoadingReviews)
                              const Padding(
                                padding: EdgeInsets.all(20.0),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF0FA981),
                                  ),
                                ),
                              )
                            else if (latestReviews.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 20.0),
                                child: Text(
                                  "Belum ada ulasan untuk menu ini.",
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              )
                            else
                              ...latestReviews.map((review) {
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
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 20,
                                            backgroundImage: NetworkImage(
                                              review['photo'],
                                            ),
                                            backgroundColor: Colors.grey[200],
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  review['name'],
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                Text(
                                                  review['email'],
                                                  style: TextStyle(
                                                    color: Colors.grey.shade500,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            review['date'],
                                            style: TextStyle(
                                              color: Colors.grey.shade500,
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
                                              (index) => Icon(
                                                Icons.star,
                                                color:
                                                    index <
                                                        review['rating'].toInt()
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
                                              borderRadius:
                                                  BorderRadius.circular(12),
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
                                          padding: const EdgeInsets.only(
                                            top: 12.0,
                                          ),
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
                                                      color: const Color(
                                                        0xFF0FA981,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      tag.trim(),
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  );
                                                })
                                                .toList(),
                                          ),
                                        ),

                                      if (review['reviewImage'] != "")
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 16.0,
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: Image.network(
                                              review['reviewImage'],
                                              height: 120,
                                              width: 120,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),

                                      const SizedBox(height: 16),

                                      // --- KUNCI PERBAIKAN: MENAMPILKAN BALASAN MITRA ---
                                      if ((review['replyText'] != null &&
                                              review['replyText']
                                                  .toString()
                                                  .isNotEmpty) ||
                                          (review['replyImage'] != null &&
                                              review['replyImage']
                                                  .toString()
                                                  .isNotEmpty))
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF0F9FA),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: const Color(
                                                0xFFB2DFDB,
                                              ).withOpacity(0.5),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF00695C),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),

                                              if (review['replyText'] != null &&
                                                  review['replyText']
                                                      .toString()
                                                      .isNotEmpty)
                                                Text(
                                                  review['replyText'],
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                    height: 1.4,
                                                  ),
                                                ),

                                              if (review['replyImage'] !=
                                                      null &&
                                                  review['replyImage']
                                                      .toString()
                                                      .isNotEmpty)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 12.0,
                                                      ),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    child: Image.network(
                                                      review['replyImage'],
                                                      height: 150,
                                                      width: double.infinity,
                                                      fit: BoxFit.cover,
                                                      errorBuilder:
                                                          (
                                                            context,
                                                            error,
                                                            stackTrace,
                                                          ) => Container(
                                                            height: 150,
                                                            width:
                                                                double.infinity,
                                                            color: Colors
                                                                .grey
                                                                .shade200,
                                                            child: const Icon(
                                                              Icons
                                                                  .broken_image,
                                                              color:
                                                                  Colors.grey,
                                                            ),
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }).toList(),

                            const SizedBox(height: 100),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildNewMenuCard(RecordModel menu, bool isSelected) {
    String img =
        'https://images.unsplash.com/photo-1599084993091-1cb5c0721cc6?q=80&w=200&fit=crop';
    if (menu.getStringValue('photo').isNotEmpty) {
      img =
          '${PocketBaseService().baseUrl}/api/files/${menu.collectionId}/${menu.id}/${menu.getStringValue('photo')}';
    }

    final summary = _getMenuSummary(menu);

    return GestureDetector(
      onTap: () {
        if (selectedMenu?.id != menu.id) {
          setState(() => selectedMenu = menu);
          _fetchReviews();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 140,
        margin: const EdgeInsets.only(right: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0FA981) : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: const Color(0xFF0FA981).withOpacity(0.15),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 80,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF2C3E50),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(img, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _getDayOnly(menu.getStringValue('date')).toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0FA981),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              summary['title'],
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Text(
              _formatRupiah(summary['price']),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF0FA981),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewFilters() {
    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: reviewFilters.length,
        itemBuilder: (context, index) {
          final filter = reviewFilters[index];
          final isSelected = filter == selectedFilter;
          return GestureDetector(
            onTap: () {
              setState(() => selectedFilter = filter);
              _fetchReviews();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF0FA981) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0FA981)
                      : Colors.grey.shade300,
                ),
              ),
              child: Center(
                child: Text(
                  filter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLaporanKonsumsi() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text(
          'LAPORAN KONSUMSI',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: Color(0xFF0F685B),
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          schoolData['name'] ?? 'Nama Sekolah',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A4D43),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 4,
          width: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF0FA981),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F6F3),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const Text(
                      'TOTAL ULASAN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F685B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      totalUlasan.toString(),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A4D43),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6E5),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const Text(
                      'RATA-RATA',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB7791F),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          partnerRating > 0
                              ? partnerRating.toStringAsFixed(1)
                              : '-',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF9C640C),
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.star,
                          color: Color(0xFF9C640C),
                          size: 28,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNutriCircle(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: Colors.black87,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
