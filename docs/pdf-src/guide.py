"""mTAPES, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *
import socle_pdf

if not getattr(socle_pdf, "_shot_bloc", False):                      # sinon un liseré noir reste sous les captures étroites
    socle_pdf.css, socle_pdf._shot_bloc = (lambda f: lambda *a: f(*a) + ".shot img { display: block; }")(socle_pdf.css), True

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Installer, filmer, monter, exporter, et laisser une IA filmer à votre place.",
         "Install, record, edit, export, and let an AI record for you."))
d.toc()

# 1 ---
d.opener("1", ("Premiers pas", "Getting started"),
         ("Installation, assistant et autorisation d'enregistrer l'écran.",
          "Installation, setup assistant and the Screen Recording permission."),
         "why.jpg", ("Premiers pas", "Getting started"))

d.add(title(("Premiers pas", "Getting started"), ("Installer mTAPES", "Install mTAPES")) +
      steps([("Sur <b>github.com/starbudweiser/mTAPES</b>, page Releases, téléchargez mTAPES-&lt;version&gt;-macOS-arm64.zip.",
              "On <b>github.com/starbudweiser/mTAPES</b>, Releases page, download mTAPES-&lt;version&gt;-macOS-arm64.zip."),
             ("Décompressez-le et glissez mTAPES.app dans Applications, puis ouvrez-la. Son icône, une cassette, apparaît dans la barre de menus.",
              "Unzip it, drag mTAPES.app to Applications and open it. Its icon, a cassette, appears in the menu bar."),
             ("Suivez l'assistant, ou ouvrez-le plus tard par <b>Assistant de configuration…</b> dans le menu.",
              "Follow the assistant, or open it later with <b>Setup assistant…</b> in the menu."),
             ("Accordez l'enregistrement de l'écran : Réglages Système, Confidentialité et sécurité, Enregistrement de l'écran.",
              "Grant Screen Recording: System Settings, Privacy & Security, Screen Recording.")]),
      ("Premiers pas", "Getting started"))

d.add(title(("Assistant", "Assistant"), ("Choisir un mode", "Choose a mode")) +
      shot_side("setup", "<p><b>Simple</b> : vous filmez, mTAPES s'occupe du reste.</p><p><b>Avancé · IA</b> : une IA filme pour vous. Ce choix active le pilotage par IA.</p><p><b>Les deux</b> : vous commencez en mode Simple, pilotage par IA désactivé.</p><p>Le mode se change à tout moment en haut de la fenêtre.</p>",
                "<p><b>Simple</b>: you record, mTAPES does the rest.</p><p><b>Advanced · AI</b>: an AI records for you. This choice turns AI control on.</p><p><b>Both</b>: you start in Simple mode, with AI control off.</p><p>You can switch mode at any time at the top of the window.</p>", width="68mm"),
      ("Premiers pas", "Getting started"))

# 2 ---
d.opener("2", ("Enregistrer", "Recording"),
         ("Choisir la cible, le son, puis lancer et arrêter la prise.",
          "Pick the target and the sound, then start and stop the take."),
         "record.jpg", ("Enregistrer", "Recording"), right=True)

d.add(title(("Enregistrer", "Recording"), ("Que voulez-vous filmer ?", "What do you want to film?")) +
      shot_side("main", "<p><b>Tout l'écran</b> : l'écran principal.</p><p><b>Une fenêtre</b> : choisissez-la dans la liste. Elle est filmée même si une autre la recouvre.</p><p><b>Une zone</b> : tracez un rectangle d'au moins 32 points de côté. Échap annule.</p><p>Si mTAPES n'a pas de cible valable, Enregistrer reste grisé.</p>",
                "<p><b>The whole screen</b>: the main display.</p><p><b>A window</b>: pick it in the list. It is filmed even if another window covers it.</p><p><b>A zone</b>: draw a rectangle at least 32 points on each side. Esc cancels.</p><p>Without a valid target, Record stays dimmed.</p>", width="68mm"),
      ("Enregistrer", "Recording"))

d.add(title(("Son et prise", "Sound and take"), ("Pendant l'enregistrement", "While recording")) +
      shot_side("recording", "<p>Activez <b>Son du Mac</b> et <b>Micro</b> avant de lancer la prise. Pour le micro, choisissez la source et vérifiez le niveau.</p><p>Arrêtez avec le bouton, le menu ou <kbd>⌥⌘R</kbd>. Le temps écoulé s'affiche aussi dans la barre de menus.</p><p>La prise s'arrête et s'enregistre d'elle-même si le Mac se met en veille, si l'écran se verrouille ou change de résolution.</p><p>Sous 2 Go libres, aucune prise ne démarre.</p>",
                "<p>Turn on <b>Mac sound</b> and <b>Microphone</b> before starting. For the microphone, choose the source and check the level.</p><p>Stop with the button, the menu or <kbd>⌥⌘R</kbd>. The elapsed time also shows in the menu bar.</p><p>The take stops and saves itself if the Mac sleeps, the screen locks or its resolution changes.</p><p>With less than 2 GB free, no take starts.</p>", width="68mm"),
      ("Enregistrer", "Recording"))

# 3 ---
d.opener("3", ("Obtenir un film", "Getting a film"),
         ("Capture simple, ou montage automatique et export.",
          "Simple capture, or automatic edit and export."),
         "film.jpg", ("Film", "Film"))

d.add(title(("Film", "Film"), ("La prise est prête", "Your take is ready")) +
      shot_side("done", "<p><b>GIF README</b> : environ 960 px de large, 9,5 Mo visés, sans son.</p><p><b>MP4 Release 1080p</b> : 1920 × 1080.</p><p><b>MP4 Short 9:16</b> : 1080 × 1920.</p><p><b>Capture simple</b> : taille d'origine, sans zoom, accéléré ni cadre.</p><p>Les fichiers sont dans le dossier exports de la prise.</p>",
                "<p><b>README GIF</b>: about 960 px wide, aimed at 9.5 MB, no sound.</p><p><b>Release MP4 1080p</b>: 1920 × 1080.</p><p><b>Short MP4 9:16</b>: 1080 × 1920.</p><p><b>Simple capture</b>: original size, no zoom, speed-up or frame.</p><p>Files go to the take's exports folder.</p>", width="68mm"),
      ("Film", "Film"))

d.add(title(("Film", "Film"), ("Capture simple et montage automatique", "Simple capture and automatic edit")) +
      shot_side("plain", "<p>Activez <b>Capture simple</b> avant d'enregistrer pour obtenir, à l'arrêt, un seul fichier MP4 dans Films/mTAPES. La prise est gardée à côté.</p>",
                "<p>Turn on <b>Simple capture</b> before recording to get a single MP4 file in Movies/mTAPES as soon as you stop. The take is kept alongside.</p>", width="50mm") +
      bullets([("La caméra reste large. Elle ne s'approche que si le texte serait trop petit, sept mouvements par minute au plus.", "The camera stays wide. It moves closer only when text would be too small, seven moves per minute at most."),
               ("Plus de 3 secondes sans action sont accélérées quatre fois.", "More than 3 seconds without an action play four times faster."),
               ("Le pointeur est lissé et les clics sont signalés.", "The pointer is smoothed and clicks are marked."),
               ("Les légendes viennent des libellés annoncés par une IA. mTAPES n'en invente pas.", "Captions come from labels announced by an AI. mTAPES does not invent any.")]),
      ("Film", "Film"))

# 4 ---
d.opener("4", ("Retoucher", "Editing"),
         ("La bibliothèque des prises et le montage à la main, en mode Avancé.",
          "The takes library and editing by hand, in Advanced mode."),
         "edit.jpg", ("Retoucher", "Editing"), right=True)

d.add(title(("Bibliothèque", "Library"), ("Retrouver une prise", "Find a take")) +
      shot("library", ("Filtrez les prises faites à la main ou pilotées par une IA, ou cherchez par nom. À droite : la fiche, les exports et le montage. Mettre à la corbeille envoie la prise à la corbeille du Mac.",
                       "Filter takes recorded by hand or driven by an AI, or search by name. On the right: details, exports and editing. Move to Trash sends the take to the Mac's Trash.")),
      ("Retoucher", "Editing"))

d.add(title(("Montage", "Edit"), ("Zooms, coupes et masques", "Zooms, cuts and masks")) +
      shot_side("editor", "<p><b>Aperçu</b> lit le film monté.</p><p><b>Zooms</b> : début, fin, échelle de 1,1 à 3, centre x et y de 0 à 1.</p><p><b>Accélérations</b> : facteur de 0,25 à 16.</p><p><b>Coupes</b> : passages retirés du film.</p><p><b>Masques flous</b> : tracez le rectangle sur l'image, il se resserre sur le texte. Cochez <b>Masque opaque</b> pour un mot de passe.</p><p><b>Recalculer automatiquement</b> refait zooms, accélérations et légendes. Coupes, masques, son et pointeur choisi sont gardés.</p>",
                "<p><b>Preview</b> plays the edited film.</p><p><b>Zooms</b>: start, end, scale from 1.1 to 3, centre x and y from 0 to 1.</p><p><b>Speed-ups</b>: factor from 0.25 to 16.</p><p><b>Cuts</b>: parts removed from the film.</p><p><b>Blur masks</b>: draw the rectangle on the picture and it tightens around the text. Tick <b>Solid mask</b> for a password.</p><p><b>Recompute automatically</b> redoes zooms, speed-ups and captions. Cuts, masks, sound and your chosen pointer are kept.</p>", width="60mm"),
      ("Retoucher", "Editing"))

d.add(title(("Pointeur", "Pointer"), ("Choisir son pointeur", "Choose your pointer")) +
      shot_side("pointer", "<p>Menu <b>Pointeur…</b> : huit formes, des couleurs, quatre tailles, l'effet de clic, un halo et une ombre.</p><p>Le choix vaut pour les prochains films. Une prise dont vous avez réglé le pointeur dans Montage garde le sien.</p><p>Le son se règle aussi dans Montage. Il n'est gardé que dans les passages à vitesse normale.</p>",
                "<p><b>Pointer…</b> menu: eight shapes, colours, four sizes, the click effect, a halo and a shadow.</p><p>The choice applies to your next films. A take whose pointer you set in Edit keeps its own.</p><p>Sound is also set in Edit. It is kept only in parts played at normal speed.</p>", width="68mm"),
      ("Retoucher", "Editing"))

# 5 ---
d.opener("5", ("Filmer avec une IA", "Recording with an AI"),
         ("Raccorder un client, l'autoriser, et savoir ce qu'il peut faire.",
          "Connect a client, allow it, and know what it can do."),
         "ai.jpg", ("IA", "AI"))

d.add(title(("Pilotage par IA", "AI control"), ("Raccorder et autoriser", "Connect and allow")) +
      shot_side("ai", "<p>En mode Avancé, cochez <b>Autoriser le pilotage par IA</b>. L'icône affiche « IA ».</p><p><b>Raccorder</b> ajoute mTAPES à Claude Code, Claude Desktop, Cursor, Codex ou Gemini CLI. Votre configuration est sauvegardée.</p><p>Redémarrez le client. À sa première demande, autorisez son nom : rien n'est filmé avant.</p><p>Le serveur HTTP local, facultatif, n'accepte que ce Mac et exige un jeton.</p>",
                "<p>In Advanced mode, turn on <b>Allow AI control</b>. The menu-bar icon shows “IA”.</p><p><b>Connect</b> adds mTAPES to Claude Code, Claude Desktop, Cursor, Codex or Gemini CLI. Your configuration is backed up.</p><p>Restart the client. On its first request, allow its name: nothing is recorded before that.</p><p>The optional local HTTP server accepts this Mac only and requires a token.</p>", width="62mm"),
      ("IA", "AI"))

d.add(title(("Outils", "Tools"), ("Ce que l'IA peut faire", "What the AI can do")) +
      table((["Outil", "Rôle"], ["Tool", "Purpose"]),
            [(["tapes_list_targets", "Lister écrans, fenêtres, applications et micros"], ["tapes_list_targets", "List screens, windows, apps and microphones"]),
             (["tapes_start, tapes_stop", "Démarrer et arrêter une prise (600 s au plus par défaut)"], ["tapes_start, tapes_stop", "Start and stop a take (600 s at most by default)"]),
             (["tapes_mark", "Annoncer un clic, une saisie ou un chapitre"], ["tapes_mark", "Announce a click, typing or a chapter"]),
             (["tapes_status, tapes_list", "Suivre la prise, lister les prises"], ["tapes_status, tapes_list", "Follow the take, list takes"]),
             (["tapes_summary", "Lire la prise, avec des images si besoin"], ["tapes_summary", "Read the take, with pictures if needed"]),
             (["tapes_finish, tapes_apply_plan", "Calculer le montage ou appliquer celui de l'IA"], ["tapes_finish, tapes_apply_plan", "Plan the edit or apply the AI's own"]),
             (["tapes_preview, tapes_export", "Vérifier sur planche-contact, puis exporter"], ["tapes_preview, tapes_export", "Check the contact sheet, then export"])]) +
      note(("Les images demandées par l'IA partent vers son service. Retirez de l'écran tout ce qu'elle ne doit pas voir avant de filmer : un masque agit sur le film, pas sur les images de la prise brute.",
            "Pictures requested by the AI go to its service. Before recording, take off the screen anything it must not see: a mask applies to the film, not to pictures of the raw take.")),
      ("IA", "AI"))

# 6 ---
d.chapter("6", ("Mises à jour et dépannage", "Updates and troubleshooting"))
d.add(title(("Mises à jour", "Updates"), ("Rester à jour", "Stay up to date")) +
      shot_side("updates", "<p>mTAPES cherche une nouvelle version chaque jour et vérifie sa signature avant de l'installer, jamais pendant une prise ou un export.</p><p>Désactivez la case pour le faire à la main.</p>",
                "<p>mTAPES looks for a new version daily and checks its signature before installing, never during a take or an export.</p><p>Untick the box to do it by hand.</p>", width="52mm") +
      table((["Message ou problème", "Que faire"], ["Message or problem", "What to do"]),
            [(["Autorisation nécessaire", "Cochez mTAPES dans les réglages d'enregistrement de l'écran, puis Vérifier à nouveau."], ["Permission needed", "Tick mTAPES in the Screen Recording settings, then Check again."]),
             (["Plus aucune image", "Rétablissez la fenêtre réduite, ou arrêtez : ce qui a été filmé est gardé."], ["No more frames", "Restore the minimised window, or stop: what was filmed is kept."]),
             (["Un clic manque", "Un appui de moins de 8 ms environ peut passer inaperçu."], ["A click is missing", "A press shorter than about 8 ms can be missed."]),
             (["GIF trop lourd", "Installez ffmpeg avec Homebrew, ou raccourcissez le film."], ["GIF too heavy", "Install ffmpeg with Homebrew, or shorten the film."])]),
      ("Mises à jour", "Updates"))
