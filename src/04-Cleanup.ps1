# Lot 4 - Nettoyage et registre des preuves
# Responsable : Steven
# Le registre est le fichier registre.json du dossier de travail : une liste d'entrées
# { Kind, Data }. Il ne connaît que des genres de preuves, jamais des missions.
#   Kind = processus         Data : pid, chemin
#   Kind = source_evenement  Data : journal, source
#   Kind = chemin            Data : chemin

function Register-Evidence {
    <#
    .SYNOPSIS
        Ajoute une entrée au registre des preuves (appelée par les lots 2 et 3).
    .DESCRIPTION
        Crée le dossier de travail et registre.json si besoin, ajoute l'entrée, réécrit le fichier
        (UTF-8). Doit survivre à un plantage : on écrit sur le disque à chaque appel.
        Lève une erreur si Data n'a pas les champs de son genre : processus (pid, chemin),
        source_evenement (journal, source), chemin (chemin).
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .PARAMETER Kind
        Genre de preuve : processus, source_evenement ou chemin.
    .PARAMETER Data
        Table de hachage des données du genre.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Dossier,
        [Parameter(Mandatory)][ValidateSet('processus', 'source_evenement', 'chemin')][string]$Kind,
        [Parameter(Mandatory)][hashtable]$Data
    )

    $champsRequis = @{
        processus        = @('pid', 'chemin')
        source_evenement = @('journal', 'source')
        chemin           = @('chemin')
    }
    foreach ($champ in $champsRequis[$Kind]) {
        if (-not $Data.ContainsKey($champ)) {
            throw "Register-Evidence : le champ '$champ' est obligatoire pour Kind = $Kind."
        }
    }

    if (-not (Test-Path -LiteralPath $Dossier -PathType Container)) {
        New-Item -ItemType Directory -Path $Dossier -Force | Out-Null
    }
    $fichier = Join-Path $Dossier 'registre.json'

    # On relit l'existant : un ArrayList évite les surprises de ConvertFrom-Json (tableau non déroulé).
    $entrees = New-Object System.Collections.ArrayList
    foreach ($entree in @(Get-EvidenceRegistry -Dossier $Dossier)) {
        [void]$entrees.Add($entree)
    }
    [void]$entrees.Add([pscustomobject]@{ Kind = $Kind; Data = [pscustomobject]$Data })

    # Écriture dans un fichier temporaire puis remplacement : un plantage en cours d'écriture
    # ne corrompt pas le registre.
    $json = ConvertTo-Json -InputObject @($entrees.ToArray()) -Depth 5
    $temporaire = "$fichier.tmp"
    Set-Content -LiteralPath $temporaire -Value $json -Encoding UTF8
    Move-Item -LiteralPath $temporaire -Destination $fichier -Force
}

function Get-EvidenceRegistry {
    <#
    .SYNOPSIS
        Lit le registre des preuves (fonction interne du lot 4, utilisée par Register-Evidence et Remove-Evidence).
    .DESCRIPTION
        Retourne les entrées du registre, chacune avec les propriétés Kind et Data.
        Retourne rien si le registre est absent ou vide. S'il est illisible, avertit (Write-Warning)
        et retourne rien : ne lève jamais d'erreur.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Dossier
    )

    $fichier = Join-Path $Dossier 'registre.json'
    if (-not (Test-Path -LiteralPath $fichier)) { return }

    try {
        $contenu = Get-Content -LiteralPath $fichier -Raw -Encoding UTF8 -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($contenu)) { return }
        $donnees = $contenu | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        Write-Warning "Registre illisible ($fichier) : $($_.Exception.Message)"
        return
    }

    foreach ($entree in $donnees) { $entree }
}

