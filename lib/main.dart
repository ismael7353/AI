import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flowphone/auto_reply.dart';
import 'package:flowphone/automation_engine.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ink = Color(0xFF20203A);
const purple = Color(0xFF6658F5);
const lilac = Color(0xFFEDEBFF);
const page = Color(0xFFF7F7FB);
const muted = Color(0xFF85859A);
const green = Color(0xFF23865B);
const greenWash = Color(0xFFE5F6ED);
const line = Color(0xFFECECF2);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FlowPhoneApp());
}

class FlowNode {
  FlowNode({required this.type, required this.title, required this.detail});

  final String type;
  String title;
  String detail;

  Map<String, Object?> toJson() => {
    'type': type,
    'title': title,
    'detail': detail,
  };

  factory FlowNode.fromJson(Map<String, dynamic> json) => FlowNode(
    type: json['type'] as String? ?? 'action',
    title: json['title'] as String? ?? 'Étape',
    detail: json['detail'] as String? ?? '',
  );
}

class FlowItem {
  FlowItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.icon,
    required this.active,
    required this.nodes,
    this.runs = 0,
    this.lastRun,
  });

  final String id;
  String name;
  String description;
  String category;
  String icon;
  bool active;
  int runs;
  DateTime? lastRun;
  List<FlowNode> nodes;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'category': category,
    'icon': icon,
    'active': active,
    'runs': runs,
    'lastRun': lastRun?.toIso8601String(),
    'nodes': nodes.map((node) => node.toJson()).toList(),
  };

  factory FlowItem.fromJson(Map<String, dynamic> json) => FlowItem(
    id:
        json['id'] as String? ??
        DateTime.now().microsecondsSinceEpoch.toString(),
    name: json['name'] as String? ?? 'Nouvelle automatisation',
    description: json['description'] as String? ?? '',
    category: json['category'] as String? ?? 'Personnel',
    icon: json['icon'] as String? ?? 'spark',
    active: json['active'] as bool? ?? false,
    runs: json['runs'] as int? ?? 0,
    lastRun: DateTime.tryParse(json['lastRun'] as String? ?? ''),
    nodes: (json['nodes'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FlowNode.fromJson)
        .toList(),
  );
}

class RunRecord {
  const RunRecord({
    required this.flowName,
    required this.time,
    required this.steps,
    required this.success,
    this.details = const [],
    this.durationMs = 0,
    this.error,
  });

  final String flowName;
  final DateTime time;
  final int steps;
  final bool success;
  final List<String> details;
  final int durationMs;
  final String? error;

  Map<String, Object?> toJson() => {
    'flowName': flowName,
    'time': time.toIso8601String(),
    'steps': steps,
    'success': success,
    'details': details,
    'durationMs': durationMs,
    'error': error,
  };

  factory RunRecord.fromJson(Map<String, dynamic> json) => RunRecord(
    flowName: json['flowName'] as String? ?? 'Automatisation',
    time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
    steps: json['steps'] as int? ?? 0,
    success: json['success'] as bool? ?? true,
    details: (json['details'] as List<dynamic>? ?? []).cast<String>(),
    durationMs: json['durationMs'] as int? ?? 0,
    error: json['error'] as String?,
  );
}

class FlowPhoneApp extends StatefulWidget {
  const FlowPhoneApp({super.key});

  @override
  State<FlowPhoneApp> createState() => _FlowPhoneAppState();
}

