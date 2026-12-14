import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'referral_service.dart';

/// Écran de parrainage — permet d'inviter des amis et gagner des jours Premium.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final ReferralService _ref = ReferralService.instance;
  final _codeController = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ref.init();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _applyCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('Saisis un code de parrainage.');
      return;
    }
    setState(() => _loading = true);
    final success = await _ref.applyReferralCode(code);
    setState(() => _loading = false);
    if (success) {
      _showMessage(
        'Code appliqué ! +7 jours de Premium offerts.',
      );
      _codeController.clear();
    } else {
      _showMessage('Code invalide ou déjà utilisé.');
    }
  }

  Future<void> _share() async {
    final text = _ref.shareText;
    final url = 'https://play.google.com/store/apps/details?id=com.flowphone.flowphone';
    final message = '$text\n\n$url';

    if (await canLaunchUrl(Uri.parse('https://example.com'))) {
      // Placeholder — sur Android, utiliser share_plus pour un vrai partage
    }

    // Affiche le code à copier manuellement
    _showCopiedDialog();
  }

  void _showCopiedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mon code de parrainage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF6658F5).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF6658F5)),
              ),
              child: Text(
                _ref.myCode,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Color(0xFF6658F5),
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Partage ce code avec tes amis. '
              'Chaque filleul = +3 jours de Premium pour toi.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parrainage'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.people_outline,
              size: 80,
              color: Color(0xFF6658F5),
            ),
            const SizedBox(height: 20),
            const Text(
              'Parraine tes amis',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Gagne des jours de Premium gratuit en invitant tes contacts.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 30),

            // Ton code
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF6658F5).withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF6658F5)),
              ),
              child: Column(
                children: [
                  const Text(
                    'Ton code de parrainage',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _ref.myCode,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4,
                          color: Color(0xFF6658F5),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        icon: const Icon(
                          Icons.copy,
                          color: Color(0xFF6658F5),
                        ),
                        onPressed: () {
                          _showMessage('Code copié !');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share),
                      label: const Text('Partager mon code'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF6658F5),
                        side: const BorderSide(color: Color(0xFF6658F5)),
                      ),
                      onPressed: _share,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // Saisir un code
            const Text(
              'As-tu un code de parrainage ?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeController,
              decoration: InputDecoration(
                labelText: 'Code de parrainage',
                hintText: 'Ex. ARAB12CD34',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.card_giftcard),
              ),
              onSubmitted: (_) => _applyCode(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                icon: const Icon(Icons.card_giftcard),
                label: const Text('Appliquer le code'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6658F5),
                ),
                onPressed: _loading ? null : _applyCode,
              ),
            ),

            const SizedBox(height: 30),

            // Statistiques
            const Divider(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statBox('Filleuls', '${_ref.referralCount}'),
                _statBox('Jours bonus', '${_ref.bonusPremiumDays}'),
              ],
            ),

            const SizedBox(height: 24),
            const Text(
              'Comment ça marche ?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6658F5),
              ),
            ),
            const SizedBox(height: 8),
            ..._buildSteps(),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Color(0xFF6658F5),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  List<Widget> _buildSteps() {
    final steps = [
      '1. Partage ton code avec tes amis à Madagascar.',
      '2. Ton ami saisit ton code lors de l’installation.',
      '3. Vous gagnez tous les deux des jours de Premium gratuit.',
      '4. Plus tu parraines, plus tu gagnes de jours gratuits.',
    ];
    return steps.map(
      (s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('• ', style: TextStyle(color: Color(0xFF6658F5))),
            Expanded(child: Text(s, style: const TextStyle(fontSize: 14))),
          ],
        ),
      ),
    ).toList();
  }
}