import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/pocketbase_service.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _notifications = [];
  List<String> _readNotifs = [];
  String _currentUserId = ''; // <--- KUNCI: Simpan ID User saat ini

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final pb = PocketBaseService().pb;
      final user = pb.authStore.record;
      if (user == null) return;

      _currentUserId = user.id; // Simpan ID-nya

      // 1. Tarik data memori "sudah dibaca" SPESIFIK UNTUK USER INI + .toList() agar bisa ditambah
      final prefs = await SharedPreferences.getInstance();
      _readNotifs = (prefs.getStringList('read_notifs_$_currentUserId') ?? [])
          .toList();

      final records = await pb
          .collection('reviews')
          .getFullList(
            filter: 'user_id="${user.id}"',
            expand: 'menu_id.school_id',
            sort: '-created',
          );

      // Tarik juga menu yang diterbitkan oleh mitra
      final menuRecords = await pb
          .collection('menus')
          .getFullList(
            filter: 'status="published"',
            expand: 'school_id,partner_id.user_id',
            sort: '-created',
          );

      List<Map<String, dynamic>> notifs = [];

      // 1. Proses Notifikasi Ulasan & Balasan
      for (var record in records) {
        String schoolId = '';
        String schoolName = 'Sekolah';
        String menuName = 'Menu';

        final expandMenu = record.expand['menu_id'];
        if (expandMenu != null && expandMenu.isNotEmpty) {
          final menu = expandMenu.first;
          menuName = menu.getStringValue('menu_name');
          if (menuName.isEmpty) menuName = "Paket Menu Sehat";
          schoolId = menu.getStringValue('school_id');

          final expandSchool = menu.expand['school_id'];
          if (expandSchool != null && expandSchool.isNotEmpty) {
            schoolName = expandSchool.first.getStringValue('name');
          }
        }

        // GENERATE NOTIFIKASI: Ulasan Terkirim
        String createdId = '${record.id}_created';
        notifs.add({
          'id': createdId,
          'type': 'created',
          'title': 'Ulasan Terkirim ✅',
          'body':
              'Ulasan Anda untuk $menuName di $schoolName berhasil dipublikasikan.',
          'date': record.getStringValue('created'),
          'schoolId': schoolId,
          'icon': Icons.check_circle,
          'color': const Color(0xFF0FA981),
          'isNew': !_readNotifs.contains(createdId),
        });

        // GENERATE NOTIFIKASI: Balasan Mitra
        final replyText = record.getStringValue('reply_text');
        final replyPhoto = record.getStringValue('reply_photo');

        if (replyText.isNotEmpty ||
            (replyPhoto.isNotEmpty && replyPhoto != '[]')) {
          String repliedId = '${record.id}_replied';
          notifs.add({
            'id': repliedId,
            'type': 'replied',
            'title': 'Balasan dari Mitra 💬',
            'body': replyText.isNotEmpty
                ? 'Mitra merespon: "$replyText"'
                : 'Mitra mengirimkan foto balasan untuk ulasan Anda.',
            'date': record.getStringValue('updated'),
            'schoolId': schoolId,
            'icon': Icons.reply_all_rounded,
            'color': const Color(0xFF3498DB),
            'isNew': !_readNotifs.contains(repliedId),
          });
        }
      }

      // 2. Proses Notifikasi Menu Baru Terbit
      for (var menu in menuRecords) {
        String schoolId = menu.getStringValue('school_id');
        String schoolName = 'Sekolah';
        final expandSchool = menu.expand['school_id'];
        if (expandSchool != null && expandSchool.isNotEmpty) {
          schoolName = expandSchool.first.getStringValue('name');
        }

        String partnerName = 'Mitra';
        final expandPartner = menu.expand['partner_id'];
        if (expandPartner != null && expandPartner.isNotEmpty) {
          final partner = expandPartner.first;
          final expandUser = partner.expand['user_id'];
          if (expandUser != null && expandUser.isNotEmpty) {
            partnerName = expandUser.first.getStringValue('full_name');
            if (partnerName.isEmpty) {
              partnerName = expandUser.first.getStringValue('name');
            }
          }
          if (partnerName.isEmpty) {
            partnerName = partner.getStringValue('company_name');
          }
        }

        String menuName = menu.getStringValue('menu_name');
        if (menuName.isEmpty) menuName = "Menu Harian";

        String publishedId = '${menu.id}_published';
        notifs.add({
          'id': publishedId,
          'type': 'menu_published',
          'title': 'Menu Baru Terbit! 🍽️',
          'body': 'Mitra $partnerName baru saja mengunggah menu "$menuName" untuk $schoolName.',
          'date': menu.getStringValue('created'),
          'schoolId': schoolId,
          'icon': Icons.restaurant_menu_rounded,
          'color': const Color(0xFFE67E22), // Warna premium oranye/coklat untuk makanan
          'isNew': !_readNotifs.contains(publishedId),
        });
      }

      notifs.sort((a, b) => b['date'].compareTo(a['date']));

      if (mounted) {
        setState(() {
          _notifications = notifs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat notifikasi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatNotifDate(String isoString) {
    if (isoString.isEmpty) return "";
    try {
      DateTime dt = DateTime.parse(isoString).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inDays == 0) {
        if (diff.inHours == 0) {
          if (diff.inMinutes == 0) return "Baru saja";
          return "${diff.inMinutes} menit yang lalu";
        }
        return "${diff.inHours} jam yang lalu";
      } else if (diff.inDays == 1) {
        return "Kemarin, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
      }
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
          'Notifikasi',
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
          : _notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada notifikasi',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                  ),
                ],
              ),
            )
          : ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: _notifications.length,
              itemBuilder: (context, index) {
                final notif = _notifications[index];
                return InkWell(
                  onTap: () async {
                    // --- KUNCI FITUR BACA: Simpan ke memori lokal secara paksa ---
                    if (notif['isNew']) {
                      final prefs = await SharedPreferences.getInstance();

                      // 1. Muat ulang data terbaru dari disk agar tidak tertimpa
                      await prefs.reload();
                      _readNotifs =
                          (prefs.getStringList('read_notifs_$_currentUserId') ??
                                  [])
                              .toList();

                      // 2. Gunakan Set untuk memastikan tidak ada ID duplikat
                      if (!_readNotifs.contains(notif['id'])) {
                        _readNotifs.add(notif['id']);
                        // 3. Await (Tunggu) perintah ini selesai 100% sebelum lanjut
                        await prefs.setStringList(
                          'read_notifs_$_currentUserId',
                          _readNotifs,
                        );
                      }

                      setState(() {
                        notif['isNew'] = false;
                      });
                    }

                    // Arahkan ke Detail Sekolah
                    if (notif['schoolId'] != null &&
                        notif['schoolId'].toString().isNotEmpty) {
                      context.push('/detail-sekolah', extra: notif['schoolId']);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: notif['isNew']
                          ? const Color(0xFFF0F9FF)
                          : Colors.white,
                      border: Border(
                        bottom: BorderSide(color: Colors.grey.shade200),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: notif['color'].withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            notif['icon'],
                            color: notif['color'],
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notif['title'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFF1A1A1A),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                notif['body'],
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _formatNotifDate(notif['date']),
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
