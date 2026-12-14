# 🚀 Guide de déploiement - AutoReply AI sur Google Play Store

## 1. Créer un keystore de signature

Sur votre machine, générez une clé de signature :

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

- **Mot de passe keystore** : choisissez un mot de passe fort
- **Mot de passe clé** : même mot de passe ou différent
- **Alias** : `upload`
- **Prénom/Nom** : vos informations
- **Organisation** : votre nom d'entreprise
- **Ville, État, Code pays** : Antananarivo, MG, MD (Madagascar)

⚠️ **Sauvegardez ce fichier `upload-keystore.jks` dans un endroit sécurisé.** Sans lui, vous ne pourrez plus mettre à jour votre app sur le Play Store.

## 2. Configurer android/key.properties

Éditez le fichier `android/key.properties` créé précédemment :

```properties
storePassword=VOTRE_MOT_DE_PASSE_KEYSTORE
keyPassword=VOTRE_MOT_DE_PASSE_CLE
keyAlias=upload
storeFile=C:/chemin/vers/upload-keystore.jks
```

⚠️ Ce fichier est dans `.gitignore` — ne le commitez jamais.

## 3. Générer l'APK ou App Bundle pour le Play Store

Google Play recommande l'**Android App Bundle (.aab)** plutôt que l'APK.

```powershell
# Générer l'App Bundle (recommandé pour Play Store)
flutter build appbundle --release

# Ou générer un APK
flutter build apk --release
```

Les fichiers de sortie se trouveront dans :
- App Bundle : `build\app\outputs\bundle\release\app-release.aab`
- APK : `build\app\outputs\flutter-apk\app-release.apk`

## 4. Créer le compte Google Play Console

1. Allez sur [play.google.com/console](https://play.google.com/console)
2. Payez les **25 $ USD** (frais unique) pour créer un compte développeur
3. Créez une nouvelle application : "AutoReply AI"

## 5. Configurer les achats in-app (Google Play Billing)

1. Dans Play Console, allez sur **Monétisation → Produits intégrés**
2. Créez deux abonnements :

| ID du produit | Type | Prix suggéré (MGA) | Description |
|--------------|------|-------------------|-------------|
| `premium_monthly_mga` | Abonnement | 5 000 Ariary | Premium 1 mois |
| `premium_yearly_mga` | Abonnement | 50 000 Ariary | Premium 1 an (2 mois offerts) |

3. Activez **Google Play Billing Library** dans votre app

## 6. Configurer les licences et contenu

Dans Play Console :
- **Contenu de l'application** : questionnaire sur les données utilisateur
- **Politique de confidentialité** : obligatoire (hébergez-la quelque part)
- **Classification par âge** : remplir le questionnaire
- **Payments** : configurez votre compte marchand Google pour recevoir les revenus

## 7. Publier l'application

1. Téléchargez l'App Bundle (.aab) dans Play Console
2. Ajoutez les notes de version
3. Sélectionnez les pays (incluez **Madagascar, MG**)
4. Envoyez pour révision (quelques jours)

## 8. Stratégie de prix pour Madagascar

| Plan | Prix (MGA) | Prix (€ approx) | Cible |
|------|-----------|-----------------|-------|
| Gratuit | 0 Ar | 0 € | Découverte, 3 contacts, 10 réponses/jour |
| Premium 1 mois | 5 000 Ar | ~1 € | Utilisateurs réguliers |
| Premium 1 an | 50 000 Ar | ~9 € | Utilisateurs fidèles (2 mois offerts) |

> 💡 **Astuce** : Le prix en Ariary malgache est plus adapté que l'euro pour le marché local.

## 9. Mise à jour de l'application

Pour chaque nouvelle version :
1. Incrémentez `versionCode` dans `pubspec.yaml` (ex: `1.0.1+2`)
2. Regénérez l'App Bundle : `flutter build appbundle --release`
3. Téléversez sur Play Console

---

## 📋 Checklist avant publication

- [ ] `android/key.properties` configuré (ne pas commiter)
- [ ] `upload-keystore.jks` sauvegardé en lieu sûr
- [ ] Produits in-app créés dans Play Console
- [ ] Politique de confidentialité publiée
- [ ] Captures d'écran de l'app préparées
- [ ] Icône de l'app (512x512) créée
- [ ] Test sur un appareil physique Android
