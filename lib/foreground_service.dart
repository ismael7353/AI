import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Service de premier plan avec notification permanente.
/// Empêche Android de tuer l'application en arrière-plan et
/// indique clairement que l'automatisation est active.
class ForegroundService {
  ForegroundService._();

  static final ForegroundService instance = ForegroundService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isRunning = false;
  static const int _notificationId = 1001;
  static const String _channelId = 'autoreply_foreground';
  static const String _channelName = 'AutoReply AI — Automatisation';

  bool get isRunning => _isRunning;

  /// Initialise les notifications locales.
  Future<void> init() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _notifications.initialize(settings);

    // Création du canal de notification (obligatoire sur Android 8+)
    await _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description:
                'Indique que l’automatisation AutoReply AI est active en arrière-plan.',
            importance: Importance.low, // peu intrusif mais permanent
          ),
        );
  }

  /// Lance la notification permanente et le mode premier plan.
  Future<void> start({required bool automationActive}) async {
    if (_isRunning) return;

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription:
          'AutoReply AI fonctionne en arrière-plan pour répondre automatiquement.',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true, // notification permanente, ne peut pas être glissée
      autoCancel: false,
      showWhen: false,
      onlyAlertOnce: true,
    );

    const details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      _notificationId,
      automationActive ? 'Automatisation active' : 'AutoReply AI',
      automationActive
          ? 'Les réponses automatiques sont en cours.'
          : 'Application en arrière-plan.',
      details,
    );

    _isRunning = true;
  }

  /// Met à jour le texte de la notification (actif / en pause).
  Future<void> update({required bool automationActive}) async {
    if (!_isRunning) return;

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription:
          'AutoReply AI fonctionne en arrière-plan pour répondre automatiquement.',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      showWhen: false,
      onlyAlertOnce: true,
    );

    const details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      _notificationId,
      automationActive ? 'Automatisation active' : 'AutoReply AI',
      automationActive
          ? 'Les réponses automatiques sont en cours.'
          : 'Application en arrière-plan.',
      details,
    );
  }

  /// Arrête la notification permanente.
  Future<void> stop() async {
    if (!_isRunning) return;
    await _notifications.cancel(_notificationId);
    _isRunning = false;
  }
}