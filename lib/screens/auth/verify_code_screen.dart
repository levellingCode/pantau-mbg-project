import 'dart:async'; // --- DITAMBAHKAN UNTUK TIMER ---
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/pocketbase_service.dart';
import '../../widgets/animated_background.dart';

class VerifyCodeScreen extends StatefulWidget {
  final String email;
  final String? role;

  const VerifyCodeScreen({super.key, required this.email, this.role});

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (index) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (index) => FocusNode());
  bool _isLoading = false;

  // --- TAMBAHAN STATE UNTUK TIMER 2 MENIT (120 DETIK) ---
  Timer? _timer;
  int _start = 120;
  bool _canResend = false;

  @override
  void initState() {
    super.initState();
    _startTimer(); // Mulai timer otomatis saat halaman dibuka
  }

  // --- LOGIKA TIMER ---
  void _startTimer() {
    _canResend = false;
    _start = 120;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0) {
        setState(() {
          _canResend = true;
          timer.cancel();
        });
      } else {
        setState(() {
          _start--;
        });
      }
    });
  }

  // --- LOGIKA KIRIM ULANG KODE ---
  Future<void> _resendCode() async {
    if (!_canResend) return;

    setState(() => _isLoading = true);
    try {
      await PocketBaseService().pb.send(
        "/api/custom/request-otp",
        method: "POST",
        body: {"email": widget.email},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kode OTP baru telah dikirim ke email Anda! ✅'),
            backgroundColor: Color(0xFF0F685B),
          ),
        );
        _startTimer(); // Reset timer kembali ke 120 detik setelah sukses kirim
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal mengirim ulang kode. Silakan coba lagi nanti.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onCodeChanged(String value, int index) {
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  Future<void> _verifyCode() async {
    // Gabungkan semua digit kode
    String code = _controllers.map((c) => c.text).join();

    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan 6 digit kode OTP dengan lengkap.'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Memanggil API Custom untuk cek OTP (SUDAH BENAR MENGGUNAKAN "otp")
      await PocketBaseService().pb.send(
        "/api/custom/verify-otp",
        method: "POST",
        body: {"email": widget.email, "otp": code},
      );

      if (mounted) {
        // Jika OTP benar, lanjut ke halaman reset password
        context.push(
          '/reset-password',
          extra: {'email': widget.email, 'code': code, 'role': widget.role},
        );
      }
    } catch (e) {
      if (mounted) {
        // Tangkap pesan error ASLI dari PocketBase
        String errorMessage = 'Kode OTP salah atau kedaluwarsa.';
        if (e.toString().contains('message:')) {
          final RegExp regex = RegExp(r'message:\s(.*?)(?:,|})');
          final match = regex.firstMatch(e.toString());
          if (match != null && match.groupCount >= 1) {
            errorMessage = match.group(1)!.trim();
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Info: $errorMessage'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel(); // --- PASTIKAN TIMER DIMATIKAN ---
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedGradientBackground(
        child: SizedBox(
          height: MediaQuery.of(context).size.height,
          child: SafeArea(
            child: Column(
              children: [
                // --- APP BAR CUSTOM ---
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.black87,
                        ),
                        onPressed: () => context.pop(),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Verifikasi Kode',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),

                // --- MAIN CONTENT (FLOATING CARD) ---
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        const SizedBox(height: 20),

                        // Floating Card Container
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24.0,
                            vertical: 40.0,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(32),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // --- ICON ---
                              Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F685B),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.mark_email_unread_rounded,
                                  size: 32,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 32),

                              // --- TITLE & SUBTITLE ---
                              const Text(
                                'Verifikasi Kode',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1A1A1A),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Kami telah mengirimkan kode 6-digit\nke email Anda. Silakan periksa kotak\nmasuk atau folder spam Anda.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade600,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 40),

                              // --- 6 CODE INPUT BOXES ---
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(6, (index) {
                                  return SizedBox(
                                    width: 45,
                                    height: 55,
                                    child: TextField(
                                      controller: _controllers[index],
                                      focusNode: _focusNodes[index],
                                      textAlign: TextAlign.center,
                                      keyboardType: TextInputType.number,
                                      maxLength: 1,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                      decoration: InputDecoration(
                                        counterText: '',
                                        filled: true,
                                        fillColor: Colors.grey.shade100,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                      onChanged: (value) =>
                                          _onCodeChanged(value, index),
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 40),

                              // --- VERIFY BUTTON ---
                              SizedBox(
                                width: double.infinity,
                                height: 60,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _verifyCode,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF075E54),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 4,
                                    shadowColor: const Color(
                                      0xFF075E54,
                                    ).withOpacity(0.5),
                                  ),
                                  child: _isLoading
                                      ? const CircularProgressIndicator(
                                          color: Colors.white,
                                        )
                                      : const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Verifikasi',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Icon(
                                              Icons.verified_outlined,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // --- UI KIRIM ULANG KODE (TERHUBUNG KE TIMER) ---
                              Column(
                                children: [
                                  Text(
                                    _canResend
                                        ? 'Tidak menerima kode?'
                                        : 'Kirim ulang tersedia dalam $_start detik',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  GestureDetector(
                                    onTap: _canResend ? _resendCode : null,
                                    child: Text(
                                      'Kirim Ulang Kode',
                                      style: TextStyle(
                                        color: _canResend
                                            ? const Color(0xFF0F685B)
                                            : Colors.grey.shade400,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
