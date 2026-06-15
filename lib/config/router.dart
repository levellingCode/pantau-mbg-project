import 'package:go_router/go_router.dart';
import '../screens/landing/landing_page.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/public/dashboard_masyarakat_screen.dart';
import '../screens/auth/login_mitra_screen.dart'; 
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/verify_code_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/partner/dashboard_mitra_screen.dart';
import '../screens/partner/upload_menu_screen.dart';
import '../screens/partner/history_screen.dart';
import '../screens/partner/profile_screen.dart';
import '../screens/partner/school_detail_screen.dart';
import '../screens/partner/menu_detail_screen.dart';
import '../screens/public/search_screen.dart';
import '../screens/public/detail_sekolah_screen.dart';
import '../screens/public/detail_mitra_screen.dart';
import '../screens/public/review_screen.dart';
import '../screens/public/profile_masyarakat_screen.dart';
import '../screens/public/write_review_screen.dart';
import '../screens/public/settings_screen.dart';
import '../screens/partner/partner_reviews_screen.dart';
import '../screens/public/notification_screen.dart';

final GoRouter router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const LandingPage()),
    GoRoute(
      path: '/login-masyarakat',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/dashboard-masyarakat',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const DashboardMasyarakatScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child, 
      ),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/verify-code',
      builder: (context, state) {
        // Ambil email dari extra dengan type casting yang benar
        final args = state.extra as Map<String, dynamic>?;
        final email = args?['email'] as String? ?? '';
        return VerifyCodeScreen(email: email);
      },
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) {
        final args = state.extra as Map<String, dynamic>?;
        return ResetPasswordScreen(
          email: args?['email'] as String? ?? '',
          code: args?['code'] as String? ?? '',
        );
      },
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>;
        return ResetPasswordScreen(
          email: extra['email'] as String,
          code: extra['code'] as String,
          role: extra['role'] as String?, // Pastikan baris ini ada
        );
      },
    ),
    GoRoute(
      path: '/login-mitra',
      builder: (context, state) =>
          const LoginMitraScreen(), // Ganti Dummy dengan Screen Asli
    ),
    GoRoute(
      path: '/dashboard-mitra',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const DashboardMitraScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child, // Kunci: Tanpa Animasi!
      ),
    ),
    GoRoute(
      path: '/upload-menu',
      pageBuilder: (context, state) {
        // Menerima ID draft jika ada (saat di-klik dari history)
        final draftId = state.extra as String?;

        return CustomTransitionPage(
          child: UploadMenuScreen(draftId: draftId),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              child, // Kunci: Tanpa Animasi!
        );
      },
    ),
    GoRoute(
      path: '/history',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const HistoryScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    ),
    GoRoute(
      path: '/school-detail',
      builder: (context, state) {
        // Menangkap data yang dilempar dari halaman profil
        final data = state.extra as Map<String, dynamic>;
        return SchoolDetailScreen(schoolData: data);
      },
    ),
    GoRoute(
      path: '/profile',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const ProfileScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    ),
    GoRoute(
      path: '/menu-detail',
      builder: (context, state) {
        // Menerima data ID dari extra
        final menuId = state.extra as String;
        return MenuDetailScreen(menuId: menuId);
      },
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (context, state) => CustomTransitionPage(
        child:
            const SearchScreen(), // Pastikan nama classnya sesuai dengan punyamu
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    ),
    GoRoute(
      path: '/detail-sekolah',
      builder: (context, state) {
        // Menangkap ID sekolah yang dilempar dari Dashboard/Search
        final schoolId = state.extra as String;
        return DetailSekolahScreen(schoolId: schoolId);
      },
    ),
    GoRoute(
      path: '/detail-mitra',
      builder: (context, state) {
        final partnerId = state.extra as String;
        return DetailMitraScreen(partnerId: partnerId);
      },
    ),
    GoRoute(
      path: '/reviews',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const ReviewScreen(), // Pastikan nama classnya sesuai
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    ),
    GoRoute(
      path: '/partner-reviews',
      builder: (context, state) => const PartnerReviewsScreen(),
    ),
    GoRoute(
      path: '/profile-masyarakat',
      pageBuilder: (context, state) => CustomTransitionPage(
        child: const ProfileMasyarakatScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    ),
    GoRoute(
      path: '/write-review',
      builder: (context, state) {
        final schoolId = state.extra as String;
        return WriteReviewScreen(schoolId: schoolId);
      },
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationScreen(),
    ),
  ],
);
