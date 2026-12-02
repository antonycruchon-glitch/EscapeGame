# Escape Game sysadmin

Jeu d'enquête en console : le joueur résout des indices avec de vraies cmdlets PowerShell, sur une
machine où le script a posé de fausses preuves (processus, journal d'événements, fichier caché,
connexion réseau). À la fin, tout est nettoyé.

> V1 : un tutoriel (3 salles très simples), deux missions (« Le fichier fantôme » et « Le serveur qui ralentit ») et une mission experte de 12 salles (« Opération Minuit »), avec classement, titres, succès et effets (machine à écrire, sons). D'autres missions s'ajoutent sans toucher au code (voir plus bas).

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
| `-Joueur` | Nom du joueur pour le classement (sinon demandé au démarrage ; Entrée = nom de la session Windows) | demandé |
| `-FichierScores` | Fichier JSON des scores | `scores.json` à côté du script |
| `-SansEffets` | Coupe la machine à écrire, les sons et les pauses d'animation | effets actifs |

Exemple : `.\Start-EscapeGame.ps1 -Mission fichier-fantome -DureeMaxMinutes 20`

Déroulement : le script vérifie les prérequis, pose les preuves, affiche l'histoire, puis le joueur **tape
directement sa réponse**. Deux mots sont réservés : `A` demande une aide et `Q` abandonne la partie
(une réponse de mission ne peut donc pas être `A` ni `Q`). À la fin (réussite, échec, abandon, erreur ou Ctrl+C),
les preuves sont supprimées, la machine revient à son état initial, et le jeu **revient au menu des missions**
après un appui sur Entrée ; `Q` dans ce menu quitte le jeu. Avec `-Mission`, une seule partie est jouée,
puis le script se termine. Si le fichier caché est resté ouvert dans le Bloc-notes, il est fermé automatiquement
au nettoyage.

**Tutoriel** : la première mission du menu, 3 salles très simples (processus, journal d'événements, fichier caché),
pour se faire la main. Elle ne compte pas dans le classement.

**Ambiance** : bandeau d'accueil, histoire écrite lettre par lettre (une touche l'affiche d'un coup), barre de
progression des salles, temps restant jaune sous 10 minutes puis rouge sous 5, petits jingles (bonne réponse,
erreur, victoire, défaite, record). `-SansEffets` désactive tout cela.

**Titre et succès** (écran de fin, mission résolue) : *Stagiaire* (moins de 50), *Technicien* (50 et plus),
*Administrateur* (75), *Architecte* (90), *Légende du SI* (100). Succès : *Sans aide*, *Sans faute*, *Éclair*
(résolue en moins du quart du temps), *Score parfait*.

**Classement** : `S` dans le menu des missions affiche, par mission, les 5 meilleurs scores de tous les joueurs
(**collectif**) et le meilleur score du joueur courant (**perso**). Seules les parties `Resolu` des missions classées
sont enregistrées (nom, mission, score, date). Quand un record est battu, une petite animation s'affiche :
record collectif (celui de tous) ou record personnel. Le fichier `scores.json` est hors du dossier de travail :
le nettoyage de fin de partie ne le supprime pas.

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
   Autres champs facultatifs : `"ordre"` (position dans le menu, 100 par défaut ; plus petit = plus haut) et
   `"classement": false` (la mission ne compte pas dans le classement, comme le tutoriel).
   Une réponse de mission ne peut pas être `A` ni `Q` (mots réservés du menu).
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
| 9 | Taper directement la bonne réponse à toutes les salles (sans `R`) | Écran de fin vert, verdict `Resolu`, dénouement affiché, puis retour au menu des missions après Entrée | à remplir |
| 10 | Quitter avec `Q` en cours de partie | Écran de fin rouge, verdict `Echec` | à remplir |
| 11 | Appuyer sur Ctrl+C en cours de partie, puis `Get-Process sys_helper` | Plus de processus, le dossier `C:\ProgramData\EscapeGame` n'existe plus | à remplir |
| 12 | Après chaque partie : `Get-EventLog -LogName Application -Source NightSync` | La source n'existe plus (les anciens événements peuvent rester, voir limites) | à remplir |
| 13 | Déposer une 2e mission dans `missions\` et relancer | La mission apparaît dans le menu et se joue | à remplir |
| 14 | Ouvrir `.note.txt` dans le Bloc-notes (`notepad` + chemin), laisser la fenêtre ouverte, finir ou abandonner la partie | Le Bloc-notes se ferme tout seul, le dossier est supprimé, « La machine est revenue à son état initial » | à remplir |
| 15 | Finir une mission puis choisir une autre dans le menu | Le menu réapparaît, la 2e mission se joue, `Q` quitte avec « À bientôt. » | à remplir |
| 16 | Jouer le tutoriel jusqu'au bout | Les 3 salles se résolvent avec les commandes des aides ; message « le score n'est pas enregistré » ; aucun fichier `scores.json` créé | à remplir |
| 17 | Résoudre une vraie mission, puis taper `S` dans le menu | Le score apparaît au classement avec le nom du joueur et la mention « <- vous » | à remplir |
| 18 | Refaire la même mission avec un meilleur score (ou changer de nom avec `-Joueur`) | Animation de record (collectif ou personnel) et message avec l'ancien record | à remplir |
| 19 | Lancer le jeu normalement, puis avec `-SansEffets` | Bandeau et histoire animés, jingles audibles ; avec `-SansEffets` tout s'affiche d'un coup et sans son | à remplir |
| 20 | Pendant la partie, laisser passer 5 minutes de la limite (ex. `-DureeMaxMinutes 6`) | Le temps restant passe au jaune puis au rouge | à remplir |
| 21 | Jouer « Opération Minuit » avec les commandes des aides | Les 12 salles sont résolvables ; titre et succès affichés à la fin | à remplir |

## Structure

```
Start-EscapeGame.ps1   lot 8, point d'entrée
src/                   un fichier par lot (01 à 07), 09 = classement
missions/              une mission = un fichier JSON
tests/                 un fichier de tests Pester par lot
```

## Limites connues

- La limite de temps n'est contrôlée qu'après chaque action du joueur (la saisie bloque la boucle).
- La connexion réseau est simulée en boucle locale (127.x.x.x) : aucun trafic ne sort de la machine.
- Windows ne permet pas de retirer un seul événement du journal Application : après plusieurs parties, les
  événements des anciennes parties restent visibles (la source, elle, est supprimée).
- Le classement collectif regroupe les joueurs qui utilisent le même fichier de scores : sur une seule VM,
  ce sont ceux de cette VM. Pour partager entre plusieurs machines, pointer `-FichierScores` vers un dossier partagé.
  Les noms ne sont pas authentifiés : n'importe qui peut taper le nom d'un autre.
- Le chronomètre démarre après la préparation de la machine et l'affichage de l'histoire.
- Le processus intrus est une copie de `powershell.exe` renommée : un antivirus peut le signaler.
