import 'dart:async';

class AutomationStep {
  const AutomationStep({
    required this.type,
    required this.title,
    required this.detail,
  });

  final String type;
  final String title;
  final String detail;
}

class StepExecution {
  const StepExecution({
    required this.title,
    required this.status,
    required this.output,
  });

  final String title;
  final StepStatus status;
  final String output;
}

enum StepStatus { completed, skipped, failed }

class AutomationExecution {
  const AutomationExecution({
    required this.steps,
    required this.variables,
    required this.duration,
    this.error,
    this.stoppedByCondition = false,
  });

  final List<StepExecution> steps;
  final Map<String, Object?> variables;
  final Duration duration;
  final String? error;
  final bool stoppedByCondition;

  bool get succeeded => error == null;
  int get completedSteps =>
      steps.where((step) => step.status == StepStatus.completed).length;
}

class AutomationEngine {
  static const maxSteps = 100;
  static const maxWait = Duration(seconds: 5);

  Future<AutomationExecution> execute(
    List<AutomationStep> steps, {
    void Function(String message)? onNotification,
    DateTime? now,
  }) async {
    if (steps.length > maxSteps) {
      return const AutomationExecution(
        steps: [
          StepExecution(
            title: 'Limite de sécurité',
            status: StepStatus.failed,
            output: 'Un scénario ne peut pas dépasser 100 blocs.',
          ),
        ],
        variables: {},
        duration: Duration.zero,
        error: 'Un scénario ne peut pas dépasser 100 blocs.',
      );
    }

    final startedAt = DateTime.now();
    final clock = now ?? startedAt;
    final variables = <String, Object?>{
      'trigger.manual': true,
      'trigger.timestamp': clock.toIso8601String(),
      'workflow.current_date': clock.toIso8601String(),
    };
    final results = <StepExecution>[];
    var stoppedByCondition = false;
    String? error;

    for (final step in steps) {
      if (stoppedByCondition || error != null) {
        results.add(
          StepExecution(
            title: step.title,
            status: StepStatus.skipped,
            output: 'Ignoré : le scénario a été arrêté.',
          ),
        );
        continue;
      }

      try {
        final output = await _executeStep(
          step,
          variables,
          onNotification: onNotification,
        );
        results.add(
          StepExecution(
            title: step.title,
            status: StepStatus.completed,
            output: output,
          ),
        );
        if (step.type == 'condition' && output == 'Condition fausse') {
          stoppedByCondition = true;
        }
      } on FormatException catch (exception) {
        error = exception.message;
        results.add(
          StepExecution(
            title: step.title,
            status: StepStatus.failed,
            output: exception.message,
          ),
        );
      }
    }

    return AutomationExecution(
      steps: List.unmodifiable(results),
      variables: Map.unmodifiable(variables),
      duration: DateTime.now().difference(startedAt),
      error: error,
      stoppedByCondition: stoppedByCondition,
    );
  }