class _FlowPhoneAppState extends State<FlowPhoneApp> {
  final _scaffoldKey = GlobalKey<ScaffoldMessengerState>();
  final _navigatorKey = GlobalKey<NavigatorState>();
  List<FlowItem> _flows = [];
  List<RunRecord> _runs = [];
  bool _loading = true;
  int _tab = 0;
  String _query = '';
  String? _runningId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFlows = prefs.getString('flowphone.flows.v1');
      final savedRuns = prefs.getString('flowphone.runs.v1');
      final decodedFlows = savedFlows == null
          ? <FlowItem>[]
          : (jsonDecode(savedFlows) as List<dynamic>)
                .whereType<Map<String, dynamic>>()
                .map(FlowItem.fromJson)
                .toList();
      final decodedRuns = savedRuns == null
          ? <RunRecord>[]
          : (jsonDecode(savedRuns) as List<dynamic>)
                .whereType<Map<String, dynamic>>()
                .map(RunRecord.fromJson)
                .toList();
      if (!mounted) return;
      setState(() {
        _flows = decodedFlows.isEmpty ? _starterFlows() : decodedFlows;
        _runs = decodedRuns;
        _loading = false;
      });
      if (decodedFlows.isEmpty) await _persist();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _flows = _starterFlows();
        _loading = false;
      });
      _notice('Impossible de lire les données locales : $error');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'flowphone.flows.v1',
        jsonEncode(_flows.map((flow) => flow.toJson()).toList()),
      );
      await prefs.setString(
        'flowphone.runs.v1',
        jsonEncode(_runs.map((run) => run.toJson()).toList()),
      );
    } catch (error) {
      _notice('La sauvegarde locale a échoué : $error');
    }
  }

  List<FlowItem> _starterFlows() => [
    FlowItem(
      id: 'starter-focus',
      name: 'Mon temps focus',
      description: 'Un rappel pour protéger vos moments importants.',
      category: 'Productivité',
      icon: 'focus',
      active: true,
      runs: 12,
      lastRun: DateTime.now().subtract(const Duration(hours: 2)),
      nodes: [
        FlowNode(
          type: 'trigger',
          title: 'Déclencheur manuel',
          detail: 'Lancement depuis Flowphone',
        ),
        FlowNode(
          type: 'condition',
          title: 'Vérifier le contexte',
          detail: '{{trigger.manual}} == true',
        ),
        FlowNode(
          type: 'notification',
          title: 'Afficher un rappel',
          detail: 'Place à votre priorité du jour ✨',
        ),
      ],
    ),
    FlowItem(
      id: 'starter-day',
      name: 'Bien démarrer la journée',
      description: 'Une petite intention pour commencer sereinement.',
      category: 'Quotidien',
      icon: 'sun',
      active: true,
      runs: 8,
      lastRun: DateTime.now().subtract(const Duration(days: 1)),
      nodes: [
        FlowNode(
          type: 'trigger',
          title: 'Déclencheur manuel',
          detail: 'Lancement depuis Flowphone',
        ),
        FlowNode(
          type: 'notification',
          title: 'Afficher un rappel',
          detail: 'Prenez un instant pour vous ☀️',
        ),
      ],
    ),
    FlowItem(
      id: 'starter-ideas',
      name: 'Capturer une idée',
      description: 'Gardez une pensée à portée de main.',
      category: 'Personnel',
      icon: 'note',
      active: false,
      runs: 3,
      nodes: [
        FlowNode(
          type: 'trigger',
          title: 'Déclencheur manuel',
          detail: 'Lancement depuis Flowphone',
        ),
        FlowNode(
          type: 'variable',
          title: 'Ajouter une note',
          detail: 'Une idée à ne pas oublier',
        ),
      ],
    ),
  ];

  void _notice(String message) {
    _scaffoldKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openCreate() {
    showModalBottomSheet<void>(
      context: _navigatorKey.currentContext ?? context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CreateFlowSheet(
        onBlank: () {
          Navigator.pop(context);
          _createFlow();
        },
        onTemplate: (template) {
          Navigator.pop(context);
          _createFromTemplate(template);
        },
      ),
    );
  }

  Future<void> _createFlow() async {
    final draft = await showDialog<FlowItem>(
      context: _navigatorKey.currentContext ?? context,
      builder: (context) => const FlowNameDialog(),
    );
    if (draft == null) return;
    setState(() {
      _flows.insert(0, draft);
      _tab = 1;
    });
    await _persist();
    _editFlow(draft);
  }

  Future<void> _createFromTemplate(FlowItem template) async {
    final flow = FlowItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: template.name,
      description: template.description,
      category: template.category,
      icon: template.icon,
      active: false,
      nodes: template.nodes
          .map(
            (node) => FlowNode(
              type: node.type,
              title: node.title,
              detail: node.detail,
            ),
          )
          .toList(),
    );
    setState(() {
      _flows.insert(0, flow);
      _tab = 1;
    });
    await _persist();
    _editFlow(flow);
  }

  Future<void> _editFlow(FlowItem flow) async {
    await showModalBottomSheet<void>(
      context: _navigatorKey.currentContext ?? context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FlowEditorSheet(
        flow: flow,
        onChanged: () {
          setState(() {});
          _persist();
        },
        onRun: () {
          Navigator.pop(context);
          _runFlow(flow);
        },
        onDelete: () {
          Navigator.pop(context);
          _deleteFlow(flow);
        },
      ),
    );
  }

  Future<void> _deleteFlow(FlowItem flow) async {
    final confirmed = await showDialog<bool>(
      context: _navigatorKey.currentContext ?? context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce scénario ?'),
        content: Text('« ${flow.name} » sera supprimé de cet appareil.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC84545),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _flows.removeWhere((item) => item.id == flow.id));
    await _persist();
  }

  Future<void> _runFlow(FlowItem flow) async {
    if (_runningId != null) return;
    setState(() => _runningId = flow.id);
    final execution = await AutomationEngine().execute(
      flow.nodes
          .map(
            (node) => AutomationStep(
              type: node.type,
              title: node.title,
              detail: node.detail,
            ),
          )
          .toList(),
      onNotification: _notice,
    );
    if (!mounted) return;
    final now = DateTime.now();
    setState(() {
      flow.runs++;
      flow.lastRun = now;
      _runningId = null;
      _runs.insert(
        0,
        RunRecord(
          flowName: flow.name,
          time: now,
          steps: execution.completedSteps,
          success: execution.succeeded,
          details: execution.steps
              .map(
                (step) => '${step.status.name}: ${step.title} — ${step.output}',
              )
              .toList(),
          durationMs: execution.duration.inMilliseconds,
          error: execution.error,
        ),
      );
      if (_runs.length > 100) _runs = _runs.take(100).toList();
    });
    await _persist();
    if (execution.succeeded) {
      _notice(
        execution.stoppedByCondition
            ? 'Scénario arrêté par une condition.'
            : 'Test terminé · ${execution.completedSteps} bloc${execution.completedSteps == 1 ? '' : 's'} exécuté${execution.completedSteps == 1 ? '' : 's'}.',
      );
    } else {
      _notice('Échec du test : ${execution.error}');
    }
  }

  Future<void> _toggleFlow(FlowItem flow) async {
    setState(() => flow.active = !flow.active);
    await _persist();
  }

  Future<void> _exportFlows() async {
    final payload = const JsonEncoder.withIndent('  ').convert({
      'format': 'flowphone-workflows',
      'version': 1,
      'workflows': _flows.map((flow) => flow.toJson()).toList(),
    });
    await Clipboard.setData(ClipboardData(text: payload));
    _notice('Export JSON copié dans le presse-papiers.');
  }

  Future<void> _importFlows() async {
    final source = await showDialog<String>(
      context: _navigatorKey.currentContext ?? context,
      builder: (context) => const _ImportFlowsDialog(),
    );
    if (source == null) return;
    try {
      final imported = _decodeWorkflowImport(source);
      setState(() {
        _flows.insertAll(0, imported);
        _tab = 1;
      });
      await _persist();
      _notice(
        '${imported.length} scénario${imported.length == 1 ? '' : 's'} importé${imported.length == 1 ? '' : 's'}. Ils restent désactivés.',
      );
    } on FormatException catch (error) {
      _notice('Import refusé : ${error.message}');
    } on TypeError {
      _notice('Import refusé : le JSON ne respecte pas le format Flowphone.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: page,
      colorScheme: ColorScheme.fromSeed(
        seedColor: purple,
        primary: purple,
        surface: Colors.white,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'AutoReply AI · Flowphone',
      debugShowCheckedModeBanner: false,
      theme: theme,
      scaffoldMessengerKey: _scaffoldKey,
      home: Scaffold(
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: purple))
              : IndexedStack(
                  index: _tab,
                  children: [
                    HomePage(
                      flows: _flows,
                      runs: _runs,
                      runningId: _runningId,
                      onCreate: _openCreate,
                      onOpenFlow: _editFlow,
                      onRun: _runFlow,
                      onToggle: _toggleFlow,
                      onSeeFlows: () => setState(() => _tab = 1),
                      onSeeHistory: () => setState(() => _tab = 4),
                    ),
                    FlowsPage(
                      flows: _flows,
                      query: _query,
                      runningId: _runningId,
                      onQuery: (value) => setState(() => _query = value),
                      onCreate: _openCreate,
                      onOpen: _editFlow,
                      onRun: _runFlow,
                      onToggle: _toggleFlow,
                      onImport: _importFlows,
                      onExport: _exportFlows,
                    ),
                    const SizedBox.shrink(),
                    const AutoReplyPage(),
                    HistoryPage(runs: _runs),
                    const SettingsPage(),
                  ],
                ),
        ),
        bottomNavigationBar: _loading
            ? null
            : _BottomBar(
                selected: _tab,
                onSelect: (index) {
                  if (index == 2) {
                    _openCreate();
                  } else {
                    setState(() => _tab = index);
                  }
                },
              ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: line)),
    ),
    padding: const EdgeInsets.fromLTRB(5, 8, 5, 5),
    child: SafeArea(
      top: false,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon: Icons.grid_view_rounded,
            label: 'Accueil',
            active: selected == 0,
            onTap: () => onSelect(0),
          ),
          _NavItem(
            icon: Icons.account_tree_rounded,
            label: 'Scénarios',
            active: selected == 1,
            onTap: () => onSelect(1),
          ),
          InkWell(
            onTap: () => onSelect(2),
            borderRadius: BorderRadius.circular(19),
            child: Container(
              width: 52,
              height: 48,
              decoration: BoxDecoration(
                color: purple,
                borderRadius: BorderRadius.circular(17),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 29,
              ),
            ),
          ),
          _NavItem(
            icon: Icons.auto_awesome_rounded,
            label: 'AutoReply',
            active: selected == 3,
            onTap: () => onSelect(3),
          ),
          _NavItem(
            icon: Icons.receipt_long_rounded,
            label: 'Journal',
            active: selected == 4,
            onTap: () => onSelect(4),
          ),
          _NavItem(
            icon: Icons.tune_rounded,
            label: 'Réglages',
            active: selected == 5,
            onTap: () => onSelect(5),
          ),
        ],
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: SizedBox(
      width: 62,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: active ? purple : muted),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? purple : muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.flows,
    required this.runs,
    required this.runningId,
    required this.onCreate,
    required this.onOpenFlow,
    required this.onRun,
    required this.onToggle,
    required this.onSeeFlows,
    required this.onSeeHistory,
  });

  final List<FlowItem> flows;
  final List<RunRecord> runs;
  final String? runningId;
  final VoidCallback onCreate;
  final ValueChanged<FlowItem> onOpenFlow;
  final ValueChanged<FlowItem> onRun;
  final ValueChanged<FlowItem> onToggle;
  final VoidCallback onSeeFlows;
  final VoidCallback onSeeHistory;

  @override
  Widget build(BuildContext context) {
    final activeCount = flows.where((flow) => flow.active).length;
    final todayRuns = runs
        .where((run) => _sameDay(run.time, DateTime.now()))
        .length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
      children: [
        _TopBrand(),
        const SizedBox(height: 26),
        Text(
          _greeting(),
          style: const TextStyle(
            color: muted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Faites place au flow.',
          style: TextStyle(
            color: ink,
            fontSize: 28,
            height: 1.14,
            fontWeight: FontWeight.w800,
            letterSpacing: -.7,
          ),
        ),
        const SizedBox(height: 19),
        _HeroCard(onCreate: onCreate),
        const SizedBox(height: 19),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Scénarios actifs',
                value: '$activeCount',
                icon: Icons.bolt_rounded,
                tint: lilac,
                accent: purple,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: _MetricCard(
                label: 'Tests aujourd’hui',
                value: '$todayRuns',
                icon: Icons.check_circle_outline_rounded,
                tint: greenWash,
                accent: green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        _SectionHeading(
          title: 'Vos scénarios',
          action: 'Tout voir',
          onTap: onSeeFlows,
        ),
        const SizedBox(height: 12),
        if (flows.isEmpty)
          _EmptyCard(onCreate: onCreate)
        else
          ...flows
              .take(3)
              .map(
                (flow) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FlowCard(
                    flow: flow,
                    running: runningId == flow.id,
                    onOpen: () => onOpenFlow(flow),
                    onRun: () => onRun(flow),
                    onToggle: () => onToggle(flow),
                  ),
                ),
              ),
        const SizedBox(height: 11),
        _SectionHeading(
          title: 'Activité récente',
          action: 'Journal',
          onTap: onSeeHistory,
        ),
        const SizedBox(height: 12),
        if (runs.isEmpty)
          const _QuietCard(
            icon: Icons.history_rounded,
            title: 'Tout est calme ici',
            detail: 'Lancez un test pour voir son déroulé dans le journal.',
          )
        else
          ...runs.take(2).map((run) => _RunTile(run: run)),
        const SizedBox(height: 20),
        const _LocalInfoBanner(),
      ],
    );
  }
}

