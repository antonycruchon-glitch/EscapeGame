# Escape Game sysadmin

Jeu d'enquête en console : le joueur résout des indices avec de vraies cmdlets PowerShell, sur une
machine où le script a posé de fausses preuves (processus, journal d'événements, fichier caché,
connexion réseau). À la fin, tout est nettoyé.

> V1 : deux missions livrées (« Le fichier fantôme » et « Le serveur qui ralentit »), d'autres s'ajoutent sans toucher au code (voir plus bas).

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

Sans paramètre, le jeu propose la liste des missions. Paramètres facultatifs :

| Paramètre | Rôle | Par défaut |
| --- | --- | --- |
| `-Mission` | Id d'une mission, pour la lancer sans passer par le menu | menu de choix |
| `-DureeMaxMinutes` | Limite de temps de la partie | 45 |
| `-Dossier` | Dossier de travail (preuves et registre), supprimé à la fin | `C:\ProgramData\EscapeGame` |
| `-CheminMissions` | Dossier des missions | `missions\` à côté du script |

Exemple : `.\Start-EscapeGame.ps1 -Mission fichier-fantome -DureeMaxMinutes 20`

Déroulement : le script vérifie les prérequis, pose les preuves, affiche l'histoire, puis le joueur répond
(`R`), demande une aide (`A`) ou abandonne (`Q`). À la fin (réussite, échec, abandon, erreur ou Ctrl+C),
les preuves sont supprimées et la machine revient à son état initial.

**Score** = 100 − 10 par aide − 5 par erreur − 1 par minute entière au-delà de 20, jamais sous 0.
**Verdict** : `Resolu` si tous les indices sont validés dans le temps imparti, sinon `Echec` (abandon compris).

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

4. Facultatif : `"ordreAleatoire": true` mélange les salles à chaque partie (les énoncés doivent alors être
   indépendants : aucun ne doit renvoyer à une autre salle). Absent ou `false`, l'ordre du fichier est gardé.
5. Pour chaque indice (affiché comme une « salle » à l'écran) : `enonce`, `reponse` (un texte, ou une liste de textes acceptés) et `aides`
   (2 aides progressives).
6. Relancer le jeu : la mission apparaît dans le menu de choix.

Un nouveau **type** de preuve demande du code : une fonction de plus dans `src/02-SystemEvidence.ps1`
ou `src/03-TraceEvidence.ps1`, qui s'inscrit au registre avec `Register-Evidence` pour que le
nettoyage la prenne en charge.

## Tests

```powershell
Invoke-Pester .\tests
```

Un fichier de tests par lot dans `tests/`. Les lots 2, 3, 4 (preuves réelles) et 8 se testent sur la
VM, en administrateur ; les lots 1, 5, 6 et 7 n'ont pas besoin de droits particuliers.

### Tests manuels

Ce que Pester ne peut pas vérifier (affichage, interruption, usage réel). Compléter la dernière colonne
lors de la recette. Les commandes des lignes 4 à 7 sont données pour « Le fichier fantôme » ; pour « Le serveur qui
ralentit », remplacer `sys_helper` par `backup_svc`, `NightSync` par `BackupSync` et `m.durand` par `s.martin`.

| # | Action | Résultat attendu | Résultat obtenu |
| --- | --- | --- | --- |
| 1 | Lancer `.\Start-EscapeGame.ps1` depuis PowerShell 7 (`pwsh`) | Message d'erreur demandant Windows PowerShell 5.1, rien n'est posé | à remplir |
| 2 | Lancer le script depuis une session non administrateur | Message d'erreur demandant les droits d'administrateur | à remplir |
| 3 | Lancer le script en administrateur, choisir la mission, taper une saisie invalide (`abc`, `0`, `9`) | Message d'erreur en rouge, le choix est redemandé | à remplir |
| 4 | Pendant la partie, dans une 2e fenêtre : `Get-Process sys_helper` | Un processus `sys_helper` est visible | à remplir |
| 5 | Dans la 2e fenêtre : `Get-NetTCPConnection -OwningProcess (Get-Process sys_helper).Id` | Une connexion vers `127.66.6.6:4444`, état Established | à remplir |
| 6 | Dans la 2e fenêtre : `Get-EventLog -LogName Application -Source NightSync -Newest 1` | L'événement 4001 est affiché | à remplir |
| 7 | Dans la 2e fenêtre : `Get-ChildItem C:\ProgramData\EscapeGame\profils\m.durand -Force` | `.note.txt` est visible avec `-Force`, absent sans | à remplir |
| 8 | Demander les deux aides, puis une 3e fois | Les 2 aides s'affichent, puis « plus d'aide » ; le score baisse de 10 par aide | à remplir |
| 9 | Répondre juste à tous les indices | Écran de fin vert, verdict `Resolu`, dénouement affiché | à remplir |
| 10 | Quitter avec `Q` en cours de partie | Écran de fin rouge, verdict `Echec` | à remplir |
| 11 | Appuyer sur Ctrl+C en cours de partie, puis `Get-Process sys_helper` | Plus de processus, le dossier `C:\ProgramData\EscapeGame` n'existe plus | à remplir |
| 12 | Après chaque partie : `Get-EventLog -LogName Application -Source NightSync` | La source n'existe plus (les anciens événements peuvent rester, voir limites) | à remplir |
| 13 | Déposer une 2e mission dans `missions\` et relancer | La mission apparaît dans le menu et se joue | à remplir |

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
- Windows ne permet pas de retirer un seul événement du journal Application : après plusieurs parties, les
  événements des anciennes parties restent visibles (la source, elle, est supprimée).
- Le chronomètre démarre après la préparation de la machine et l'affichage de l'histoire.
- Le processus intrus est une copie de `powershell.exe` renommée : un antivirus peut le signaler.
