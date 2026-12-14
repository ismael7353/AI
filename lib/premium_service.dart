import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Niveaux d'abonnement disponibles.
enum PremiumTier {
  free,
  premium,
}

/// Détails d'un produit d'abonnement (Google Play Billing).
class PremiumProduct {
  const PremiumProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    required this.tier,
  });

  final String id;
  final String title;
  final String description;
  final String price;
  final String currency;
  final PremiumTier tier;

  @override
  String toString() => '$title ($price $currency)';
}

/// Service central pour le mode Premium et la monétisation.
class PremiumService extends ChangeNotifier {
  PremiumService._();

  static final PremiumService instance = PremiumService._();

  final InAppPurchase _iap = InAppPurchase.instance;

  PremiumTier _tier = PremiumTier.free;
  DateTime? _expiryDate;
  DateTime? _trialStartDate;
  bool _isLoading = false;
  String? _error;
  List<ProductDetails> _products = [];
  bool _purchaseAvailable = false;

  // IDs des produits Google Play (à configurer dans la Console Google Play).
  static const String _premiumMonthlyId = 'premium_monthly_mga';
  static const String _premiumYearlyId = 'premium_yearly_mga';

  PremiumTier get tier => _tier;
  DateTime? get expiryDate => _expiryDate;
  bool get isPremium => _tier == PremiumTier.premium &&
      (_expiryDate == null || _expiryDate!.isAfter(DateTime.now()));

  /// Période d'essai gratuit de 3 jours (une seule fois par appareil).
  bool get isTrialActive {
    if (_trialStartDate == null) return false;
    if (isPremium) return false; // déjà abonné
    final now = DateTime.now();
    return now.difference(_trialStartDate!).inDays < 3;
  }

  /// Jours restants dans l'essai (0 à 3).
  int get daysRemainingInTrial {
    if (!isTrialActive) return 0;
    final now = DateTime.now();
    final elapsed = now.difference(_trialStartDate!).inDays;
    return (3 - elapsed).clamp(0, 3);
  }

  /// Démarre l'essai de 3 jours si jamais utilisé.
  Future<void> startTrial() async {
    if (_trialStartDate != null) return; // déjà utilisé
    final now = DateTime.now();
    _trialStartDate = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('premium.trialStart', now.toIso8601String());
    notifyListeners();
  }

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<ProductDetails> get products => _products;
  bool get purchaseAvailable => _purchaseAvailable;

  /// Limites du plan Gratuit.
  static const int freeDailyRepliesLimit = 10;
  static const int freeMaxContacts = 3;
  static const bool freeConversationMemory = false;
  static const bool freeScreenshotReply = false;
  static const bool freeScheduling = false;
  static const bool freeCustomProfiles = false;

  /// Le plan Premium débloque tout sans limite.
  static const int premiumDailyRepliesLimit = -1; // illimité
  static const int premiumMaxContacts = -1;
  static const bool premiumConversationMemory = true;
  static const bool premiumScreenshotReply = true;
  static const bool premiumScheduling = true;
  static const bool premiumCustomProfiles = true;

  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    try {
      _purchaseAvailable = await _iap.isAvailable();

      final productIds = <String>{_premiumMonthlyId, _premiumYearlyId};
      final ProductDetailsResponse response = await _iap.queryProductDetails(
        productIds,
      );
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint('Produits non trouvés : ${response.notFoundIDs}');
      }
      _products = response.productDetails;

      await _restoreSubscription();

      // Démarre l'essai de 3 jours automatiquement à la première ouverture
      if (!isPremium && _trialStartDate == null) {
        await startTrial();
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Restaure l'abonnement depuis SharedPreferences (et vérifie l'expiration).
  Future<void> _restoreSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('premium.tier');
    final expiry = prefs.getString('premium.expiryDate');
    final trialStart = prefs.getString('premium.trialStart');

    if (saved != null) {
      _tier = saved == 'premium' ? PremiumTier.premium : PremiumTier.free;
    }
    if (expiry != null) {
      _expiryDate = DateTime.tryParse(expiry);
    }
    if (trialStart != null) {
      _trialStartDate = DateTime.tryParse(trialStart);
    }

    // Si l'abonnement premium a expiré, repasser en gratuit.
    if (_tier == PremiumTier.premium &&
        _expiryDate != null &&
        _expiryDate!.isBefore(DateTime.now())) {
      _tier = PremiumTier.free;
      _expiryDate = null;
      await prefs.remove('premium.tier');
      await prefs.remove('premium.expiryDate');
    }

    notifyListeners();
  }

  /// Lance l'achat d'un abonnement premium via Google Play Billing.
  Future<void> buyPremium({required bool yearly}) async {
    if (!_purchaseAvailable) {
      _error = 'Les achats in-app ne sont pas disponibles sur cet appareil.';
      notifyListeners();
      return;
    }

    // Utilisation des IDs en dur au lieu d'essayer d'accéder aux getters ProductDetails
    // qui ont changé dans la version 3.3.2 de in_app_purchase
    final product = yearly
        ? ProductDetails(
            id: _premiumYearlyId,
            title: 'Premium 1 an',
            description: 'Abonnement annuel',
            price: '50000',
          )
        : ProductDetails(
            id: _premiumMonthlyId,
            title: 'Premium 1 mois',
            description: 'Abonnement mensuel',
            price: '5000',
          );

    final purchaseParam = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    // Note : pour un vrai abonnement renouvelable, utiliser buyNonConsumable
    // et écouter purchaseUpdated via _iap.purchaseStream.
  }

  /// Active manuellement le premium (après paiement externe Mola/Airtel/Orange).
  Future<void> activatePremium({
    required int months,
  }) async {
    _tier = PremiumTier.premium;
    _expiryDate = DateTime.now().add(Duration(days: 30 * months));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('premium.tier', 'premium');
    await prefs.setString(
      'premium.expiryDate',
      _expiryDate!.toIso8601String(),
    );

    _error = null;
    notifyListeners();
  }

  /// Repasse en plan gratuit.
  Future<void> downgradeFree() async {
    _tier = PremiumTier.free;
    _expiryDate = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('premium.tier');
    await prefs.remove('premium.expiryDate');
    notifyListeners();
  }

  /// Vérifie si une fonctionnalité premium est accessible (inclut l'essai).
  bool canUseFeature(Feature feature) {
    if (isTrialActive) return true;
    switch (feature) {
      case Feature.dailyRepliesUnlimited:
        return isPremium;
      case Feature.maxContacts:
        return isPremium;
      case Feature.conversationMemory:
        return isPremium;
      case Feature.screenshotReply:
        return isPremium;
      case Feature.scheduling:
        return isPremium;
      case Feature.customProfiles:
        return isPremium;
      case Feature.adFree:
        return isPremium;
    }
  }

  /// Retourne la limite quotidienne de réponses selon le plan.
  int get dailyRepliesLimit => isPremium
      ? premiumDailyRepliesLimit
      : freeDailyRepliesLimit;

  /// Retourne le nombre max de contacts autorisés.
  int get maxContacts => isPremium ? premiumMaxContacts : freeMaxContacts;
}

/// Fonctionnalités verrouillables par le premium.
enum Feature {
  dailyRepliesUnlimited,
  maxContacts,
  conversationMemory,
  screenshotReply,
  scheduling,
  customProfiles,
  adFree,
}