class _TopBrand extends StatelessWidget {
  const _TopBrand();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: purple,
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
      ),
      const SizedBox(width: 9),
      const Text(
        'flowphone',
        style: TextStyle(
          fontSize: 19,
          color: ink,
          fontWeight: FontWeight.w800,
          letterSpacing: -.5,
        ),
      ),
      const Spacer(),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: line),
        ),
        child: const Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 14, color: green),
            SizedBox(width: 5),
            Text(
              'Local',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFFFE9DF),
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Icon(
          Icons.waving_hand_rounded,
          size: 18,
          color: Color(0xFFCF7146),
        ),
      ),
    ],
  );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(21),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF6254F4), Color(0xFF887CFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(23),
      boxShadow: [
        BoxShadow(
          color: purple.withValues(alpha: .19),
          blurRadius: 22,
          offset: const Offset(0, 9),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -10,
          top: -19,
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 114,
            color: Colors.white.withValues(alpha: .12),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .17),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'VOTRE ESPACE AUTOMATISATION',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 13),
            const Text(
              'Les petites tâches,\nà votre façon.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 23,
                height: 1.12,
                letterSpacing: -.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Créez un scénario simple et gardez le contrôle.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: .86),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 17),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Créer un scénario'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: purple,
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.accent,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 29,
              height: 29,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: accent),
            ),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                color: ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.action,
    required this.onTap,
  });
  final String title;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(
          color: ink,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: -.3,
        ),
      ),
      const Spacer(),
      InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Text(
              action,
              style: const TextStyle(
                color: purple,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.arrow_forward_rounded, size: 14, color: purple),
          ],
        ),
      ),
    ],
  );
}

