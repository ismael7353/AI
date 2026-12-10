import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/main.dart';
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
              return [];
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('AutoReply is the app home and offers only its core screens', (
    tester,
  ) async {
    await tester.pumpWidget(const FlowPhoneApp());
    await tester.pumpAndSettle();

    expect(find.text('AUTOREPLY AI'), findsOneWidget);
    expect(find.text('AutoReply'), findsOneWidget);
    expect(find.text('Capture IA'), findsOneWidget);
    expect(find.text('Journal'), findsNothing);
    expect(find.text('Créer'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
