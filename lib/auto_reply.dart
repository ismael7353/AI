import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flowphone/screenshot_reply.dart';
import 'package:flowphone/premium_screen.dart';
import 'package:flowphone/premium_service.dart';
import 'package:flowphone/privacy_policy_screen.dart';
import 'package:flowphone/voice_service.dart';
import 'package:flowphone/battery_service.dart';
import 'package:flowphone/foreground_service.dart';
import 'package:flowphone/referral_screen.dart';
import 'package:flowphone/referral_service.dart';
import 'package:flowphone/supabase_service.dart';
import 'package:url_launcher/url_launcher.dart';

const _channel = MethodChannel('com.flowphone.flowphone/auto_reply');
const _violet = Color(0xFF6658F5);
const _ink = Color(0xFF20203A);
const _muted = Color(0xFF85859A);
const _line = Color(0xFFECECF2);
const _personalityProfiles = [
  'Professionnel',
  'Amical / décontracté',
  'Romantique',
  'Dragueur (flirt léger)',
  'Sarcastique',
  'Service client',
  'Mode occupé',
  'Personnalisé',
];
const _relationships = {
  'friend': 'Ami / amie',
  'family': 'Famille',
  'romantic': 'Relation romantique',
  'work': 'Travail',
  'other': 'Autre',
};
const _genders = {
  'unspecified': 'Non précisé',
  'man': 'Homme',
  'woman': 'Femme',
};

class ReplyWindow {
  const ReplyWindow({
    required this.startMinute,
    required this.endMinute,
    required this.profile,
    this.delaySeconds = 0,
  });

  final int startMinute;
  final int endMinute;
  final String profile;
  final int delaySeconds;

  Map<String, Object?> toJson() => {
    'startMinute': startMinute,
    'endMinute': endMinute,
    'profile': profile,
    'delaySeconds': delaySeconds,
  };

  factory ReplyWindow.fromJson(Map<dynamic, dynamic> json) {
    final savedDelay = ((json['delaySeconds'] as num?)?.toInt() ?? 0)
        .clamp(0, 3600)
        .toInt();
    return ReplyWindow(
      startMinute: ((json['startMinute'] as num?)?.toInt() ?? 540)
          .clamp(0, 1439)
          .toInt(),
      endMinute: ((json['endMinute'] as num?)?.toInt() ?? 1020)
          .clamp(0, 1439)
          .toInt(),
      profile:
          json['profile'] is String &&
              _personalityProfiles.contains(json['profile'])
          ? json['profile'] as String
          : 'Amical / décontracté',
      delaySeconds: const [0, 30, 60, 300, 900, 3600].contains(savedDelay)
          ? savedDelay
          : 0,
    );
  }
}

class ContactAutomationSettings {
  const ContactAutomationSettings({
    this.relationship = 'friend',
    this.gender = 'unspecified',
    this.instructions = '',
    this.windows = const [],
  });

  final String relationship;
  final String gender;
  final String instructions;
  final List<ReplyWindow> windows;

  Map<String, Object?> toJson() => {
    'relationship': relationship,
    'gender': gender,
    'instructions': instructions,
    'windows': windows.map((window) => window.toJson()).toList(),
  };

  factory ContactAutomationSettings.fromJson(Map<dynamic, dynamic> json) {
    final rawValue = json['windows'];
    final rawWindows = rawValue is List ? rawValue : const <dynamic>[];
    return ContactAutomationSettings(
      relationship: _relationships.containsKey(json['relationship'])
          ? json['relationship'] as String
          : 'friend',
      gender: _genders.containsKey(json['gender'])
          ? json['gender'] as String
          : 'unspecified',
      instructions: json['instructions'] as String? ?? '',
      windows: rawWindows
          .whereType<Map<dynamic, dynamic>>()
          .map(ReplyWindow.fromJson)
          .where((window) => window.startMinute != window.endMinute)
          .toList(),
    );
  }
}

class AutoReplyConfig {
  const AutoReplyConfig({
    this.enabled = false,
    this.provider = 'OpenAI',
    this.model = 'gpt-4o-mini',
    this.profile = 'Professionnel',
    this.instructions = 'Réponds toujours en français.',
    this.length = 'Courte',
    this.packages = const [],
    this.filterMode = 'Tout le monde',
    this.contacts = const [],
    this.contactProfiles = const {},
    this.contactInstructions = const {},
    this.selectedContactIds = const [],
    this.contactSettings = const {},
    this.keywords = const [],
    this.excludeGroups = true,
    this.maxConsecutive = 3,
    this.cooldownMinutes = 0,
    this.dailyLimit = 30,
    this.delaySeconds = 3,
    this.scheduleEnabled = false,
    this.startHour = 22,
    this.endHour = 8,
    this.days = const [1, 2, 3, 4, 5, 6, 7],
    this.conversationMemoryEnabled = false,
  });

