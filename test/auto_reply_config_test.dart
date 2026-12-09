import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/auto_reply.dart';

void main() {
  test('AutoReply is disabled and has no selected apps by default', () {
    const config = AutoReplyConfig();

    expect(config.enabled, isFalse);
    expect(config.packages, isEmpty);
    expect(config.excludeGroups, isTrue);
  });

  test('settings survive local JSON persistence', () {
    const config = AutoReplyConfig(
      provider: 'Gemini',
      model: 'gemini-2.0-flash',
      profile: 'Service client',
      instructions: 'Réponds en français.',
      packages: ['com.whatsapp', 'org.telegram.messenger'],
      filterMode: 'Liste blanche',
      contacts: ['Alex'],
      contactInstructions: {'Alex': 'Réponds avec plus de détails.'},
      keywords: ['urgent'],
      maxConsecutive: 2,
      cooldownMinutes: 10,
      dailyLimit: 12,
      delaySeconds: 4,
      scheduleEnabled: true,
      startHour: 21,
      endHour: 7,
      days: [1, 5],
    );

    final restored = AutoReplyConfig.fromJson(
      jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
    );

    expect(restored.toJson(), config.toJson());
  });
}
