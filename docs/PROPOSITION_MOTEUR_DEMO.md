# Proposition — moteur de démos professionnel pour mTAPES

Rédigée le 28/11/2026 après lecture de Matte (site et guide), de la sélection Moonb (16 démos) et analyse image par image de la vidéo
TomTom « Map Maker » (1 min 42). Rien n'est codé : ce document attend la validation de Stéphan.

## 1. Diagnostic du moteur actuel

Le Planner actuel pense en **événements de zoom** : un zoom par groupe d'actions séparées de moins de 2 s (échelle 1,5 à 2,2, plateau
jusqu'à 0,9 s après la dernière action, entrée/sortie de 0,45 s). Sur une démo animée par une IA qui clique toutes les 2 à 4 s, cela donne
une caméra qui respire en permanence : zoom, dézoom, zoom. C'est le défaut que Stéphan décrit.

Causes précises :
- le zoom suit **les clics**, pas **l'intention** : un clic sur un gros bouton n'a aucune raison de zoomer ;
- aucune notion de **budget** (nombre de mouvements par minute) ni de **temps de repos** minimal ;
- on revient toujours à l'image entière entre deux zooms (le « dézoom » est le vrai coupable) ;
- aucun **récit** : pas de chapitres, pas de cartes de titre, pas de rythme voulu, pas de musique, pas de fin.

## 2. Ce que montrent les références

**Matte** (éditeur manuel, cher et très complet) : curseur lissé qui se pose sur chaque clic, cadrage de la fenêtre sur fond, texte en
3 à 6 mots (≈ 1 s pour 3 à 4 mots), **coupes franches, pas de fondus**, écran fixe 2 à 3 s maximum, « en cas de doute, accélère »,
musique discrète à 20-30 % du niveau « juste », pas de voix qui décrit l'évident, fin de 3 à 5 s sur le résultat, 30 à 60 s en page
d'accueil. Ses pages ne donnent **aucun paramètre chiffré de leur zoom automatique** : il faut établir les nôtres. À retenir aussi :
une mise en scène « Director » où l'humain marque des cibles et le moteur dessine les mouvements, et un serveur MCP (même idée que nous).

**Moonb** (16 démos) : ouvrir sur le **problème**, jamais sur le logo ; une seule tâche par vidéo ; 30 s à 2 min ; lisible sans le son ;
une fin avec un seul appel à l'action ; un enregistrement brut sans couche de mouvement fait « rapport de bug ».

**TomTom Map Maker** (le concept retenu) — structure observée :
1. carte de titre sur fond blanc (« Maps should reflect your brand ») ;
2. logo / produit ;
3. **5 chapitres** nommés par une carte de titre de 2 s (« Styles gallery », « Color theming », « Advanced editing », « Online styles »,
   puis « Share / Publish »), un mot en couleur, mélange de graisses (gras / italique) ;
4. sous chaque titre, **une seule séquence d'écran de 10 à 15 s**, l'interface **à plein cadre**, rythme calme, **peu de zoom** (un
   recadrage lent par chapitre quand un panneau est petit, par exemple le sélecteur de couleur ou le code JSON) ;
5. coupes nettes entre chapitres, pas de transition décorative ;
6. fin : adresse du site, logo, déclinaisons (mobile, tablette) puis logo seul.
Le film est une **alternance de cartes de chapitre et de démonstrations calmes**, pas un enregistrement « animé ».

## 3. Principes du moteur proposé

1. **Une caméra continue, pas des zooms.** Un seul chemin de caméra pour toute la vidéo, avec peu de « plans » : large (fenêtre entière)
   ou focus (≈ 1,3 à 1,6, jamais plus de 2). On passe d'un focus à un autre en **glissant** (panoramique), jamais en repassant par le large.