function Stop-PathViewer {
    <#
    .SYNOPSIS
        Ferme le Bloc-notes (ou un éditeur simple) qui a ouvert un fichier du chemin donné.
    .DESCRIPTION
        Un fichier laissé ouvert dans le Bloc-notes par le joueur empêche ou gêne le nettoyage. On cherche
        les processus notepad, notepad++ et wordpad dont le titre de fenêtre contient le nom d'un fichier du
        chemin, ou dont la ligne de commande contient le chemin. Fermeture douce d'abord, puis forcée.
        Ne lève jamais d'erreur.
    .PARAMETER Chemin
        Fichier ou dossier que l'on s'apprête à supprimer.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Chemin
    )

    try {
        $noms = New-Object System.Collections.ArrayList
        if (Test-Path -LiteralPath $Chemin -PathType Leaf) {
            [void]$noms.Add((Split-Path -Path $Chemin -Leaf))
        }
        elseif (Test-Path -LiteralPath $Chemin -PathType Container) {
            foreach ($fichier in Get-ChildItem -LiteralPath $Chemin -Recurse -File -Force -ErrorAction SilentlyContinue) {
                [void]$noms.Add($fichier.Name)
            }
        }

        $visionneuses = 'notepad', 'notepad++', 'wordpad'
        foreach ($processus in @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $visionneuses -contains $_.Name })) {
            $concerne = $false
            $titre = [string]$processus.MainWindowTitle
            foreach ($nom in $noms) {
                if ($titre.IndexOf($nom, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $concerne = $true }
            }
            if (-not $concerne) {
                try {
                    $ligne = [string](Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($processus.Id)" -ErrorAction Stop).CommandLine
                    if ($ligne.IndexOf($Chemin, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $concerne = $true }
                }
                catch { }
            }
            if ($concerne) {
                [void]$processus.CloseMainWindow()
                if (-not $processus.WaitForExit(2000)) {
                    Stop-Process -Id $processus.Id -Force -ErrorAction SilentlyContinue
                    [void]$processus.WaitForExit(2000)
                }
            }
        }
    }
    catch { }
}

function Remove-PathWithRetry {
    <#
    .SYNOPSIS
        Supprime un fichier ou un dossier en fermant d'abord les éditeurs qui l'ont ouvert, avec 3 essais.
    .PARAMETER Chemin
        Fichier ou dossier à supprimer.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Chemin
    )

    for ($essai = 1; $essai -le 3; $essai++) {
        Stop-PathViewer -Chemin $Chemin
        try {
            Remove-Item -LiteralPath $Chemin -Recurse -Force -ErrorAction Stop
            return
        }
        catch {
            if ($essai -eq 3) { throw }
            Start-Sleep -Milliseconds 700
        }
    }
}

