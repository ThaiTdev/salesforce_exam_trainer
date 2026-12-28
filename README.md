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

Les étapes ci-dessous sont prévues pour Windows et le terminal PowerShell de VS Code. Ouvrir le dossier du projet dans VS Code, puis ouvrir **Terminal > Nouveau terminal**.

#### 1. Installer les outils Android

Installer [Android Studio](https://developer.android.com/studio). Dans l'assistant de premier démarrage, choisir l'installation **Standard** et installer le SDK Android ainsi que les composants proposés.

Dans Android Studio, ouvrir **More Actions > SDK Manager** (ou **Tools > SDK Manager** si un projet est ouvert). Dans l'onglet **SDK Tools**, vérifier que ces composants sont installés, puis cliquer sur **Apply** si des composants doivent être ajoutés :

- **Android SDK Platform-Tools**
- **Android SDK Build-Tools**
- **Android SDK Command-line Tools (latest)**

Un émulateur Android est facultatif si l'installation se fait sur un téléphone physique.

#### 2. Vérifier Flutter et accepter les licences

Dans le terminal PowerShell, se placer à la racine du projet (le dossier qui contient `pubspec.yaml`), puis exécuter :

```powershell
flutter doctor -v
flutter doctor --android-licenses
```

Répondre `y` aux demandes d'acceptation des licences. Relancer `flutter doctor -v` : la section **Android toolchain** doit afficher une coche verte.

Si `flutter doctor --android-licenses` indique que les outils en ligne de commande sont absents, retourner dans **SDK Manager > SDK Tools**, installer **Android SDK Command-line Tools (latest)**, fermer et rouvrir le terminal, puis réessayer.

Si Flutter ne trouve toujours pas le SDK et que celui-ci a été installé à son emplacement Windows par défaut, indiquer son chemin à Flutter :

```powershell
flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk"
flutter doctor -v
```

Si Android Studio a installé le SDK ailleurs, remplacer ce chemin par celui affiché en haut de la fenêtre **SDK Manager**.

#### 3. Installer directement sur un téléphone avec un câble USB

Sur le téléphone Android :

1. Ouvrir **Paramètres > À propos du téléphone** et toucher **Numéro de build** sept fois. Selon le fabricant, ce réglage peut se trouver dans **Informations sur le logiciel**.
2. Revenir aux paramètres, ouvrir **Options pour les développeurs**, puis activer **Débogage USB**.
3. Connecter le téléphone au PC avec un câble USB permettant le transfert de données, déverrouiller le téléphone et accepter la demande **Autoriser le débogage USB**.

Dans le terminal à la racine du projet, vérifier que le téléphone apparaît :

```powershell
flutter devices
```

Repérer l'identifiant du téléphone dans la liste, puis lancer l'application (Flutter la compile et l'installe automatiquement) :

```powershell
flutter run -d IDENTIFIANT_AFFICHE
```

Remplacer `IDENTIFIANT_AFFICHE` par l'identifiant exact donné par `flutter devices`. Pour arrêter l'application lancée depuis le terminal, appuyer sur `q`.

Si aucun téléphone n'apparaît, essayer un autre câble ou port USB, choisir le mode **Transfert de fichiers** sur le téléphone, vérifier que le débogage USB est activé et accepter la demande d'autorisation sur l'écran. Certains téléphones Windows nécessitent aussi l'installation du pilote USB du fabricant.

#### 4. Créer un APK et l'installer sans lancer Flutter sur le téléphone

Pour fabriquer un fichier installable à transférer sur le téléphone :

```powershell
flutter pub get
flutter build apk --release
```

L'APK est créé ici :

```text
build\app\outputs\flutter-apk\app-release.apk
```

Pour l'installer :

1. Transférer `app-release.apk` sur le téléphone, par exemple par câble USB, Google Drive ou un autre moyen de transfert de fichiers.
2. Sur le téléphone, ouvrir l'application **Fichiers** (ou **Téléchargements**) et toucher `app-release.apk`.
3. Si Android bloque l'installation, ouvrir **Paramètres** depuis l'avertissement et autoriser **l'installation d'applications inconnues** pour l'application qui ouvre le fichier (par exemple **Fichiers** ou le navigateur).
4. Revenir au fichier APK, toucher **Installer**, puis **Ouvrir**. L'autorisation peut être désactivée après l'installation.

Cette configuration signe la version de test avec une clé debug : elle convient pour une installation personnelle, mais pas pour publier sur Google Play. Pour publier, il faudra configurer une clé de signature personnelle et un identifiant d'application unique. Ne pas partager la clé de signature.

### iPhone

La cible iOS est incluse dans le projet. Elle nécessite **un Mac avec Xcode** : Windows ne peut pas compiler ni signer l'application pour iPhone. Le projet cible actuellement **iOS 15.0 ou une version ultérieure**.

#### 1. Préparer un Mac

Installer Xcode depuis le Mac App Store, l'ouvrir une première fois et accepter ses conditions d'utilisation. Dans **Xcode > Settings > Locations**, choisir la version installée de **Command Line Tools**.

Transférer ou cloner le projet sur le Mac, puis ouvrir le dossier contenant `pubspec.yaml` dans Terminal. Exécuter :

```bash
sudo xcodebuild -license accept
flutter doctor -v
flutter pub get
```

Dans `flutter doctor -v`, vérifier que les sections **Flutter** et **Xcode** sont correctement configurées. Si Flutter signale qu'un outil iOS requis manque, installer le composant indiqué puis relancer `flutter doctor -v`.

#### 2. Configurer la signature Apple dans Xcode

Connecter l'iPhone au Mac par USB, le déverrouiller et accepter **Faire confiance à cet ordinateur** sur l'iPhone. Dans le Terminal, à la racine du projet, ouvrir l'espace de travail iOS :

```bash
open ios/Runner.xcworkspace
```

Dans Xcode :

1. Dans le navigateur de projet, sélectionner le projet **Runner**, puis la cible **Runner**.
2. Ouvrir **Signing & Capabilities** et cocher **Automatically manage signing**.
3. Dans **Team**, choisir votre équipe Apple. Si aucune équipe n'apparaît, ajouter votre compte Apple dans **Xcode > Settings > Accounts**. Pour un essai sur votre propre téléphone, l'équipe personnelle peut convenir.
4. Remplacer le **Bundle Identifier** `com.example.salesforceExamTrainer` par un identifiant unique que vous contrôlez, par exemple `com.votredomaine.salesforceexamtrainer`.

L'identifiant doit être unique pour votre application et rester le même pour ses futures mises à jour. Xcode peut demander d'enregistrer l'iPhone pour le développement ou de créer un profil de signature ; accepter ces demandes.

#### 3. Installer et lancer l'application sur l'iPhone

Sur l'iPhone, activer le **Mode développeur** si iOS le demande : **Réglages > Confidentialité et sécurité > Mode développeur**, puis redémarrer et confirmer l'activation. Le nom ou l'emplacement de ce réglage peut varier selon la version d'iOS.

Dans Terminal, afficher les appareils détectés, puis lancer l'application sur l'iPhone :

```bash
flutter devices
flutter run -d IDENTIFIANT_AFFICHE
```

Remplacer `IDENTIFIANT_AFFICHE` par l'identifiant indiqué pour l'iPhone. Flutter compile l'application, la signe pour le développement et l'installe sur l'appareil. Si iOS demande de faire confiance au développeur, suivre les instructions affichées dans **Réglages**. L'iPhone doit rester déverrouillé et connecté au Mac pendant la première installation.

#### 4. Préparer une archive pour distribution

Après avoir configuré la signature et l'identifiant d'application, créer une archive iOS :

```bash
flutter build ipa --release
```

Le fichier `.ipa` est généré dans `build/ios/ipa/`. Il ne s'installe pas en ouvrant simplement le fichier, contrairement à un APK Android : il doit être signé et distribué par un moyen autorisé par Apple. Pour partager l'application à des testeurs, utiliser **TestFlight** ; pour la publier, utiliser **App Store Connect**. Ces distributions nécessitent l'adhésion au programme développeur Apple et une signature de distribution valide.

Un APK Android ne peut pas être installé sur iPhone.

## Format CSV attendu

Les colonnes obligatoires sont :

- `Question`
- `Réponse A`
- `Réponse B`
- `Réponse C`
- `Bonne réponse` (valeur unique comme `C`, ou plusieurs valeurs comme `A, C, E`)

Les colonnes `Réponse D` à `Réponse H` et `Explication` sont facultatives. Chaque question peut avoir jusqu'à huit réponses, dans l'ordre A, B, C, D, E, F, G, H. Une éventuelle colonne `Domaine` est ignorée ; elle n'est plus nécessaire.

Le nombre de réponses sélectionnables est déterminé par les lettres de la colonne `Bonne réponse` : aucune virgule (par exemple `C`) donne un choix unique ; deux virgules (`A, C, E`) donnent trois choix. Dans un CSV séparé par des virgules, entourer cette cellule de guillemets, sinon le CSV la découpera en plusieurs colonnes. L'application affiche des cases à cocher pour plusieurs bonnes réponses et conserve le choix unique pour une seule.

Exemple :

```csv
Question,Reponse A,Reponse B,Reponse C,Reponse D,Reponse E,Reponse F,Reponse G,Reponse H,Bonne reponse,Explication
"Quels choix sont corrects ?","Choix A","Choix B","Choix C","Choix D","Choix E","Choix F","Choix G","Choix H","B, D, F, H","Les réponses B, D, F et H sont correctes."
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
- Mascotte Agentforce : un message de bienvenue dans une bulle sur l’accueil, « Bonne révision ! » au début du quiz et des félicitations ou encouragements dans la même bulle sur les résultats. L’image stockée localement.
- Au clic sur un examen, choix entre l'entraînement actuel et un examen blanc chronométré (durée et nombre de questions configurables).
- En examen blanc, possibilité de passer une question, d'y revenir à tout moment, puis de soumettre les réponses une fois toutes les questions répondues ; à l'expiration du temps, les réponses sont soumises automatiquement.
- Le résultat d'un examen blanc indique les réponses manquantes et applique un seuil de réussite de 90 %.
- Choix entre l'ordre du fichier CSV et un ordre aléatoire avant chaque quiz.
- Mélange des réponses à chaque nouvelle série et à chaque reprise d'un quiz ; l'ordre change aussi lors d'un rejeu.
- Reprise d'une session en cours après fermeture de l'application.
- Les examens avec une session en cours sont signalés en vert dans la bibliothèque.
- La croix permet de quitter après confirmation et de supprimer la progression sauvegardée.
- Suppression à tout moment d'un test sauvegardé depuis le menu de son examen, sans supprimer l'examen.
- Après un échec, la série recommence depuis la première question.
- Après 100 %, choix entre recommencer la série ou continuer avec les prochaines questions non validées du CSV, avec choix du nombre de questions de la série suivante.
- À la réouverture d'une série réussie, choix entre la rejouer ou continuer avec une série suivante dont le nombre de questions est configurable.
- Après la réussite d'une série, possibilité de la rejouer ou de passer à la série suivante.
- L’historique identifie chaque série avec le nom de l’examen, le nombre de questions et son numéro de série.
- Depuis l’historique, consultation et rejeu d’une série complète ou d’une question individuelle ; le rejeu conserve la progression habituelle.
- Correction et explications à la fin.
- Historique local des résultats, avec suppression individuelle ou complète.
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
