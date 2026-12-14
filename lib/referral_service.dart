import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Système de parrainage pour gagner des utilisateurs à Madagascar.
/// Chaque utilisateur a un code de parrainage unique.
/// Quand un nouvel utilisateur s'inscrit avec ce code, les deux gagnent
/// des jours de Premium gratuits.
class ReferralService {
  ReferralService._();

  static final ReferralService instance = ReferralService._();

  // Clés de stockage
  static const String _myCodeKey = 'referral.my_code';
  static const String _referredByKey = 'referral.referred_by';
  static const String _referralCountKey = 'referral.count';
  static const String _premiumDaysKey = 'referral.premium_days';
  static const String _usedCodesKey = 'referral.used_codes';

  String? _myCode;
  String? _referredBy;
  int _referralCount = 0;
  int _bonusPremiumDays = 0;
  List<String> _usedCodes = [];

  String get myCode => _myCode ?? '';
  String? get referredBy => _referredBy;
  int get referralCount => _referralCount;
  int get bonusPremiumDays => _bonusPremiumDays;
  List<String> get usedCodes => _usedCodes;

  /// Génère ou récupère le code de parrainage de l'utilisateur.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _myCode = prefs.getString(_myCodeKey);
    if (_myCode == null || _myCode!.isEmpty) {
      _myCode = _generateCode();
      await prefs.setString(_myCodeKey, _myCode!);
    }
    _referredBy = prefs.getString(_referredByKey);
    _referralCount = prefs.getInt(_referralCountKey) ?? 0;
    _bonusPremiumDays = prefs.getInt(_premiumDaysKey) ?? 0;
    final used = prefs.getStringList(_usedCodesKey) ?? [];
    _usedCodes = used.cast<String>();
  }

  /// Génère un code alphanumérique de 8 caractères.
  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final code = List.generate(
      8,
      (_) => chars[DateTime.now().millisecond % chars.length],
    ).join();
    return 'AR${code}'; // AR = Ariary / Madagascar
  }

  /// Applique un code de parrainage lors de la première ouverture.
  /// Retourne true si le code est valide et appliqué.
  Future<bool> applyReferralCode(String code) async {
    final cleaned = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();

    // Ne peut pas s'appliquer soi-même
    if (cleaned == _myCode) return false;

    // Déjà utilisé par cet utilisateur
    if (_usedCodes.contains(cleaned)) return false;

    // Valide le format (8 caractères après AR)
    if (!RegExp(r'^AR[A-Z0-9]{8}$').hasMatch(cleaned)) return false;

    _referredBy = cleaned;
    _usedCodes.add(cleaned);

    // Donne 7 jours de bonus Premium au nouveau filleul
    _bonusPremiumDays += 7;

    await prefs.setString(_referredByKey, cleaned);
    await prefs.setStringList(_usedCodesKey, _usedCodes);
    await prefs.setInt(_premiumDaysKey, _bonusPremiumDays);

    // Notifie le parrain (compteur + 1)
    await _incrementReferral(cleaned);

    return true;
  }

  /// Incrémente le compteur de parrainage du parrain et lui donne des jours bonus.
  Future<void> _incrementReferral(String sponsorCode) async {
    final prefs = await SharedPreferences.getInstance();
    // Stocke le nombre de filleuls par code (clé dynamique)
    final key = '_referral_sponsor_$sponsorCode';
    final current = prefs.getInt(key) ?? 0;
    await prefs.setInt(key, current + 1);

    // Le parrain gagne 3 jours de Premium par filleul
    final sponsorBonusKey = '_referral_bonus_$sponsorCode';
    final sponsorBonus = prefs.getInt(sponsorBonusKey) ?? 0;
    await prefs.setInt(sponsorBonusKey, sponsorBonus + 3);
  }

  /// Récupère les jours bonus Premium accumulés par l'utilisateur connecté.
  Future<int> getMyBonusDays() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_premiumDaysKey) ?? 0;
  }

  /// Ajoute des jours bonus après un parrainage réussi.
  Future<void> addBonusDays(int days) async {
    _bonusPremiumDays += days;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_premiumDaysKey, _bonusPremiumDays);
  }

  /// Texte de partage pour inviter des amis.
  String get shareText {
    return '''
🤖 Découvre AutoReply AI — Réponses automatiques IA

Utilise mon code de parrainage : $_myCode
et gagne 7 jours de Premium gratuit !

Je gagne aussi 3 jours par ami parrainé.

Télécharge l'app et réponds automatiquement à tes contacts.
''';
  }
}