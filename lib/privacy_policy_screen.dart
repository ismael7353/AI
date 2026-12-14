import 'package:flutter/material.dart';

/// Écran Politique de Confidentialité — requis par Google Play Store.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Politique de Confidentialité'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Politique de Confidentialité',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6658F5),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Dernière mise à jour : 14 décembre 2026',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            _buildSection(
              '1. Responsable du traitement',
              "AutoReply AI (ci-après « l'Application ») est éditée à titre personnel. "
              'L’Application ne collecte aucune donnée personnelle vous concernant '
              'en dehors de votre appareil.',
            ),
            _buildSection(
              '2. Données collectées',
              'L’Application fonctionne localement sur votre téléphone. '
              'Les seules données traitées sont :\n'
              '• Les noms et numéros de contacts que vous autorisez à répondre,\n'
              '• Les contenus de messages uniquement pour les contacts que vous avez sélectionnés, '
              'stockés localement,\n'
              '• Votre clé API IA (OpenAI, Gemini ou OpenRouter), stockée de manière sécurisée '
              'dans l’Android Keystore, jamais transmise à un tiers.',
            ),
            _buildSection(
              '3. Supabase — Mémoire des conversations (optionnel)',
              'Si vous activez la mémoire des conversations, les messages des contacts '
              'sélectionnés sont envoyés à votre propre projet Supabase. '
              'Vous devez configurer vous-même l’URL et la clé publique Supabase. '
              'AutoReply AI n’a pas accès à votre base de données Supabase. '
              'Les messages sont automatiquement supprimés après 30 jours.',
            ),
            _buildSection(
              '4. Utilisation de l’IA',
              'Les messages sont envoyés au fournisseur IA que vous avez choisi '
              '(OpenAI, Gemini ou OpenRouter) uniquement pour générer des réponses. '
              'Chaque fournisseur applique ses propres conditions de confidentialité. '
              'L’Application n’utilise l’IA que lorsque c’est nécessaire, pour économiser vos tokens.',
            ),
            _buildSection(
              '5. Partage des données',
              'Aucune donnée personnelle n’est partagée, vendue ou transmise à des tiers. '
              'Les clés API et les messages restent sur votre appareil ou sur votre propre projet Supabase.',
            ),
            _buildSection(
              '6. Sécurité',
              'Les clés API sont chiffrées avec Android Keystore. '
              'L’Application ne stocke pas vos mots de passe Supabase en clair.',
            ),
            _buildSection(
              '7. Vos droits',
              'Vous pouvez à tout moment :\n'
              '• Désactiver les réponses automatiques,\n'
              '• Supprimer les données locales (paramètres de l’Application),\n'
              '• Révoquer l’accès aux notifications dans les réglages Android,\n'
              '• Désconnecter Supabase depuis l’Application.',
            ),
            _buildSection(
              '8. Enfants',
              "L'Application n’est pas destinée aux enfants de moins de 13 ans.",
            ),
            _buildSection(
              '9. Modifications',
              'Cette politique peut être mise à jour. La dernière version est disponible dans l’Application.',
            ),
            const SizedBox(height: 24),
            const Text(
              'Contact',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pour toute question sur cette politique, contactez-nous depuis l’Application '
              'ou par e-mail à l’adresse indiquée sur le Google Play Store.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF6658F5),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          content,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}