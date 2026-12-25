# mTAPES, guide utilisateur

Version 1.3.1 · macOS 15 ou plus, Apple Silicon · DESKTOP MAC TOOLKIT

## Installer

1. Téléchargez `mTAPES-<version>-macOS-arm64.zip` sur la [page Releases](https://github.com/starbudweiser/mTAPES/releases/latest).
2. Décompressez-le, glissez `mTAPES.app` dans Applications et ouvrez-la. Son icône apparaît dans la barre de menus.
3. Autorisez l'enregistrement de l'écran (Réglages Système, Confidentialité et sécurité, Enregistrement de l'écran).

L'assistant de configuration (menu **Assistant de configuration…**) propose trois choix :

- **Simple** : vous filmez, mTAPES s'occupe du reste.
- **Avancé · IA** : une IA filme pour vous. Ce choix active le pilotage par IA.
- **Les deux** : vous commencez en mode Simple, pilotage par IA désactivé.

Le mode se change en haut de la fenêtre principale.

![Fenêtre principale en mode Avancé](img/advanced-fr.png)

## Enregistrer

Choisissez quoi filmer :

- **Tout l'écran** : l'écran principal.
- **Une fenêtre** : elle est filmée même si une autre la recouvre.
- **Une zone** : tracez un rectangle d'au moins 32 points de côté (Échap annule). La zone n'est pas conservée après avoir quitté l'appli.

Activez au besoin **Son du Mac** et **Micro** (choix de la source et niveau d'entrée). En mode Avancé, **Couleurs étendues (Display P3)** ; laissez désactivé pour le web et les GIF.

Lancez et arrêtez avec le bouton, le menu ou ⌥⌘R. La prise s'arrête d'elle-même, et reste enregistrée, si le Mac se met en veille, si l'écran se verrouille ou change de résolution. Quitter pendant une prise la termine proprement. Sous 2 Go libres, aucune prise ne démarre.

## Obtenir un film

| Bouton | Résultat |
|---|---|
| GIF README | `readme.gif`, environ 960 px, 9,5 Mo visés, sans son |
| MP4 Release 1080p | `release_1080p.mp4`, 1920 × 1080 |
| MP4 Short 9:16 | `short_9x16.mp4`, 1080 × 1920 |
| Capture simple | `capture.mp4`, taille d'origine, sans zoom, accéléré ni cadre |

Les prises sont des paquets `.tape` dans `~/Movies/mTAPES` ; les exports sont dans leur dossier `exports`. La prise brute n'est jamais modifiée.

L'interrupteur **Capture simple**, activé avant d'enregistrer, donne à l'arrêt un seul fichier MP4 dans `~/Movies/mTAPES`.

Le GIF est plus léger si `ffmpeg` est installé (Homebrew). Sans lui, il est plus lourd et son poids n'est pas garanti.

Le montage automatique garde la caméra large et ne s'approche que si le texte serait trop petit. Il accélère quatre fois les attentes de plus de 3 secondes, lisse le pointeur, encadre l'image et reprend comme légendes les libellés annoncés par une IA.

## Retoucher (mode Avancé)

**Bibliothèque des prises…** : filtre (main ou IA), recherche, fiche, exports, **Afficher dans le Finder**, **Mettre à la corbeille**.

![Bibliothèque des prises, données de démonstration](img/library-fr.png)

Sous la fiche, **Montage** :

- **Aperçu** du film monté.
- **Zooms** : début, fin, échelle (1,1 à 3), centre x et y (0 à 1).
- **Accélérations** : facteur de 0,25 à 16.
- **Coupes** : passages retirés.
- **Masques flous** : tracez le rectangle sur l'image ; il se resserre sur le texte. **Masque opaque** pour un mot de passe ou un jeton.
- **Légendes** : 80 caractères au plus.
- **Pointeur** et **Son** (le son n'est gardé qu'à vitesse normale).
- **Recalculer automatiquement** refait zooms, accélérations et légendes, y compris ceux faits à la main. Coupes, masques, réglages du son et pointeur choisi sont gardés.

Le menu **Pointeur…** règle le pointeur des prochains films : forme, couleur, taille, effet de clic, halo, ombre.

## Filmer avec une IA

1. En mode Avancé, cochez **Autoriser le pilotage par IA** dans le menu (l'icône affiche « IA »).
2. Dans **Pilotage par IA…**, cliquez sur **Raccorder** (Claude Code, Claude Desktop, Cursor, Codex, Gemini CLI). Votre configuration est sauvegardée. À la main : `claude mcp add mtapes -- "/Applications/mTAPES.app/Contents/MacOS/mtapes-cli" mcp`.
3. Redémarrez le client. À sa première demande, autorisez son nom dans le menu. Rien n'est filmé avant.

Les clients sans ligne de commande peuvent utiliser le serveur HTTP local (`http://127.0.0.1:47321/mcp`, jeton obligatoire). Les 11 outils `tapes_*` servent à lister les cibles, filmer, annoncer les actions, monter, vérifier et exporter ; voir [PROMPTING.md](../PROMPTING.md).

L'IA peut demander des images de la prise pour la monter : elles partent vers son service. Retirez de l'écran ce qu'elle ne doit pas voir avant de filmer, car un masque agit sur le film et pas sur les images de la prise brute.

## Mises à jour

Recherche quotidienne sur GitHub, vérification de la signature, installation hors prise et hors export. Réglable dans **Rechercher les mises à jour…**.

## Dépannage et limites

- **Autorisation nécessaire** : cochez mTAPES dans les réglages, puis **Vérifier à nouveau**.
- **Plus aucune image** : rétablissez la fenêtre réduite, ou arrêtez la prise ; ce qui a été filmé est gardé.
- Un clic de moins de 8 ms environ peut passer inaperçu.
- Une fenêtre qui grandit après le départ est coupée à sa taille initiale.
- Pas de vidéo HDR : un écran HDR est filmé en SDR.

Licence MIT, © 2026 Starbudweiser. Fourni en l'état, sans garantie.