class FlowCard extends StatelessWidget {
  const FlowCard({
    super.key,
    required this.flow,
    required this.running,
    required this.onOpen,
    required this.onRun,
    required this.onToggle,
  });
  final FlowItem flow;
  final bool running;
  final VoidCallback onOpen;
  final VoidCallback onRun;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final tint = flow.active ? lilac : const Color(0xFFF0F0F4);
    final accent = flow.active ? purple : muted;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: line),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FlowIcon(
                    name: flow.icon,
                    background: tint,
                    foreground: accent,
                    size: 43,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          flow.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          flow.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            _StatusPill(active: flow.active),
                            const SizedBox(width: 7),
                            Text(
                              '${flow.nodes.length} blocs',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: flow.active,
                    onChanged: (_) => onToggle(),
                    activeTrackColor: purple,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1, color: line),
              ),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: muted.withValues(alpha: .85),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      flow.lastRun == null
                          ? 'Jamais testé'
                          : 'Testé ${_relativeTime(flow.lastRun!)}',
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: running ? null : onRun,
                    icon: Icon(
                      running
                          ? Icons.hourglass_top_rounded
                          : Icons.play_arrow_rounded,
                      size: 17,
                    ),
                    label: Text(running ? 'En cours' : 'Tester'),
                    style: TextButton.styleFrom(
                      foregroundColor: purple,
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      minimumSize: const Size(0, 32),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active});
  final bool active;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: active ? greenWash : const Color(0xFFF1F1F4),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: active ? green : muted,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          active ? 'Actif' : 'En pause',
          style: TextStyle(
            color: active ? green : muted,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _FlowIcon extends StatelessWidget {
  const _FlowIcon({
    required this.name,
    required this.background,
    required this.foreground,
    this.size = 46,
  });
  final String name;
  final Color background;
  final Color foreground;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size * .31),
    ),
    child: Icon(_iconFor(name), color: foreground, size: size * .5),
  );
}

