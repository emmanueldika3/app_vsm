import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class MatchService {
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000/api';
    }

    if (Platform.isAndroid) {
      return 'http://10.52.90.145:8000/api';
    }

    return 'http://127.0.0.1:8000/api';
  }

  final String token;

  MatchService({required this.token});

  // Récupérer le bilan et la liste de tous les matchs/entraînements de la saison active
  Future getMatchesAnnualSummary() async {
    final response = await http.get(
      Uri.parse('$baseUrl/matches/annual-summary'),
      headers: _headers(),
    );

    return _handleResponse(response);
  }

  // Helpers internes
  Map<String, String> _headers() => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Map<String, dynamic> _handleResponse(http.Response response) {
    final data = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    } else {
      throw Exception(
        data['message'] ??
            'Une erreur est survenue lors de la récupération des matchs.',
      );
    }
  }

  // Enregistrer un nouveau score de match ou d'entraînement
  Future recordMatchScore({
    required String type, // 'match' ou 'training'
    required String opponent,
    required String matchDate,
    required int vsmScore,
    required int opponentScore,
    String location = 'Stade de EP du Génie (PK11)',
    int? eventId, // 👈 Ajouté ici pour la liaison avec l'événement actif
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/matches'),
      headers: _headers(),
      body: jsonEncode({
        'type': type,
        'opponent': opponent,
        'match_date': matchDate,
        'vsm_score': vsmScore,
        'opponent_score': opponentScore,
        'location': location,
        'event_id': eventId, // 👈 Transmis vers l'API Laravel
      }),
    );

    return _handleResponse(response);
  }
}
