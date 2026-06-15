import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import '../../services/pocketbase_service.dart';

class WriteReviewScreen extends StatefulWidget {
  final String schoolId;
  const WriteReviewScreen({super.key, required this.schoolId});

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  bool isLoading = true;
  bool isSubmitting = false;

  bool hasReviewed = false;

  String partnerName = "Memuat data mitra...";
  String currentMenuId = "";
  String currentPartnerId = "";

  int _starRating = 5;
  String _selectedEmoji = 'MANTAP';
  final Set<String> _selectedTags = {'Lezat', 'Sehat', 'Porsi Pas'};
  final TextEditingController _reviewController = TextEditingController();
  final List<XFile> _selectedPhotos = [];

  final List<Map<String, String>> _emojis = [
    {'label': 'BURUK', 'icon': '😞'},
    {'label': 'KURANG', 'icon': '🙁'},
    {'label': 'CUKUP', 'icon': '😐'},
    {'label': 'ENAK', 'icon': '😊'},
    {'label': 'MANTAP', 'icon': '😍'},
  ];

  final List<String> _availableTags = [
    'Lezat',
    'Sehat',
    'Porsi Pas',
    'Bersih',
    'Cepat',
  ];

  @override
  void initState() {
    super.initState();
    _loadMenuAndPartnerData();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadMenuAndPartnerData() async {
    try {
      final pb = PocketBaseService().pb;
      final userId = pb.authStore.record?.id ?? pb.authStore.model?.id;

      String targetSchoolId = widget.schoolId;
      String? targetMenuId;

      if (widget.schoolId.contains('|')) {
        final parts = widget.schoolId.split('|');
        targetSchoolId = parts[0];
        targetMenuId = parts[1];
      }

      RecordModel menuRecord;

      if (targetMenuId != null && targetMenuId.isNotEmpty) {
        menuRecord = await pb
            .collection('menus')
            .getOne(targetMenuId, expand: 'partner_id.user_id');
      } else {
        final menuResult = await pb
            .collection('menus')
            .getList(
              page: 1,
              perPage: 1,
              filter: 'school_id="$targetSchoolId" && status="published"',
              sort: '-date',
              expand: 'partner_id.user_id',
            );
        if (menuResult.items.isEmpty) throw Exception("Tidak ada menu terbit");
        menuRecord = menuResult.items.first;
      }

      currentMenuId = menuRecord.id;

      // --- CEK ANTI SPAM: Apakah user sudah pernah review menu ini? ---
      if (userId != null) {
        try {
          final checkReview = await pb
              .collection('reviews')
              .getList(
                page: 1,
                perPage: 1,
                filter: 'user_id="$userId" && menu_id="$currentMenuId"',
              );
          if (checkReview.items.isNotEmpty) {
            hasReviewed = true; // User ini ketahuan sudah review!
          }
        } catch (_) {}
      }

      String mitraName = "Mitra Katering";
      final expandPartner = menuRecord.expand['partner_id'];
      if (expandPartner != null && expandPartner.isNotEmpty) {
        final p = expandPartner.first;
        currentPartnerId = p.id;
        final expandUser = p.expand['user_id'];
        if (expandUser != null && expandUser.isNotEmpty) {
          mitraName = expandUser.first.getStringValue('full_name');
          if (mitraName.isEmpty)
            mitraName = expandUser.first.getStringValue('name');
        }
        if (mitraName.isEmpty) mitraName = p.getStringValue('company_name');
      }

      if (mounted) {
        setState(() {
          partnerName = mitraName;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          partnerName = "Menu tidak ditemukan";
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal memuat data mitra.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage();
    if (images.isNotEmpty) setState(() => _selectedPhotos.addAll(images));
  }

  void _removePhoto(int index) =>
      setState(() => _selectedPhotos.removeAt(index));

  String get _starText {
    switch (_starRating) {
      case 1:
        return "Sangat Buruk";
      case 2:
        return "Buruk";
      case 3:
        return "Cukup Baik";
      case 4:
        return "Sangat Baik";
      case 5:
        return "Luar Biasa!";
      default:
        return "";
    }
  }

  Future<void> _submitReview() async {
    if (currentMenuId.isEmpty) return;
    if (_reviewController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon isi ulasan lengkap Anda.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final pb = PocketBaseService().pb;
      final userId = pb.authStore.record?.id ?? pb.authStore.model?.id;

      if (userId == null) throw Exception("Anda harus login untuk mengulas.");

      List<http.MultipartFile> multipartFiles = [];
      for (var file in _selectedPhotos) {
        final bytes = await file.readAsBytes();
        multipartFiles.add(
          http.MultipartFile.fromBytes(
            'photo_proof',
            bytes,
            filename: file.name,
          ),
        );
      }

      String tagsString = _selectedTags.join(', ');
      bool isSaved = false;

      try {
        await pb
            .collection('reviews')
            .create(
              body: {
                'user_id': userId,
                'menu_id': currentMenuId,
                'rating': _starRating,
                'comment': _reviewController.text.trim(),
                'tags': tagsString,
              },
              files: multipartFiles,
            );
        isSaved = true;
      } catch (createError) {
        final verifyData = await pb
            .collection('reviews')
            .getList(
              page: 1,
              perPage: 1,
              filter: 'user_id="$userId" && menu_id="$currentMenuId"',
              sort: '-created',
            );
        if (verifyData.items.isNotEmpty)
          isSaved = true;
        else
          throw createError;
      }

      if (isSaved) {
        if (currentPartnerId.isNotEmpty) {
          try {
            final allReviews = await pb
                .collection('reviews')
                .getFullList(filter: 'menu_id.partner_id="$currentPartnerId"');
            double total = 0;
            for (var r in allReviews) total += r.getDoubleValue('rating');
            double newAvg = allReviews.isNotEmpty
                ? total / allReviews.length
                : 0;
            await pb
                .collection('partners')
                .update(
                  currentPartnerId,
                  body: {'rating_avg': double.parse(newAvg.toStringAsFixed(1))},
                );
          } catch (e) {
            print("Auto-update diabaikan");
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Terima kasih! Ulasan Anda berhasil dikirim. 🎉'),
              backgroundColor: Color(0xFF0FA981),
            ),
          );
          context.pop();
        }
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengirim ulasan.'),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F685B)),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Tulis Ulasan',
          style: TextStyle(
            color: Color(0xFF0F685B),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: false,
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF0FA981)),
            )
          : hasReviewed
          // --- LAYAR JIKA SUDAH PERNAH MENGULAS ---
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF0FA981),
                      size: 100,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Anda Sudah Mengulas',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Satu akun hanya dapat memberikan ulasan satu kali untuk setiap jadwal menu demi menjaga keaslian penilaian.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, height: 1.5),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: () => context.pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F685B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: const Text(
                        'Kembali',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          // --- LAYAR FORM ULASAN NORMAL ---
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MENILAI MITRA',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F685B),
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    partnerName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bagikan pendapat Anda mengenai kualitas makanan hari ini.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24),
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
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (index) {
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _starRating = index + 1),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.0,
                                ),
                                child: Icon(
                                  index < _starRating
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: const Color(0xFFF39C12),
                                  size: 40,
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _starText,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB87B1E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Bagaimana kualitasnya?',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: _emojis.map((emoji) {
                        final isSelected = _selectedEmoji == emoji['label'];
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedEmoji = emoji['label']!),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFE8F4F1)
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  emoji['icon']!,
                                  style: const TextStyle(fontSize: 28),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                emoji['label']!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? const Color(0xFF0F685B)
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Tambahkan Foto',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            width: 100,
                            height: 100,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F3F5),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.grey.shade300,
                                style: BorderStyle.solid,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.grey,
                                  size: 28,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'UPLOAD',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ..._selectedPhotos.asMap().entries.map((entry) {
                          int idx = entry.key;
                          XFile file = entry.value;
                          return Stack(
                            children: [
                              Container(
                                width: 100,
                                height: 100,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  image: DecorationImage(
                                    image: kIsWeb
                                        ? NetworkImage(file.path)
                                        : FileImage(File(file.path))
                                              as ImageProvider,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 16,
                                child: GestureDetector(
                                  onTap: () => _removePhoto(idx),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Apa yang menonjol?',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableTags.map((tag) {
                      final isSelected = _selectedTags.contains(tag);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected)
                              _selectedTags.remove(tag);
                            else
                              _selectedTags.add(tag);
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF0FA981)
                                : const Color(0xFFEBEBEB),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Ulasan Lengkap',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBEBEB),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextField(
                      controller: _reviewController,
                      maxLines: 5,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        hintText: 'Bagikan pengalaman Anda...',
                        hintStyle: TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : _submitReview,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0FA981),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text(
                              'Kirim Ulasan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}
