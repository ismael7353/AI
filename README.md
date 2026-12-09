# Flowphone

Flowphone est une application Android de création et de test de scénarios locaux, avec une fonction AutoReply AI facultative.

## Fonctions disponibles

- Tableau de bord et liste filtrable des scénarios.
- Création à partir de zéro ou depuis trois modèles modifiables.
- Moteur local séquentiel : déclencheur manuel, variables, conditions, calculs simples, rappels intégrés à l’application et pauses de test.
- Transmission de variables entre blocs avec `{{nom}}`, par exemple `{{total}}`.
- Conditions `==`, `!=`, `>`, `<`, `>=`, `<=`, `contains` et `not contains`. Exemple : `{{amount}} >= 10`.
- Calculs arithmétiques simples. Exemple : `total = {{amount}} + 2`.
- Journal des résultats par bloc, durée, erreurs et étapes ignorées.
- Import/export JSON de scénarios, avec validation, limites de taille et scénarios importés désactivés par défaut.
- Activation et mise en pause manuelles.
- Exécution de test au premier plan et journal local des tests.
- Conservation des scénarios et de l’historique sur l’appareil avec `shared_preferences`.
- AutoReply AI pour les notifications WhatsApp, Messenger, Telegram et Google Messages lorsque l’application source expose une action de réponse rapide.
- Règles de personnalité, instructions, longueur, contacts, mots-clés, groupes, horaires, refroidissement, limite par contact et quota journalier.
- Personnalisation des prochaines réponses par contact et désactivation rapide depuis l’historique.
- Clé API chiffrée avec Android Keystore et historique local des réponses.

Les « scénarios actifs » sont activés manuellement, mais ne s’exécutent pas en arrière-plan. Le bouton **Tester** exécute leur séquence sur l’appareil au premier plan ; les rappels sont affichés dans Flowphone et ne sont pas des notifications système. AutoReply AI est un service Android séparé, désactivé par défaut. Les réponses automatiques nécessitent une action `RemoteInput` dans la notification ; Android et les applications sources ne garantissent pas sa présence ni l’identification exacte des conversations de groupe.

## Activer AutoReply AI sur Android

1. Ouvrez l’onglet **AutoReply**, choisissez OpenAI ou Gemini et enregistrez votre clé API. La clé est chiffrée via Android Keystore.
2. Autorisez **l’accès aux notifications** depuis le bouton de la page. Android ouvre son écran système dédié ; activez AutoReply AI, puis revenez dans l’application.
3. Sélectionnez les applications, configurez le profil et les règles, puis enregistrez-les.
4. Activez le bouton principal. Une confirmation explique que le texte des notifications sélectionnées est envoyé au fournisseur IA configuré.

Le service déclare `android.permission.BIND_NOTIFICATION_LISTENER_SERVICE` dans le manifeste : cette permission est une protection Android de niveau système, elle n’est pas demandée par une boîte de dialogue de permission classique. L’utilisateur accorde volontairement l’accès dans les réglages **Accès aux notifications**. L’application ne peut pas s’accorder elle-même cette permission. La permission `INTERNET` sert aux appels API ; `POST_NOTIFICATIONS` n’est pas requis pour écouter les notifications.

Les limites et filtres sont appliqués localement avant l’appel API. Le délai configuré est une attente de sécurité avant envoi et ne simule pas un indicateur de saisie. Les contacts sont comparés au nom affiché dans la notification ; cette valeur dépend de l’application source et peut manquer. L’accès aux notifications peut exposer des données sensibles : n’activez que les applications nécessaires, consultez la politique de confidentialité du fournisseur IA et désactivez la fonction à tout moment depuis AutoReply ou les réglages Android.

Les clés API sont stockées dans le coffre Android et ne sont pas incluses dans les préférences Flutter. L’historique récent et les compteurs restent dans les préférences locales. Aucune réponse n’est envoyée si la notification ne fournit pas d’action de réponse rapide, si une règle bloque le contact, ou si un quota est atteint.

## Développement et tests

Prérequis : Flutter stable et Android SDK configuré.

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

APK de test : `build\app\outputs\flutter-apk\app-debug.apk`.

## APK release

Le workflow GitHub Actions `.github/workflows/android-apk.yml` lance l’analyse, les tests et construit un APK debug à chaque push, pull request ou lancement manuel. Il publie les APK comme artefacts téléchargeables depuis l’exécution GitHub Actions. Un APK release signé est également produit si les secrets de signature sont configurés.

Pour activer la signature release :

1. Créez et conservez une clé de publication hors du dépôt. Exemple PowerShell :

```powershell
keytool -genkeypair -v -keystore autoreply-upload.jks -alias autoreply-ai -keyalg RSA -keysize 2048 -validity 10000
```

2. Dans **Settings → Secrets and variables → Actions** du dépôt GitHub, ajoutez ces secrets :
   - `ANDROID_KEYSTORE_BASE64` : contenu Base64 du fichier `.jks`. Pour le copier dans le presse-papiers Windows : `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\autoreply-upload.jks")) | Set-Clipboard`
   - `ANDROID_KEYSTORE_PASSWORD` : mot de passe du keystore
   - `ANDROID_KEY_ALIAS` : `autoreply-ai` (ou l’alias choisi)
   - `ANDROID_KEY_PASSWORD` : mot de passe de la clé
3. Lancez le workflow **Android APK** avec **Run workflow**, ou poussez un changement. Sans ces secrets, seul l’APK debug est généré. Avec ces secrets, téléchargez `autoreply-ai-release` dans les artefacts du workflow.

Ne commitez jamais le fichier `.jks`, le Base64 ou les mots de passe. La même clé de signature doit être sauvegardée de manière sécurisée et réutilisée pour les mises à jour. Pour une diffusion plus fiable et l’examen Play Protect, privilégiez ensuite une piste de test Google Play et fournissez une politique de confidentialité couvrant l’accès aux notifications et le transfert aux fournisseurs IA. La signature release seule ne garantit pas l’absence d’avertissement Play Protect.
# AI
