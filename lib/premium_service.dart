
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PremiumTier {
  free,
  premium,
}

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

  // Identifiants publics accessibles depuis premium_screen.dart.
  static const String premiumMonthlyId = 'premium_monthly_mga';
  static const String premiumYearlyId = 'premium_yearly_mga';

  PremiumTier get tier => _tier;
  DateTime? get expiryDate => _expiryDate;

  bool get isPremium =>
      _tier == PremiumTier.premium &&
      (_expiryDate == null || _expiryDate!.isAfter(DateTime.now()));

  bool get isTrialActive {
    if (_trialStartDate == null || isPremium) return false;

    return DateTime.now().difference(_trialStartDate!).inDays < 3;
  }

  int get daysRemainingInTrial {
    if (!isTrialActive) return 0;

    final elapsed =
        DateTime.now().difference(_trialStartDate!).inDays;

    return (3 - elapsed).clamp(0, 3);
  }

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<ProductDetails> get products => _products;
  bool get purchaseAvailable => _purchaseAvailable;

  static const int freeDailyRepliesLimit = 10;
  static const int freeMaxContacts = 3;

  static const bool freeConversationMemory = false;
  static const bool freeScreenshotReply = false;
  static const bool freeScheduling = false;
  static const bool freeCustomProfiles = false;

  static const int premiumDailyRepliesLimit = -1;
  static const int premiumMaxContacts = -1;

  static const bool premiumConversationMemory = true;
  static const bool premiumScreenshotReply = true;
  static const bool premiumScheduling = true;
  static const bool premiumCustomProfiles = true;

  Future<void> startTrial() async {
    if (_trialStartDate != null) return;

    final now = DateTime.now();
    _trialStartDate = now;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'premium.trialStart',
      now.toIso8601String(),
    );

    notifyListeners();
  }

  Future<void> init() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _restoreSubscription();

      _purchaseAvailable = await _iap.isAvailable();

      if (_purchaseAvailable) {
        final productIds = <String>{
          premiumMonthlyId,
          premiumYearlyId,
        };

        final response = await _iap.queryProductDetails(productIds);

        if (response.error != null) {
          _error = response.error!.message;
        }

        if (response.notFoundIDs.isNotEmpty) {
          debugPrint(
            'Produits non trouvés : ${response.notFoundIDs}',
          );
        }

        _products = response.productDetails;
      }

      if (!isPremium && _trialStartDate == null) {
        await startTrial();
      }
    } catch (e) {
      _error = e.toString();
      debugPrint('Premium initialization error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _restoreSubscription() async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getString('premium.tier');
    final expiry = prefs.getString('premium.expiryDate');
    final trialStart = prefs.getString('premium.trialStart');

    if (saved != null) {
      _tier = saved == 'premium'
          ? PremiumTier.premium
          : PremiumTier.free;
    }

    if (expiry != null) {
      _expiryDate = DateTime.tryParse(expiry);
    }

    if (trialStart != null) {
      _trialStartDate = DateTime.tryParse(trialStart);
    }

    if (_tier == PremiumTier.premium &&
        _expiryDate != null &&
        !_expiryDate!.isAfter(DateTime.now())) {
      _tier = PremiumTier.free;
      _expiryDate = null;

      await prefs.remove('premium.tier');
      await prefs.remove('premium.expiryDate');
    }

    notifyListeners();
  }

  /// Achat avec un véritable produit récupéré depuis Google Play.
  Future<void> buyPremium({required bool yearly}) async {
    _error = null;

    if (!_purchaseAvailable) {
      _error =
          'Les achats in-app ne sont pas disponibles sur cet appareil.';
      notifyListeners();
      return;
    }

    final productId = yearly
        ? premiumYearlyId
        : premiumMonthlyId;

    ProductDetails? product;

    for (final item in _products) {
      if (item.id == productId) {
        product = item;
        break;
      }
    }

    if (product == null) {
      _error =
          'Produit introuvable sur Google Play : $productId';
      notifyListeners();
      return;
    }

    final purchaseParam = PurchaseParam(
      productDetails: product,
    );

    final launched = await _iap.buyNonConsumable(
      purchaseParam: purchaseParam,
    );

    if (!launched) {
      _error = 'Impossible de démarrer le processus d’achat.';
      notifyListeners();
    }
  }

  /// Activation après validation du paiement.
  Future<void> activatePremium({
    required int months,
  }) async {
    if (months <= 0) {
      throw ArgumentError.value(months, 'months');
    }

    _tier = PremiumTier.premium;

    _expiryDate = DateTime.now().add(
      Duration(days: 30 * months),
    );

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('premium.tier', 'premium');

    await prefs.setString(
      'premium.expiryDate',
      _expiryDate!.toIso8601String(),
    );

    _error = null;
    notifyListeners();
  }

  Future<void> downgradeFree() async {
    _tier = PremiumTier.free;
    _expiryDate = null;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('premium.tier');
    await prefs.remove('premium.expiryDate');

    notifyListeners();
  }

  bool canUseFeature(Feature feature) {
    if (isTrialActive) return true;

    switch (feature) {
      case Feature.dailyRepliesUnlimited:
      case Feature.maxContacts:
      case Feature.conversationMemory:
      case Feature.screenshotReply:
      case Feature.scheduling:
      case Feature.customProfiles:
      case Feature.adFree:
        return isPremium;
    }
  }

  int get dailyRepliesLimit =>
      isPremium ? premiumDailyRepliesLimit : freeDailyRepliesLimit;

  int get maxContacts =>
      isPremium ? premiumMaxContacts : freeMaxContacts;
}

enum Feature {
  dailyRepliesUnlimited,
  maxContacts,
  conversationMemory,
  screenshotReply,
  scheduling,
  customProfiles,
  adFree,
}
