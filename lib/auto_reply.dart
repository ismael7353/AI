import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.flowphone.flowphone/auto_reply');
const _violet = Color(0xFF6658F5);
const _ink = Color(0xFF20203A);
const _muted = Color(0xFF85859A);
const _line = Color(0xFFECECF2);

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
    this.contactInstructions = const {},
    this.keywords = const [],
    this.excludeGroups = true,
    this.maxConsecutive = 3,
    this.cooldownMinutes = 5,
    this.dailyLimit = 30,
    this.delaySeconds = 3,
    this.scheduleEnabled = false,
    this.startHour = 22,
    this.endHour = 8,
    this.days = const [1, 2, 3, 4, 5, 6, 7],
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
  final Map<String, String> contactInstructions;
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
    'contactInstructions': contactInstructions,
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
  };

  factory AutoReplyConfig.fromJson(
    Map<String, dynamic> json,
  ) => AutoReplyConfig(
    enabled: json['enabled'] as bool? ?? false,
    provider: json['provider'] as String? ?? 'OpenAI',
    model: json['model'] as String? ?? 'gpt-4o-mini',
    profile: json['profile'] as String? ?? 'Professionnel',
    instructions:
        json['instructions'] as String? ?? 'Réponds toujours en français.',
    length: json['length'] as String? ?? 'Courte',
    packages:
        (json['packages'] as List<dynamic>?)?.whereType<String>().toList() ??
        const [],
    filterMode: json['filterMode'] as String? ?? 'Tout le monde',
    contacts:
        (json['contacts'] as List<dynamic>?)?.whereType<String>().toList() ??
        const [],
    contactInstructions:
        (json['contactInstructions'] as Map<dynamic, dynamic>?)?.map(
          (key, value) => MapEntry('$key', '$value'),
        ) ??
        const {},
    keywords:
        (json['keywords'] as List<dynamic>?)?.whereType<String>().toList() ??
        const [],
    excludeGroups: json['excludeGroups'] as bool? ?? true,
    maxConsecutive: json['maxConsecutive'] as int? ?? 3,
    cooldownMinutes: json['cooldownMinutes'] as int? ?? 5,
    dailyLimit: json['dailyLimit'] as int? ?? 30,
    delaySeconds: json['delaySeconds'] as int? ?? 3,
    scheduleEnabled: json['scheduleEnabled'] as bool? ?? false,
    startHour: json['startHour'] as int? ?? 22,
    endHour: json['endHour'] as int? ?? 8,
    days:
        (json['days'] as List<dynamic>?)?.whereType<int>().toList() ??
        const [1, 2, 3, 4, 5, 6, 7],
  );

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
    Map<String, String>? contactInstructions,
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
    contactInstructions: contactInstructions ?? this.contactInstructions,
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
  );
}

class AutoReplyPage extends StatefulWidget {
  const AutoReplyPage({super.key});

  @override
  State<AutoReplyPage> createState() => _AutoReplyPageState();
}

