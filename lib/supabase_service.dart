import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service Supabase optimisé pour le stockage des conversations.
///
/// Stratégie d'optimisation pour éviter le lag et la consommation de données :
/// 1. **Écriture par batch** : les messages sont mis en file d'attente et envoyés
///    par lots toutes les 30 secondes ou quand le batch atteint 10 messages.
/// 2. **Cache local** : les conversations récentes sont gardées en mémoire pour
///    un affichage instantané sans aller sur le réseau.
/// 3. **Compression** : seuls les 50 derniers messages par contact sont synchronisés.
/// 4. **Suppression automatique** : messages plus vieux que 30 jours.
class SupabaseService {
  SupabaseService._();

  static final SupabaseService instance = SupabaseService._();

  static const String _supabaseTable = 'conversations';
  static const int _maxBatchSize = 10;
  static const Duration _batchInterval = Duration(seconds: 30);
  static const int _maxRecentMessagesPerContact = 50;
  static const int _retentionDays = 30;

  SupabaseClient? _client;
  bool _initialized = false;
  bool _signedIn = false;

  // File d'attente des messages en attente de synchronisation
  final Queue<Map<String, dynamic>> _syncQueue = Queue();
  Timer? _batchTimer;
  bool _isSyncing = false;

  // Cache local des conversations récentes (clé : contactId)
  final Map<String, List<Map<String, dynamic>>> _localCache = {};

  bool get isInitialized => _initialized;
  bool get isSignedIn => _signedIn;
  SupabaseClient? get client => _client;

