# Taskable

Gestion de tâches pour **Android** et **Windows** (Flutter), sur le modèle de Snoozable.

- Vues Tâches (par date ou par liste), Calendrier, Terminées, Réglages ; « + » au centre
  du menu du bas.
- Tous les champs de Google Tasks, plus heure, alerte, répétition et favori.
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

## Icônes

```powershell
python tool/generate_icon.py
```
