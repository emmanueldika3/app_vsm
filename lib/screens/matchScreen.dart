import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vsm_app/provider/auth_provider.dart';
import 'package:vsm_app/services/MatchService.dart';
import 'package:vsm_app/models/event_model.dart'; // 👈 Import indispensable pour reconnaître l'EventModel

class MatchesScreen extends StatefulWidget {
  final String token;
  final dynamic activeEvent; // Peut recevoir un EventModel ou être null

  const MatchesScreen({Key? key, required this.token, this.activeEvent})
    : super(key: key);

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  // Palette officielle VSM
  static const Color greenPrimary = Color(0xFF1E5235);
  static const Color goldAccent = Color(0xFFD4AF37);
  static const Color bordeauxRed = Color(0xFF6B1D2F);

  late MatchService _matchService;
  late Future _matchesFuture;

  @override
  void initState() {
    super.initState();
    _matchService = MatchService(token: widget.token);
    _matchesData();
  }

  void _matchesData() {
    setState(() {
      _matchesFuture = _matchService.getMatchesAnnualSummary();
    });
  }

  // Vérifie si l'utilisateur connecté est Président ou Secrétaire
  bool _canRecordScore(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return false;

    final String role = user.role.toString().toLowerCase().trim();

    return role.contains('president') ||
        role.contains('président') ||
        role.contains('secretaire') ||
        role.contains('secrétaire') ||
        role.contains('secretary');
  }

