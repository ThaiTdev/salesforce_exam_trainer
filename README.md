# Salesforce Exam Trainer

Application Flutter hors ligne : bibliothèque d'examens CSV, choix de l'ordre des questions, sauvegarde locale d'une session et correction avec explications.

## Prérequis

- Visual Studio Code
- Flutter SDK installé et ajouté au PATH
- Extension **Flutter** (elle installe aussi l'extension Dart)
- Android Studio / Android SDK pour lancer sur Android
- Pour compiler iOS : un Mac avec Xcode est nécessaire.

## Ouvrir le projet

1. Décompresser l'archive.
2. Dans VS Code, ouvrir le dossier `salesforce_exam_trainer`.
3. Ouvrir le terminal intégré.
4. Exécuter :

```bash
flutter pub get
```

## Installer sur un téléphone

L'application fonctionne sans serveur et sans connexion après son installation. Les examens, sessions et résultats sont enregistrés sur le téléphone. La progression d'un quiz est sauvegardée automatiquement sur le même téléphone et peut être reprise en rouvrant l'examen.

Pour changer de téléphone, ouvrir le menu **Sauvegarde** puis **Exporter une sauvegarde**. Transférer le fichier JSON créé vers le nouveau téléphone (par câble, AirDrop ou un espace de fichiers), ouvrir l'application et choisir **Restaurer une sauvegarde**. La restauration remplace les données déjà présentes sur le nouveau téléphone. Ce transfert est manuel et ne synchronise pas les appareils automatiquement.

### Android

Installer Android Studio et le SDK Android, puis accepter les licences avec `flutter doctor --android-licenses`. Pour produire un APK :

```bash
flutter pub get
flutter build apk --release
```

Le fichier se trouve dans `build/app/outputs/flutter-apk/app-release.apk`. Transférer cet APK sur le téléphone Android et l'ouvrir pour l'installer ; Android peut demander d'autoriser l'installation depuis cette source. Pour distribuer l'application à d'autres personnes ou publier sur Google Play, configurer une clé de signature personnelle et un identifiant d'application unique avant de créer la version finale. Ne pas partager la clé de signature.

### iPhone

La cible iOS est incluse dans le projet, mais la compilation et la signature d'une application iPhone nécessitent un Mac avec Xcode. Depuis ce Mac, ouvrir le projet Flutter, configurer la signature Apple et lancer :

```bash
flutter pub get
flutter build ios --release
```

Pour installer l'application sur un iPhone ou la partager à d'autres, il faut la signer et la distribuer via un moyen accepté par Apple (par exemple TestFlight ou l'App Store). Un APK Android ne peut pas être installé sur iPhone.

Ce poste Windows ne dispose pas actuellement du SDK Android ; il ne peut donc pas encore générer l'APK. Vérifier la configuration avec `flutter doctor` après l'installation d'Android Studio. Il ne peut pas compiler iOS.

## Format CSV attendu

Les colonnes obligatoires sont :

- `Question`
- `Réponse A`
- `Réponse B`
- `Réponse C`
- `Bonne réponse` (valeur A, B, C ou D si la réponse D est renseignée)

Les colonnes `Réponse D` et `Explication` sont facultatives. Chaque question doit avoir au moins deux réponses, dans l'ordre A, B, C, D. Une éventuelle colonne `Domaine` est ignorée ; elle n'est plus nécessaire.

Exemple :

```csv
Question,Reponse A,Reponse B,Reponse C,Reponse D,Bonne reponse,Explication
"Que permet Agentforce ?","Choix A","Choix B","Choix C","Choix D","B","Explication de la bonne réponse."
```

Conseils :

- Enregistrer le fichier en UTF-8.
- Utiliser des guillemets autour des cellules qui contiennent des virgules ou des retours à la ligne.
- Le nom de l'examen est le nom du fichier sans l'extension `.csv`.
- Deux examens ne peuvent pas avoir le même nom (comparaison sans tenir compte des majuscules/minuscules).

## Ce que contient cette première base

- Import d'un CSV depuis le sélecteur de fichiers.
- Validation des colonnes et des bonnes réponses.
- Bibliothèque d'examens avec nom déduit du fichier.
- Choix entre l'ordre du fichier CSV et un ordre aléatoire avant chaque quiz.
- Conservation de l'ordre des réponses A, B, C, D du fichier CSV.
- Reprise d'une session en cours après fermeture de l'application.
- Répétition de toute la série si le score est inférieur à 100 %, jusqu'à sa réussite.
- Après 100 %, choix entre recommencer la série ou continuer avec les prochaines questions non validées du CSV.
- L’historique identifie chaque série avec le nom de l’examen, le nombre de questions et son numéro de série.
- Correction et explications à la fin.
- Historique local des résultats.
- Suppression d'un examen.

## Limites à traiter dans les prochaines itérations

Cette base est un prototype initial, pas encore une version de production :

- Le verrouillage après réussite sera ajouté dans une prochaine étape.
- Il faudra tester les CSV réels (séparateur virgule ou point-virgule, encodages, noms de colonnes) avant de figer le format.
- Les données restent locales à chaque téléphone et peuvent être supprimées lors d'une désinstallation ou d'un effacement des données. Utiliser l'export de sauvegarde avant de changer de téléphone ; la synchronisation automatique entre appareils n'est pas prise en charge.
- Les dossiers natifs Android et iOS sont générés, mais l'application n'a pas encore été compilée ni testée sur un appareil.

## Architecture actuelle

- Flutter / Dart
- CSV lu à l'import
- Données, sessions et historique conservés localement avec SharedPreferences
- Aucun serveur, aucune API, aucune IA et aucune base de données distante

## Lancer le projet

- flutter run -d chrome
