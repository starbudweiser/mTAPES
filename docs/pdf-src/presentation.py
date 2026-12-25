"""mTAPES, document « Présentation » (FR | EN)."""
from socle_pdf import *
import socle_pdf

if not getattr(socle_pdf, "_shot_bloc", False):                      # sinon un liseré noir reste sous les captures étroites
    socle_pdf.css, socle_pdf._shot_bloc = (lambda f: lambda *a: f(*a) + ".shot img { display: block; }")(socle_pdf.css), True

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Un enregistreur d'écran pour Mac qui monte vos démos, et qu'une IA peut piloter.",
         "A screen recorder for Mac that edits your demos, and that an AI can drive."))
d.toc()

# 1 ---
d.opener("1", ("Pourquoi mTAPES", "Why mTAPES"),
         ("Filmer une démo prend une minute. La rendre lisible prend souvent bien plus : zoomer, couper l'attente, masquer une adresse, exporter un fichier assez léger.",
          "Filming a demo takes a minute. Making it readable often takes much longer: zooming, cutting the waiting, hiding an address, exporting a light enough file."),
         "why.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait mTAPES", "What mTAPES does")) +
      cards([("Filmer", "Tout l'écran, une fenêtre même recouverte, ou une zone tracée à la souris. Une IA peut aussi filmer les fenêtres d'une seule application. Le son du Mac et le micro sont enregistrés en pistes à part.",
              "Record", "The whole screen, a window even when covered, or an area you draw. An AI can also film the windows of one application. Mac sound and microphone are recorded as separate tracks."),
             ("Monter tout seul", "Zooms sur les actions, temps morts accélérés, pointeur lissé, cadre et fond. La prise brute reste intacte.",
              "Edit by itself", "Zooms on actions, dead time sped up, smoothed pointer, frame and background. The raw take stays untouched."),
             ("Exporter", "GIF pour un README, MP4 1080p pour une version, MP4 vertical pour les réseaux, ou la vidéo telle quelle.",
              "Export", "A GIF for a README, a 1080p MP4 for a release, a vertical MP4 for social networks, or the video as is."),
             ("Confier à une IA", "Un serveur MCP intégré permet à Claude Code, Codex, Cursor et d'autres de filmer, d'annoncer leurs gestes et de monter. Désactivé par défaut.",
              "Hand it to an AI", "A built-in MCP server lets Claude Code, Codex, Cursor and others record, announce their actions and edit. Off by default.")]),
      ("Présentation", "Overview"))

d.add(title(("Fenêtre", "Window"), ("Deux modes", "Two modes")) +
      shot_side("advanced", "<p><b>Le mode Simple</b> se limite à une petite fenêtre : ce que vous voulez filmer, le son, puis Enregistrer.</p><p><b>Le mode Avancé</b>, ci-contre, ajoute les couleurs étendues (Display P3), la bibliothèque des prises et le pilotage par IA.</p><p>L'appli vit dans la barre de menus. ⌥⌘R démarre et arrête une prise.</p>",
                "<p><b>Simple mode</b> is one small window: what you want to film, the sound, then Record.</p><p><b>Advanced mode</b>, shown here, adds wide colour (Display P3), the takes library and AI control.</p><p>The app lives in the menu bar. ⌥⌘R starts and stops a take.</p>", width="68mm"),
      ("Présentation", "Overview"))

