import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/automation_engine.dart';

void main() {
  test(
    'passes data through variables, arithmetic, conditions and reminders',
    () async {
      final messages = <String>[];
      final result = await AutomationEngine().execute(const [
        AutomationStep(type: 'trigger', title: 'Start', detail: ''),
        AutomationStep(type: 'variable', title: 'Amount', detail: 'amount=18'),
        AutomationStep(
          type: 'math',
          title: 'Total',
          detail: 'total = {{amount}} + 2',
        ),
        AutomationStep(
          type: 'condition',
          title: 'Check',
          detail: '{{total}} >= 20',
        ),
        AutomationStep(
          type: 'notification',
          title: 'Reminder',
          detail: 'Total: {{total}}',
        ),
      ], onNotification: messages.add);

      expect(result.succeeded, isTrue);
      expect(result.completedSteps, 5);
      expect(result.variables['total'], '20');
      expect(messages, ['Total: 20']);
    },
  );

  test('stops remaining steps when a condition is false', () async {
    final result = await AutomationEngine().execute(const [
      AutomationStep(type: 'trigger', title: 'Start', detail: ''),
      AutomationStep(
        type: 'condition',
        title: 'Check',
        detail: '{{trigger.manual}} == false',
      ),
      AutomationStep(
        type: 'notification',
        title: 'Reminder',
        detail: 'Should not run',
      ),
    ]);

    expect(result.succeeded, isTrue);
    expect(result.stoppedByCondition, isTrue);
    expect(result.completedSteps, 2);
    expect(result.steps.last.status, StepStatus.skipped);
  });

  test('records an invalid condition and skips subsequent actions', () async {
    final result = await AutomationEngine().execute(const [
      AutomationStep(type: 'trigger', title: 'Start', detail: ''),
      AutomationStep(
        type: 'condition',
        title: 'Check',
        detail: 'not a condition',
      ),
      AutomationStep(
        type: 'notification',
        title: 'Reminder',
        detail: 'Should not run',
      ),
    ]);

    expect(result.succeeded, isFalse);
    expect(result.error, contains('Condition invalide'));
    expect(result.steps[1].status, StepStatus.failed);
    expect(result.steps.last.status, StepStatus.skipped);
  });

  test(
    'enforces bounded waits and a maximum number of workflow steps',
    () async {
      final longWait = await AutomationEngine().execute(const [
        AutomationStep(type: 'wait', title: 'Pause', detail: '6'),
      ]);
      final tooManySteps = await AutomationEngine().execute(
        List.generate(
          AutomationEngine.maxSteps + 1,
          (index) =>
              AutomationStep(type: 'trigger', title: 'Step $index', detail: ''),
        ),
      );

      expect(longWait.succeeded, isFalse);
      expect(longWait.error, contains('0 et 5 secondes'));
      expect(tooManySteps.succeeded, isFalse);
      expect(tooManySteps.error, contains('100 blocs'));
    },
  );
}
