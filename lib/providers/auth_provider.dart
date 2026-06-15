import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';
import '../services/pocketbase_service.dart';

class AuthProvider with ChangeNotifier {
  final PocketBaseService _pbService = PocketBaseService();
  RecordModel? _user;
  bool _isLoading = false;
  String? _errorMessage;

  RecordModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  Future<bool> login(String email, String password) async {
    _setLoading(true);
    try {
      final authResult = await _pbService.pb
          .collection('users')
          .authWithPassword(email, password);
      _user = authResult.record;
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    }
  }

  Future<bool> register(
    String name,
    String email,
    String password,
    String passwordConfirm,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Data JSON yang 100% persis dengan kolom di tabel users milikmu
      final body = <String, dynamic>{
        "name": name, // Cukup masukkan nama asli saja
        "full_name": name,
        "email": email,
        "emailVisibility": true,
        "password": password,
        "passwordConfirm": passwordConfirm,
        "role": "masyarakat", // Sesuai dengan opsi di tabel
      };

      // Tembak ke database untuk membuat akun
      await PocketBaseService().pb.collection('users').create(body: body);

      // Otomatis Login setelah sukses daftar
      await PocketBaseService().pb
          .collection('users')
          .authWithPassword(email, password);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      // Tangkap error jika gagal
      _errorMessage = "Gagal mendaftar. Pastikan email belum terpakai.";
      print("Error detail dari PocketBase: $e");
      notifyListeners();
      return false;
    }
  }

  void logout() {
    _pbService.pb.authStore.clear();
    _user = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    _errorMessage = null;
    notifyListeners();
  }

  void _setError(String message) {
    _isLoading = false;
    _errorMessage = message;
    notifyListeners();
  }
}
