import 'package:pocketbase/pocketbase.dart';
import '../config/app_config.dart';

class PocketBaseService {
  static final PocketBaseService _instance = PocketBaseService._internal();
  factory PocketBaseService() => _instance;
  PocketBaseService._internal();

  final PocketBase pb = PocketBase(AppConfig.pocketBaseUrl);

  // --- TAMBAHKAN BARIS INI ---
  // Jembatan agar profile_screen.dart tahu apa isi URL dari AppConfig
  String get baseUrl => AppConfig.pocketBaseUrl;
}