# 2 ---
d.opener("2", ("Comment ça marche", "How it works"),
         ("Vous filmez, mTAPES prépare le montage, vous choisissez le format.",
          "You record, mTAPES prepares the edit, you pick the format."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Filmer.</b> Choisissez la cible et appuyez sur Enregistrer. La fenêtre de mTAPES n'apparaît pas dans la vidéo.",
              "<b>Record.</b> Pick the target and press Record. The mTAPES window does not appear in the video."),
             ("<b>Arrêter.</b> La prise est enregistrée dans Films/mTAPES, sur votre Mac.",
              "<b>Stop.</b> The take is saved in Movies/mTAPES, on your Mac."),
             ("<b>Ajuster si besoin.</b> Dans la bibliothèque : zooms, vitesses, coupes, masques, légendes et pointeur, avec aperçu.",
              "<b>Adjust if needed.</b> In the library: zooms, speeds, cuts, masks, captions and pointer, with a preview."),
             ("<b>Exporter.</b> Un clic par format. Le fichier arrive dans le dossier de la prise.",
              "<b>Export.</b> One click per format. The file lands in the take's folder.")]) +
      shot("planche", ("Planche-contact d'un montage : chaque vignette porte son temps dans le film et dans la prise. Les images viennent d'une prise de démonstration fictive.",
                       "Contact sheet of an edit: each picture shows its time in the film and in the take. The pictures come from a fictional demo take."), width="92%"),
      ("Fonctionnement", "How it works"))

# 3 ---
d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites connues.",
          "Technical facts and known limits."),
         "record.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.3.1, licence MIT"], ["Version", "1.3.1, MIT license"]),
             (["Système", "macOS 15 ou plus, Apple Silicon"], ["System", "macOS 15 or later, Apple Silicon"]),
             (["Autorisations", "Enregistrement de l'écran ; micro seulement si vous l'activez"], ["Permissions", "Screen Recording; microphone only if you turn it on"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Exports", "GIF, MP4 H.264 ; HEVC pour la capture simple"], ["Exports", "GIF, H.264 MP4; HEVC for simple capture"]),
             (["GIF", "Plus léger avec ffmpeg (Homebrew). Sans lui, il est plus lourd et son poids n'est pas garanti."], ["GIF", "Lighter with ffmpeg (Homebrew). Without it the file is heavier and its size is not guaranteed."])]) +
      h3(("Ce que mTAPES ne fait pas", "What mTAPES does not do")) +
      bullets([("La vidéo HDR : un écran HDR est filmé en SDR.", "HDR video: an HDR screen is filmed in SDR."),
               ("Un montage par IA sans IA raccordée : il n'y a pas de moteur local pour cela.", "AI editing with no AI connected: there is no local engine for it."),
               ("Suivre une fenêtre qui grandit : ce qui dépasse sa taille de départ est coupé.", "Follow a window that grows: anything beyond its starting size is cropped.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Confidentialité et licence", "Privacy and license"))
d.add(title(("Confidentialité", "Privacy"), ("Vos images", "Your pictures")) +
      text(["Les prises, le montage et les exports restent sur votre Mac. mTAPES contacte GitHub une fois par jour pour chercher une mise à jour, ce que vous pouvez désactiver.",
            "Si vous raccordez une IA, elle peut demander des images de la prise pour la monter. Ces images partent alors vers le service de cette IA."],
           ["Takes, edits and exports stay on your Mac. mTAPES contacts GitHub once a day to look for an update, which you can switch off.",
            "If you connect an AI, it can ask for pictures of the take in order to edit it. Those pictures then go to that AI's service."], tags=True) +
      identity("mTAPES fait partie du DESKTOP MAC TOOLKIT.", "mTAPES is part of the DESKTOP MAC TOOLKIT.") +
      text(["mTAPES est publié sous <b>licence MIT</b>, fourni en l'état et sans garantie. Code source : <b>github.com/starbudweiser/mTAPES</b>.",
            "Le soutien est facultatif et ne débloque rien : github.com/sponsors/starbudweiser."],
           ["mTAPES is released under the <b>MIT license</b>, as is and without warranty. Source code: <b>github.com/starbudweiser/mTAPES</b>.",
            "Support is optional and unlocks nothing: github.com/sponsors/starbudweiser."]) +
      stats([("3", ("formats montés", "edited formats")), ("11", ("outils MCP", "MCP tools")), ("4", ("langues", "languages")), ("1.3.1", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
