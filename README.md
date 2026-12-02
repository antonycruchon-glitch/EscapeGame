# Escape Game sysadmin

Jeu d'enquête en console : le joueur résout des indices avec de vraies cmdlets PowerShell, sur une
machine où le script a posé de fausses preuves (processus, journal d'événements, fichier caché,
connexion réseau). À la fin, tout est nettoyé.

> Squelette : les parties marquées « À compléter » sont à écrire par le lot 8 (responsable : Anthony).

## Prérequis

- Windows PowerShell **5.1**, lancé **en administrateur** (`New-EventLog` et `Write-EventLog`
  n'existent pas dans PowerShell 7).
- **VM de test uniquement**, jamais un poste réel. Faire un snapshot avant la première partie.
- Un antivirus peut réagir au processus renommé : exclure le dossier du jeu
  (`C:\ProgramData\EscapeGame` par défaut).
- Pester 5 pour les tests : `Install-Module Pester -Force -SkipPublisherCheck`
  (la version 3.4 livrée avec Windows ne convient pas).
- Fichiers `.ps1` en UTF-8 **avec BOM** (accents corrects sous Windows PowerShell 5.1).

## Lancer le jeu

```powershell
.\Start-EscapeGame.ps1
```

À compléter : paramètres disponibles (`-Mission`, `-DureeMaxMinutes`, `-Dossier`, `-CheminMissions`).

## Ajouter une mission

Une mission est un fichier JSON du dossier `missions/`. Aucun code du moteur ne change.

1. Copier `missions/_modele.json` sous un nouveau nom, par exemple `missions/ma-mission.json`.
2. Remplir les champs : `id` (identique au nom du fichier sans `.json`), `titre`, `histoire`,
   `denouement`, `preuves`, `indices`. Le mot `{dossier}` dans un texte est remplacé par le dossier
   de travail du jeu.
3. Choisir les preuves parmi les types connus :

   | Type | Champs |
   | --- | --- |
   | `processus` | `nom` |
   | `connexion` | `processus`, `adresse`, `port` |
   | `evenement` | `source`, `id`, `message` |
   | `fichier_cache` | `dossier`, `nom`, `contenu` |

4. Pour chaque indice : `enonce`, `reponse` (un texte, ou une liste de textes acceptés) et `aides`
   (2 aides progressives).
5. Relancer le jeu : la mission apparaît dans le menu de choix.

Un nouveau **type** de preuve demande du code : une fonction de plus dans `src/02-SystemEvidence.ps1`
ou `src/03-TraceEvidence.ps1`, qui s'inscrit au registre avec `Register-Evidence` pour que le
nettoyage la prenne en charge.

## Tests

```powershell
Invoke-Pester .\tests
```

Un fichier de tests par lot dans `tests/`. Les lots 2, 3, 4 (preuves réelles) et 8 se testent sur la
VM, en administrateur. À compléter : tests manuels documentés (entrée, sortie attendue, sortie obtenue).

## Structure

```
Start-EscapeGame.ps1   lot 8, point d'entrée
src/                   un fichier par lot (01 à 07)
missions/              une mission = un fichier JSON
tests/                 un fichier de tests Pester par lot
```

## Limites connues

- La limite de temps n'est contrôlée qu'après chaque action du joueur (la saisie bloque la boucle).
- La connexion réseau est simulée en boucle locale (127.x.x.x) : aucun trafic ne sort de la machine.
- À compléter au fil du projet.
