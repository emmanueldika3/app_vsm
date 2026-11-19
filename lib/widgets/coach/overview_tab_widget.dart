import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vsm_app/provider/coach/event_provider.dart';
import 'package:vsm_app/provider/announcement_provider.dart';
import 'package:vsm_app/provider/auth_provider.dart';
import 'package:vsm_app/widgets/coach/AnnouncementOverviewCard.dart';
import 'package:vsm_app/widgets/coach/effectif_status_widget.dart';
import 'package:vsm_app/widgets/coach/event_card_widget.dart';

class OverviewTabWidget extends StatefulWidget {
  const OverviewTabWidget({super.key});

  @override
  State<OverviewTabWidget> createState() => _OverviewTabWidgetState();
}

class _OverviewTabWidgetState extends State<OverviewTabWidget> {
  static const Color greenPrimary = Color(0xFF1E5235);
  static const Color greenDark = Color(0xFF0A1E13);
  static const Color bordeauxRed = Color(0xFF6B1D2F);
  static const Color goldAccent = Color(0xFFD4AF37);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final eventProvider = Provider.of<EventProvider>(context, listen: false);
      eventProvider.fetchUpcomingEvent();

      final announcementProvider = Provider.of<AnnouncementProvider>(
        context,
        listen: false,
      );
      announcementProvider.fetchLatestAnnouncement();
    });
  }

  // --- OUVERTURE DU FORMULAIRE DE CRÉATION D'ÉVÉNEMENT (ÉTAT VIDE) ---
  void _openCreateEventDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const _EmptyStateEventFormDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final bool canManageEvents = authProvider.isCoach;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          Provider.of<EventProvider>(
            context,
            listen: false,
          ).fetchUpcomingEvent(),
          Provider.of<AnnouncementProvider>(
            context,
            listen: false,
          ).fetchLatestAnnouncement(),
        ]);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- SECTION PROCHAIN ÉVÉNEMENT / MATCH ---
            Consumer<EventProvider>(
              builder: (context, eventProvider, child) {
                final upcomingEvent = eventProvider.upcomingEvent;

                final available = upcomingEvent?.availableCount ?? 0;
                final uncertain = upcomingEvent?.uncertainCount ?? 0;
                final unavailable = upcomingEvent?.unavailableCount ?? 0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eventProvider.isLoading)
                      Container(
                        height: 180,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(child: CircularProgressIndicator()),
                      )
                    else if (eventProvider.hasError)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                eventProvider.errorMessage,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.refresh,
                                color: Colors.red,
                              ),
                              onPressed: () =>
                                  eventProvider.fetchUpcomingEvent(),
                            ),
                          ],
                        ),
                      )
                    else if (!eventProvider.hasEvent)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Prochain Événement",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: greenPrimary,
                                  ),
                                ),
                                if (canManageEvents)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.more_vert,
                                      color: Colors.black,
                                      size: 24,
                                    ),
                                    onPressed: () => _showEmptyStateAdminMenu(context),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 24.0),
                                child: Text(
                                  "Aucun événement à venir pour le moment.",
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      EventCardWidget(
                        event: eventProvider.upcomingEvent!,
                        isCoachOrAdmin: true,
                        onPresenceChanged: (newStatus) async {
                          final authProvider = Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          );
                          final eventProvider = Provider.of<EventProvider>(
                            context,
                            listen: false,
                          );

                          final prefs = await SharedPreferences.getInstance();
                          debugPrint(
                            "TOKEN DANS SHARED_PREFERENCES : ${prefs.getString('auth_token')}",
                          );

                          await eventProvider.updatePresence(
                            newStatus,
                            token: authProvider.token,
                          );
                        },
                      ),

                    const SizedBox(height: 24),

                    // --- SECTION ÉTAT DE L'EFFECTIF (BOUTONS & COMPTEURS) ---
                    if (eventProvider.hasEvent)
                      EffectifStatusWidget(
                        availableCount: available,
                        uncertainCount: uncertain,
                        unavailableCount: unavailable,
                      ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // --- SECTION DERNIER COMMUNIQUÉ (EN BAS) ---
            AnnouncementOverviewCard(
              onTap: () {
                // Navigation vers la liste complète des communiqués
                Navigator.pushNamed(context, '/announcements/latest');
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- MENU ADMIN POUR L'ÉTAT VIDE ---
  void _showEmptyStateAdminMenu(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Gestion de l'événement",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: greenDark,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildActionIconButton(
                    icon: Icons.add_circle_outline,
                    label: "Ajouter",
                    color: greenPrimary,
                    onTap: () {
                      Navigator.pop(ctx);
                      _openCreateEventDialog(context);
                    },
                  ),
                  _buildActionIconButton(
                    icon: Icons.edit_outlined,
                    label: "Modifier",
                    color: Colors.grey,
                    onTap: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Aucun événement à modifier.")),
                      );
                    },
                  ),
                  _buildActionIconButton(
                    icon: Icons.cancel_outlined,
                    label: "Annuler",
                    color: Colors.grey,
                    onTap: () {
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionIconButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// FORMULAIRE DIALOG POUR L'ÉTAT VIDE
// ==========================================
class _EmptyStateEventFormDialog extends StatefulWidget {
  const _EmptyStateEventFormDialog();

  @override
  State<_EmptyStateEventFormDialog> createState() => _EmptyStateEventFormDialogState();
}

class _EmptyStateEventFormDialogState extends State<_EmptyStateEventFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _homeTeamController = TextEditingController(text: 'VSM FC');
  final _awayTeamController = TextEditingController();
  final _venueController = TextEditingController();
  DateTime _selectedDateTime = DateTime.now().add(const Duration(days: 3));
  String _selectedType = 'match';

  @override
  void dispose() {
    _titleController.dispose();
    _homeTeamController.dispose();
    _awayTeamController.dispose();
    _venueController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (time == null) return;

    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Nouvel événement'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Titre (ex: Match de championnat)',
                ),
                validator: (val) =>
                    val == null || val.isEmpty ? 'Champ requis' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedType,
                items: const [
                  DropdownMenuItem(value: 'match', child: Text('Match')),
                  DropdownMenuItem(
                    value: 'training',
                    child: Text('Entraînement'),
                  ),
                ],
                onChanged: (val) =>
                    setState(() => _selectedType = val ?? 'match'),
                decoration: const InputDecoration(
                  labelText: 'Type d\'événement',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _homeTeamController,
                decoration: const InputDecoration(labelText: 'Équipe Domicile'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _awayTeamController,
                decoration: const InputDecoration(
                  labelText: 'Équipe Extérieure / Adversaire',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _venueController,
                decoration: const InputDecoration(labelText: 'Lieu / Stade'),
                validator: (val) =>
                    val == null || val.isEmpty ? 'Champ requis' : null,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      "Date : ${_selectedDateTime.day.toString().padLeft(2, '0')}/${_selectedDateTime.month.toString().padLeft(2, '0')}/${_selectedDateTime.year} à ${_selectedDateTime.hour.toString().padLeft(2, '0')}h${_selectedDateTime.minute.toString().padLeft(2, '0')}",
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickDateTime,
                    icon: const Icon(Icons.calendar_today, size: 14),
                    label: const Text(
                      'Modifier',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E5235),
          ),
          onPressed: () async {
            if (_formKey.currentState!.validate()) {
              final formattedDateTime =
                  "${_selectedDateTime.year}-${_selectedDateTime.month.toString().padLeft(2, '0')}-${_selectedDateTime.day.toString().padLeft(2, '0')} ${_selectedDateTime.hour.toString().padLeft(2, '0')}:${_selectedDateTime.minute.toString().padLeft(2, '0')}:00";

              // Clés strictes validées par l'API Laravel (venue et event_date_time)
              final data = {
                'title': _titleController.text,
                'type': _selectedType,
                'home_team': _homeTeamController.text,
                'away_team': _awayTeamController.text,
                'venue': _venueController.text,
                'event_date_time': formattedDateTime,
              };

              Navigator.pop(context);

              final authProvider = Provider.of<AuthProvider>(
                context,
                listen: false,
              );
              final eventProvider = Provider.of<EventProvider>(
                context,
                listen: false,
              );

              final bool success = await eventProvider.createEvent(
                data,
                token: authProvider.token,
              );

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? "Événement créé avec succès !"
                          : "Erreur lors de l'enregistrement de l'événement.",
                    ),
                    backgroundColor: success ? const Color(0xFF1E5235) : const Color(0xFF6B1D2F),
                  ),
                );
              }
            }
          },
          child: const Text(
            'Créer',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }
}