class _AutoReplyPageState extends State<AutoReplyPage>
    with WidgetsBindingObserver {
  AutoReplyConfig _config = const AutoReplyConfig();
  bool _hasApiKey = false;
  String? _apiKeyProvider;
  bool _listenerGranted = false;
  int _sentToday = 0;
  List<Map<String, dynamic>> _history = [];
  final _instructions = TextEditingController();
  final _apiKey = TextEditingController();
  final _contacts = TextEditingController();
  final _keywords = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAccess();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _instructions.dispose();
    _apiKey.dispose();
    _contacts.dispose();
    _keywords.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('autoreply.config.v1');
    final config = saved == null
        ? const AutoReplyConfig()
        : AutoReplyConfig.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    bool granted = false;
    bool hasKey = false;
    String? keyProvider;
    Map<dynamic, dynamic>? stats;
    try {
      granted =
          await _channel.invokeMethod<bool>('hasNotificationAccess') ?? false;
      hasKey = await _channel.invokeMethod<bool>('hasApiKey') ?? false;
      keyProvider = await _channel.invokeMethod<String>('getApiKeyProvider');
      stats = await _channel.invokeMapMethod<dynamic, dynamic>('getStats');
    } on PlatformException {
      // The settings remain available in non-Android previews.
    } on MissingPluginException {
      // The native service is Android-only.
    }
    if (!mounted) return;
    setState(() {
      _config = config;
      _instructions.text = config.instructions;
      _contacts.text = config.contacts.join(', ');
      _keywords.text = config.keywords.join(', ');
      _listenerGranted = granted;
      _hasApiKey = hasKey;
      _apiKeyProvider = keyProvider;
      _sentToday = (stats?['sentToday'] as num?)?.toInt() ?? 0;
      _history = (stats?['history'] as List<dynamic>? ?? [])
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => item.map((key, value) => MapEntry('$key', value)))
          .toList();
    });
  }

  Future<void> _save({bool? enabled}) async {
    final updated = _config.copyWith(
      enabled: enabled,
      instructions: _instructions.text.trim(),
      contacts: _tokens(_contacts.text),
      keywords: _tokens(_keywords.text),
    );
    if (updated.enabled &&
        (!_listenerGranted ||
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('autoreply.config.v1', jsonEncode(updated.toJson()));
    setState(() => _config = updated);
    _message('Configuration enregistrée sur cet appareil.');
  }

  List<String> _tokens(String value) => value
      .split(RegExp(r'[,;\n]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toSet()
      .toList();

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
        contacts: _tokens(_contacts.text),
        keywords: _tokens(_keywords.text),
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

  Future<void> _deleteApiKey() async {
    try {
      await _channel.invokeMethod<void>('deleteApiKey');
      setState(() => _hasApiKey = false);
      await _save(enabled: false);
    } on PlatformException catch (error) {
      _message('Impossible de supprimer la clé : ${error.message}');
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

  Future<void> _editText(
    String title,
    TextEditingController controller, {
    int maxLines = 1,
  }) async {
    final draft = TextEditingController(text: controller.text);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: draft,
          autofocus: true,
          maxLines: maxLines,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.text),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (result != null) {
      controller.text = result;
      if (mounted) setState(() {});
    }
    draft.dispose();
  }

  Future<void> _editContactInstruction(String contact) async {
    final controller = TextEditingController(
      text: _config.contactInstructions[contact] ?? '',
    );
    final instruction = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Réponses à $contact'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Consigne personnalisée',
            hintText: 'Ex. Réponds avec plus de détails.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (instruction == null) return;
    final instructions = {..._config.contactInstructions};
    if (instruction.isEmpty) {
      instructions.remove(contact);
    } else {
      instructions[contact] = instruction;
    }
    setState(
      () => _config = _config.copyWith(contactInstructions: instructions),
    );
    await _save();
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
            'Le contenu des notifications sélectionnées sera transmis au fournisseur IA configuré. Les réponses pourront être envoyées automatiquement par l’application concernée. Vérifiez vos règles avant de continuer.',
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
              Expanded(child: _metric('Quota restant', '$remaining')),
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
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _config = _config.copyWith(
                          provider: value,
                          model: value == 'OpenAI'
                              ? 'gpt-4o-mini'
                              : 'gemini-2.0-flash',
                        );
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: _config.model,
                  decoration: const InputDecoration(
                    labelText: 'Modèle',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) =>
                      _config = _config.copyWith(model: value.trim()),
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
          _heading('Personnalité et règles'),
          _card(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _config.profile,
                  decoration: const InputDecoration(labelText: 'Personnalité'),
                  items:
                      const [
                            'Professionnel',
                            'Amical / décontracté',
                            'Sarcastique',
                            'Service client',
                            'Mode occupé',
                            'Personnalisé',
                          ]
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(
                        () => _config = _config.copyWith(profile: value),
                      );
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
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
                    }
                  },
                ),
                const SizedBox(height: 8),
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
                TextFormField(
                  controller: _contacts,
                  decoration: const InputDecoration(
                    labelText: 'Contacts (séparés par des virgules)',
                    hintText: 'Ex. Alex, +33123456789',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _config.filterMode,
                  decoration: const InputDecoration(
                    labelText: 'Filtre des contacts',
                  ),
                  items: const ['Tout le monde', 'Liste blanche', 'Liste noire']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(
                        () => _config = _config.copyWith(filterMode: value),
                      );
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _keywords,
                  decoration: const InputDecoration(
                    labelText: 'Mots-clés requis (séparés par des virgules)',
                    hintText: 'urgent, prix, disponible',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ignorer les discussions de groupe'),
                  value: _config.excludeGroups,
                  onChanged: (value) => setState(
                    () => _config = _config.copyWith(excludeGroups: value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _heading('Anti-spam et horaires'),
          _card(
            child: Column(
              children: [
                _numberSetting(
                  'Réponses consécutives max. par contact',
                  _config.maxConsecutive,
                  1,
                  10,
                  (value) => _config = _config.copyWith(maxConsecutive: value),
                ),
                _numberSetting(
                  'Refroidissement (minutes)',
                  _config.cooldownMinutes,
                  0,
                  1440,
                  (value) => _config = _config.copyWith(cooldownMinutes: value),
                ),
                _numberSetting(
                  'Limite quotidienne',
                  _config.dailyLimit,
                  1,
                  500,
                  (value) => _config = _config.copyWith(dailyLimit: value),
                ),
                _numberSetting(
                  'Délai avant envoi (secondes)',
                  _config.delaySeconds,
                  0,
                  30,
                  (value) => _config = _config.copyWith(delaySeconds: value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Planifier les heures actives'),
                  value: _config.scheduleEnabled,
                  onChanged: (value) => setState(
                    () => _config = _config.copyWith(scheduleEnabled: value),
                  ),
                ),
                if (_config.scheduleEnabled)
                  Row(
                    children: [
                      Expanded(
                        child: _hourPicker(
                          'Début',
                          _config.startHour,
                          (value) => setState(
                            () => _config = _config.copyWith(startHour: value),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _hourPicker(
                          'Fin',
                          _config.endHour,
                          (value) => setState(
                            () => _config = _config.copyWith(endHour: value),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_config.scheduleEnabled)
                  Wrap(
                    spacing: 2,
                    children: List.generate(7, (index) {
                      final day = index + 1;
                      final labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
                      return FilterChip(
                        label: Text(labels[index]),
                        selected: _config.days.contains(day),
                        onSelected: (selected) {
                          final days = [..._config.days];
                          selected ? days.add(day) : days.remove(day);
                          setState(
                            () => _config = _config.copyWith(days: days),
                          );
                        },
                      );
                    }),
                  ),
              ],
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
            'Le service Android ne peut répondre que si la notification expose une action de réponse rapide. Les noms de contacts sont comparés au titre de notification; Android ne fournit pas toujours un identifiant fiable.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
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

  Widget _numberSetting(
    String title,
    int value,
    int min,
    int max,
    ValueChanged<int> update,
  ) => Row(
    children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 12))),
      IconButton(
        onPressed: value <= min
            ? null
            : () => setState(() => update(value - 1)),
        icon: const Icon(Icons.remove_circle_outline, size: 20),
      ),
      Text('$value'),
      IconButton(
        onPressed: value >= max
            ? null
            : () => setState(() => update(value + 1)),
        icon: const Icon(Icons.add_circle_outline, size: 20),
      ),
    ],
  );

  Widget _hourPicker(String title, int hour, ValueChanged<int> update) =>
      OutlinedButton(
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: hour, minute: 0),
          );
          if (picked != null) update(picked.hour);
        },
        child: Text('$title · ${hour.toString().padLeft(2, '0')}:00'),
      );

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
              IconButton(
                tooltip: 'Corriger les prochaines réponses à ce contact',
                onPressed: () => _editContactInstruction(contact),
                icon: const Icon(Icons.edit_note_outlined, size: 18),
              ),
              IconButton(
                tooltip: 'Désactiver pour ce contact',
                onPressed: () async {
                  final contacts = {..._config.contacts, contact}.toList();
                  setState(() {
                    _config = _config.copyWith(
                      contacts: contacts,
                      filterMode: 'Liste noire',
                    );
                    _contacts.text = contacts.join(', ');
                  });
                  await _save();
                },
                icon: const Icon(Icons.block_outlined, size: 18),
              ),
            ],
          ),
          Text(reply, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
