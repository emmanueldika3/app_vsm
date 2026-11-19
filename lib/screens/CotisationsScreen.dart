import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vsm_app/provider/auth_provider.dart';
import 'package:vsm_app/services/TreasuryService.dart';

class CotisationsScreen extends StatefulWidget {
  const CotisationsScreen({super.key});

  @override
  State<CotisationsScreen> createState() => _CotisationsScreenState();
}

class _CotisationsScreenState extends State<CotisationsScreen> {
  static const Color greenPrimary = Color(0xFF1E5235);
  static const Color goldAccent = Color(0xFFD4AF37);
  static const Color bordeauxRed = Color(0xFF6B1D2F);

  bool _isLoading = true;
  String? _errorMessage;
  String _seasonName = 'Saison en cours';
  List<dynamic> _membresList = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final String? token = authProvider.token;

      if (token == null || token.isEmpty) {
        throw Exception("Token d'authentification manquant.");
      }

      final treasuryService = TreasuryService(token: token);
      final response = await treasuryService.getAllMembersAnnualStatus();

      setState(() {
        _seasonName = response['season']?.toString() ?? 'Saison en cours';
        _membresList = response['data'] ?? [];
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
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Cotisations Annuelles',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: greenPrimary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: greenPrimary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: bordeauxRed),
              const SizedBox(height: 12),
              Text(
                "Erreur : $_errorMessage",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: bordeauxRed,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: greenPrimary),
                onPressed: _loadData,
                child: const Text(
                  'Réessayer',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_membresList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.info_outline, size: 48, color: Colors.orange),
            const SizedBox(height: 12),
            const Text(
              "Aucun membre trouvé dans la base.",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: greenPrimary),
              onPressed: _loadData,
              child: const Text(
                'Actualiser',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: greenPrimary,
      child: ListView.builder(
        padding: const EdgeInsets.all(12.0),
        itemCount: _membresList.length,
        itemBuilder: (context, index) {
          final m = _membresList[index];
          final memberName = m['member_name']?.toString() ?? 'Membre';
          final annualFee = m['annual_fee'] ?? {};

          final double paidVal = (annualFee['paid'] ?? 0).toDouble();
          final double expectedVal = (annualFee['expected'] ?? 0).toDouble();
          final double remainingVal = (annualFee['remaining'] ?? 0).toDouble();
          final String status = annualFee['status']?.toString() ?? 'Partiel';
          final List transactions = annualFee['transactions'] ?? [];

          final bool isSold = status == 'Soldé' || paidVal >= expectedVal;

          // Initiales sécurisées
          String initials = 'VS';
          if (memberName.trim().isNotEmpty) {
            final parts = memberName.trim().split(' ');
            if (parts.length >= 2 &&
                parts[0].isNotEmpty &&
                parts[1].isNotEmpty) {
              initials = '${parts[0][0]}${parts[1][0]}'.toUpperCase();
            } else {
              initials = memberName
                  .trim()
                  .substring(0, memberName.trim().length >= 2 ? 2 : 1)
                  .toUpperCase();
            }
          }

          return Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: goldAccent.withOpacity(0.4)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                _showAnnualDetailsModal(
                  context,
                  memberName,
                  paidVal,
                  expectedVal,
                  remainingVal,
                  status,
                  transactions,
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: greenPrimary.withOpacity(0.15),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          color: greenPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            memberName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            "Cotisation Annuelle",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "${expectedVal.toStringAsFixed(0)} FCFA",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isSold ? greenPrimary : Colors.orange.shade800)
                                    .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isSold
                                ? "Soldé"
                                : "${paidVal.toStringAsFixed(0)} FCFA Versés",
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isSold
                                  ? greenPrimary
                                  : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAnnualDetailsModal(
    BuildContext context,
    String memberName,
    double paid,
    double expected,
    double remaining,
    String status,
    List transactions,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20.0),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      "Cotisation Annuelle - $memberName",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: greenPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                "Saison : $_seasonName",
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 12),
              _modalDetailRow(
                "Objectif Annuel",
                "${expected.toStringAsFixed(0)} FCFA",
              ),
              _modalDetailRow(
                "Montant Versé",
                "${paid.toStringAsFixed(0)} FCFA",
              ),
              _modalDetailRow(
                "Reste à Payer",
                "${remaining.toStringAsFixed(0)} FCFA",
              ),
              _modalDetailRow("Situation", status),
              const SizedBox(height: 16),
              const Text(
                "Historique des versements (Annuel) :",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: greenPrimary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: transactions.isEmpty
                    ? const Center(
                        child: Text("Aucune transaction annuelle enregistrée."),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: transactions.length,
                        itemBuilder: (context, index) {
                          final tx = transactions[index];
                          return Card(
                            elevation: 0,
                            color: Colors.grey.shade50,
                            margin: const EdgeInsets.only(bottom: 6),
                            child: ListTile(
                              dense: true,
                              title: Text(
                                "Montant : ${tx['amount'] ?? 0} FCFA",
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                "Statut : ${tx['status'] ?? 'Validé'}",
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: greenPrimary,
                    foregroundColor: Colors.white,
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

  Widget _modalDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
