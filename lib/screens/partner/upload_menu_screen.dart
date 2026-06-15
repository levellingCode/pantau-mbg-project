import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class MenuItemInput {
  TextEditingController nameCtrl = TextEditingController();
  TextEditingController priceCtrl = TextEditingController();
}

class UploadMenuScreen extends StatefulWidget {
  final String? draftId;
  const UploadMenuScreen({super.key, this.draftId});

  @override
  State<UploadMenuScreen> createState() => _UploadMenuScreenState();
}

class _UploadMenuScreenState extends State<UploadMenuScreen> {
  final int _selectedIndex = 1;

  String imageUrl = "https://i.pravatar.cc/150?img=68";
  String partnerId = "";
  List<Map<String, String>> availableSchools = [];
  String? selectedSchoolId;
  DateTime selectedDate = DateTime.now();
  XFile? menuPhoto;
  String? existingImageUrl;

  // --- KUNCI PERUBAHAN: Pisahkan Nama Menu Utama dan Lauk Tambahan ---
  final TextEditingController _menuNameCtrl = TextEditingController();
  List<MenuItemInput> menuItems =
      []; // Mulai dengan kosong, ini khusus lauk tambahan

  bool isLoading = true;
  bool isSubmitting = false;

  final List<Color> _indicatorColors = [
    const Color(0xFFB87B1E),
    const Color(0xFF3498DB),
    const Color(0xFF9B59B6),
    const Color(0xFFE74C3C),
    const Color(0xFF0F685B),
  ];