  final bool enabled;
  final String provider;
  final String model;
  final String profile;
  final String instructions;
  final String length;
  final List<String> packages;
  final String filterMode;
  final List<String> contacts;
  final Map<String, String> contactProfiles;
  final Map<String, String> contactInstructions;
  final List<String> selectedContactIds;
  final Map<String, ContactAutomationSettings> contactSettings;
  final List<String> keywords;
  final bool excludeGroups;
  final int maxConsecutive;
  final int cooldownMinutes;
  final int dailyLimit;
  final int delaySeconds;
  final bool scheduleEnabled;
  final int startHour;
  final int endHour;
  final List<int> days;
  final bool conversationMemoryEnabled;

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'provider': provider,
    'model': model,
    'profile': profile,
    'instructions': instructions,
    'length': length,
    'packages': packages,
    'filterMode': filterMode,
    'contacts': contacts,
    'contactProfiles': contactProfiles,
    'contactInstructions': contactInstructions,
    'selectedContactIds': selectedContactIds,
    'contactSettings': contactSettings.map(
      (key, value) => MapEntry(key, value.toJson()),
    ),
    'keywords': keywords,
    'excludeGroups': excludeGroups,
    'maxConsecutive': maxConsecutive,
    'cooldownMinutes': cooldownMinutes,
    'dailyLimit': dailyLimit,
    'delaySeconds': delaySeconds,
    'scheduleEnabled': scheduleEnabled,
    'startHour': startHour,
    'endHour': endHour,
    'days': days,
    'conversationMemoryEnabled': conversationMemoryEnabled,
  };

  factory AutoReplyConfig.fromJson(Map<String, dynamic> json) {
    final savedProvider = json['provider'] as String?;
    final provider = const ['OpenAI', 'Gemini', 'OpenRouter'].contains(
      savedProvider,
    )
        ? savedProvider!
        : 'OpenAI';
    final savedModel = json['model'] as String?;
    final contactProfiles = <String, String>{};
    (json['contactProfiles'] as Map<dynamic, dynamic>?)?.forEach((key, value) {
      final profile = '$value';
      if (_personalityProfiles.contains(profile)) {
        contactProfiles['$key'] = profile;
      }
    });
    final contactSettings = <String, ContactAutomationSettings>{};
    (json['contactSettings'] as Map<dynamic, dynamic>?)?.forEach((key, value) {
      if (value is Map<dynamic, dynamic>) {
        contactSettings['$key'] = ContactAutomationSettings.fromJson(value);
      }
    });
    final model = provider == 'Gemini' &&
            (savedModel == null || savedModel == 'gemini-2.0-flash')
        ? 'gemini-3.8-flash'
        : provider == 'OpenRouter' &&
              (savedModel == null || savedModel == 'openrouter/free')
        ? _defaultModelForProvider(provider)
        : savedModel ?? _defaultModelForProvider(provider);
    return AutoReplyConfig(
      enabled: json['enabled'] as bool? ?? false,
      provider: provider,
      model: model,
      profile: _personalityProfiles.contains(json['profile'])
          ? json['profile'] as String
          : 'Professionnel',
      instructions:
          json['instructions'] as String? ?? 'Réponds toujours en français.',
      length: const ['Courte', 'Moyenne', 'Détaillée'].contains(json['length'])
          ? json['length'] as String
          : 'Courte',
      packages:
          (json['packages'] as List<dynamic>?)?.whereType<String>().toList() ??
          const [],
      filterMode:
          const [
            'Tout le monde',
            'Liste blanche',
            'Liste noire',
          ].contains(json['filterMode'])
          ? json['filterMode'] as String
          : 'Tout le monde',
      contacts:
          (json['contacts'] as List<dynamic>?)?.whereType<String>().toList() ??
          const [],
      contactProfiles: contactProfiles,
      contactInstructions:
          (json['contactInstructions'] as Map<dynamic, dynamic>?)?.map(
            (key, value) => MapEntry('$key', '$value'),
          ) ??
          const {},
      selectedContactIds:
          (json['selectedContactIds'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const [],
      contactSettings: contactSettings,
      keywords:
          (json['keywords'] as List<dynamic>?)?.whereType<String>().toList() ??
          const [],
      excludeGroups: json['excludeGroups'] as bool? ?? true,
      maxConsecutive: ((json['maxConsecutive'] as num?)?.toInt() ?? 3).clamp(0, 100).toInt(),
      cooldownMinutes: 0,
      dailyLimit: ((json['dailyLimit'] as num?)?.toInt() ?? 30).clamp(0, 500).toInt(),
      delaySeconds: ((json['delaySeconds'] as int? ?? 3).clamp(0, 3)).toInt(),
      scheduleEnabled: json['scheduleEnabled'] as bool? ?? false,
      startHour: ((json['startHour'] as num?)?.toInt() ?? 22).clamp(0, 23).toInt(),
      endHour: ((json['endHour'] as num?)?.toInt() ?? 8).clamp(0, 23).toInt(),
      days:
          (json['days'] as List<dynamic>?)?.whereType<int>().toList() ??
          const [1, 2, 3, 4, 5, 6, 7],
      conversationMemoryEnabled:
          json['conversationMemoryEnabled'] as bool? ?? false,
    );
  }

  AutoReplyConfig copyWith({
    bool? enabled,
    String? provider,
    String? model,
    String? profile,
    String? instructions,
    String? length,
    List<String>? packages,
    String? filterMode,
    List<String>? contacts,
    Map<String, String>? contactProfiles,
    Map<String, String>? contactInstructions,
    List<String>? selectedContactIds,
    Map<String, ContactAutomationSettings>? contactSettings,
    List<String>? keywords,
    bool? excludeGroups,
    int? maxConsecutive,
    int? cooldownMinutes,
    int? dailyLimit,
    int? delaySeconds,
    bool? scheduleEnabled,
    int? startHour,
    int? endHour,
    List<int>? days,
    bool? conversationMemoryEnabled,
  }) => AutoReplyConfig(
    enabled: enabled ?? this.enabled,
    provider: provider ?? this.provider,
    model: model ?? this.model,
    profile: profile ?? this.profile,
    instructions: instructions ?? this.instructions,
    length: length ?? this.length,
    packages: packages ?? this.packages,
    filterMode: filterMode ?? this.filterMode,
    contacts: contacts ?? this.contacts,
    contactProfiles: contactProfiles ?? this.contactProfiles,
    contactInstructions: contactInstructions ?? this.contactInstructions,
    selectedContactIds: selectedContactIds ?? this.selectedContactIds,
    contactSettings: contactSettings ?? this.contactSettings,
    keywords: keywords ?? this.keywords,
    excludeGroups: excludeGroups ?? this.excludeGroups,
    maxConsecutive: maxConsecutive ?? this.maxConsecutive,
    cooldownMinutes: cooldownMinutes ?? this.cooldownMinutes,
    dailyLimit: dailyLimit ?? this.dailyLimit,
    delaySeconds: delaySeconds ?? this.delaySeconds,
    scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
    startHour: startHour ?? this.startHour,
    endHour: endHour ?? this.endHour,
    days: days ?? this.days,
    conversationMemoryEnabled:
        conversationMemoryEnabled ?? this.conversationMemoryEnabled,
  );
}

class AutoReplyShell extends StatefulWidget {
  const AutoReplyShell({super.key});

  @override
  State<AutoReplyShell> createState() => _AutoReplyShellState();
}

class _AutoReplyShellState extends State<AutoReplyShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: IndexedStack(
        index: _tab,
        children: const [
          AutoReplyPage(),
          ScreenshotReplyPage(),
          PremiumScreen(),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (index) => setState(() => _tab = index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.auto_awesome_outlined),
          selectedIcon: Icon(Icons.auto_awesome),
          label: 'AutoReply',
        ),
        NavigationDestination(
          icon: Icon(Icons.image_search_outlined),
          selectedIcon: Icon(Icons.image_search),
          label: 'Capture IA',
        ),
        NavigationDestination(
          icon: Icon(Icons.card_membership_outlined),
          selectedIcon: Icon(Icons.card_membership),
          label: 'Premium',
        ),
      ],
    ),
  );
}

class AutoReplyPage extends StatefulWidget {
  const AutoReplyPage({super.key});

  @override
  State<AutoReplyPage> createState() => _AutoReplyPageState();
}

String _defaultModelForProvider(String provider) {
  switch (provider) {
    case 'Gemini':
      return 'gemini-3.8-flash';
    case 'OpenRouter':
      return 'google/gemma-4-31b-it:free';
    default:
      return 'gpt-4o-mini';
  }
}

