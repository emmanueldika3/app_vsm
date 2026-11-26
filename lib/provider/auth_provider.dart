import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  static String get baseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api';
    } else if (Platform.isAndroid) {
      return 'http://10.208.55.145:8000/api';
    } else {
      return 'http://127.0.0.1:8000/api';
    }
  }

  UserModel? _user;
  String? _token;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get user => _user;
  UserModel? get currentUser => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _token != null && _user != null;

  // Rôles & permissions VSM
  bool get isPresident => _user?.role == UserRole.president;
  bool get isAdmin =>
      _user?.role == UserRole.admin || _user?.role == UserRole.president;
  bool get isSecretary =>
      _user?.role == UserRole.secretary ||
      _user?.role == UserRole.admin ||
      _user?.role == UserRole.president;
  bool get isCoach =>
      _user?.role == UserRole.coach ||
      _user?.role == UserRole.secretary ||
      _user?.role == UserRole.admin ||
      _user?.role == UserRole.president;
  bool get isTreasurer =>
      _user?.role == UserRole.treasurer ||
      _user?.role == UserRole.admin ||
      _user?.role == UserRole.president;

  bool get canManageUsers => isAdmin;
  bool get canManageMatches => isCoach;
  bool get canManageFinances => isTreasurer;

  // Tous les membres authentifiés peuvent publier dans la galerie
  bool get canManageGallery => _user != null;
  bool get canDeleteGallery => isSecretary;

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    await tryAutoLogin();
  }

  Map<String, String> _getHeaders({
    bool withAuth = true,
    bool includeJsonContentType = true,
  }) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (includeJsonContentType) {
      headers['Content-Type'] = 'application/json';
    }
    if (withAuth && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Map<String, String> authenticatedHeaders({
    bool includeJsonContentType = true,
  }) {
    return _getHeaders(
      withAuth: true,
      includeJsonContentType: includeJsonContentType,
    );
  }

  Future<bool> login({required String phone, required String password}) async {
    _setLoading(true);
    _clearError();

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: _getHeaders(withAuth: false),
        body: jsonEncode({'phone': phone, 'password': password}),
      );

      final responseData = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final rawToken = responseData['token'] ?? responseData['access_token'];
        _token = rawToken?.toString();

        final userJson = responseData['user'] ?? responseData['data'];
        if (userJson is Map<String, dynamic>) {
          _user = UserModel.fromJson(userJson);
        }

        final prefs = await SharedPreferences.getInstance();
        if (_token != null && _token!.isNotEmpty) {
          await prefs.setString(_tokenKey, _token!);
        }
        if (_user != null) {
          await prefs.setString(_userKey, jsonEncode(_user!.toJson()));
        }

        _setLoading(false);
        notifyListeners();
        return true;
      } else {
        _errorMessage =
            responseData['message']?.toString() ?? 'Identifiants incorrects.';
        _setLoading(false);
        return false;
      }
    } catch (_) {
      _errorMessage = 'Erreur de connexion réseau. Vérifiez le serveur.';
      _setLoading(false);
      return false;
    }
  }

  Future<void> fetchProfile() async {
    if (_token == null || _token!.isEmpty) return;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/user'),
        headers: _getHeaders(),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final userJson = data is Map<String, dynamic>
            ? (data['data'] ?? data['user'] ?? data)
            : null;

        if (userJson is Map<String, dynamic>) {
          _user = UserModel.fromJson(userJson);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_userKey, jsonEncode(_user!.toJson()));
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Erreur lors du chargement du profil: $e');
    }
  }

  Future<bool> updateProfilePhoto(XFile imageFile) async {
    if (_token == null || _token!.isEmpty) return false;

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/user/photo'),
      );

      request.headers.addAll({
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      });

      final bytes = await imageFile.readAsBytes();
      final filename = imageFile.name.isNotEmpty
          ? imageFile.name
          : 'avatar.jpg';
      request.files.add(
        http.MultipartFile.fromBytes('photo', bytes, filename: filename),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        if (responseData is Map<String, dynamic> &&
            responseData['user'] is Map<String, dynamic>) {
          _user = UserModel.fromJson(responseData['user']);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_userKey, jsonEncode(_user!.toJson()));
        }

        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint("Erreur lors de l'envoi de la photo : $e");
    }
    return false;
  }

  Future<bool> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();

    if (!prefs.containsKey(_tokenKey) || !prefs.containsKey(_userKey)) {
      return false;
    }

    try {
      _token = prefs.getString(_tokenKey);
      final userString = prefs.getString(_userKey);
      if (userString != null && userString.isNotEmpty) {
        final userMap = jsonDecode(userString);
        if (userMap is Map<String, dynamic>) {
          _user = UserModel.fromJson(userMap);
        }
      }

      if (_token == null || _token!.isEmpty || _user == null) {
        await logout();
        return false;
      }

      notifyListeners();
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  Future<void> logout() async {
    if (_token != null && _token!.isNotEmpty) {
      try {
        await http.post(Uri.parse('$baseUrl/logout'), headers: _getHeaders());
      } catch (_) {}
    }

    _user = null;
    _token = null;
    _errorMessage = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);

    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }
}
