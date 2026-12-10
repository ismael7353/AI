import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.flowphone.flowphone/auto_reply');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          switch (call.method) {
            case 'hasNotificationAccess':
            case 'hasApiKey':
              return false;
            case 'getApiKeyProvider':
              return null;
            case 'getStats':
              return {'sentToday': 0, 'history': []};
            case 'getSupabaseStatus':
              return {'configured': false, 'signedIn': false};
            case 'getDiscoveredContacts':
              return [
                {
                  'id': 'contact-hash',
                  'name': 'Alex',
                  'packageName': 'com.whatsapp',
                  'lastSeen': 1,
                },
              ];
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('the app exposes only AutoReply and screenshot reply', (
    tester,
  ) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    expect(find.text('Réponses à votre façon.'), findsOneWidget);
    expect(find.text('Scénarios'), findsNothing);
    await tester.tap(find.text('Capture IA'));
    await tester.pumpAndSettle();
    expect(find.text('Choisir une capture d’écran'), findsOneWidget);
    expect(find.text('Copier la réponse'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('contact settings persist relationship, gender and schedule', (
    tester,
  ) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    final scrollable = find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    final contactToggle = find.widgetWithText(SwitchListTile, 'Alex');
    await tester.scrollUntilVisible(contactToggle, 250, scrollable: scrollable);
    await tester.ensureVisible(contactToggle);
    await tester.pumpAndSettle();
    await tester.tap(contactToggle);
    await tester.pumpAndSettle();
    final editButton = find.text('Relation, intention et horaires');
    await tester.scrollUntilVisible(editButton, 200, scrollable: scrollable);
    await tester.ensureVisible(editButton);
    await tester.tap(find.text('Relation, intention et horaires'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('autoreply-contact-relationship')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Relation romantique').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('autoreply-contact-gender')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Femme').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('autoreply-add-window')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer').last);
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      prefs.getString('autoreply.config.v1')!,
    ) as Map<String, dynamic>;
    expect(saved['selectedContactIds'], ['contact-hash']);
    final settings =
        (saved['contactSettings'] as Map<String, dynamic>)['contact-hash']
            as Map<String, dynamic>;
    expect(settings['relationship'], 'romantic');
    expect(settings['gender'], 'woman');
    expect((settings['windows'] as List<dynamic>), hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