2. **Budget de mouvement** : au plus un changement de plan toutes les 8 s en moyenne, durée minimale d'un plan 4 s, durée du mouvement
   0,8 à 1,2 s (courbe lente au départ et à l'arrivée), au plus 35 % du film en focus.
3. **Zoomer pour une raison** : seulement si la cible est petite (< 8 % de la largeur visible) ou si l'action se passe dans une zone
   éloignée du centre. Un gros bouton, un menu ou une page entière ne déclenchent rien.
4. **Zone morte** : la caméra ne suit pas chaque déplacement ; elle ne bouge que si l'action sort d'un cadre « confortable » (60 % du
   cadre central). Elle anticipe de 0,4 s, jamais après coup.
5. **Récit avant montage** : chaque démo est un scénario `problème → chapitres → résultat → appel à l'action`. Les chapitres viennent des
   repères `tapes_mark kind=chapter` déjà prévus (l'IA les annonce) ; sinon un plan par défaut.
6. **Rythme** : temps morts accélérés ×3 à ×8 avec rampes douces (pas de saut), plafond de 2 s d'écran immobile, coupes franches.
7. **Peu de texte** : titres de chapitre 2 s, légendes 3 à 6 mots, tout lisible à vitesse normale.
8. **Silence maîtrisé** : lit de musique à bas niveau (réglable, désactivable), son du Mac conservé si présent, jamais de commentaire
   automatique de l'évident.

## 4. Les briques à construire

| Brique | Rôle | Remarque |
|---|---|---|
| **Scénario** (`story.json`) | chapitres, titres, durée voulue, cibles à mettre en valeur | rempli par l'IA via MCP, ou déduit des repères |
| **Directeur de caméra** | calcule le chemin unique (plans large/focus, panoramiques) sous contraintes de budget | remplace le Planner de zooms actuel |
| **Cartes de chapitre** | titre plein cadre, fond clair ou sombre, mot en couleur, 4 modèles, animation texte sobre | style TomTom, couleurs Socle ou de la marque de l'appli |
| **Cadre** | fenêtre sur fond (dégradé, uni, papier) ou plein cadre ; cadre appareil en option | déjà partiellement présent |
| **Curseur** | lissage, pose sur chaque clic, onde discrète, taille adaptée | déjà présent, à calmer |
| **Ouverture / fin** | problème en une ligne ; résultat puis logo et adresse (appel à l'action) | modèles par appli |
| **Musique** | lit calé sur les chapitres, volume par défaut 25 %, coupures aux fins de chapitre | bibliothèque locale (RESSOURCES) |
| **Formats** | 16:9 pour le site et YouTube, 9:16 recadrage intelligent, 1:1 ; exports GIF et MP4 | existants |
| **Contrôle qualité** | métriques automatiques + planche-contact relue par l'IA avant l'export | voir §5 |

Données supplémentaires utiles : la **taille et la position réelles de l'élément cliqué** (arbre d'accessibilité macOS, côté appli), ce
qui permet la règle « zoomer seulement si la cible est petite » avec certitude, sans deviner.

## 5. Garde-fous qualité (contrôle automatique)

Avant chaque export, mesurer et refuser/corriger : changements de plan par minute (≤ 7), part du film en focus (≤ 35 %), vitesse de
caméra maximale, plan le plus court (≥ 4 s), écran fixe le plus long (≤ 2,5 s hors chapitre), nombre de mots par légende (≤ 6),
niveau de musique, durée totale par destination. Génération d'une **planche-contact** (une image toutes les 2 s) que l'IA relit pour
corriger avant de rendre la main : c'est la boucle « regarder avant de livrer ».

## 6. Plan de réalisation

1. **Lot 1 — la caméra** (le défaut qui gêne aujourd'hui) : directeur de caméra à budget, zone morte, panoramiques, métriques. Test
   sur les prises existantes (mHUB, mORTEX, sKYCRASH, mABBAJACK) avec planches-contacts avant/après.
2. **Lot 2 — le récit** : `story.json`, chapitres venant des repères, cartes de chapitre (4 modèles), ouverture et fin.
3. **Lot 3 — le son** : lit de musique calé, niveaux, coupes ; son du Mac et micro conservés.
4. **Lot 4 — la précision** : tailles d'éléments par l'arbre d'accessibilité, recadrage 9:16 intelligent, réglages par appli.
5. **Lot 5 — l'éditeur** : ces réglages (budget, style de cartes, musique) exposés dans le panneau Montage ; l'IA garde la main par MCP.

## 7. Décisions à prendre

1. **Style des cartes de chapitre** : blanc façon TomTom, sombre façon Socle, ou au choix selon l'appli ?
2. **Intensité du zoom par défaut** : « presque jamais » (recommandé : large avec rares focus), ou « modéré » ?
3. **Musique** : par défaut activée avec un lit discret, ou désactivée ?
4. **Ordre** : lot 1 (caméra) d'abord, puis le récit, comme proposé ?
