import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:flutter/foundation.dart';

import 'premium_service.dart';

/// Écran d'abonnement Premium avec paiement Google Play Billing
/// et préparation pour paiement mobile money (Mola, Airtel Money, Orange Money).
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final PremiumService _premium = PremiumService.instance;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _premium.init();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Passer Premium'),
        centerTitle: true,
      ),
      body: AnimatedBuilder(
        animation: _premium,
        builder: (context, child) {
          if (_premium.isLoading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (_premium.isPremium) {
            return _buildPremiumActive();
          }

          return _buildSubscriptionOffers();
        },
      ),
    );
  }

  Widget _buildPremiumActive() {
    final expiry = _premium.expiryDate;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.workspace_premium,
            size: 80,
            color: Colors.amber,
          ),
          const SizedBox(height: 20),
          const Text(
            'Vous êtes Premium !',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            expiry != null
                ? 'Abonnement actif jusqu\'au ${_formatDate(expiry)}'
                : 'Abonnement actif',
            style: const TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 30),
          const Text(
            'Fonctionnalités déverrouillées :',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 15),
          ..._buildFeatureList(),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton(
              onPressed: () {
                _premium.downgradeFree();
              },
              child: const Text('Repasser en gratuit'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionOffers() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.card_membership,
            size: 80,
            color: Color(0xFF6658F5),
          ),
          const SizedBox(height: 20),
          const Text(
            'Passez en Premium',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          const Text(
            'Débloquez toutes les fonctionnalités sans limite.',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 30),
          ..._buildOfferCards(),
          const SizedBox(height: 30),
          const Divider(),
          const SizedBox(height: 20),
          const Text(
            'Paiement par Mobile Money (bientôt disponible)',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 15),
          const Text(
            'Mola, Airtel Money et Orange Money arrivent bientôt pour payer '
            'directement depuis Madagascar sans carte bancaire.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _loading ? null : _requestMobileMoneyAccess,
              icon: const Icon(Icons.phone_android),
              label: const Text('Être alerté quand Mobile Money est disponible'),
            ),
          ),
        ],
      ),
    );
  }

  
List<Widget> _buildOfferCards() {
  final monthly = _premium.products.where(
    (p) => p.id == PremiumService.premiumMonthlyId,
  );

  final yearly = _premium.products.where(
    (p) => p.id == PremiumService.premiumYearlyId,
  );

  final monthlyProduct = monthly.isEmpty ? null : monthly.first;
  final yearlyProduct = yearly.isEmpty ? null : yearly.first;

  return [
    _buildOfferCard(
      title: 'Premium 1 mois',
      subtitle: 'Renouvelable chaque mois',
      price: monthlyProduct?.price ?? '5 000 MGA',
      isPopular: false,
      onTap: monthlyProduct == null
          ? () => _showProductUnavailable()
          : () => _subscribe(monthlyProduct),
    ),
    const SizedBox(height: 16),
    _buildOfferCard(
      title: 'Premium 1 an',
      subtitle: 'Meilleur rapport qualité-prix',
      price: yearlyProduct?.price ?? '50 000 MGA',
      isPopular: true,
      onTap: yearlyProduct == null
          ? () => _showProductUnavailable()
          : () => _subscribe(yearlyProduct),
    ),
  ];
}

void _showProductUnavailable() {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Ce produit est momentanément indisponible sur Google Play.',
      ),
    ),
  );
}


  Widget _buildOfferCard({
    required String title,
    required String subtitle,
    required String price,
    required bool isPopular,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isPopular ? const Color(0xFF6658F5) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPopular ? const Color(0xFF6658F5) : Colors.grey.shade300,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (isPopular)
                  const Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      'POPULAIRE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isPopular ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: isPopular ? Colors.white70 : Colors.grey,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  price,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isPopular ? Colors.amber : const Color(0xFF6658F5),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isPopular ? 'Économisez 2 mois' : 'Sans engagement',
                  style: TextStyle(
                    fontSize: 12,
                    color: isPopular ? Colors.amber : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFeatureList() {
    final features = [
      'Réponses automatiques illimitées par jour',
      'Nombre illimité de contacts autorisés',
      'Mémoire des conversations (Supabase)',
      'Réponses à partir de captures d\'écran',
      'Plages horaires de réponse programmées',
      'Profils de contact personnalisés',
      'Sans publicité',
    ];
    return features.map(
      (f) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                f,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    ).toList();
  }

  
Future<void> _subscribe(ProductDetails product) async {
  setState(() => _loading = true);

  try {
    await _premium.buyPremium(
      yearly: product.id == PremiumService.premiumYearlyId,
    );

    if (mounted && _premium.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_premium.error!),
          backgroundColor: Colors.red,
        ),
      );
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l’achat : $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() => _loading = false);
    }
  }
}


  Future<void> _requestMobileMoneyAccess() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vous serez notifié dès que Mola, Airtel Money et Orange Money seront disponibles.',
          ),
          backgroundColor: Color(0xFF6658F5),
        ),
      );
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}