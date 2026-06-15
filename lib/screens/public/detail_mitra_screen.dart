import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/pocketbase_service.dart';

class DetailMitraScreen extends StatefulWidget {
  final String partnerId;
  const DetailMitraScreen({super.key, required this.partnerId});

  @override
  State<DetailMitraScreen> createState() => _DetailMitraScreenState();
}

class _DetailMitraScreenState extends State<DetailMitraScreen> {
  bool isLoading = true;

  Map<String, dynamic> partnerData = {};
  List<Map<String, dynamic>> servedSchools = [];
  List<Map<String, dynamic>> sampleMenus = [];

  @override
  void initState() {
    super.initState();
    _loadDetailData();
  }

  Future<void> _loadDetailData() async {
    final pb = PocketBaseService().pb;
    try {
      final pRecord = await pb
          .collection('partners')
          .getOne(widget.partnerId, expand: 'user_id');

      String photoUrl =
          'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?q=80&w=400&fit=crop';
      String partnerName = "Mitra Katering";
      String partnerEmail = "Email tidak tersedia";

      final expandUser = pRecord.expand['user_id'];
      if (expandUser != null && expandUser.isNotEmpty) {
        final u = expandUser.first;
        partnerName = u.getStringValue('full_name');
        if (partnerName.isEmpty) partnerName = u.getStringValue('name');

        String rawEmail = u.getStringValue('email');
        if (rawEmail.isNotEmpty) {
          partnerEmail = rawEmail;
        }

        final avatarFile = u.getStringValue('avatar');
        if (avatarFile.isNotEmpty) {
          photoUrl =
              '${PocketBaseService().baseUrl}/api/files/${u.collectionId}/${u.id}/$avatarFile';
        }
      }

      if (partnerName.isEmpty)
        partnerName = pRecord.getStringValue('company_name');
      if (partnerName.isEmpty)
        partnerName = pRecord.getStringValue('pemilik_mitra');

      partnerData = {
        'name': partnerName,
        'image': photoUrl,
        'rating': pRecord.getDoubleValue('rating_avg'),
        'address': pRecord.getStringValue('address'),
        'phone': pRecord.getStringValue('phone'),
        'pemilik_mitra': pRecord.getStringValue('pemilik_mitra'),
        'certification_number': pRecord.getStringValue('certification_number'),
        'email': partnerEmail,
      };

      final schoolRecords = await pb
          .collection('partner_schools')
          .getFullList(
            filter: 'partner_id="${widget.partnerId}"',
            expand: 'school_id',
          );

      servedSchools = schoolRecords
          .map((rec) {
            if (rec.expand['school_id'] != null &&
                rec.expand['school_id']!.isNotEmpty) {
              final s = rec.expand['school_id']!.first;
              return {
                'id': s.id,
                'name': s.getStringValue('name'),
                'address': s.getStringValue('address'),
              };
            }
            return {'id': '', 'name': 'Sekolah', 'address': ''};
          })
          .where((s) => s['id'] != '')
          .toList();

      // KUNCI PERBAIKAN: Menarik nama menu dan memastikan filter published
      final menuRecords = await pb
          .collection('menus')
          .getList(
            page: 1,
            perPage: 5,
            filter: 'partner_id="${widget.partnerId}" && status="published"',
            sort: '-date',
          );

      sampleMenus = menuRecords.items.map((m) {
        String img =
            'https://images.unsplash.com/photo-1599084993091-1cb5c0721cc6?q=80&w=200&fit=crop';
        if (m.getStringValue('photo').isNotEmpty) {
          img =
              '${PocketBaseService().baseUrl}/api/files/${m.collectionId}/${m.id}/${m.getStringValue('photo')}';
        }
        return {
          'id': m.id,
          'name': m.getStringValue('menu_name'), // MENAMBAHKAN NAMA MENU
          'date': m.getStringValue('date').split(' ')[0],
          'image': img,
          'calories': m.getIntValue('calories'),
        };
      }).toList();

      if (mounted) setState(() => isLoading = false);
    } catch (e) {
      print("Gagal load detail mitra: $e");
      if (mounted) setState(() => isLoading = false);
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
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F685B)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Detail Mitra',
          style: TextStyle(
            color: Color(0xFF0F685B),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF0FA981)),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(
                      top: 24,
                      left: 24,
                      right: 24,
                      bottom: 32,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundImage: NetworkImage(
                            partnerData['image'] ?? '',
                          ),
                          backgroundColor: Colors.grey[200],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          partnerData['name'] ?? 'Mitra Katering',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (partnerData['rating'] > 0) ...[
                              const Icon(
                                Icons.star,
                                color: Colors.amber,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${partnerData['rating']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ] else ...[
                              const Icon(
                                Icons.star_border,
                                color: Colors.grey,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Belum dinilai',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2ECC71).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'MITRA RESMI',
                                style: TextStyle(
                                  color: Color(0xFF2ECC71),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(
                          icon: Icons.person_outline,
                          label: 'Pemilik Mitra',
                          value:
                              partnerData['pemilik_mitra']?.isNotEmpty == true
                              ? partnerData['pemilik_mitra']
                              : '',
                        ),
                        _buildInfoRow(
                          icon: Icons.badge_outlined,
                          label: 'Nomor Sertifikasi / Izin',
                          value:
                              partnerData['certification_number']?.isNotEmpty ==
                                  true
                              ? partnerData['certification_number']
                              : '',
                        ),
                        _buildInfoRow(
                          icon: Icons.mail_outline,
                          label: 'Email',
                          value: partnerData['email']?.isNotEmpty == true
                              ? partnerData['email']
                              : '',
                        ),
                        _buildInfoRow(
                          icon: Icons.location_on_outlined,
                          label: 'Alamat Perusahaan',
                          value: partnerData['address']?.isNotEmpty == true
                              ? partnerData['address']
                              : '',
                        ),
                        _buildInfoRow(
                          icon: Icons.phone_outlined,
                          label: 'Nomor Telepon',
                          value: partnerData['phone']?.isNotEmpty == true
                              ? partnerData['phone']
                              : '',
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Sekolah yang Dilayani',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (servedSchools.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        "Belum ada data sekolah yang dilayani.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...servedSchools
                        .map(
                          (school) => Container(
                            margin: const EdgeInsets.only(
                              left: 20,
                              right: 20,
                              bottom: 12,
                            ),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFE8F4F1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.school,
                                    color: Color(0xFF0F685B),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        school['name'],
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        school['address'],
                                        style: TextStyle(
                                          color: Colors.grey.shade500,
                                          fontSize: 12,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),

                  const SizedBox(height: 24),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Portofolio Menu',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (sampleMenus.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        "Mitra ini belum mengunggah menu.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    SizedBox(
                      height: 150,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        physics: const BouncingScrollPhysics(),
                        itemCount: sampleMenus.length,
                        itemBuilder: (context, index) {
                          final menu = sampleMenus[index];
                          return Container(
                            width:
                                130, // Sedikit dilebarkan agar teks nama menu lega
                            margin: const EdgeInsets.only(right: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              image: DecorationImage(
                                image: NetworkImage(menu['image']),
                                fit: BoxFit.cover,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withOpacity(0.85),
                                  ],
                                ),
                              ),
                              padding: const EdgeInsets.all(12),
                              alignment: Alignment.bottomLeft,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // --- KUNCI: MENAMPILKAN NAMA MENU ---
                                  Text(
                                    menu['name'].toString().isNotEmpty
                                        ? menu['name']
                                        : 'Paket Menu',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.local_fire_department,
                                        color: Colors.orange,
                                        size: 10,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${menu['calories']} kCal',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    menu['date'],
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 9,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                  const SizedBox(height: 50),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    bool showDivider = true,
  }) {
    String displayValue = (value.trim().isEmpty) ? "-" : value;

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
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
                    label.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayValue,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (showDivider)
          const Padding(
            padding: EdgeInsets.only(left: 56, top: 12, bottom: 12),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFF1F3F5)),
          ),
      ],
    );
  }
}