function Remove-Evidence {
    <#
    .SYNOPSIS
        Remet la machine à l'état initial, quelle que soit la mission.
    .DESCRIPTION
        Lit registre.json et défait chaque entrée (processus d'abord, puis sources, puis chemins) : arrête le processus (seulement si le PID porte
        encore le chemin enregistré), retire la source d'événements, supprime les chemins. Supprime
        ensuite le dossier de travail. Si le joueur a laissé le fichier caché ouvert dans le Bloc-notes, la
        fenêtre est fermée avant la suppression (voir Stop-PathViewer). Ne lève jamais d'erreur (le finally de Start-EscapeGame
        l'appelle) et peut être relancé autant de fois que l'on veut.
        Garde-fous : le dossier de travail n'est supprimé que s'il contient un registre.json (ou
        s'il est vide), jamais s'il est à la racine d'un lecteur. Si une entrée n'a pas pu être
        défaite, ou si le registre est illisible, le dossier et son registre sont conservés pour
        qu'un nouvel appel puisse réessayer.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .OUTPUTS
        Objet avec les propriétés Supprimes (nombre d'éléments défaits) et Erreurs (liste de messages).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Dossier
    )

    $supprimes = 0
    $erreurs = New-Object System.Collections.ArrayList

    try {
        $fichierRegistre = Join-Path $Dossier 'registre.json'
        $registreExiste = Test-Path -LiteralPath $fichierRegistre -PathType Leaf

        $entrees = @(Get-EvidenceRegistry -Dossier $Dossier -WarningVariable avertissements -WarningAction SilentlyContinue)
        if (@($avertissements).Count -gt 0) {
            [void]$erreurs.Add('registre.json est illisible : les preuves ne peuvent pas être défaites.')
        }

        # Ordre de défaite : d'abord les processus (ils verrouillent leurs fichiers), puis les sources
        # d'événements, puis les chemins, quel que soit l'ordre d'inscription.
        $ordre = @{ processus = 0; source_evenement = 1; chemin = 2 }
        $entrees = @($entrees | Sort-Object { if ($ordre.ContainsKey([string]$_.Kind)) { $ordre[[string]$_.Kind] } else { 9 } })

        foreach ($entree in $entrees) {
            try {
                switch ($entree.Kind) {
                    'processus' {
                        $processus = Get-Process -Id ([int]$entree.Data.pid) -ErrorAction SilentlyContinue
                        # Le PID peut avoir été réutilisé : on n'arrête que le processus qui porte le chemin enregistré.
                        if ($processus -and ($processus.Path -eq $entree.Data.chemin)) {
                            Stop-Process -Id $processus.Id -Force -ErrorAction Stop
                            [void]$processus.WaitForExit(3000)
                            $supprimes++
                        }
                    }
                    'source_evenement' {
                        if ([System.Diagnostics.EventLog]::SourceExists($entree.Data.source)) {
                            # On retire la source, jamais le journal (-LogName) : Application est un journal du système.
                            Remove-EventLog -Source $entree.Data.source -ErrorAction Stop
                            $supprimes++
                        }
                    }
                    'chemin' {
                        if (Test-Path -LiteralPath $entree.Data.chemin) {
                            Remove-PathWithRetry -Chemin $entree.Data.chemin
                            $supprimes++
                        }
                    }
                    default {
                        [void]$erreurs.Add("Genre de preuve inconnu dans le registre : '$($entree.Kind)'.")
                    }
                }
            }
            catch {
                [void]$erreurs.Add("Impossible de défaire l'entrée '$($entree.Kind)' : $($_.Exception.Message)")
            }
        }

        if (Test-Path -LiteralPath $Dossier -PathType Container) {
            $complet = [System.IO.Path]::GetFullPath($Dossier).TrimEnd('\')
            $racine = [System.IO.Path]::GetPathRoot($complet).TrimEnd('\')
            $vide = -not (Get-ChildItem -LiteralPath $Dossier -Force | Select-Object -First 1)

            if ($erreurs.Count -gt 0) {
                # On garde le dossier et registre.json : un nouvel appel pourra réessayer.
            }
            elseif ($complet -eq $racine) {
                [void]$erreurs.Add("Le dossier de travail '$Dossier' est une racine de lecteur : il n'est pas supprimé.")
            }
            elseif (-not ($registreExiste -or $vide)) {
                [void]$erreurs.Add("Le dossier '$Dossier' ne contient pas de registre.json : il n'est pas supprimé.")
            }
            else {
                Remove-PathWithRetry -Chemin $Dossier
                $supprimes++
            }
        }
    }
    catch {
        [void]$erreurs.Add("Nettoyage interrompu : $($_.Exception.Message)")
    }

    [pscustomobject]@{
        Supprimes = $supprimes
        Erreurs   = @($erreurs)
    }
}

function Test-EvidenceClean {
    <#
    .SYNOPSIS
        Vérifie qu'il ne reste aucune trace du jeu (sert aux tests et au critère d'acceptation).
    .DESCRIPTION
        $true si le dossier de travail n'existe plus, si aucun processus ne porte un chemin du
        dossier et si aucune des sources d'événements demandées n'existe encore (le registre n'existe
        plus après le nettoyage : l'appelant donne les sources dans -Source).
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .PARAMETER Source
        Sources d'événements à vérifier (facultatif), par exemple 'NightSync'.
    .OUTPUTS
        $true s'il ne reste rien, sinon $false.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Dossier,
        [string[]]$Source = @()
    )

    if (Test-Path -LiteralPath $Dossier) {
        return $false
    }

    $racine = [System.IO.Path]::GetFullPath($Dossier).TrimEnd('\') + '\'
    foreach ($processus in Get-Process -ErrorAction SilentlyContinue) {
        try { $chemin = $processus.Path } catch { continue }
        if ($chemin -and $chemin.StartsWith($racine, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $false
        }
    }

    foreach ($nom in $Source) {
        try {
            if ([System.Diagnostics.EventLog]::SourceExists($nom)) {
                return $false
            }
        }
        catch {
            # Source illisible : on ne peut pas affirmer qu'elle a disparu.
            return $false
        }
    }

    $true
}
