# 📱 Intégration Mola / Mobile Money (Madagascar)

## Situation actuelle

Les API Mola (et autres opérateurs mobile money à Madagascar) ne sont pas encore disponibles. Le code actuel prévoit une **intégration future** :

- `premium_service.dart` → méthode `activatePremium(months:)` pour activation manuelle après paiement externe
- `premium_screen.dart` → bouton "Être alerté quand Mobile Money est disponible"

## Quand les API Mola seront disponibles

Voici le plan d'intégration prévu :

### 1. Créer un service Mola

Fichier : `lib/mola_service.dart`

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class MolaService {
  static const String _apiBase = 'https://api.mola.mg/v1'; // URL à confirmer
  final _storage = const FlutterSecureStorage();

  /// Demande de paiement Mobile Money
  Future<MolaPaymentResponse> requestPayment({
    required String phoneNumber,
    required int amountAr, // montant en Ariary
    required String description,
  }) async {
    final apiKey = await _storage.read(key: 'mola.api_key');
    final response = await http.post(
      Uri.parse('$_apiBase/payments/request'),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'phone': phoneNumber,
        'amount': amountAr,
        'currency': 'MGA',
        'description': description,
        'callbackUrl': 'com.flowphone.flowphone://payment-callback',
      }),
    );
    return MolaPaymentResponse.fromJson(jsonDecode(response.body));
  }

  /// Vérifier le statut d'un paiement
  Future<MolaPaymentStatus> checkPayment(String transactionId) async {
    // implémentation à venir
  }
}

class MolaPaymentResponse {
  final String transactionId;
  final String status;
  final String? checkoutUrl;

  MolaPaymentResponse({
    required this.transactionId,
    required this.status,
    this.checkoutUrl,
  });

  factory MolaPaymentResponse.fromJson(Map<String, dynamic> json) {
    return MolaPaymentResponse(
      transactionId: json['transaction_id'] as String,
      status: json['status'] as String,
      checkoutUrl: json['checkout_url'] as String?,
    );
  }
}

class MolaPaymentStatus {
  final String status; // 'pending', 'completed', 'failed'
  final String transactionId;

  MolaPaymentStatus({required this.status, required this.transactionId});
}
```

### 2. Intégrer dans PremiumScreen

Remplacer le bouton "Être alerté" par un vrai flux de paiement :

```dart
Future<void> _payWithMola(ProductDetails product) async {
  final phone = await _askPhoneNumber();
  if (phone == null) return;

  setState(() => _loading = true);
  try {
    final response = await MolaService().requestPayment(
      phoneNumber: phone,
      amountAr: _parsePrice(product.price), // convertir "5 000 MGA" → 5000
      description: 'Abonnement Premium AutoReply AI - ${product.title}',
    );

    // Ouvrir l'URL de checkout Mola si disponible
    if (response.checkoutUrl != null) {
      // utiliser url_launcher pour ouvrir le lien Mola
    }

    // Attendre le callback de paiement (via deep link ou polling)
    await _waitForPayment(response.transactionId);

    if (/* paiement confirmé */) {
      await _premium.activatePremium(months: product.id == yearly ? 12 : 1);
    }
  } catch (e) {
    _showMessage('Erreur Mola : $e');
  } finally {
    setState(() => _loading = false);
  }
}
```

### 3. Deep link pour le callback Mola

Dans `android/app/src/main/AndroidManifest.xml`, ajoutez un intent filter pour recevoir le callback de paiement :

```xml
<intent-filter>
    <action android:name="android.intent.action.VIEW"/>
    <category android:name="android.intent.category.DEFAULT"/>
    <category android:name="android.intent.category.BROWSABLE"/>
    <data android:scheme="com.flowphone.flowphone" android:host="payment-callback"/>
</intent-filter>
```

### 4. Stockage sécurisé de la clé API Mola

Ajoutez à `pubspec.yaml` :
```yaml
flutter_secure_storage: ^9.2.2  # déjà présent
```

La clé API Mola doit être stockée avec `flutter_secure_storage` (Android Keystore), jamais en clair.

---

## 💰 Stratégie de revenus à Madagascar

### Sources de revenus recommandées

| Source | Prix | Fréquence | Margin |
|--------|------|-----------|--------|
| Premium 1 mois (Play Billing) | 5 000 Ar | Mensuel | ~70% (Google prend 30%) |
| Premium 1 an (Play Billing) | 50 000 Ar | Annuel | ~70% |
| Premium via Mola/Airtel/Orange | 5 000 Ar | Mensuel | ~90-95% (pas de commission Google) |
| Fonctionnalités à l'achat unique | 2 000-10 000 Ar | Une fois | ~90-95% |

### Recommandation

1. **Lancez d'abord avec Google Play Billing** (carte bancaire, solde Google Play) pour tester le marché
2. **Ajoutez Mola/Airtel Money dès que les API sont disponibles** pour capter les utilisateurs sans carte bancaire (majorité à Madagascar)
3. **Proposez un prix légèrement plus bas pour le paiement Mobile Money** (pas de commission Google) pour inciter les utilisateurs à passer par ce canal

### Exemple de revenus potentiels

| Utilisateurs | Taux conversion Premium | Prix moyen | Revenu mensuel |
|-------------|------------------------|------------|----------------|
| 1 000 | 5% (50 users) | 5 000 Ar | 250 000 Ar (~50 €) |
| 5 000 | 5% (250 users) | 5 000 Ar | 1 250 000 Ar (~250 €) |
| 10 000 | 8% (800 users) | 5 000 Ar | 4 000 000 Ar (~800 €) |