  // Ouvre le formulaire d'enregistrement pré-rempli et gère la liaison event_id
  void _showRecordMatchDialog() {
    // -------------------------------------------------------------------------
    // DÉBOGAGE : Analyse de l'événement actif reçu dans le terminal
    // -------------------------------------------------------------------------
    print('--- DEBUG ÉVÉNEMENT ACTIF ---');
    print('widget.activeEvent est null ? : ${widget.activeEvent == null}');
    print('Type de widget.activeEvent : ${widget.activeEvent?.runtimeType}');
    print('Contenu complet : ${widget.activeEvent}');
    if (widget.activeEvent != null) {
      if (widget.activeEvent is EventModel) {
        final EventModel ev = widget.activeEvent;
        print('ID extrait (EventModel) : ${ev.id}');
      } else if (widget.activeEvent is Map) {
        print('ID extrait (Map) : ${widget.activeEvent['id']}');
      }
    }
    print('-----------------------------');
    // -------------------------------------------------------------------------

    String initialType = 'match';
    String initialOpponent = '';
    String initialLocation = 'Stade de EP du Génie (PK11)';
    String initialDate = DateTime.now().toIso8601String();
    int? activeEventId;

    // Extraction et sécurisation des données selon le type d'objet reçu
    if (widget.activeEvent != null) {
      if (widget.activeEvent is EventModel) {
        final EventModel ev = widget.activeEvent;
        activeEventId = ev.id;

        final evType = ev.type.toLowerCase();
        initialType = evType.contains('train') || evType.contains('entrain')
            ? 'training'
            : 'match';

        initialOpponent = ev.awayTeam ?? ev.title;
        initialLocation = ev.venue;

        if (ev.eventDateTime != null) {
          initialDate = ev.eventDateTime.toIso8601String();
        }
      } else if (widget.activeEvent is Map) {
        final Map<String, dynamic> ev = widget.activeEvent;
        activeEventId = ev['id'];

        final evType = (ev['type'] ?? '').toString().toLowerCase();
        initialType = evType.contains('train') || evType.contains('entrain')
            ? 'training'
            : 'match';

        initialOpponent = (ev['away_team'] ?? ev['title'] ?? '').toString();
        initialLocation = (ev['venue'] ?? 'Stade de EP du Génie (PK11)')
            .toString();

        if (ev['event_date_time'] != null) {
          initialDate = ev['event_date_time'].toString();
        }
      }
    }

    String selectedType = initialType;
    final opponentController = TextEditingController(text: initialOpponent);
    final locationController = TextEditingController(text: initialLocation);
    final vsmScoreController = TextEditingController(text: '0');
    final opponentScoreController = TextEditingController(text: '0');
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Enregistrer un score',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: greenPrimary,
                          ),
                        ),
                        // Badge dynamique indiquant si l'événement est lié ou en saisie libre
                        Chip(
                          avatar: Icon(
                            activeEventId != null ? Icons.link : Icons.link_off,
                            size: 14,
                            color: activeEventId != null
                                ? greenPrimary
                                : Colors.grey,
                          ),
                          label: Text(
                            activeEventId != null
                                ? 'Événement lié'
                                : 'Saisie libre',
                            style: TextStyle(
                              fontSize: 11,
                              color: activeEventId != null
                                  ? greenPrimary
                                  : Colors.grey,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          backgroundColor: activeEventId != null
                              ? goldAccent.withOpacity(0.2)
                              : Colors.grey.withOpacity(0.1),
                          side: BorderSide(
                            color: activeEventId != null
                                ? goldAccent
                                : Colors.grey.shade300,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField(
                      value: selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type de rencontre',
                        labelStyle: const TextStyle(color: greenPrimary),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: greenPrimary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'match',
                          child: Text('Match Officiel / Amical'),
                        ),
                        DropdownMenuItem(
                          value: 'training',
                          child: Text('Entraînement (Dimanche)'),
                        ),
                      ],
                      onChanged: (val) =>
                          setModalState(() => selectedType = val.toString()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: opponentController,
                      decoration: InputDecoration(
                        labelText: selectedType == 'match'
                            ? 'Équipe adverse (ou titre)'
                            : 'Adversaire / Équipe interne',
                        labelStyle: const TextStyle(color: greenPrimary),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: greenPrimary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: vsmScoreController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: greenPrimary,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Score VSM',
                              labelStyle: const TextStyle(color: greenPrimary),
                              focusedBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                  color: greenPrimary,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            '-',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: goldAccent,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: opponentScoreController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: bordeauxRed,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Score Adversaire',
                              labelStyle: const TextStyle(color: bordeauxRed),
                              focusedBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                  color: bordeauxRed,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: locationController,
                      decoration: InputDecoration(
                        labelText: 'Lieu / Stade',
                        labelStyle: const TextStyle(color: greenPrimary),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: greenPrimary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: greenPrimary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(
                              color: goldAccent,
                              width: 1.2,
                            ),
                          ),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                setModalState(() => isSubmitting = true);
                                try {
                                  await _matchService.recordMatchScore(
                                    type: selectedType,
                                    opponent:
                                        opponentController.text.trim().isEmpty
                                        ? (selectedType == 'training'
                                              ? 'Match interne VSM'
                                              : 'Adversaire')
                                        : opponentController.text.trim(),
                                    matchDate: initialDate,
                                    vsmScore:
                                        int.tryParse(vsmScoreController.text) ??
                                        0,
                                    opponentScore:
                                        int.tryParse(
                                          opponentScoreController.text,
                                        ) ??
                                        0,
                                    location: locationController.text.trim(),
                                    eventId:
                                        activeEventId, // 👈 Liaison transmise à l'API Laravel
                                  );
                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    _matchesData();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Score et liaison enregistrés avec succès !',
                                        ),
                                        backgroundColor: greenPrimary,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setModalState(() => isSubmitting = false);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Erreur : $e'),
                                      backgroundColor: bordeauxRed,
                                    ),
                                  );
                                }
                              },
                        child: isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: goldAccent,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Valider et enregistrer le score',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: const Text(
          'Bilan Matchs & Entraînements',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: greenPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: goldAccent),
            onPressed: _matchesData,
          ),
        ],
      ),
      floatingActionButton: _canRecordScore(context)
          ? FloatingActionButton.extended(
              onPressed: _showRecordMatchDialog,
              backgroundColor: greenPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: goldAccent, width: 1.5),
              ),
              icon: const Icon(Icons.add, color: goldAccent),
              label: const Text(
                'Enregistrer un score',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            )
          : null,
      body: FutureBuilder(
        future: _matchesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: greenPrimary),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Erreur : ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: bordeauxRed),
                ),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: Text('Aucune donnée disponible.'));
          }

          final Map<String, dynamic> data =
              snapshot.data as Map<String, dynamic>;
          final season = data['season'] ?? 'Saison en cours';
          final summary = data['summary'] ?? {};
          final matches = data['data'] as List<dynamic>;

          final int totalPlayed = summary['total_played'] ?? 0;
          final int won = summary['won'] ?? 0;
          final int lost = summary['lost'] ?? 0;
          final int drawn = summary['drawn'] ?? 0;

          return RefreshIndicator(
            color: greenPrimary,
            onRefresh: () async => _matchesData(),
            child: ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: greenPrimary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: goldAccent, width: 1.2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.emoji_events,
                        color: goldAccent,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        season,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildStatCard(
                      'Joués',
                      totalPlayed.toString(),
                      const Color(0xFF1F2937),
                    ),
                    const SizedBox(width: 8),
                    _buildStatCard('Gagnés', won.toString(), greenPrimary),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildStatCard('Nuls', drawn.toString(), goldAccent),
                    const SizedBox(width: 8),
                    _buildStatCard('Perdus', lost.toString(), bordeauxRed),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 20,
                      decoration: BoxDecoration(
                        color: goldAccent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Historique des rencontres',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: greenPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                matches.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'Aucune rencontre enregistrée pour cette saison.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final match = matches[index];
                          final isMatch = match['type'] == 'match';
                          final typeLabel = isMatch
                              ? 'Match Officiel'
                              : 'Entraînement (Dimanche)';
                          final opponent =
                              match['opponent'] ?? 'Match interne VSM';
                          final vsmScore = match['vsm_score'] ?? 0;
                          final opponentScore = match['opponent_score'] ?? 0;
                          final result = match['result'];
                          final date = match['match_date'] ?? '';

                          Color resultColor = Colors.grey;
                          String resultText = '-';
                          if (result == 'won') {
                            resultColor = greenPrimary;
                            resultText = 'Victoire';
                          } else if (result == 'lost') {
                            resultColor = bordeauxRed;
                            resultText = 'Défaite';
                          } else if (result == 'drawn') {
                            resultColor = goldAccent;
                            resultText = 'Nul';
                          }

                          return Card(
                            elevation: 2,
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: resultColor.withOpacity(0.35),
                                width: 1.2,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              isMatch
                                                  ? Icons.sports_soccer
                                                  : Icons.fitness_center,
                                              size: 16,
                                              color: isMatch
                                                  ? greenPrimary
                                                  : goldAccent,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              typeLabel,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'VSM vs $opponent',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          date,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: greenPrimary.withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          '$vsmScore - $opponentScore',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: greenPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: resultColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: resultColor,
                                          ),
                                        ),
                                        child: Text(
                                          resultText,
                                          style: TextStyle(
                                            color: result == 'drawn'
                                                ? const Color(0xFF9E7B12)
                                                : resultColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 75),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color accentColor) {
    return Expanded(
      child: Card(
        elevation: 2,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: accentColor.withOpacity(0.35), width: 1.2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: accentColor == goldAccent
                      ? const Color(0xFFB59124)
                      : accentColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