class _AutoReplyPageState extends State<AutoReplyPage>
    with WidgetsBindingObserver {
  AutoReplyConfig _config = const AutoReplyConfig();
  bool _hasApiKey = false;
  String? _apiKeyProvider;
  bool _providerQuotaBlocked = false;
  bool _supabaseConfigured = false;
  bool _supabaseSignedIn = false;
  bool _supabaseReachable = false;
  bool _checkingSupabase = false;
  String? _supabaseEmail;
  String? _supabaseConnectionMessage;
  bool _listenerGranted = false;
  int _sentToday = 0;
  Timer? _saveDebounce;
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _knownContacts = [];
  final _instructions = TextEditingController();
  final _apiKey = TextEditingController();
  final _supabaseUrl = TextEditingController();
  final _supabaseApiKey = TextEditingController();
  final _supabaseEmailController = TextEditingController();
  final _supabasePassword = TextEditingController();
  final PremiumService _premium = PremiumService.instance;
  final VoiceService _voice = VoiceService.instance;
  final BatteryService _battery = BatteryService.instance;
  final ForegroundService _foreground = ForegroundService.instance;
  final ReferralService _referral = ReferralService.instance;
  final SupabaseService _supabase = SupabaseService.instance;

  // État de la liste contacts : recherche, tri, pagination
  String _contactSearch = '';
  String _contactSort = 'name'; // 'name' ou 'package'
  int _contactPage = 0;
  static const int _contactPageSize = 15;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _voice.init();
    _battery.enable(); // Empêche le téléphone de mettre l'app en veille
    _foreground.init(); // Initialise les notifications locales
    _referral.init(); // Initialise le système de parrainage
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAccess();
      _refreshKnownContacts();
    }
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _instructions.dispose();
    _apiKey.dispose();
    _supabaseUrl.dispose();
    _supabaseApiKey.dispose();
    _supabaseEmailController.dispose();
    _supabasePassword.dispose();
    _voice.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('autoreply.config.v1');
    Map<String, dynamic>? savedConfig;
    var config = const AutoReplyConfig();
    try {
      if (saved != null) {
        savedConfig = jsonDecode(saved) as Map<String, dynamic>;
        config = AutoReplyConfig.fromJson(savedConfig);
      }
    } catch (_) {
      // Sauvegarde illisible : on repart des réglages par défaut.
      savedConfig = null;
    }
    if (savedConfig != null && savedConfig['model'] != config.model) {
      await prefs.setString('autoreply.config.v1', jsonEncode(config.toJson()));
    }
    final supabaseUrl = prefs.getString('supabase.url') ?? '';
    final supabaseApiKey = prefs.getString('supabase.anon_key') ?? '';
    bool granted = false;
    bool hasKey = false;
    bool providerQuotaBlocked = false;
    String? keyProvider;
    Map<dynamic, dynamic>? stats;
    Map<dynamic, dynamic>? supabaseStatus;
    List<dynamic>? knownContacts;
    try {
      granted =
          await _channel.invokeMethod<bool>('hasNotificationAccess') ?? false;
      hasKey = await _channel.invokeMethod<bool>('hasApiKey') ?? false;
      keyProvider = await _channel.invokeMethod<String>('getApiKeyProvider');
      providerQuotaBlocked =
          await _channel.invokeMethod<bool>('isProviderQuotaBlocked', {
            'provider': config.provider,
          }) ??
          false;
      stats = await _channel.invokeMapMethod<dynamic, dynamic>('getStats');
      supabaseStatus = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getSupabaseStatus',
      );
      knownContacts = await _channel.invokeListMethod<dynamic>(
        'getDiscoveredContacts',
      );
    } on PlatformException {
      // The settings remain available in non-Android previews.
    } on MissingPluginException {
      // The native service is Android-only.
    }
    final supabaseSignedIn = supabaseStatus?['signedIn'] as bool? ?? false;
    final hasScheduledContact = config.selectedContactIds.any(
      (id) => config.contactSettings[id]?.windows.isNotEmpty ?? false,
    );
    final effectiveConfig = config.copyWith(
      enabled:
          config.enabled &&
          config.packages.isNotEmpty &&
          config.selectedContactIds.isNotEmpty &&
          hasScheduledContact,
      conversationMemoryEnabled:
          config.conversationMemoryEnabled &&
          supabaseSignedIn &&
          _premium.canUseFeature(Feature.conversationMemory),
    );
    if (savedConfig != null &&
        jsonEncode(effectiveConfig.toJson()) != jsonEncode(config.toJson())) {
      await prefs.setString(
        'autoreply.config.v1',
        jsonEncode(effectiveConfig.toJson()),
      );
    }
    if (!mounted) return;
    setState(() {
      _config = effectiveConfig;
      _instructions.text = effectiveConfig.instructions;
      _listenerGranted = granted;
      _hasApiKey = hasKey;
      _apiKeyProvider = keyProvider;
      _providerQuotaBlocked = providerQuotaBlocked;
      _supabaseUrl.text = supabaseUrl;
      _supabaseApiKey.text = supabaseApiKey;
      _supabaseConfigured = supabaseStatus?['configured'] as bool? ?? false;
      _supabaseSignedIn = supabaseStatus?['signedIn'] as bool? ?? false;
      _supabaseReachable = supabaseStatus?['reachable'] as bool? ?? false;
      _supabaseEmail = supabaseStatus?['email'] as String?;

      // Initialise Supabase si configuré et connecté
      if (supabaseUrl.isNotEmpty &&
          supabaseApiKey.isNotEmpty &&
          supabaseSignedIn &&
          !_supabase.isInitialized) {
        _supabase.init(
          supabaseUrl: supabaseUrl,
          supabaseAnonKey: supabaseApiKey,
        );
      }
      _knownContacts = (knownContacts ?? [])
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => item.map((key, value) => MapEntry('$key', value)))
          .toList();
      _sentToday = (stats?['sentToday'] as num?)?.toInt() ?? 0;
      _history = (stats?['history'] as List<dynamic>? ?? [])
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => item.map((key, value) => MapEntry('$key', value)))
          .toList();
    });
    await _premium.init();
  }

  Future<void> _save({
    bool? enabled,
    bool? conversationMemoryEnabled,
    bool showMessage = true,
  }) async {
    _saveDebounce?.cancel();
    _saveDebounce = null;
    var updated = _config.copyWith(
      enabled: enabled,
      conversationMemoryEnabled: conversationMemoryEnabled,
      instructions: _instructions.text.trim(),
    );
    // Un réglage qui rend l'automatisation impossible doit quand même être
    // enregistré : on la met en pause au lieu d'abandonner la sauvegarde.
    final ready =
        _listenerGranted &&
        _hasApiKey &&
        _apiKeyProvider == updated.provider &&
        updated.packages.isNotEmpty &&
        updated.selectedContactIds.any(
          (id) => updated.contactSettings[id]?.windows.isNotEmpty ?? false,
        );
    final paused = enabled == null && updated.enabled && !ready;
    if (paused) updated = updated.copyWith(enabled: false);
    if (updated.enabled && (!_listenerGranted ||
            !_hasApiKey ||
            _apiKeyProvider != updated.provider)) {
      _message(
        !_listenerGranted
            ? 'Autorisez d’abord l’accès aux notifications Android.'
            : !_hasApiKey
            ? 'Ajoutez d’abord une clé API valide.'
            : 'Enregistrez une clé API pour le fournisseur sélectionné.',
      );
      return;
    }
    if (updated.enabled && updated.packages.isEmpty) {
      _message('Sélectionnez au moins une application de messagerie.');
      return;
    }
    if (updated.enabled && updated.selectedContactIds.isEmpty) {
      _message('Choisissez au moins un contact autorisé.');
      return;
    }
    if (!_premium.isPremium &&
        updated.selectedContactIds.length > PremiumService.freeMaxContacts) {
      _message(
        'Limite gratuite : ${PremiumService.freeMaxContacts} contacts maximum. '
        'Passez Premium pour débloquer les contacts illimités.',
      );
      return;
    }
    if (updated.enabled &&
        !updated.selectedContactIds.any(
          (id) => updated.contactSettings[id]?.windows.isNotEmpty ?? false,
        )) {
      _message('Ajoutez une plage horaire à un contact avant l’activation.');
      return;
    }
    if (updated.conversationMemoryEnabled && !_supabaseSignedIn) {
      _message('Connectez-vous à Supabase avant d’activer la mémoire.');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('autoreply.config.v1', jsonEncode(updated.toJson()));
    if (!mounted) return;
    setState(() => _config = updated);
    if (paused) {
      _message('Réglage enregistré. Automatisation mise en pause.');
    } else if (showMessage) {
      _message('Configuration enregistrée sur cet appareil.');
    }
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 500), () {
      _saveDebounce = null;
      if (mounted) _save(showMessage: false);
    });
  }

  Future<bool> _saveSupabaseConfiguration() async {
    final url = _supabaseUrl.text.trim();
    final apiKey = _supabaseApiKey.text.trim();
    if (url.isEmpty || apiKey.isEmpty) {
      _message('Saisissez l’URL du projet et sa clé publique Supabase.');
      return false;
    }
    try {
      await _channel.invokeMethod<void>('saveSupabaseConfig', {
        'url': url,
        'apiKey': apiKey,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('supabase.url', url);
      await prefs.setString('supabase.anon_key', apiKey);
      final status = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getSupabaseStatus',
      );
      final signedIn = status?['signedIn'] as bool? ?? false;
      var config = _config;
      if (config.conversationMemoryEnabled && !signedIn) {
        config = config.copyWith(conversationMemoryEnabled: false);
        await prefs.setString(
          'autoreply.config.v1',
          jsonEncode(config.toJson()),
        );
      }
      if (mounted) {
        setState(() {
          _config = config;
          _supabaseConfigured = status?['configured'] as bool? ?? false;
          _supabaseSignedIn = signedIn;
          _supabaseReachable = false;
          _supabaseConnectionMessage = null;
          _supabaseEmail = status?['email'] as String?;
        });
      }
      return true;
    } on PlatformException catch (error) {
      _message('Configuration Supabase impossible : ${error.message}');
      return false;
    } on MissingPluginException {
      _message('La connexion Supabase est disponible uniquement sur Android.');
      return false;
    }
  }

  Future<void> _authenticateSupabase({required bool createAccount}) async {
    if (!await _saveSupabaseConfiguration()) return;
    final email = _supabaseEmailController.text.trim();
    final password = _supabasePassword.text;
    if (email.isEmpty || password.isEmpty) {
      _message('Saisissez votre adresse e-mail et votre mot de passe.');
      return;
    }
    try {
      final response = await _channel.invokeMapMethod<dynamic, dynamic>(
        'authenticateSupabase',
        {'email': email, 'password': password, 'createAccount': createAccount},
      );
      final status = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getSupabaseStatus',
      );
      if (!mounted) return;
      setState(() {
        _supabaseConfigured = status?['configured'] as bool? ?? false;
        _supabaseSignedIn = status?['signedIn'] as bool? ?? false;
        _supabaseReachable = false;
        _supabaseConnectionMessage = null;
        _supabaseEmail = status?['email'] as String?;
        _supabasePassword.clear();
      });
      _message(
        response?['message'] as String? ??
            'État de la connexion Supabase mis à jour.',
      );
    } on PlatformException catch (error) {
      _message('Connexion Supabase impossible : ${error.message}');
    } on MissingPluginException {
      _message('La connexion Supabase est disponible uniquement sur Android.');
    }
  }

  Future<void> _signOutSupabase() async {
    try {
      await _channel.invokeMethod<void>('signOutSupabase');
      final updated = _config.copyWith(conversationMemoryEnabled: false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'autoreply.config.v1',
        jsonEncode(updated.toJson()),
      );
      if (!mounted) return;
      setState(() {
        _config = updated;
        _supabaseSignedIn = false;
        _supabaseEmail = null;
      });
      _message(
        'Déconnexion Supabase effectuée. La mémoire des conversations est désactivée.',
      );
    } on PlatformException catch (error) {
      _message('Déconnexion Supabase impossible : ${error.message}');
    } on MissingPluginException {
      _message('La connexion Supabase est disponible uniquement sur Android.');
    }
  }

  Future<void> _testSupabaseConnection() async {
    if (!_supabaseSignedIn) {
      _message('Connectez-vous à Supabase avant de tester la base.');
      return;
    }
    setState(() => _checkingSupabase = true);
    try {
      final response = await _channel.invokeMapMethod<dynamic, dynamic>(
        'testSupabaseConnection',
      );
      if (!mounted) return;
      setState(() {
        _supabaseReachable = response?['reachable'] as bool? ?? false;
        _supabaseConnectionMessage =
            response?['message'] as String? ?? 'Connexion Supabase vérifiée.';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _supabaseReachable = false;
        _supabaseConnectionMessage = error.message;
      });
      _message('Test Supabase échoué : ${error.message}');
    } on MissingPluginException {
      _message('La vérification Supabase est disponible sur Android.');
    } finally {
      if (mounted) setState(() => _checkingSupabase = false);
    }
  }

  Future<void> _toggleConversationMemory(bool enabled) async {
    if (enabled && !_supabaseSignedIn) {
      _message('Connectez-vous à Supabase avant d’activer la mémoire.');
      return;
    }
    if (enabled && !_premium.canUseFeature(Feature.conversationMemory)) {
      _message(
        'La mémoire des conversations est une fonctionnalité Premium. '
        'Passez Premium pour l’activer.',
      );
      return;
    }
    if (enabled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Activer la mémoire des conversations ?'),
          content: const Text(
            'Les messages des contacts que vous avez sélectionnés et les réponses envoyées seront enregistrés dans Supabase et utilisés comme contexte. Suppression après 30 jours. N’activez cette option que si vous acceptez ce stockage.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Activer'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _save(conversationMemoryEnabled: enabled);
  }

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _requestNotificationAccess() async {
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } on PlatformException catch (error) {
      _message('Impossible d’ouvrir les réglages Android : ${error.message}');
    } on MissingPluginException {
      _message(
        'L’accès aux notifications est disponible uniquement sur Android.',
      );
    }
  }

  Future<void> _saveApiKey() async {
    final value = _apiKey.text.trim();
    if (value.isEmpty) {
      _message('Saisissez une clé API.');
      return;
    }
    try {
      final updated = _config.copyWith(
        enabled: false,
        instructions: _instructions.text.trim(),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'autoreply.config.v1',
        jsonEncode(updated.toJson()),
      );
      await _channel.invokeMethod<void>('saveApiKey', {
        'apiKey': value,
        'provider': updated.provider,
      });
      _apiKey.clear();
      if (!mounted) return;
      setState(() {
        _config = updated;
        _hasApiKey = true;
        _apiKeyProvider = updated.provider;
      });
      _message('Clé enregistrée. Les réponses automatiques sont désactivées.');
    } on PlatformException catch (error) {
      _message('Impossible d’enregistrer la clé : ${error.message}');
    } on MissingPluginException {
      _message('Le stockage sécurisé est disponible uniquement sur Android.');
    }
  }

  /// Ouvre un dialog pour configurer la clé API du fournisseur sélectionné.
  /// Redirige vers la page de récupération de la clé selon le provider.
  /// Gemini est recommandé (meilleur rapport qualité/prix pour Madagascar).
  Future<void> _openApiKeySetupDialog() async {
    final providers = [
      {'name': 'Gemini', 'recommended': true,
       'url': 'https://makersuite.google.com/app/apikey',
       'info': 'Recommandé — clés gratuites, excellent pour le français'},
      {'name': 'OpenAI', 'recommended': false,
       'url': 'https://platform.openai.com/api-keys',
       'info': 'Populaire, clés payantes'},
      {'name': 'OpenRouter', 'recommended': false,
       'url': 'https://openrouter.ai/keys',
       'info': 'Accès à plusieurs modèles'},
    ];

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Configurer une clé API IA'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choisissez votre fournisseur IA :',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ...providers.map((p) => ListTile(
                leading: Icon(
                  (p['recommended'] == true) ? Icons.star : Icons.auto_awesome,
                  color: (p['recommended'] == true) ? Colors.amber : null,
                ),
                title: Text(
                  p['name'] as String,
                  style: TextStyle(
                    fontWeight: (p['recommended'] == true)
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: (p['recommended'] == true) ? Colors.amber : null,
                  ),
                ),
                subtitle: Text(p['info'] as String,
                    style: const TextStyle(fontSize: 12)),
                onTap: () => Navigator.pop(context, p['name'] as String),
              )),
              const Divider(),
              ListTile(
                leading: const Text('💡'),
                title: const Text('Gemini recommandé'),
                subtitle: const Text(
                    'Clés gratuites, rapide, supporte bien le français.',
                    style: TextStyle(fontSize: 12)),
                onTap: () => Navigator.pop(context, 'Gemini'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );

    if (result == null || !mounted) return;

    final providerInfo = providers.firstWhere(
      (p) => p['name'] == result,
      orElse: () => providers.first,
    );

    final url = providerInfo['url'] as String;
    try {
      await launchUrl(Uri.parse(url));
      if (mounted) {
        _message(
          'Page ouverte pour obtenir votre clé API ${result}. '
          'Copiez-la, puis collez-la ici dans AutoReply AI.',
        );
      }
    } catch (e) {
      if (mounted) {
        _message('Impossible d’ouvrir le lien : $e');
      }
    }
  }

  Future<void> _reactivateProvider() async {
    try {
      await _channel.invokeMethod<void>('clearProviderQuotaBlock', {
        'provider': _config.provider,
      });
      if (!mounted) return;
      setState(() => _providerQuotaBlocked = false);
      _message(
        'Fournisseur réactivé. Vérifiez que le quota ou la facturation est rétabli avant le prochain appel.',
      );
    } on PlatformException catch (error) {
      _message('Impossible de réactiver le fournisseur : ${error.message}');
    } on MissingPluginException {
      _message('Cette action est disponible uniquement sur Android.');
    }
  }

  Future<void> _deleteApiKey() async {
    try {
      await _channel.invokeMethod<void>('deleteApiKey');
      if (!mounted) return;
      setState(() => _hasApiKey = false);
      await _save(enabled: false);
    } on PlatformException catch (error) {
      _message('Impossible de supprimer la clé : ${error.message}');
    } on MissingPluginException {
      _message('Le stockage sécurisé est disponible uniquement sur Android.');
    }
  }

  Future<void> _refreshAccess() async {
    try {
      final granted =
          await _channel.invokeMethod<bool>('hasNotificationAccess') ?? false;
      if (mounted) setState(() => _listenerGranted = granted);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  Future<void> _refreshKnownContacts() async {
    try {
      final contacts = await _channel.invokeListMethod<dynamic>(
        'getDiscoveredContacts',
      );
      if (!mounted) return;
      setState(() {
        _knownContacts = (contacts ?? [])
            .whereType<Map<dynamic, dynamic>>()
            .map((item) => item.map((key, value) => MapEntry('$key', value)))
            .toList();
      });
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  Future<void> _editText(
    String title,
    TextEditingController controller, {
    int maxLines = 1,
  }) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => _TextEditDialog(
        title: title,
        initialText: controller.text,
        maxLines: maxLines,
      ),
    );
    if (result != null) {
      controller.text = result;
      if (mounted) {
        setState(() {});
        await _save(showMessage: false);
      }
    }
  }

  Future<void> _toggleContact(String id, bool selected) async {
    final selectedIds = {..._config.selectedContactIds};
    final settings = {..._config.contactSettings};
    if (selected) {
      if (!_premium.isPremium &&
          selectedIds.length >= PremiumService.freeMaxContacts) {
        _message(
          'Limite gratuite : ${PremiumService.freeMaxContacts} contacts maximum. '
          'Passez Premium pour débloquer les contacts illimités.',
        );
        return;
      }
      selectedIds.add(id);
      settings.putIfAbsent(id, ContactAutomationSettings.new);
    } else {
      selectedIds.remove(id);
    }
    final disableAutomation =
        _config.enabled &&
        !selectedIds.any(
          (contactId) => settings[contactId]?.windows.isNotEmpty ?? false,
        );
    setState(() {
      _config = _config.copyWith(
        enabled: disableAutomation ? false : null,
        selectedContactIds: selectedIds.toList(),
        contactSettings: settings,
      );
    });
    await _save(showMessage: false);
  }

  Future<void> _editContact(String id, String displayName) async {
    final result = await showDialog<ContactAutomationSettings>(
      context: context,
      builder: (context) => _ContactAutomationDialog(
        contactName: displayName,
        initialSettings:
            _config.contactSettings[id] ?? const ContactAutomationSettings(),
      ),
    );
    if (result == null || !mounted) return;
    final settings = {..._config.contactSettings, id: result};
    final disableAutomation =
        _config.enabled &&
        !_config.selectedContactIds.any(
          (contactId) => settings[contactId]?.windows.isNotEmpty ?? false,
        );
    setState(
      () => _config = _config.copyWith(
        enabled: disableAutomation ? false : null,
        contactSettings: settings,
      ),
    );
    await _save(showMessage: false);
  }

  /// Annonce vocalement un message reçu (mode voix, sans token IA).
  /// À appeler depuis le moteur d’automatisation quand un message arrive.
  Future<void> announceIncomingMessage({
    required String contactName,
    required String messagePreview,
  }) async {
    await _voice.announceMessage(
      contactName: contactName,
      messagePreview: messagePreview,
    );
    // Démarre le service de premier plan quand un message arrive
    // (utile si l'app est en arrière-plan)
    if (_foreground.isRunning == false && _config.enabled) {
      await _foreground.start(automationActive: true);
    }
  }

  /// Met à jour l'état du service de premier plan (active / en pause)
  Future<void> _updateForegroundStatus() async {
    await _foreground.update(automationActive: _config.enabled);
  }

  Future<void> _togglePackage(String package) async {
    final packages = [..._config.packages];
    if (packages.contains(package)) {
      packages.remove(package);
    } else {
      packages.add(package);
    }
    setState(() => _config = _config.copyWith(packages: packages));
    await _save();
  }

  Future<void> _toggleEnabled(bool value) async {
    if (value) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Activer les réponses automatiques ?'),
          content: const Text(
            'Seuls les contacts que vous activez seront analysés. Les réponses automatiques sont limitées à leurs plages horaires et peuvent être envoyées après le délai choisi. Si la mémoire est activée, les messages de ces contacts sont conservés dans Supabase pendant 30 jours.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Activer'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _save(enabled: value);
  }

  /// Contacts filtrés par recherche, triés et paginés.
  List<Map<String, dynamic>> get _filteredContacts {
    var list = _knownContacts.where((contact) {
      final name = (contact['name'] as String? ?? '').toLowerCase();
      final pkg = (contact['packageName'] as String? ?? '').toLowerCase();
      final search = _contactSearch.toLowerCase();
      return name.contains(search) || pkg.contains(search);
    }).toList();

    list.sort((a, b) {
      final nameA = (a['name'] as String? ?? '').toLowerCase();
      final nameB = (b['name'] as String? ?? '').toLowerCase();
      if (_contactSort == 'name') {
        return nameA.compareTo(nameB);
      } else {
        final pkgA = (a['packageName'] as String? ?? '').toLowerCase();
        final pkgB = (b['packageName'] as String? ?? '').toLowerCase();
        return pkgA.compareTo(pkgB);
      }
    });

    final start = _contactPage * _contactPageSize;
    if (start >= list.length) return [];
    return list.skip(start).take(_contactPageSize).toList();
  }

  int get _contactTotalPages =>
      (_knownContacts.where((contact) {
            final name = (contact['name'] as String? ?? '').toLowerCase();
            final pkg = (contact['packageName'] as String? ?? '').toLowerCase();
            final search = _contactSearch.toLowerCase();
            return name.contains(search) || pkg.contains(search);
          }).length /
          _contactPageSize)
          .ceil();

  /// Carte d'appel à l'action pour configurer une clé API quand aucune n'est présente.
  Widget _buildApiKeySetupCard() {
    return Card(
      color: const Color(0xFFF5F3FF),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.security, color: Color(0xFF6658F5)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Clé API IA requise',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF20203A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Ajoutez une clé API pour activer les réponses automatiques. '
              'Gemini est recommandé : clés gratuites, rapide, excellent support du français.',
              style: TextStyle(fontSize: 13, color: Color(0xFF85859A)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Configurer ma clé API'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6658F5),
                ),
                onPressed: _openApiKeySetupDialog,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (_config.dailyLimit - _sentToday).clamp(
      0,
      _config.dailyLimit,
    );
    return RefreshIndicator(
      onRefresh: () async {
        await _refreshAccess();
        await _load();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          const Text(
            'AUTOREPLY AI',
            style: TextStyle(
              color: _violet,
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Réponses à votre façon.',
            style: TextStyle(
              color: _ink,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          if (!_hasApiKey) _buildApiKeySetupCard(),
          ..._setupGuide(),
          if (!_premium.isPremium) _buildTrialBanner(),
          _card(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _config.enabled ? 'Automatisation active' : 'En pause',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _listenerGranted
                            ? 'Accès Android ${_listenerGranted ? 'autorisé' : 'requis'}'
                            : 'Autorisation Android requise',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _config.enabled,
                  activeTrackColor: _violet,
                  onChanged: _toggleEnabled,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _metric('Réponses aujourd’hui', '$_sentToday')),
              const SizedBox(width: 10),
              Expanded(
                child: _metric('Réponses restantes aujourd’hui', '$remaining'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _heading('Accès et fournisseur'),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _actionRow(
                  icon: Icons.notifications_active_outlined,
                  title: 'Accès aux notifications',
                  detail: _listenerGranted
                      ? 'Autorisé sur cet appareil'
                      : 'À autoriser dans les réglages Android',
                  action: _listenerGranted ? 'Vérifier' : 'Autoriser',
                  onTap: () async {
                    if (!_listenerGranted) {
                      await _requestNotificationAccess();
                    } else {
                      await _refreshAccess();
                    }
                  },
                ),
                const Divider(height: 24),
                DropdownButtonFormField<String>(
                  initialValue: _config.provider,
                  decoration: const InputDecoration(
                    labelText: 'Fournisseur IA',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'OpenAI', child: Text('OpenAI')),
                    DropdownMenuItem(value: 'Gemini', child: Text('Gemini')),
                    DropdownMenuItem(
                      value: 'OpenRouter',
                      child: Text('OpenRouter (gratuit)'),
                    ),
                  ],
                  onChanged: (value) async {
                    if (value != null) {
                      setState(() {
                        _config = _config.copyWith(
                          provider: value,
                          model: _defaultModelForProvider(value),
                        );
                        _providerQuotaBlocked = false;
                      });
                      _scheduleSave();
                      try {
                        final blocked = await _channel
                            .invokeMethod<bool>('isProviderQuotaBlocked', {
                              'provider': value,
                            });
                        if (mounted && _config.provider == value) {
                          setState(
                            () => _providerQuotaBlocked = blocked ?? false,
                          );
                        }
                      } on PlatformException catch (error) {
                        _message(
                          'Impossible de vérifier le quota : ${error.message}',
                        );
                      } on MissingPluginException {
                        _message(
                          'La vérification du quota est disponible uniquement sur Android.',
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: ValueKey(_config.provider),
                  initialValue: _config.model,
                  decoration: const InputDecoration(
                    labelText: 'Modèle',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    _config = _config.copyWith(model: value.trim());
                    _scheduleSave();
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _apiKey,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _hasApiKey
                        ? 'Clé API enregistrée · remplacez-la ici'
                        : 'Clé API',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: _saveApiKey,
                      icon: const Icon(Icons.save_outlined),
                      tooltip: 'Enregistrer la clé',
                    ),
                  ),
                  onSubmitted: (_) => _saveApiKey(),
                ),
                if (_config.provider == 'OpenRouter')
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Utilisez une clé API sk-or-v1- créée sur openrouter.ai/keys, pas un jeton JWT qui expire après 15 minutes. Le routeur gratuit peut être limité ou temporairement indisponible.',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                if (_providerQuotaBlocked) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_config.provider} temporairement suspendu',
                          style: const TextStyle(
                            color: Color(0xFF8A4B08),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Aucun nouvel appel ne sera fait. Vérifiez le quota ou, pour OpenRouter, remplacez la clé si elle a expiré.',
                          style: TextStyle(color: Color(0xFF6D5B4B)),
                        ),
                        TextButton.icon(
                          onPressed: _reactivateProvider,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réactiver après vérification'),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_hasApiKey)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _deleteApiKey,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Supprimer la clé'),
                    ),
                  ),
                const Text(
                  'La clé est chiffrée avec Android Keystore. Les messages transmis au fournisseur suivent ses conditions de confidentialité.',
                  style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
                ),
                if (_hasApiKey && _apiKeyProvider != _config.provider)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Cette clé appartient à un autre fournisseur. Enregistrez une nouvelle clé avant d’activer les réponses.',
                      style: TextStyle(color: Colors.red, fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _heading('Mémoire des conversations'),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _config.conversationMemoryEnabled,
                  activeTrackColor: _violet,
                  title: const Text('Utiliser le contexte Supabase'),
                  subtitle: const Text(
                    'Enregistre les messages reçus et les réponses envoyées. L’IA s’appuie sur les 6 derniers messages de la conversation. Suppression après 30 jours.',
                  ),
                  onChanged: _toggleConversationMemory,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _supabaseUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL du projet Supabase',
                    hintText: 'https://votre-projet.supabase.co',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _supabaseApiKey,
                  decoration: const InputDecoration(
                    labelText: 'Clé publique anon / publishable',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _supabaseEmailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'E-mail Supabase',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _supabasePassword,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: const InputDecoration(
                    labelText: 'Mot de passe',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) =>
                      _authenticateSupabase(createAccount: false),
                ),
                const SizedBox(height: 8),
                Text(
                  _supabaseSignedIn
                      ? '${_supabaseReachable ? 'Base Supabase vérifiée' : 'Connecté · base non testée'}${_supabaseEmail == null ? '' : ' · $_supabaseEmail'}'
                      : _supabaseConfigured
                      ? 'Projet configuré · connexion requise'
                      : 'Non configuré',
                  style: TextStyle(
                    color: _supabaseReachable ? Colors.green : _muted,
                    fontSize: 12,
                  ),
                ),
                if (_supabaseConnectionMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      _supabaseConnectionMessage!,
                      style: TextStyle(
                        color: _supabaseReachable ? Colors.green : Colors.red,
                        fontSize: 11,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saveSupabaseConfiguration,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Enregistrer le projet'),
                    ),
                    FilledButton.icon(
                      onPressed: () =>
                          _authenticateSupabase(createAccount: false),
                      icon: const Icon(Icons.login),
                      label: const Text('Se connecter'),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          _authenticateSupabase(createAccount: true),
                      child: const Text('Créer un compte'),
                    ),
                    if (_supabaseSignedIn)
                      OutlinedButton.icon(
                        onPressed: _checkingSupabase
                            ? null
                            : _testSupabaseConnection,
                        icon: _checkingSupabase
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.storage_outlined),
                        label: const Text('Tester la base'),
                      ),
                    if (_supabaseSignedIn)
                      TextButton(
                        onPressed: _signOutSupabase,
                        child: const Text('Se déconnecter'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Utilisez uniquement la clé publique du projet, jamais une clé service_role. Les identifiants de session sont chiffrés avec Android Keystore.',
                  style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _heading('Applications surveillées'),
          _card(
            child: Column(
              children: [
                _packageTile('WhatsApp', 'com.whatsapp'),
                _packageTile('Messenger', 'com.facebook.orca'),
                _packageTile('Telegram', 'org.telegram.messenger'),
                _packageTile(
                  'Google Messages (SMS)',
                  'com.google.android.apps.messaging',
                ),
                _packageTile(
                  'Samsung Messages (SMS)',
                  'com.samsung.android.messaging',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _heading('Réglages généraux'),
          _card(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  key: const Key('autoreply-response-length'),
                  initialValue: _config.length,
                  decoration: const InputDecoration(
                    labelText: 'Longueur des réponses',
                  ),
                  items: const ['Courte', 'Moyenne', 'Détaillée']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _config = _config.copyWith(length: value));
                      _scheduleSave();
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text('Limite par jour : ${_config.dailyLimit} réponses'),
                Slider(
                  value: _config.dailyLimit.clamp(5, 500).toDouble(),
                  min: 5,
                  max: 500,
                  divisions: 99,
                  onChanged: (value) {
                    setState(
                      () => _config = _config.copyWith(
                        dailyLimit: value.round(),
                      ),
                    );
                    _scheduleSave();
                  },
                ),
                _actionRow(
                  icon: Icons.edit_note_rounded,
                  title: 'Instructions personnalisées',
                  detail: _config.instructions,
                  action: 'Modifier',
                  onTap: () => _editText(
                    'Instructions personnalisées',
                    _instructions,
                    maxLines: 5,
                  ),
                ),
                const SizedBox(height: 12),
                _actionRow(
                  icon: Icons.volume_up_outlined,
                  title: 'Mode Vocal',
                  detail: _voice.isEnabled
                      ? 'L\'application annonce les messages reçus'
                      : 'Désactivé · aucune annonce vocale',
                  action: _voice.isEnabled ? 'Désactiver' : 'Activer',
                  onTap: () async {
                    await _voice.setEnabled(!_voice.isEnabled);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 8),
                _actionRow(
                  icon: Icons.battery_saver_outlined,
                  title: 'Éveil du téléphone',
                  detail: _battery.isWakelockEnabled
                      ? 'Le téléphone reste éveillé pendant les réponses'
                      : 'Le téléphone peut se mettre en veille',
                  action: _battery.isWakelockEnabled ? 'Désactiver' : 'Activer',
                  onTap: () async {
                    await _battery.toggle();
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                _actionRow(
                  icon: Icons.description_outlined,
                  title: 'Politique de confidentialité',
                  detail: 'Lire comment vos données sont protégées',
                  action: 'Voir',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _heading('Contacts détectés · réponses autorisées uniquement ici'),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Recherche
                TextField(
                  key: const Key('autoreply-contact-search'),
                  decoration: InputDecoration(
                    labelText: 'Rechercher un contact',
                    hintText: 'Nom ou application...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _contactSearch = value;
                      _contactPage = 0;
                    });
                  },
                ),
                const SizedBox(height: 10),
                // Tri
                Row(
                  children: [
                    const Text('Trier par : ', style: TextStyle(fontSize: 12, color: _muted)),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _contactSort,
                      items: const [
                        DropdownMenuItem(value: 'name', child: Text('Nom')),
                        DropdownMenuItem(value: 'package', child: Text('Application')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _contactSort = value;
                            _contactPage = 0;
                          });
                        }
                      },
                    ),
                    const Spacer(),
                    Text(
                      '${_contactPage + 1} / ${_contactTotalPages > 0 ? _contactTotalPages : 1}',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_filteredContacts.isEmpty)
                  const Text(
                    'Aucun contact trouvé.',
                    style: TextStyle(color: _muted, fontSize: 12),
                  )
                else
                  Column(
                    children: _filteredContacts.map((contact) {
                      final id = contact['id'] as String? ?? '';
                      final name = contact['name'] as String? ?? 'Contact';
                      final packageName =
                          contact['packageName'] as String? ?? '';
                      final selected = _config.selectedContactIds.contains(id);
                      final settings = _config.contactSettings[id];
                      return Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: selected,
                            activeTrackColor: _violet,
                            title: Text(name),
                            subtitle: Text(
                              '${_appLabel(packageName)} · ${selected ? (settings?.windows.isNotEmpty == true ? '${settings!.windows.length} plage(s) configurée(s)' : 'aucune plage horaire') : 'désactivé'}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            onChanged: (value) => _toggleContact(id, value),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _editContact(id, name),
                              icon: const Icon(Icons.tune, size: 18),
                              label: const Text(
                                'Relation, intention et horaires',
                              ),
                            ),
                          ),
                          const Divider(height: 16),
                        ],
                      );
                    }).toList(),
                  ),
                // Pagination
                if (_filteredContacts.isNotEmpty && _contactTotalPages > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left, size: 20),
                          onPressed: _contactPage > 0
                              ? () => setState(() => _contactPage--)
                              : null,
                          tooltip: 'Page précédente',
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right, size: 20),
                          onPressed: _contactPage < _contactTotalPages - 1
                              ? () => setState(() => _contactPage++)
                              : null,
                          tooltip: 'Page suivante',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Les pseudos sont gardés localement. Un contact désactivé ne déclenche ni analyse IA ni réponse. Les plages se répètent chaque jour; hors plage, aucune réponse n’est envoyée.',
              style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
            ),
          ),
          const SizedBox(height: 18),
          _heading('Historique récent'),
          if (_history.isEmpty)
            _card(
              child: const Text(
                'Aucune réponse enregistrée.',
                style: TextStyle(color: _muted),
              ),
            )
          else
            ..._history.take(10).map(_historyTile),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () async {
              await _save();
              await _load();
            },
            icon: const Icon(Icons.save_outlined),
            label: const Text('Enregistrer les règles'),
            style: FilledButton.styleFrom(
              backgroundColor: _violet,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Android ne peut envoyer une réponse que si l’application source expose une action de réponse rapide.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }

  /// Bannière d'essai gratuit de 3 jours affichée aux non-abonnés.
  Widget _buildTrialBanner() {
    final days = _premium.daysRemainingInTrial;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6658F5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard, color: Color(0xFF6658F5), size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Essai gratuit de 3 jours activé !',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6658F5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Profitez de toutes les fonctionnalités Premium pendant encore '
            '$days jour${days > 1 ? 's' : ''}. Ensuite, l’abonnement sera requis.',
            style: const TextStyle(fontSize: 12, color: Colors.black87),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PremiumScreen()),
                );
              },
              child: const Text('Voir les offres Premium'),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _setupGuide() {
    final steps = <String, bool>{
      'Autoriser les notifications': _listenerGranted,
      'Ajouter la clé du fournisseur choisi':
          _hasApiKey && _apiKeyProvider == _config.provider,
      'Cocher une application': _config.packages.isNotEmpty,
      'Donner un horaire à un contact': _config.selectedContactIds.any(
        (id) => _config.contactSettings[id]?.windows.isNotEmpty ?? false,
      ),
    };
    final done = steps.values.where((ok) => ok).length;
    if (done == steps.length) return const [];
    return [
      _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Démarrage : $done/${steps.length}'),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: done / steps.length),
            const SizedBox(height: 8),
            for (final step in steps.entries)
              Text('${step.value ? '✓' : '○'} ${step.key}'),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ];
  }

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      title,
      style: const TextStyle(
        color: _ink,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _card({required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 2),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: _line),
    ),
    child: Material(color: Colors.transparent, child: child),
  );

  Widget _metric(String title, String value) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(color: _violet, fontSize: 22)),
        Text(title, style: const TextStyle(color: _muted, fontSize: 11)),
      ],
    ),
  );

  Widget _actionRow({
    required IconData icon,
    required String title,
    required String detail,
    required String action,
    required VoidCallback onTap,
  }) => Row(
    children: [
      Icon(icon, color: _violet),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ),
      ),
      TextButton(onPressed: onTap, child: Text(action)),
    ],
  );

  Widget _packageTile(String title, String package) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(package, style: const TextStyle(fontSize: 10)),
    value: _config.packages.contains(package),
    activeColor: _violet,
    onChanged: (_) => _togglePackage(package),
  );

  String _appLabel(String package) => switch (package) {
    'com.whatsapp' => 'WhatsApp',
    'com.facebook.orca' => 'Messenger',
    'org.telegram.messenger' => 'Telegram',
    'com.google.android.apps.messaging' => 'Google Messages',
    'com.samsung.android.messaging' => 'Samsung Messages',
    _ => package,
  };

  Widget _historyTile(Map<String, dynamic> item) {
    final contact = item['contact'] as String? ?? 'Contact';
    final reply = item['reply'] as String? ?? '';
    final timestamp = item['timestamp'] as num?;
    final time = timestamp == null
        ? ''
        : TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(timestamp.toInt()),
          ).format(context);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  contact,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(time, style: const TextStyle(color: _muted, fontSize: 11)),
            ],
          ),
          Text(reply, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _TextEditDialog extends StatefulWidget {
  const _TextEditDialog({
    required this.title,
    required this.initialText,
    required this.maxLines,
  });

  final String title;
  final String initialText;
  final int maxLines;

  @override
  State<_TextEditDialog> createState() => _TextEditDialogState();
}

class _TextEditDialogState extends State<_TextEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('autoreply-text-editor'),
      controller: _controller,
      maxLines: widget.maxLines,
      decoration: const InputDecoration(border: OutlineInputBorder()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Enregistrer'),
      ),
    ],
  );
}

class _ContactAutomationDialog extends StatefulWidget {
  const _ContactAutomationDialog({
    required this.contactName,
    required this.initialSettings,
  });

  final String contactName;
  final ContactAutomationSettings initialSettings;

  @override
  State<_ContactAutomationDialog> createState() =>
      _ContactAutomationDialogState();
}

class _ContactAutomationDialogState extends State<_ContactAutomationDialog> {
  late final TextEditingController _instructions;
  late String _relationship;
  late String _gender;
  late List<ReplyWindow> _windows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _instructions = TextEditingController(
      text: widget.initialSettings.instructions,
    );
    _relationship = widget.initialSettings.relationship;
    _gender = widget.initialSettings.gender;
    _windows = [...widget.initialSettings.windows];
  }

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickTime(int index, {required bool start}) async {
    final window = _windows[index];
    final value = start ? window.startMinute : window.endMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );
    if (picked == null || !mounted) return;
    final minute = picked.hour * 60 + picked.minute;
    setState(() {
      _windows[index] = ReplyWindow(
        startMinute: start ? minute : window.startMinute,
        endMinute: start ? window.endMinute : minute,
        profile: window.profile,
        delaySeconds: window.delaySeconds,
      );
      _error = null;
    });
  }

  bool _windowsOverlap() {
    for (var minute = 0; minute < 1440; minute++) {
      var active = 0;
      for (final window in _windows) {
        if (window.startMinute < window.endMinute
            ? minute >= window.startMinute && minute < window.endMinute
            : minute >= window.startMinute || minute < window.endMinute) {
          active++;
        }
      }
      if (active > 1) return true;
    }
    return false;
  }

  String _formatMinute(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  void _save() {
    if (_windows.any((window) => window.startMinute == window.endMinute)) {
      setState(
        () => _error = 'Le début et la fin d’une plage doivent différer.',
      );
      return;
    }
    if (_windowsOverlap()) {
      setState(
        () => _error = 'Les plages horaires ne doivent pas se chevaucher.',
      );
      return;
    }
    Navigator.pop(
      context,
      ContactAutomationSettings(
        relationship: _relationship,
        gender: _gender,
        instructions: _instructions.text.trim(),
        windows: _windows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.contactName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: const Key('autoreply-contact-relationship'),
              initialValue: _relationship,
              decoration: const InputDecoration(labelText: 'Relation'),
              items: _relationships.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _relationship = value);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: const Key('autoreply-contact-gender'),
              initialValue: _gender,
              decoration: const InputDecoration(
                labelText: 'Genre (facultatif, jamais deviné)',
              ),
              items: _genders.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _gender = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('autoreply-contact-instruction'),
              controller: _instructions,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Consigne personnelle',
                hintText: 'Ex. Reste naturel et réponds simplement.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Horaires quotidiens',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  key: const Key('autoreply-add-window'),
                  onPressed: () => setState(() {
                    _windows.add(
                      const ReplyWindow(
                        startMinute: 540,
                        endMinute: 1020,
                        profile: 'Amical / décontracté',
                      ),
                    );
                    _error = null;
                  }),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const Text(
              'Aucune plage = aucune réponse automatique. Les délais sont appliqués avant l’envoi.',
              style: TextStyle(color: _muted, fontSize: 11),
            ),
            for (var index = 0; index < _windows.length; index++)
              Card(
                  key: ObjectKey(_windows[index]),
                  margin: const EdgeInsets.only(top: 8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickTime(index, start: true),
                              child: Text(
                                _formatMinute(_windows[index].startMinute),
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text('à'),
                          ),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickTime(index, start: false),
                              child: Text(
                                _formatMinute(_windows[index].endMinute),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Supprimer cette plage',
                            onPressed: () =>
                                setState(() => _windows.removeAt(index)),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey('autoreply-window-style-$index'),
                        initialValue: _windows[index].profile,
                        decoration: const InputDecoration(
                          labelText: 'Style de réponse',
                        ),
                        items: _personalityProfiles
                            .map(
                              (profile) => DropdownMenuItem(
                                value: profile,
                                child: Text(profile),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          final old = _windows[index];
                          setState(
                            () => _windows[index] = ReplyWindow(
                              startMinute: old.startMinute,
                              endMinute: old.endMinute,
                              profile: value,
                              delaySeconds: old.delaySeconds,
                            ),
                          );
                        },
                      ),
                      DropdownButtonFormField<int>(
                        key: ValueKey('autoreply-window-delay-$index'),
                        initialValue: _windows[index].delaySeconds,
                        decoration: const InputDecoration(
                          labelText: 'Délai avant envoi',
                        ),
                        items:
                            const {
                                  0: 'Immédiat',
                                  30: '30 secondes',
                                  60: '1 minute',
                                  300: '5 minutes',
                                  900: '15 minutes',
                                  3600: '1 heure',
                                }.entries
                                .map(
                                  (entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          final old = _windows[index];
                          setState(
                            () => _windows[index] = ReplyWindow(
                              startMinute: old.startMinute,
                              endMinute: old.endMinute,
                              profile: old.profile,
                              delaySeconds: value,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _save, child: const Text('Enregistrer')),
    ],
  );
}