  final TextEditingController _calCtrl = TextEditingController();
  final TextEditingController _proCtrl = TextEditingController();
  final TextEditingController _carbCtrl = TextEditingController();
  final TextEditingController _fatCtrl = TextEditingController();
  bool isTargetMet = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData().then((_) {
      if (widget.draftId != null) {
        _loadDraftData();
      }
    });
  }

  Future<void> _loadDraftData() async {
    try {
      final pb = PocketBaseService().pb;
      final record = await pb
          .collection('menus')
          .getOne(widget.draftId!, expand: 'menu_items_via_menu_id');

      if (mounted) {
        setState(() {
          selectedSchoolId = record.getStringValue('school_id');
          selectedDate = DateTime.parse(
            record.getStringValue('date'),
          ).toLocal();

          // Load Nama Menu Utama
          _menuNameCtrl.text = record.getStringValue('menu_name');

          int cal = record.getIntValue('calories');
          int pro = record.getIntValue('protein');
          int carb = record.getIntValue('carbs');
          int fat = record.getIntValue('fat');

          if (cal > 0) _calCtrl.text = cal.toString();
          if (pro > 0) _proCtrl.text = pro.toString();
          if (carb > 0) _carbCtrl.text = carb.toString();
          if (fat > 0) _fatCtrl.text = fat.toString();

          final photoFile = record.getStringValue('photo');
          if (photoFile.isNotEmpty) {
            existingImageUrl =
                '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$photoFile';
          }

          final expandItems = record.expand['menu_items_via_menu_id'];
          menuItems.clear();
          if (expandItems != null && expandItems.isNotEmpty) {
            for (var item in expandItems) {
              final newItem = MenuItemInput();
              newItem.nameCtrl.text = item.getStringValue('item_name');
              newItem.priceCtrl.text = item.getIntValue('price').toString();
              menuItems.add(newItem);
            }
          }
          _validateNutrition();
        });
      }
    } catch (e) {
      print('Gagal load draft: $e');
    }
  }

  void _validateNutrition() {
    int cal = int.tryParse(_calCtrl.text) ?? 0;
    int pro = int.tryParse(_proCtrl.text) ?? 0;
    int carb = int.tryParse(_carbCtrl.text) ?? 0;
    int fat = int.tryParse(_fatCtrl.text) ?? 0;

    bool isCaloriesOk = cal >= 450 && cal <= 700;
    bool isProteinOk = pro >= 15;
    bool isCarbsOk = carb >= 50;
    bool isFatOk = fat >= 12;

    bool met = isCaloriesOk && isProteinOk && isCarbsOk && isFatOk;
    if (isTargetMet != met) setState(() => isTargetMet = met);
  }

  int get _calculatedTotalBudget {
    int total = 0;
    for (var item in menuItems) {
      String cleanPrice = item.priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
      total += int.tryParse(cleanPrice) ?? 0;
    }
    return total;
  }

  Future<void> _loadInitialData() async {
    final pb = PocketBaseService().pb;
    if (pb.authStore.isValid) {
      final record = pb.authStore.record;
      if (record != null) {
        final avatarFilename = record.getStringValue('avatar');
        if (avatarFilename.isNotEmpty) {
          imageUrl =
              '${PocketBaseService().baseUrl}/api/files/${record.collectionId}/${record.id}/$avatarFilename';
        }
        try {
          final partnerRecord = await pb
              .collection('partners')
              .getFirstListItem('user_id="${record.id}"');
          partnerId = partnerRecord.id;

          final schoolsRecords = await pb
              .collection('partner_schools')
              .getFullList(
                filter: 'partner_id="$partnerId"',
                expand: 'school_id',
              );

          List<Map<String, String>> fetchedSchools = [];
          for (var ps in schoolsRecords) {
            final expandData = ps.expand['school_id'];
            if (expandData != null && expandData.isNotEmpty) {
              fetchedSchools.add({
                'id': expandData.first.id,
                'name': expandData.first.getStringValue('name'),
              });
            }
          }

          if (mounted) {
            setState(() {
              availableSchools = fetchedSchools;
              if (availableSchools.isNotEmpty && selectedSchoolId == null) {
                selectedSchoolId = availableSchools.first['id'];
              }
              isLoading = false;
            });
          }
        } catch (e) {
          if (mounted) setState(() => isLoading = false);
        }
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) setState(() => menuPhoto = picked);
  }

  void _addNewItem() => setState(() => menuItems.add(MenuItemInput()));
  void _removeItem(int index) {
    setState(() => menuItems.removeAt(index));
  }

  Future<void> _submitMenu({
    required String statusToSave,
    required String targetRoute,
  }) async {
    if (selectedSchoolId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih sekolah terlebih dahulu!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (menuPhoto == null && existingImageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan upload foto menu!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_menuNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama Menu Utama wajib diisi!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    for (var item in menuItems) {
      if (item.nameCtrl.text.isEmpty || item.priceCtrl.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nama Lauk Tambahan & Harga tidak boleh kosong!'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => isSubmitting = true);

    try {
      final pb = PocketBaseService().pb;

      Uint8List? imageBytes;
      if (menuPhoto != null) {
        imageBytes = await menuPhoto!.readAsBytes();
      } else if (existingImageUrl != null) {
        final response = await http.get(Uri.parse(existingImageUrl!));
        imageBytes = response.bodyBytes;
      }

      String finalStatus = statusToSave;
      String rejectReason = "";

      if (statusToSave == 'published' && imageBytes != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🤖 AI sedang menganalisa foto Anda...'),
              duration: Duration(seconds: 4),
            ),
          );
        }

        const apiKey = 'AIzaSyAtB-jzQkiBqpvCRaP3ok4nBV9m-AdNi9Y';
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent?key=$apiKey',
        );
        final base64Image = base64Encode(imageBytes);

        try {
          final aiResponse = await http.post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "contents": [
                {
                  "parts": [
                    {
                      "text":
                          "Kamu adalah AI Kurator Makanan yang tegas. Tugasmu mengecek foto ini: 1. Apakah ini foto makanan sungguhan? 2. Apakah foto cukup jelas (tidak sangat blur/gelap)? Jika bagus, balas persis JSON ini: {\"is_valid\": true, \"reason\": \"ok\"}. Jika foto sangat blur, gelap, atau bukan makanan, balas JSON: {\"is_valid\": false, \"reason\": \"alasan singkat pakai bahasa Indonesia\"}. JANGAN BERI TEKS LAIN SELAIN JSON!",
                    },
                    {
                      "inline_data": {
                        "mime_type": "image/jpeg",
                        "data": base64Image,
                      },
                    },
                  ],
                },
              ],
            }),
          );

          if (aiResponse.statusCode == 200) {
            final responseData = jsonDecode(aiResponse.body);
            final aiText =
                responseData['candidates'][0]['content']['parts'][0]['text']
                    as String;
            String cleanJson = aiText
                .replaceAll('```json', '')
                .replaceAll('```', '')
                .trim();
            Map<String, dynamic> aiAnalysis = jsonDecode(cleanJson);

            bool isFotoBagus = aiAnalysis['is_valid'] ?? false;
            if (!isFotoBagus) {
              finalStatus = 'rejected';
              rejectReason = aiAnalysis['reason'] ?? 'Foto ditolak oleh AI.';
            }
          } else {
            if (mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Gagal mengecek AI. Mohon cek Terminal.'),
                  backgroundColor: Colors.red,
                ),
              );
            setState(() => isSubmitting = false);
            return;
          }
        } catch (e) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Koneksi ke server AI gagal.'),
                backgroundColor: Colors.red,
              ),
            );
          setState(() => isSubmitting = false);
          return;
        }
      }

      int totalCal = int.tryParse(_calCtrl.text) ?? 0;
      int totalPro = int.tryParse(_proCtrl.text) ?? 0;
      int totalCarb = int.tryParse(_carbCtrl.text) ?? 0;
      int totalFat = int.tryParse(_fatCtrl.text) ?? 0;

      final bodyData = {
        'partner_id': partnerId,
        'school_id': selectedSchoolId,
        'menu_name': _menuNameCtrl.text.trim(), // SIMPAN NAMA MENU UTAMA
        'date': selectedDate.toIso8601String(),
        'status': finalStatus,
        'rejection_reason': rejectReason,
        'total_budget': _calculatedTotalBudget,
        'calories': totalCal,
        'protein': totalPro,
        'carbs': totalCarb,
        'fat': totalFat,
      };

      RecordModel menuRecord;

      if (widget.draftId != null) {
        if (menuPhoto != null) {
          final multipartFile = http.MultipartFile.fromBytes(
            'photo',
            imageBytes!,
            filename: menuPhoto!.name,
          );
          menuRecord = await pb
              .collection('menus')
              .update(widget.draftId!, body: bodyData, files: [multipartFile]);
        } else {
          menuRecord = await pb
              .collection('menus')
              .update(widget.draftId!, body: bodyData);
        }

        final oldItems = await pb
            .collection('menu_items')
            .getFullList(filter: 'menu_id="${widget.draftId}"');
        for (var old in oldItems) {
          await pb.collection('menu_items').delete(old.id);
        }
      } else {
        final multipartFile = http.MultipartFile.fromBytes(
          'photo',
          imageBytes!,
          filename: menuPhoto!.name,
        );
        menuRecord = await pb
            .collection('menus')
            .create(body: bodyData, files: [multipartFile]);
      }

      for (var item in menuItems) {
        String cleanPrice = item.priceCtrl.text.replaceAll(
          RegExp(r'[^0-9]'),
          '',
        );
        await pb
            .collection('menu_items')
            .create(
              body: {
                'menu_id': menuRecord.id,
                'item_name': item.nameCtrl.text.trim(),
                'price': int.tryParse(cleanPrice) ?? 0,
              },
            );
      }

      if (mounted) {
        String pesan = '';
        if (finalStatus == 'rejected') {
          pesan = 'Upload Gagal: Foto ditolak oleh AI.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(pesan), backgroundColor: Colors.red),
          );
        } else if (finalStatus == 'pending') {
          pesan = 'Menu disimpan sebagai Draft!';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(pesan), backgroundColor: Colors.green),
          );
        } else {
          pesan = 'Menu Harian Berhasil Diupload! 🎉';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(pesan), backgroundColor: Colors.green),
          );
        }
        context.go('/history');
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error Sistem: $e'),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String formattedDate =
        "${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.year}";
    String formattedTotal = _calculatedTotalBudget.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF0F685B)),
              )
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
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

                    Text(
                      widget.draftId != null
                          ? "Lanjutkan Draft"
                          : "Upload Today's Menu",
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1A1A1A),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Submit high-quality nutritional data for school\nmeals.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 30),

                    _buildLabel('SCHOOL INSTITUTION'),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEBEBEB),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                        ),
                        value: selectedSchoolId,
                        items: availableSchools
                            .map(
                              (school) => DropdownMenuItem<String>(
                                value: school['id'],
                                child: Text(
                                  school['name']!,
                                  style: const TextStyle(
                                    color: Color(0xFF1A1A1A),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => selectedSchoolId = value),
                        icon: const Icon(
                          Icons.keyboard_arrow_down,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    _buildLabel('SERVICE DATE'),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEBEBEB),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                color: Color(0xFF1A1A1A),
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const Icon(
                              Icons.calendar_today,
                              color: Colors.grey,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: double.infinity,
                        padding: (menuPhoto == null && existingImageUrl == null)
                            ? const EdgeInsets.symmetric(vertical: 32)
                            : EdgeInsets.zero,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFF0F685B),
                            width: 1.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: menuPhoto != null
                              ? FutureBuilder<Uint8List>(
                                  future: menuPhoto!.readAsBytes(),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState ==
                                        ConnectionState.waiting)
                                      return const SizedBox(
                                        height: 180,
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            color: Color(0xFF0F685B),
                                          ),
                                        ),
                                      );
                                    if (snapshot.hasData)
                                      return _buildImageOverlay(
                                        Image.memory(
                                          snapshot.data!,
                                          width: double.infinity,
                                          height: 180,
                                          fit: BoxFit.cover,
                                        ),
                                      );
                                    return const SizedBox();
                                  },
                                )
                              : (existingImageUrl != null)
                              ? _buildImageOverlay(
                                  Image.network(
                                    existingImageUrl!,
                                    width: double.infinity,
                                    height: 180,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF0F685B),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.cloud_upload_outlined,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Tap to Upload Menu Photo',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F685B),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'JPG, PNG or PDF (Max 10MB)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade500,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // --- INPUT NAMA MENU UTAMA (BARU) ---
                    const Text(
                      'Detail Menu & Lauk Pauk',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildMainMenuInputCard(), // Memanggil widget khusus Nama Menu
                    // --- INPUT LAUK TAMBAHAN ---
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lauk Tambahan',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        InkWell(
                          onTap: _addNewItem,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F4F1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.add,
                                  color: Color(0xFF0F685B),
                                  size: 16,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Add Lauk',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F685B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (menuItems.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'Belum ada lauk tambahan.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: menuItems.length,
                        itemBuilder: (context, index) {
                          return _buildInputItemCard(
                            itemInput: menuItems[index],
                            indicatorColor:
                                _indicatorColors[index %
                                    _indicatorColors.length],
                            onDelete: () => _removeItem(index),
                            index: index,
                          );
                        },
                      ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F4F1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF0F685B).withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Estimasi Harga',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
                            ),
                          ),
                          Text(
                            'Rp $formattedTotal',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    _buildNutritionSummaryBox(),
                    const SizedBox(height: 40),

                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () => _submitMenu(
                                statusToSave: 'published',
                                targetRoute: '/history',
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F685B),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: isSubmitting
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text(
                                "Submit Menu",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: isSubmitting
                            ? null
                            : () => _submitMenu(
                                statusToSave: 'pending',
                                targetRoute: '/history',
                              ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: const Text(
                          "Save as Draft",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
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

  // WIDGET BARU: KARTU NAMA MENU UTAMA
  Widget _buildMainMenuInputCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF0F685B),
          width: 1.5,
        ), // Border hijau khas utama
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F685B).withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 8,
              decoration: const BoxDecoration(
                color: Color.fromARGB(255, 15, 104, 70),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nama Menu',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F685B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextFormField(
                        controller: _menuNameCtrl,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Contoh: Nasi Kuning',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                          isDense: true,
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageOverlay(Widget imageWidget) {
    return Stack(
      alignment: Alignment.center,
      children: [
        imageWidget,
        Container(
          width: double.infinity,
          height: 180,
          color: Colors.black.withOpacity(0.4),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.cameraswitch_outlined, color: Colors.white, size: 32),
            SizedBox(height: 8),
            Text(
              'Tap untuk Ganti Foto',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildInputItemCard({
    required MenuItemInput itemInput,
    required Color indicatorColor,
    required VoidCallback onDelete,
    required int index,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: indicatorColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: TextFormField(
                          controller: itemInput.nameCtrl,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Lauk',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: TextFormField(
                          controller: itemInput.priceCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (value) => setState(() {}),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Harga',
                            prefixText: 'Rp ',
                            prefixStyle: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F685B),
                            ),
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F685B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onDelete,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionSummaryBox() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(
                Icons.analytics_outlined,
                color: Color(0xFFB87B1E),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Nutrition Summary',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A1A1A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildEditableNutritionBox('CALORIES', _calCtrl, 'kcal'),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildEditableNutritionBox('PROTEIN', _proCtrl, 'g'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildEditableNutritionBox('CARBS', _carbCtrl, 'g'),
              ),
              const SizedBox(width: 16),
              Expanded(child: _buildEditableNutritionBox('FAT', _fatCtrl, 'g')),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isTargetMet
                    ? const Color(0xFFFCECDA)
                    : const Color(0xFFFDEDEC),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isTargetMet
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                    color: isTargetMet
                        ? const Color(0xFFB87B1E)
                        : const Color(0xFFE74C3C),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isTargetMet
                        ? 'MEMENUHI TARGET STANDAR'
                        : 'BELUM MEMENUHI TARGET',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isTargetMet
                          ? const Color(0xFFB87B1E)
                          : const Color(0xFFE74C3C),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditableNutritionBox(
    String label,
    TextEditingController controller,
    String unit,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 50,
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A),
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText: '0',
                  ),
                  onChanged: (value) => _validateNutrition(),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                unit,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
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
