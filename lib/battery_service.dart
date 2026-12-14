import 'package:wakelock_plus/wakelock_plus.dart';

/// Service pour empêcher le téléphone de mettre l'application en veille.
/// Utilise WakeLock pour maintenir le CPU actif pendant les réponses automatiques.
class BatteryService {
  BatteryService._();

  static final BatteryService instance = BatteryService._();

  bool _wakelockEnabled = false;

  bool get isWakelockEnabled => _wakelockEnabled;

  /// Active le wake lock (écran allumé, CPU actif).
  Future<void> enable() async {
    await WakelockPlus.enable();
    _wakelockEnabled = true;
  }

  /// Désactive le wake lock.
  Future<void> disable() async {
    await WakelockPlus.disable();
    _wakelockEnabled = false;
  }

  /// Bascule le wake lock.
  Future<void> toggle() async {
    if (_wakelockEnabled) {
      await disable();
    } else {
      await enable();
    }
  }
}