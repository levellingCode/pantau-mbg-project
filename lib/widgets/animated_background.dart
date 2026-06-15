import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';

class AnimatedGradientBackground extends StatefulWidget {
  final Widget? child;

  const AnimatedGradientBackground({Key? key, this.child}) : super(key: key);

  @override
  State<AnimatedGradientBackground> createState() =>
      _AnimatedGradientBackgroundState();
}

class _AnimatedGradientBackgroundState extends State<AnimatedGradientBackground>
    with TickerProviderStateMixin {
  late final AnimationController _c1;
  late final AnimationController _c2;
  late final AnimationController _c3;

  @override
  void initState() {
    super.initState();
    // Durasi dibuat beda-beda supaya gerakannya tidak monoton / kaku
    _c1 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);

    _c2 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);

    _c3 = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      // Warna dasar sedikit kehijauan agar nyambung dengan blob
      color: const Color(0xFFF0F6F5),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // --- Blob 1: Pojok kanan atas (hijau teal cerah) ---
          _MovingBlob(
            controller: _c1,
            baseLeftFraction: 0.55,
            baseTopFraction: -0.15,
            size: 400,
            color: const Color(0xFFB9E8E4), // Teal 500
            opacity: 0.60,
            blurSigma: 70,
            moveX: 130, // ← gerak horizontal besar (pixel)
            moveY: 100, // ← gerak vertikal besar (pixel)
            phase: 0,
          ),

          // --- Blob 2: Pojok kiri bawah (hijau teal gelap) ---
          _MovingBlob(
            controller: _c2,
            baseLeftFraction: -0.18,
            baseTopFraction: 0.55,
            size: 450,
            color: const Color(0xFF95E9DF), // Teal 800
            opacity: 0.55,
            blurSigma: 75,
            moveX: 120,
            moveY: 140,
            phase: 2.2,
          ),

          // --- Blob 3: Tengah bawah (hijau muda sebagai accent) ---
          _MovingBlob(
            controller: _c3,
            baseLeftFraction: 0.35,
            baseTopFraction: 0.60,
            size: 380,
            color: const Color(0xFF4DB6AC), // Teal 300
            opacity: 0.50,
            blurSigma: 65,
            moveX: 110,
            moveY: 90,
            phase: 4.5,
          ),

          // Konten halaman (form login, teks, tombol)
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _MovingBlob extends StatelessWidget {
  final AnimationController controller;
  final double baseLeftFraction; // Posisi awal (0.0 = kiri, 1.0 = kanan)
  final double baseTopFraction; // Posisi awal (0.0 = atas, 1.0 = bawah)
  final double size;
  final Color color;
  final double opacity;
  final double blurSigma;
  final double moveX; // Jarak gerak horizontal dalam PIXEL
  final double moveY; // Jarak gerak vertikal dalam PIXEL
  final double phase; // Supaya tiap blob tidak sinkron

  const _MovingBlob({
    required this.controller,
    required this.baseLeftFraction,
    required this.baseTopFraction,
    required this.size,
    required this.color,
    required this.opacity,
    required this.blurSigma,
    required this.moveX,
    required this.moveY,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final t = controller.value * 2 * pi;

        // Gerakan organik dengan sinusoidal
        final offsetX = moveX * sin(t + phase);
        final offsetY =
            moveY *
            cos(
              t * 0.85 + phase,
            ); // 0.85 supaya jalannya oval, bukan garis lurus

        final left = (screen.width * baseLeftFraction) + offsetX;
        final top = (screen.height * baseTopFraction) + offsetY;

        return Positioned(
          left: left,
          top: top,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(opacity),
              ),
            ),
          ),
        );
      },
    );
  }
}