  /// Initialise Supabase avec l'URL et la clé anonyme.
  Future<bool> init({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    if (_initialized) return true;

    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
        debug: kDebugMode,
      );
      _client = Supabase.instance.client;
      _initialized = true;

      // Démarre le processeur de batch
      _startBatchProcessor();

      // Charge le cache local au démarrage
      await _loadLocalCache();

      return true;
    } catch (e) {
      debugPrint('Supabase init error: $e');
      return false;
    }
  }

  /// Connecte l'utilisateur à Supabase (email/password).
  Future<bool> signIn({
    required String email,
    required String password,
    bool createAccount = false,
  }) async {
    if (_client == null) return false;

    try {
      final response = createAccount
          ? await _client!.auth.signUp(
              email: email,
              password: password,
            )
          : await _client!.auth.signInWithPassword(
              email: email,
              password: password,
            );

      _signedIn = response.user != null;
      return _signedIn;
    } catch (e) {
      debugPrint('Supabase sign in error: $e');
      return false;
    }
  }

  /// Déconnecte l'utilisateur.
  Future<void> signOut() async {
    if (_client == null) return;
    try {
      await _client!.auth.signOut();
    } catch (_) {}
    _signedIn = false;
    _localCache.clear();
    _syncQueue.clear();
    _batchTimer?.cancel();
  }

  /// Vérifie si l'utilisateur est connecté.
  Future<bool> checkAuthState() async {
    if (_client == null) return false;
    try {
      final session = _client!.auth.currentSession;
      _signedIn = session != null;
      return _signedIn;
    } catch (_) {
      _signedIn = false;
      return false;
    }
  }

  /// Démarre le processeur de batch pour envoyer les messages par lots.
  void _startBatchProcessor() {
    _batchTimer = Timer.periodic(_batchInterval, (_) => _flushBatch());
  }

  /// Envoie le batch actuel si assez de messages attendent.
  Future<void> _flushBatch() async {
    if (_isSyncing || _syncQueue.isEmpty || !_signedIn) return;

    _isSyncing = true;
    try {
      final batch = <Map<String, dynamic>>[];
      while (_syncQueue.isNotEmpty && batch.length < _maxBatchSize) {
        batch.add(_syncQueue.removeFirst());
      }

      if (batch.isNotEmpty && _client != null) {
        await _client!.from(_supabaseTable).insert(batch);
      }
    } catch (e) {
      debugPrint('Supabase batch sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  /// Ajoute un message à la file de synchronisation (non bloquant).
  Future<void> queueMessage({
    required String contactId,
    required String contactName,
    required String message,
    required bool isIncoming,
    required DateTime timestamp,
    String? aiResponse,
  }) async {
    if (!_signedIn || _client == null) return;

    final entry = {
      'contact_id': contactId,
      'contact_name': contactName,
      'message': message,
      'is_incoming': isIncoming,
      'ai_response': aiResponse,
      'timestamp': timestamp.toIso8601String(),
      'user_id': _client!.auth.currentUser?.id,
      'synced': false,
    };

    _syncQueue.addLast(entry);
    _localCache.putIfAbsent(contactId, () => []);
    _localCache[contactId]!.add(entry);

    // Garde seulement les messages récents dans le cache
    if (_localCache[contactId]!.length > _maxRecentMessagesPerContact) {
      _localCache[contactId] =
          _localCache[contactId]!.sublist(
            _localCache[contactId]!.length - _maxRecentMessagesPerContact,
          );
    }

    // Force un flush si le batch est plein
    if (_syncQueue.length >= _maxBatchSize) {
      _flushBatch();
    }
  }

  /// Récupère les conversations récentes d'un contact depuis le cache local.
  List<Map<String, dynamic>> getRecentMessages(String contactId,
      {int limit = 20}) {
    final messages = _localCache[contactId] ?? [];
    return messages.reversed.take(limit).toList();
  }

  /// Récupère tous les contacts avec conversations dans le cache local.
  List<String> getCachedContactIds() => _localCache.keys.toList();

  /// Charge le cache local depuis SharedPreferences (démarrage rapide, pas de réseau).
  Future<void> _loadLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheJson = prefs.getString('supabase.local_cache');
      if (cacheJson != null) {
        final decoded = jsonDecode(cacheJson) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is List) {
            _localCache[key] = List<Map<String, dynamic>>.from(value);
          }
        });
      }
    } catch (_) {}
  }

  /// Sauvegarde le cache local dans SharedPreferences (persistance hors ligne).
  Future<void> _persistLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheJson = jsonEncode(_localCache);
      await prefs.setString('supabase.local_cache', cacheJson);
    } catch (_) {}
  }

  /// Nettoie les messages plus vieux que la période de rétention.
  Future<void> cleanupOldMessages() async {
    if (_client == null || !_signedIn) return;

    final cutoff =
        DateTime.now().subtract(Duration(days: _retentionDays))
            .toIso8601String();

    try {
      await _client!
          .from(_supabaseTable)
          .delete()
          .eq('user_id', _client!.auth.currentUser?.id ?? '')
          .lt('timestamp', cutoff);

      // Nettoie aussi le cache local
      final now = DateTime.now();
      _localCache.forEach((contactId, messages) {
        _localCache[contactId] = messages.where((msg) {
          final ts = DateTime.tryParse(msg['timestamp'] ?? '');
          return ts != null &&
              now.difference(ts).inDays < _retentionDays;
        }).toList();
      });
      await _persistLocalCache();
    } catch (e) {
      debugPrint('Supabase cleanup error: $e');
    }
  }

  /// Teste la connexion à Supabase.
  Future<bool> testConnection() async {
    if (_client == null || !_signedIn) return false;
    try {
      await _client!.from(_supabaseTable).select('id').limit(1);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Récupère l'email de l'utilisateur connecté.
  String? get currentUserEmail =>
      _client?.auth.currentUser?.email;

  /// Récupère l'ID de l'utilisateur connecté.
  String? get currentUserId => _client?.auth.currentUser?.id;

  /// Force la vidange du batch (appelée avant fermeture de l'app).
  Future<void> flushNow() async {
    while (_syncQueue.isNotEmpty) {
      await _flushBatch();
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await _persistLocalCache();
  }

  /// Dispose le service (appelé quand l'app se ferme).
  Future<void> dispose() async {
    _batchTimer?.cancel();
    await flushNow();
  }
}

extension QueueExtension<T> on Queue<T> {
  List<T> take(int count) {
    final result = <T>[];
    for (var i = 0; i < count && isNotEmpty; i++) {
      result.add(removeFirst());
    }
    return result;
  }
}