import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flowphone/auto_reply.dart';

void main() {
  test('AutoReply is disabled and has no selected apps by default', () {
    const config = AutoReplyConfig();

    expect(config.enabled, isFalse);
    expect(config.packages, isEmpty);
    expect(config.excludeGroups, isTrue);
    expect(config.conversationMemoryEnabled, isFalse);
    expect(AutoReplyConfig.fromJson({}).conversationMemoryEnabled, isFalse);
  });

  test('Gemini selects a supported default model when none is saved', () {
    final config = AutoReplyConfig.fromJson({'provider': 'Gemini'});

    expect(config.model, 'gemini-3.8-flash');
  });

  test('Gemini migrates the retired default model', () {
    final config = AutoReplyConfig.fromJson({
      'provider': 'Gemini',
      'model': 'gemini-2.0-flash',
    });

    expect(config.model, 'gemini-3.8-flash');
  });

  test('OpenRouter defaults to a free text and vision model', () {
    final config = AutoReplyConfig.fromJson({'provider': 'OpenRouter'});

    expect(config.provider, 'OpenRouter');
    expect(config.model, 'google/gemma-4-31b-it:free');
  });

  test('OpenRouter migrates from the random free model router', () {
    final config = AutoReplyConfig.fromJson({
      'provider': 'OpenRouter',
      'model': 'openrouter/free',
    });

    expect(config.model, 'google/gemma-4-31b-it:free');
  });

  test('caps a previously configured send delay at three seconds', () {
    final config = AutoReplyConfig.fromJson({'delaySeconds': 30});

    expect(config.delaySeconds, 3);
  });

  test('removes the legacy cooldown that blocked consecutive messages', () {
    final config = AutoReplyConfig.fromJson({'cooldownMinutes': 5});

    expect(config.cooldownMinutes, 0);
  });

  test('contact schedules round-trip with selected IDs and hourly delays', () {
    const config = AutoReplyConfig(
      selectedContactIds: ['contact-hash'],
      contactSettings: {
        'contact-hash': ContactAutomationSettings(
          relationship: 'romantic',
          gender: 'woman',
          instructions: 'Reste respectueux.',
          windows: [
            ReplyWindow(
              startMinute: 60,
              endMinute: 120,
              profile: 'Dragueur (flirt léger)',
              delaySeconds: 3600,
            ),
          ],
        ),
      },
    );

    final restored = AutoReplyConfig.fromJson(
      jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
    );

    expect(restored.selectedContactIds, ['contact-hash']);
    expect(
      restored.contactSettings['contact-hash']?.windows.single.delaySeconds,
      3600,
    );
    expect(restored.contactSettings['contact-hash']?.relationship, 'romantic');
  });

  test('invalid saved contact windows are discarded safely', () {
    final config = AutoReplyConfig.fromJson({
      'contactSettings': {
        'contact-hash': {
          'gender': 'unknown',
          'windows': [
            {'startMinute': 80, 'endMinute': 80, 'delaySeconds': 90000},
          ],
        },
      },
    });

    expect(config.contactSettings['contact-hash']?.gender, 'unspecified');
    expect(config.contactSettings['contact-hash']?.windows, isEmpty);
  });

  test('ignores unsupported saved styles instead of breaking dropdowns', () {
    final config = AutoReplyConfig.fromJson({
      'profile': 'Style supprimé',
      'contactProfiles': {'Alex': 'Style supprimé'},
    });

    expect(config.profile, 'Professionnel');
    expect(config.contactProfiles, isEmpty);
  });

  test('settings survive local JSON persistence', () {
    const config = AutoReplyConfig(
      provider: 'Gemini',
      model: 'gemini-3.8-flash',
      profile: 'Service client',
      instructions: 'Réponds en français.',
      packages: ['com.whatsapp', 'org.telegram.messenger'],
      filterMode: 'Liste blanche',
      contacts: ['Alex'],
      contactProfiles: {'Alex': 'Dragueur (flirt léger)'},
      contactInstructions: {'Alex': 'Réponds avec plus de détails.'},
      keywords: ['urgent'],
      maxConsecutive: 2,
      cooldownMinutes: 0,
      dailyLimit: 12,
      delaySeconds: 3,
      scheduleEnabled: true,
      startHour: 21,
      endHour: 7,
      days: [1, 5],
      conversationMemoryEnabled: true,
    );

    final restored = AutoReplyConfig.fromJson(
      jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
    );

    expect(restored.toJson(), config.toJson());
  });
}
