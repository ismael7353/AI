import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('dashboard loads starter workflows and navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    expect(find.text('Faites place au flow.'), findsOneWidget);
    expect(find.text('Créer un scénario'), findsOneWidget);

    await tester.tap(find.text('Scénarios'));
    await tester.pumpAndSettle();
    expect(find.text('Scénarios'), findsWidgets);
    expect(find.text('Mon temps focus'), findsOneWidget);
  });

  testWidgets('running a workflow adds a local history record', (tester) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Scénarios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tester').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Mon temps focus'), findsOneWidget);
    expect(find.text('1 test enregistré'), findsOneWidget);
  });

  testWidgets('imports JSON workflows as disabled scenarios', (tester) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Scénarios'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Importer un JSON'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('workflow-import-input')), '''
      {
        "format": "flowphone-workflows",
        "version": 1,
        "workflows": [{
          "id": "external-id",
          "name": "Scénario importé",
          "description": "Test d’import",
          "category": "Personnel",
          "icon": "spark",
          "active": true,
          "nodes": [{
            "type": "trigger",
            "title": "Déclencheur manuel",
            "detail": "Lancement manuel"
          }]
        }]
      }
      ''');
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('workflow-import-input')))
          .controller!
          .text,
      contains('"format"'),
    );
    final importButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Importer'),
    );
    expect(importButton.onPressed, isNotNull);
    await tester.tap(find.text('Importer').last);
    await tester.pumpAndSettle();

    expect(find.text('Importer des scénarios'), findsNothing);
    expect(find.textContaining('Import refusé'), findsNothing);
    expect(find.text('Scénario importé'), findsOneWidget);
    expect(find.text('En pause'), findsWidgets);
  });
}