IconData _iconFor(String name) => switch (name) {
  'sun' => Icons.wb_sunny_rounded,
  'note' => Icons.edit_note_rounded,
  'focus' => Icons.center_focus_strong_rounded,
  'wallet' => Icons.account_balance_wallet_rounded,
  'mail' => Icons.mark_email_unread_rounded,
  'calendar' => Icons.calendar_month_rounded,
  'spark' => Icons.auto_awesome_rounded,
  _ => Icons.bolt_rounded,
};

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.onCreate});
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => _QuietCard(
    icon: Icons.account_tree_outlined,
    title: 'Votre premier scénario vous attend',
    detail: 'Commencez par un petit rappel ou une idée.',
    action: 'Créer',
    onAction: onCreate,
  );
}

class _QuietCard extends StatelessWidget {
  const _QuietCard({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String detail;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: line),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: lilac,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: purple, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: const TextStyle(color: muted, fontSize: 10.5),
              ),
            ],
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class _LocalInfoBanner extends StatelessWidget {
  const _LocalInfoBanner();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFF0EFFD),
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Row(
      children: [
        Icon(Icons.shield_outlined, size: 18, color: purple),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'Vos scénarios restent sur cet appareil. Aucune connexion requise.',
            style: TextStyle(
              color: ink,
              fontSize: 10.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class FlowsPage extends StatelessWidget {
  const FlowsPage({
    super.key,
    required this.flows,
    required this.query,
    required this.runningId,
    required this.onQuery,
    required this.onCreate,
    required this.onOpen,
    required this.onRun,
    required this.onToggle,
    required this.onImport,
    required this.onExport,
  });
  final List<FlowItem> flows;
  final String query;
  final String? runningId;
  final ValueChanged<String> onQuery;
  final VoidCallback onCreate;
  final ValueChanged<FlowItem> onOpen;
  final ValueChanged<FlowItem> onRun;
  final ValueChanged<FlowItem> onToggle;
  final VoidCallback onImport;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final visible = flows
        .where(
          (flow) => '${flow.name} ${flow.description} ${flow.category}'
              .toLowerCase()
              .contains(query.toLowerCase()),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        const _PageTitle(
          eyebrow: 'VOTRE ESPACE',
          title: 'Scénarios',
          subtitle: 'Composez votre quotidien, bloc après bloc.',
        ),
        const SizedBox(height: 18),
        TextField(
          onChanged: onQuery,
          decoration: InputDecoration(
            hintText: 'Rechercher un scénario',
            hintStyle: const TextStyle(fontSize: 13, color: muted),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: muted,
              size: 20,
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(color: purple),
            ),
          ),
        ),
        const SizedBox(height: 17),
        Row(
          children: [
            Text(
              '${visible.length} scénario${visible.length == 1 ? '' : 's'}',
              style: const TextStyle(
                color: ink,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: onExport,
              tooltip: 'Exporter en JSON',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.ios_share_rounded, size: 19),
            ),
            IconButton(
              onPressed: onImport,
              tooltip: 'Importer un JSON',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.file_download_outlined, size: 20),
            ),
            TextButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Nouveau'),
            ),
          ],
        ),
        if (visible.isEmpty)
          _QuietCard(
            icon: Icons.search_off_rounded,
            title: 'Aucun résultat',
            detail: 'Essayez un autre mot-clé.',
          )
        else
          ...visible.map(
            (flow) => Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: FlowCard(
                flow: flow,
                running: runningId == flow.id,
                onOpen: () => onOpen(flow),
                onRun: () => onRun(flow),
                onToggle: () => onToggle(flow),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const _LocalInfoBanner(),
      ],
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });
  final String eyebrow;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow,
        style: const TextStyle(
          fontSize: 10,
          color: purple,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        title,
        style: const TextStyle(
          color: ink,
          fontSize: 27,
          fontWeight: FontWeight.w800,
          letterSpacing: -.6,
        ),
      ),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: muted, fontSize: 12)),
    ],
  );
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.runs});
  final List<RunRecord> runs;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
    children: [
      const _PageTitle(
        eyebrow: 'TOUT SOUS CONTRÔLE',
        title: 'Journal',
        subtitle: 'L’historique des tests lancés sur cet appareil.',
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.insights_rounded,
                color: Color(0xFFB7B0FF),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${runs.length} test${runs.length == 1 ? '' : 's'} enregistré${runs.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Les données sont stockées localement.',
                    style: TextStyle(color: Color(0xFFBEBECD), fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 19),
      if (runs.isEmpty)
        const _QuietCard(
          icon: Icons.history_rounded,
          title: 'Pas encore de test',
          detail: 'Ouvrez un scénario et appuyez sur « Tester ».',
        )
      else
        ...runs.map((run) => _RunTile(run: run, expanded: true)),
      const SizedBox(height: 16),
      const _LocalInfoBanner(),
    ],
  );
}

