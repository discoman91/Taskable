# Taskable

Gestion de tâches pour **Android** et **Windows** (Flutter), sur le modèle de Snoozable.

- Vues Tâches, Listes, Terminées, Réglages ; « + » au centre
  du menu du bas.
- Tâches : liste, titre, détails, favori, terminée, liens venus de Google Tasks. Pas
  d'échéance, d'alerte, de répétition ni de sous-tâches.
- Tablette : une colonne par liste, trois à l'écran ; appui long pour déplacer une tâche
  dans sa colonne ou vers une autre.
- Android : « Partager › Taskable » (objet = titre, texte = détails), à enregistrer.
- Tablette : colonnes déplacées en glissant leur en-tête ; Personnalisation sur deux
  colonnes.
- Listes de même nom fusionnées à l'ouverture.
- Import Google Tasks et synchronisation par Google Drive.
- Thèmes, tailles de police, couleurs, « Langue et région » (13 langues).
- Sauvegarde et restauration d'un fichier `.bak`.
- Menu Développeur : `taskable.ini`, `[developpeur] afficher=oui`.

## Installer un poste

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

Identifiants Google : voir [docs/GOOGLE.md](docs/GOOGLE.md).

## Compiler

```powershell
.\compile.ps1 windows
```

```powershell
.\compile.ps1 AWRT025507000804
```

## Passer d'un poste à l'autre

`Bascule vers Bureau.bat` ou `Bascule vers Maison.bat` (appelés aussi par `compile.ps1`
et `setup.ps1` via `bascule.ps1`).

## Lien avec Snoozable (Android)

Réglages › Développeur › « Synchro inter-applications » à Oui : la fiche d'une tâche
affiche « Créer un rappel Snoozable », qui ouvre Snoozable sur un nouveau rappel au
titre de la tâche.
Dans Snoozable, « Synchro Taskable » (Réglages › Développeur) doit aussi être à Oui.

## Icônes

Liste à cocher dans la couleur de l'application (orange par défaut) sur fond blanc : lanceur
Android (un `activity-alias` par couleur, changé quand l'appli passe en arrière-plan),
fenêtre et barre des tâches Windows (le fichier `.exe` reste orange).

```powershell
python tool/generate_icon.py
```
