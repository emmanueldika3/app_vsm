import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/user_model.dart';
import '../provider/auth_provider.dart';

class AnnuaireScreen extends StatefulWidget {
  final String? token;
  final String baseUrl;

  const AnnuaireScreen({
    super.key,
    this.token,
    this.baseUrl = 'http://127.0.0.1:8000/api', // À adapter à ton URL API
  });

  @override
  State<AnnuaireScreen> createState() => _AnnuaireScreenState();
}

class _AnnuaireScreenState extends State<AnnuaireScreen> {
  // Charte couleurs VSM
  static const Color greenPrimary = Color(0xFF1E5235);
  static const Color goldAccent = Color(0xFFD4AF37);
  static const Color bordeauxRed = Color(0xFF6B1D2F);

  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _allMembers = [];
  List<UserModel> _filteredMembers = [];
  bool _isLoading = true;
  String? _errorMessage;
  UserRole? _selectedRole; // null = Tous les rôles

  @override
  void initState() {
    super.initState();
    _fetchMembers();
    _searchController.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _resolveToken(BuildContext context) {
    if (widget.token != null && widget.token!.isNotEmpty) {
      return widget.token!;
    }
    try {
      return Provider.of<AuthProvider>(context, listen: false).token ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _fetchMembers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = _resolveToken(context);
      final uri = Uri.parse(
        '${widget.baseUrl}/users',
      ).replace(queryParameters: {'status': 'active'});

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final List<dynamic> rawUsers = decoded['data'] as List<dynamic>? ?? [];
        final members = rawUsers
            .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
            .toList();

        if (!mounted) return;
        setState(() {
          _allMembers = members;
          _applyFilters();
          _isLoading = false;
        });
      } else {
        throw Exception('Erreur serveur (${response.statusCode})');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Impossible de charger l\'annuaire : $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase().trim();

    setState(() {
      _filteredMembers = _allMembers.where((member) {
        if (_selectedRole != null && member.role != _selectedRole) {
          return false;
        }
        if (query.isEmpty) return true;

        final matchName = member.fullName.toLowerCase().contains(query);
        final matchPhone = member.phone.toLowerCase().contains(query);
        final matchRole = member.roleLabel.toLowerCase().contains(query);
        final matchPosition = (member.position ?? '').toLowerCase().contains(
          query,
        );

        return matchName || matchPhone || matchRole || matchPosition;
      }).toList();
    });
  }

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'VSM';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length.clamp(1, 2))
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _normalizePhoneForWa(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 9 && digits.startsWith('6')) {
      return '237$digits';
    }
    return digits;
  }

  Future<void> _callMember(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) {
      _showMessage('Numéro non disponible.', isError: true);
      return;
    }
    final uri = Uri(scheme: 'tel', path: cleanPhone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showMessage('Impossible de lancer l\'appel.', isError: true);
    }
  }

  Future<void> _whatsappMember(String phone) async {
    final waNumber = _normalizePhoneForWa(phone);
    if (waNumber.isEmpty) {
      _showMessage('Numéro WhatsApp indisponible.', isError: true);
      return;
    }
    final uri = Uri.parse('https://wa.me/$waNumber');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _showMessage('Impossible d\'ouvrir WhatsApp.', isError: true);
    }
  }

  Future<void> _copyPhone(String phone) async {
    if (phone.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: phone.trim()));
    _showMessage('Numéro copié : ${phone.trim()}');
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? bordeauxRed : greenPrimary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleChips = [
      {'role': null, 'label': 'Tous'},
      {'role': UserRole.president, 'label': 'Président'},
      {'role': UserRole.secretary, 'label': 'Secrétaire'},
      {'role': UserRole.treasurer, 'label': 'Trésorerie'},
      {'role': UserRole.coach, 'label': 'Coachs'},
      {'role': UserRole.admin, 'label': 'Admin'},
      {'role': UserRole.player, 'label': 'Joueurs'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Annuaire des Membres',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: greenPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: goldAccent),
            onPressed: _fetchMembers,
          ),
        ],
      ),
      body: Column(
        children: [
          // Barre de recherche + filtres par rôle
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Rechercher un membre ou un numéro...',
                    prefixIcon: const Icon(Icons.search, color: greenPrimary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => _searchController.clear(),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: goldAccent),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: greenPrimary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: roleChips.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final chip = roleChips[index];
                      final UserRole? chipRole = chip['role'] as UserRole?;
                      final bool selected = _selectedRole == chipRole;

                      return ChoiceChip(
                        label: Text(chip['label'] as String),
                        selected: selected,
                        selectedColor: greenPrimary,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : Colors.black87,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 12,
                        ),
                        side: BorderSide(
                          color: selected ? goldAccent : Colors.grey.shade300,
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selectedRole = chipRole;
                          });
                          _applyFilters();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Liste des membres
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: greenPrimary),
                  )
                : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: bordeauxRed),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: greenPrimary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _fetchMembers,
                            child: const Text('Réessayer'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _filteredMembers.isEmpty
                ? const Center(child: Text('Aucun membre trouvé.'))
                : RefreshIndicator(
                    color: greenPrimary,
                    onRefresh: _fetchMembers,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: _filteredMembers.length,
                      itemBuilder: (context, index) {
                        final membre = _filteredMembers[index];
                        final hasPhone = membre.phone.trim().isNotEmpty;

                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: goldAccent, width: 1),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: greenPrimary,
                              backgroundImage:
                                  (membre.photoUrl != null &&
                                      membre.photoUrl!.isNotEmpty)
                                  ? NetworkImage(membre.photoUrl!)
                                  : null,
                              child:
                                  (membre.photoUrl == null ||
                                      membre.photoUrl!.isEmpty)
                                  ? Text(
                                      _getInitials(membre.fullName),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )
                                  : null,
                            ),
                            title: Text(
                              membre.fullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    membre.roleTitle,
                                    style: const TextStyle(
                                      color: goldAccent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    hasPhone
                                        ? membre.phone
                                        : 'Numéro non renseigné',
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            trailing: hasPhone
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.copy,
                                          size: 20,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () =>
                                            _copyPhone(membre.phone),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.chat,
                                          size: 20,
                                          color: greenPrimary,
                                        ),
                                        onPressed: () =>
                                            _whatsappMember(membre.phone),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.phone,
                                          color: greenPrimary,
                                        ),
                                        onPressed: () =>
                                            _callMember(membre.phone),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