  Future<String> _executeStep(
    AutomationStep step,
    Map<String, Object?> variables, {
    void Function(String message)? onNotification,
  }) async {
    switch (step.type) {
      case 'trigger':
        return 'Déclencheur manuel reçu.';
      case 'variable':
        final separator = step.detail.indexOf('=');
        final key = separator < 0
            ? 'note'
            : step.detail.substring(0, separator).trim();
        final rawValue = separator < 0
            ? step.detail.trim()
            : step.detail.substring(separator + 1).trim();
        if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_.-]{0,63}$').hasMatch(key)) {
          throw const FormatException(
            'Variable invalide. Utilisez un nom comme note ou user.name.',
          );
        }
        final value = _interpolate(rawValue, variables);
        variables[key] = value;
        return '$key = $value';
      case 'condition':
        final passed = _evaluateCondition(step.detail, variables);
        return passed ? 'Condition vraie' : 'Condition fausse';
      case 'notification':
        final message = _interpolate(step.detail, variables);
        if (message.isEmpty) {
          throw const FormatException(
            'Le texte du rappel ne peut pas être vide.',
          );
        }
        onNotification?.call(message);
        return 'Rappel Flowphone : $message';
      case 'wait':
        final seconds = double.tryParse(step.detail.trim());
        if (seconds == null || seconds < 0 || seconds > maxWait.inSeconds) {
          throw const FormatException(
            'La pause doit être comprise entre 0 et 5 secondes pour un test.',
          );
        }
        await Future<void>.delayed(
          Duration(milliseconds: (seconds * 1000).round()),
        );
        return 'Pause de ${seconds.toStringAsFixed(seconds.truncateToDouble() == seconds ? 0 : 1)} s terminée.';
      case 'math':
        return _calculate(step.detail, variables);
      default:
        throw FormatException('Bloc non pris en charge : ${step.type}.');
    }
  }

  bool _evaluateCondition(String expression, Map<String, Object?> variables) {
    const operators = [
      ' not contains ',
      ' contains ',
      ' >= ',
      ' <= ',
      ' == ',
      ' != ',
      ' > ',
      ' < ',
    ];
    for (final operator in operators) {
      final index = expression.indexOf(operator);
      if (index < 0) continue;

      final left = _operand(expression.substring(0, index).trim(), variables);
      final right = _operand(
        expression.substring(index + operator.length).trim(),
        variables,
      );
      final leftNumber = double.tryParse('$left');
      final rightNumber = double.tryParse('$right');
      switch (operator.trim()) {
        case '==':
          return '$left' == '$right';
        case '!=':
          return '$left' != '$right';
        case 'contains':
          return '$left'.toLowerCase().contains('$right'.toLowerCase());
        case 'not contains':
          return !'$left'.toLowerCase().contains('$right'.toLowerCase());
        case '>':
          return _compareNumbers(leftNumber, rightNumber, operator) > 0;
        case '<':
          return _compareNumbers(leftNumber, rightNumber, operator) < 0;
        case '>=':
          return _compareNumbers(leftNumber, rightNumber, operator) >= 0;
        case '<=':
          return _compareNumbers(leftNumber, rightNumber, operator) <= 0;
      }
    }
    throw const FormatException(
      'Condition invalide. Exemple : {{trigger.manual}} == true',
    );
  }

  int _compareNumbers(double? left, double? right, String operator) {
    if (left == null || right == null) {
      throw FormatException(
        'Les opérateurs $operator nécessitent deux nombres.',
      );
    }
    return left.compareTo(right);
  }

  String _calculate(String expression, Map<String, Object?> variables) {
    final separator = expression.indexOf('=');
    if (separator <= 0) {
      throw const FormatException('Calcul invalide. Exemple : total = 12 + 3');
    }
    final key = expression.substring(0, separator).trim();
    if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_.-]{0,63}$').hasMatch(key)) {
      throw const FormatException('Nom de variable de calcul invalide.');
    }
    final formula = expression.substring(separator + 1).trim();
    final match = RegExp(
      r'^(\{\{\s*[a-zA-Z0-9_.-]+\s*\}\}|-?\d+(?:\.\d+)?)\s*([+\-*/])\s*(\{\{\s*[a-zA-Z0-9_.-]+\s*\}\}|-?\d+(?:\.\d+)?)$',
    ).firstMatch(formula);
    if (match == null) {
      throw const FormatException(
        'Calcul invalide. Seules les opérations simples +, -, * et / sont acceptées.',
      );
    }
    final left = double.tryParse(_interpolate(match[1]!, variables));
    final right = double.tryParse(_interpolate(match[3]!, variables));
    if (left == null || right == null) {
      throw const FormatException(
        'Les opérandes du calcul doivent être numériques.',
      );
    }
    final value = switch (match[2]) {
      '+' => left + right,
      '-' => left - right,
      '*' => left * right,
      '/' when right != 0 => left / right,
      '/' => throw const FormatException('Division par zéro impossible.'),
      _ => throw const FormatException('Opérateur de calcul non reconnu.'),
    };
    if (!value.isFinite || value.abs() > 1e15) {
      throw const FormatException(
        'Le résultat du calcul dépasse la limite autorisée.',
      );
    }
    final normalized = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
    variables[key] = normalized;
    return '$key = $normalized';
  }

  Object? _operand(String raw, Map<String, Object?> variables) {
    final interpolated = _interpolate(raw, variables);
    if (interpolated == 'true') return true;
    if (interpolated == 'false') return false;
    return interpolated;
  }

  String _interpolate(String value, Map<String, Object?> variables) {
    return value.replaceAllMapped(
      RegExp(r'\{\{\s*([a-zA-Z0-9_.-]+)\s*\}\}'),
      (match) => '${variables[match[1]] ?? ''}',
    );
  }
}