class _RunTile extends StatelessWidget {
  const _RunTile({required this.run, this.expanded = false});
  final RunRecord run;
  final bool expanded;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: line),
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: run.success ? greenWash : const Color(0xFFFFEEEE),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            run.success ? Icons.check_rounded : Icons.error_outline_rounded,
            color: run.success ? green : Colors.red,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                run.flowName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${_dateLabel(run.time)} · ${run.steps} bloc${run.steps == 1 ? '' : 's'} · ${run.durationMs} ms',
                style: const TextStyle(color: muted, fontSize: 10),
              ),
              if (expanded && run.error != null) ...[
                const SizedBox(height: 4),
                Text(
                  run.error!,
                  style: const TextStyle(
                    color: Color(0xFFC84545),
                    fontSize: 10,
                  ),
                ),
              ],
              if (expanded && run.details.isNotEmpty) ...[
                const SizedBox(height: 7),
                ...run.details.map(
                  (detail) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 9.5),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
    children: [
      const _PageTitle(
        eyebrow: 'À VOTRE RYTHME',
        title: 'Réglages',
        subtitle: 'Transparence et contrôle, dès le départ.',
      ),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6658F5), Color(0xFF8980FF)],
          ),
          borderRadius: BorderRadius.circular(21),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_moon_rounded, color: Colors.white, size: 26),
            SizedBox(height: 11),
            Text(
              'Privé par défaut.',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Les scénarios et règles restent sur cet appareil. Si vous activez AutoReply AI, le texte des notifications sélectionnées est envoyé au fournisseur IA choisi.',
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.45),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const _SettingRow(
        icon: Icons.storage_rounded,
        title: 'Stockage',
        subtitle: 'Données locales sur cet appareil',
        trailing: 'Local',
        tint: greenWash,
        accent: green,
      ),
      const _SettingRow(
        icon: Icons.notifications_none_rounded,
        title: 'Accès notifications',
        subtitle: 'Consentement Android requis pour AutoReply AI',
        trailing: 'Optionnel',
        tint: lilac,
        accent: purple,
      ),
      const _SettingRow(
        icon: Icons.hub_outlined,
        title: 'Connecteurs',
        subtitle: 'Aucun compte tiers connecté',
        trailing: '0 connecté',
        tint: Color(0xFFFFF1E6),
        accent: Color(0xFFCE7944),
      ),
      const _SettingRow(
        icon: Icons.auto_awesome_outlined,
        title: 'Assistant IA',
        subtitle: 'Configuration et clé dans l’onglet AutoReply',
        trailing: 'Désactivé par défaut',
        tint: Color(0xFFEAF2FF),
        accent: Color(0xFF477BC8),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: line),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'À propos de cette version',
              style: TextStyle(
                color: ink,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 7),
            Text(
              'Les scénarios Flowphone s’exécutent localement lorsque vous lancez un test. AutoReply AI est une fonction Android distincte, désactivée par défaut : elle nécessite l’autorisation Notification access et envoie les messages sélectionnés au fournisseur choisi afin de générer une réponse. Consultez les règles, le quota et l’historique avant de l’activer.',
              style: TextStyle(color: muted, fontSize: 10.5, height: 1.45),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.tint,
    required this.accent,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final Color tint;
  final Color accent;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: line),
    ),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: ink,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 9.5),
              ),
            ],
          ),
        ),
        Text(
          trailing,
          style: TextStyle(
            color: accent,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class CreateFlowSheet extends StatelessWidget {
  const CreateFlowSheet({
    super.key,
    required this.onBlank,
    required this.onTemplate,
  });
  final VoidCallback onBlank;
  final ValueChanged<FlowItem> onTemplate;
  @override
  Widget build(BuildContext context) {
    final templates = _templates();
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: page,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 39,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8D8E0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'On commence comment ?',
              style: TextStyle(
                color: ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Choisissez un point de départ. Vous pourrez tout modifier.',
              style: TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: onBlank,
              borderRadius: BorderRadius.circular(17),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: purple,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Partir de zéro',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Donnez un nom à votre scénario',
                            style: TextStyle(
                              color: Color(0xFFE4E1FF),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'OU CHOISIR UN MODÈLE',
              style: TextStyle(
                color: muted,
                fontSize: 9,
                letterSpacing: .9,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            ...templates.map(
              (template) => ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 1),
                leading: _FlowIcon(
                  name: template.icon,
                  background: lilac,
                  foreground: purple,
                  size: 39,
                ),
                title: Text(
                  template.name,
                  style: const TextStyle(
                    color: ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  template.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: muted),
                onTap: () => onTemplate(template),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<FlowItem> _templates() => [
  FlowItem(
    id: 'template-focus',
    name: 'Pause focus',
    description: 'Ajoutez un rappel à votre routine.',
    category: 'Productivité',
    icon: 'focus',
    active: false,
    nodes: [
      FlowNode(
        type: 'trigger',
        title: 'Déclencheur manuel',
        detail: 'Lancement depuis Flowphone',
      ),
      FlowNode(
        type: 'condition',
        title: 'Vérifier le contexte',
        detail: '{{trigger.manual}} == true',
      ),
      FlowNode(
        type: 'notification',
        title: 'Afficher un rappel',
        detail: 'Une chose à la fois. Vous gérez.',
      ),
    ],
  ),
  FlowItem(
    id: 'template-note',
    name: 'Petite idée',
    description: 'Ajoutez une note à votre scénario.',
    category: 'Personnel',
    icon: 'note',
    active: false,
    nodes: [
      FlowNode(
        type: 'trigger',
        title: 'Déclencheur manuel',
        detail: 'Lancement depuis Flowphone',
      ),
      FlowNode(
        type: 'variable',
        title: 'Ajouter une note',
        detail: 'Modifiez ce texte dans le bloc.',
      ),
    ],
  ),
  FlowItem(
    id: 'template-morning',
    name: 'Rituel du matin',
    description: 'Un message doux pour commencer.',
    category: 'Quotidien',
    icon: 'sun',
    active: false,
    nodes: [
      FlowNode(
        type: 'trigger',
        title: 'Déclencheur manuel',
        detail: 'Lancement depuis Flowphone',
      ),
      FlowNode(
        type: 'notification',
        title: 'Afficher un rappel',
        detail: 'Une nouvelle journée, à votre rythme ☀️',
      ),
    ],
  ),
];

class FlowNameDialog extends StatefulWidget {
  const FlowNameDialog({super.key});
  @override
  State<FlowNameDialog> createState() => _FlowNameDialogState();
}

class _FlowNameDialogState extends State<FlowNameDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nouveau scénario'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nom',
            hintText: 'Ex. Ma routine du soir',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _description,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Description',
            hintText: 'À quoi sert ce scénario ?',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                FlowItem(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  name: _name.text.trim(),
                  description: _description.text.trim().isEmpty
                      ? 'Mon nouveau scénario.'
                      : _description.text.trim(),
                  category: 'Personnel',
                  icon: 'spark',
                  active: false,
                  nodes: [
                    FlowNode(
                      type: 'trigger',
                      title: 'Déclencheur manuel',
                      detail: 'Lancement depuis Flowphone',
                    ),
                  ],
                ),
              ),
        child: const Text('Continuer'),
      ),
    ],
  );
}

class _ImportFlowsDialog extends StatefulWidget {
  const _ImportFlowsDialog();

  @override
  State<_ImportFlowsDialog> createState() => _ImportFlowsDialogState();
}

class _ImportFlowsDialogState extends State<_ImportFlowsDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteClipboard() async {
    final clipboard = await Clipboard.getData('text/plain');
    if (clipboard == null || !mounted) return;
    setState(() => _controller.text = clipboard.text ?? '');
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Importer des scénarios'),
    content: SizedBox(
      width: 420,
      child: TextField(
        key: const Key('workflow-import-input'),
        controller: _controller,
        autofocus: true,
        minLines: 5,
        maxLines: 10,
        decoration: const InputDecoration(
          hintText: 'Collez ici le JSON exporté depuis Flowphone.',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton.icon(
        onPressed: _pasteClipboard,
        icon: const Icon(Icons.content_paste_rounded, size: 17),
        label: const Text('Coller'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Importer'),
      ),
    ],
  );
}

List<FlowItem> _decodeWorkflowImport(String source) {
  final decoded = jsonDecode(source);
  dynamic rawWorkflows;
  if (decoded is List<dynamic>) {
    rawWorkflows = decoded;
  } else if (decoded is Map<String, dynamic>) {
    if (decoded['format'] != 'flowphone-workflows' || decoded['version'] != 1) {
      throw const FormatException(
        'Format non reconnu. Utilisez un export Flowphone version 1.',
      );
    }
    rawWorkflows = decoded['workflows'];
  } else {
    throw const FormatException(
      'Le JSON doit contenir une liste de scénarios.',
    );
  }

  if (rawWorkflows is! List<dynamic> ||
      rawWorkflows.isEmpty ||
      rawWorkflows.length > 50) {
    throw const FormatException(
      'Le fichier doit contenir entre 1 et 50 scénarios.',
    );
  }

  final knownTypes = {
    'trigger',
    'condition',
    'notification',
    'variable',
    'wait',
    'math',
  };
  final flows = <FlowItem>[];
  for (var index = 0; index < rawWorkflows.length; index++) {
    final rawFlow = rawWorkflows[index];
    if (rawFlow is! Map<String, dynamic>) {
      throw const FormatException('Un scénario du fichier est invalide.');
    }
    final sanitized = Map<String, dynamic>.from(rawFlow)
      ..['id'] = '${DateTime.now().microsecondsSinceEpoch}-$index'
      ..['active'] = false
      ..['runs'] = 0
      ..['lastRun'] = null;
    final flow = FlowItem.fromJson(sanitized);
    if (flow.name.trim().isEmpty ||
        flow.name.length > 80 ||
        flow.description.length > 500) {
      throw const FormatException('Un nom ou une description est trop long.');
    }
    if (flow.nodes.isEmpty ||
        flow.nodes.length > AutomationEngine.maxSteps ||
        flow.nodes.first.type != 'trigger' ||
        flow.nodes.any(
          (node) =>
              !knownTypes.contains(node.type) ||
              node.title.length > 80 ||
              node.detail.length > 2000,
        )) {
      throw const FormatException(
        'Chaque scénario doit commencer par un déclencheur et contenir des blocs pris en charge.',
      );
    }
    flows.add(flow);
  }
  return flows;
}

class FlowEditorSheet extends StatelessWidget {
  const FlowEditorSheet({
    super.key,
    required this.flow,
    required this.onChanged,
    required this.onRun,
    required this.onDelete,
  });
  final FlowItem flow;
  final VoidCallback onChanged;
  final VoidCallback onRun;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    initialChildSize: .88,
    minChildSize: .55,
    maxChildSize: .96,
    expand: false,
    builder: (context, scrollController) => Container(
      decoration: const BoxDecoration(
        color: page,
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 39,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8D8E0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ÉDITEUR DE SCÉNARIO',
                            style: TextStyle(
                              color: purple,
                              fontSize: 9,
                              letterSpacing: .9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            flow.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onDelete,
                      tooltip: 'Supprimer',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onRun,
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Tester'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: purple,
                          side: const BorderSide(color: Color(0xFFDAD7FF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          flow.active = !flow.active;
                          onChanged();
                        },
                        icon: Icon(
                          flow.active
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 18,
                        ),
                        label: Text(
                          flow.active ? 'Mettre en pause' : 'Activer',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: flow.active ? ink : purple,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: line),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              children: [
                Row(
                  children: [
                    const Text(
                      'Étapes du scénario',
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${flow.nodes.length} blocs',
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (flow.nodes.isEmpty)
                  const _QuietCard(
                    icon: Icons.add_rounded,
                    title: 'Ajoutez votre première étape',
                    detail: 'Un déclencheur ou une action.',
                  )
                else
                  ...flow.nodes.asMap().entries.map(
                    (entry) => _NodeTile(
                      node: entry.value,
                      number: entry.key + 1,
                      isLast: entry.key == flow.nodes.length - 1,
                      onTap: () => _editNode(context, entry.key, onChanged),
                      onDelete: () {
                        flow.nodes.removeAt(entry.key);
                        onChanged();
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _chooseNode(context, onChanged),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Ajouter un bloc'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: purple,
                    side: const BorderSide(color: Color(0xFFDAD7FF)),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _LocalInfoBanner(),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  void _chooseNode(BuildContext context, VoidCallback onChanged) {
    final options = [
      (
        'condition',
        'Condition',
        'Ex. {{trigger.manual}} == true',
        Icons.alt_route_rounded,
      ),
      (
        'notification',
        'Afficher un rappel',
        'Affiche un message dans Flowphone pendant un test.',
        Icons.notifications_active_outlined,
      ),
      (
        'variable',
        'Ajouter une note',
        'Conservez une note dans le scénario.',
        Icons.edit_note_rounded,
      ),
      (
        'wait',
        'Petite pause',
        'Temporisation de test, jusqu’à 5 secondes.',
        Icons.hourglass_empty_rounded,
      ),
      ('math', 'Calcul', 'Ex. total = 12 + 3', Icons.calculate_outlined),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ajouter un bloc',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 8),
              ...options.map(
                (option) => ListTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: lilac,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(option.$4, color: purple, size: 19),
                  ),
                  title: Text(
                    option.$2,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    option.$3,
                    style: const TextStyle(fontSize: 10, color: muted),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    flow.nodes.add(
                      FlowNode(
                        type: option.$1,
                        title: option.$2,
                        detail: _defaultDetail(option.$1),
                      ),
                    );
                    onChanged();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editNode(BuildContext context, int index, VoidCallback onChanged) {
    final node = flow.nodes[index];
    final controller = TextEditingController(text: node.detail);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(node.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Paramètres du bloc',
            helperText: 'Variable : nom=valeur · Condition : {{nom}} == valeur · Calcul : total = 12 + 3 · Pause : 0 à 5 s',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              node.detail = controller.text.trim();
              onChanged();
              Navigator.pop(context);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}

String _defaultDetail(String type) => switch (type) {
  'condition' => '{{trigger.manual}} == true',
  'notification' => 'Votre rappel s’affichera ici ✨',
  'variable' => 'note=Votre note personnelle',
  'wait' => '1',
  'math' => 'total = 12 + 3',
  _ => '',
};

class _NodeTile extends StatelessWidget {
  const _NodeTile({
    required this.node,
    required this.number,
    required this.isLast,
    required this.onTap,
    required this.onDelete,
  });
  final FlowNode node;
  final int number;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final icon = switch (node.type) {
      'trigger' => Icons.flash_on_rounded,
      'condition' => Icons.alt_route_rounded,
      'notification' => Icons.notifications_active_outlined,
      'variable' => Icons.edit_note_rounded,
      'wait' => Icons.hourglass_empty_rounded,
      'math' => Icons.calculate_outlined,
      _ => Icons.extension_rounded,
    };
    return Column(
      children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 35,
                    height: 35,
                    decoration: BoxDecoration(
                      color: number == 1 ? const Color(0xFFFFF2DB) : lilac,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: number == 1 ? const Color(0xFFD29035) : purple,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.title,
                          style: const TextStyle(
                            color: ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          node.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 34,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!isLast)
          SizedBox(
            height: 23,
            child: Column(
              children: [
                Container(width: 1, height: 11, color: const Color(0xFFD7D5E4)),
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: purple,
                      borderRadius: BorderRadius.only(
                        bottomRight: Radius.circular(2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

bool _sameDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Bonjour 👋';
  if (hour < 18) return 'Bel après-midi 👋';
  return 'Bonsoir 👋';
}

String _relativeTime(DateTime date) {
  final difference = DateTime.now().difference(date);
  if (difference.inMinutes < 1) return 'à l’instant';
  if (difference.inHours < 1) return 'il y a ${difference.inMinutes} min';
  if (difference.inDays < 1) return 'il y a ${difference.inHours} h';
  if (difference.inDays == 1) return 'hier';
  return 'il y a ${difference.inDays} j';
}

String _dateLabel(DateTime date) {
  final today = DateTime.now();
  if (_sameDay(date, today)) {
    return 'Aujourd’hui à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
