import 'package:flutter/material.dart';
import 'package:vsm_app/services/TreasuryService.dart';

class MemberFinancialSummaryCard extends StatefulWidget {
  final String token; // Token Sanctum de l'utilisateur

  const MemberFinancialSummaryCard({super.key, required this.token});

  @override
  State<MemberFinancialSummaryCard> createState() =>
      _MemberFinancialSummaryCardState();
}

class _MemberFinancialSummaryCardState
    extends State<MemberFinancialSummaryCard> {
  static const Color greenPrimary = Color(0xFF1E5235);

  late final TreasuryService _treasuryService;

  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _financialData;
  String _seasonName = 'Saison en cours';
  String _memberName = '';

  // Montants fixes provenant de la table Season
  double _adhesionFee = 0.0;
  double _renewalFee = 0.0;
  double _annualFee = 0.0;

  @override
  void initState() {
    super.initState();
    _treasuryService = TreasuryService(token: widget.token);
    _fetchMyFinancialSummary();
  }

  // Conversion sécurisée en double pour éviter les erreurs de type et le bug dartx
  double _safeDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? 0.0;
    return 0.0;
  }

  Future<void> _fetchMyFinancialSummary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _treasuryService.getMyFinancialSummary();

      setState(() {
        _seasonName = response['season']?.toString() ?? 'Saison en cours';
        _adhesionFee = _safeDouble(response['adhesion_fee']);
        _renewalFee = _safeDouble(response['renewal_fee']);
        _annualFee = _safeDouble(response['annual_fee']);

        _financialData = response['data'];
        _memberName = _financialData?['member_name'] ?? '';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const CircularProgressIndicator(color: greenPrimary),
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 32),
            const SizedBox(height: 8),
            const Text(
              'Erreur de chargement',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 4),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _fetchMyFinancialSummary,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    final globalStatus = _financialData?['global_status'] ?? 'Incomplet';
    final isUpToDate = globalStatus == 'En Règle';

    // 1. Données Adhésion (Objectif fixe venant de la table Season)
    final adhesion = _financialData?['adhesion'] ?? {};
    final adhesionExpectedVal = _adhesionFee > 0 ? _adhesionFee : _safeDouble(adhesion['expected']);
    final adhesionPaidVal = _safeDouble(adhesion['paid']);
    final adhesionRemainingVal = (adhesionExpectedVal - adhesionPaidVal).clamp(0.0, double.infinity);

    final adhesionExpected = '${adhesionExpectedVal.round()} FCFA';
    final adhesionPaidFormatted = '${adhesionPaidVal.round()} FCFA';
    final adhesionRemaining = '${adhesionRemainingVal.round()} FCFA';
    
    String adhesionStatus = 'Impayé';
    if (adhesionRemainingVal <= 0 && adhesionExpectedVal > 0) {
      adhesionStatus = 'Payé';
    } else if (adhesionPaidVal > 0) {
      adhesionStatus = 'Partiel';
    }

    // 2. Données Cotisation Annuelle (Objectif fixe venant de la table Season)
    final annualFeeData = _financialData?['annual_fee'] ?? {};
    final annualExpectedVal = _annualFee > 0 ? _annualFee : _safeDouble(annualFeeData['expected']);
    final annualPaidVal = _safeDouble(annualFeeData['paid']);
    final annualRemainingVal = (annualExpectedVal - annualPaidVal).clamp(0.0, double.infinity);

    final annualExpected = '${annualExpectedVal.round()} FCFA';
    final annualPaidFormatted = '${annualPaidVal.round()} FCFA';
    final annualRemaining = '${annualRemainingVal.round()} FCFA';
    
    String annualStatus = 'Impayé';
    if (annualRemainingVal <= 0 && annualExpectedVal > 0) {
      annualStatus = 'Soldé';
    } else if (annualPaidVal > 0) {
      annualStatus = 'Partiel';
    }

    // 3. Données Participations & Événements
    final eventsParticipation = _financialData?['events_participation'] ?? {};
    final eventTotalPaidVal = _safeDouble(eventsParticipation['total_paid']);
    final eventTotalPaid = '${eventTotalPaidVal.round()} FCFA';
    final List<dynamic> eventRecapList = eventsParticipation['recap'] ?? [];

    final StringBuffer eventsDetailsBuffer = StringBuffer();
    eventsDetailsBuffer.writeln("Cumul total versé : $eventTotalPaid\n");

    if (eventRecapList.isEmpty) {
      eventsDetailsBuffer.write(
        "Aucune participation aux événements ou caisses spéciales enregistrée pour cette saison.",
      );
    } else {
      eventsDetailsBuffer.writeln("Détail des versements :");
      for (final item in eventRecapList) {
        final title = item['title'] ?? 'Événement';
        final amount = _safeDouble(item['amount_paid']).round().toString();
        final date = item['date'] != null ? ' (${item['date']})' : '';
        eventsDetailsBuffer.writeln("• $title$date : $amount FCFA");
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête avec la saison et les montants globaux
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "État Financier Global",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: greenPrimary,
                      ),
                    ),
                    if (_memberName.isNotEmpty)
                      Text(
                        _memberName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black54,
                        ),
                      ),
                    Text(
                      _seasonName,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Adhésion : ${_adhesionFee.round()} FCFA | Réinscription : ${_renewalFee.round()} FCFA | Annuelle : ${_annualFee.round()} FCFA",
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (isUpToDate ? Colors.green : Colors.orange)
                      .withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  globalStatus,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isUpToDate ? Colors.green : Colors.orange.shade800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. Droit d'Adhésion / Réinscription
          _buildSectionHeader("1. Droit d'Adhésion / Réinscription"),
          const SizedBox(height: 8),
          _buildClickableStatusRow(
            context,
            title: "Frais d'Adhésion",
            amount: adhesionExpected,
            status: adhesionStatus,
            statusColor: adhesionRemainingVal <= 0
                ? Colors.green
                : (adhesionPaidVal > 0 ? Colors.orange.shade800 : Colors.red),
            detailsTitle: "Détails de l'Adhésion",
            detailsContent:
                "Montant fixe de la saison : $adhesionExpected\nMontant versé : $adhesionPaidFormatted\nReste à payer : $adhesionRemaining\nStatut : $adhesionStatus",
          ),

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // 2. Cotisation Annuelle & Tranches
          _buildSectionHeader("2. Cotisation Annuelle"),
          const SizedBox(height: 8),
          _buildClickableStatusRow(
            context,
            title: "Objectif Annuel",
            amount: annualExpected,
            status: "$annualPaidFormatted Versés",
            statusColor: greenPrimary,
            detailsTitle: "Détails de la Cotisation Annuelle",
            detailsContent:
                "Objectif fixe de la saison : $annualExpected\nCumul des tranches versées : $annualPaidFormatted",
          ),
          const SizedBox(height: 6),
          _buildClickableStatusRow(
            context,
            title: "Reste à Payer",
            amount: annualRemaining,
            status: annualStatus,
            statusColor: annualRemainingVal == 0
                ? Colors.green
                : Colors.orange.shade800,
            detailsTitle: "État du Solde Annuel",
            detailsContent:
                "Reste dû pour solder l'exercice : $annualRemaining\nÉtat : $annualStatus",
          ),

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // 3. Section Événements / Participations
          _buildSectionHeader("3. Participations & Événements"),
          const SizedBox(height: 8),
          _buildClickableStatusRow(
            context,
            title: "Caisses Spéciales & Matchs",
            amount: eventTotalPaid,
            status:
                "${eventRecapList.length} ${eventRecapList.length > 1 ? 'versés' : 'versé'}",
            statusColor: eventTotalPaidVal > 0
                ? Colors.blue.shade700
                : Colors.grey.shade600,
            detailsTitle: "Récapitulatif des Participations",
            detailsContent: eventsDetailsBuffer.toString().trim(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildClickableStatusRow(
    BuildContext context, {
    required String title,
    required String amount,
    required String status,
    required Color statusColor,
    required String detailsTitle,
    required String detailsContent,
  }) {
    return InkWell(
      onTap: () {
        _showDetailsModal(context, detailsTitle, detailsContent);
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                Text(
                  amount,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailsModal(BuildContext context, String title, String content) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: greenPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.4,
                ),
                child: SingleChildScrollView(
                  child: Text(
                    content,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: greenPrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Fermer"),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}