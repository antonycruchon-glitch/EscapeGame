# Lot 3 - Preuves traces (journal d'événements et fichier caché)
# Responsable : Steven
# Windows PowerShell 5.1 en administrateur : New-EventLog et Write-EventLog n'existent pas dans PowerShell 7.
# Chaque preuve posée est inscrite au registre avec Register-Evidence (lot 4).

function Initialize-TraceEvidence {
    <#
    .SYNOPSIS
        Pose les preuves de type evenement et fichier_cache de la mission.
    .DESCRIPTION
        Pour chaque preuve "evenement" : créer la source dans le journal Application si elle n'existe
        pas (New-EventLog), écrire l'événement (Write-EventLog), inscrire la source au registre
        (Kind = source_evenement).
        Pour chaque preuve "fichier_cache" : créer {Dossier}\profils\<dossier>\<nom> avec le contenu
        voulu, lui donner l'attribut Hidden, inscrire le chemin du dossier de profil au registre
        (Kind = chemin).
        Les types du lot 2 (processus, connexion) sont laissés de côté sans message ; un type
        inconnu de tous les lots : Write-Warning et on continue.
        Une source qui existait déjà n'est jamais inscrite au registre : elle ne nous appartient pas
        et ne sera donc pas supprimée au nettoyage. Les événements déjà écrits restent dans le
        journal Application (Windows ne permet pas d'en retirer un seul).
    .PARAMETER Mission
        La mission chargée par Import-Mission.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .OUTPUTS
        [bool] $true si toutes les preuves de ces types sont en place.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission,
        [Parameter(Mandatory)][string]$Dossier
    )

    $typesLot3 = 'evenement', 'fichier_cache'
    $typesLot2 = 'processus', 'connexion'
    $motifNom = '^[A-Za-z0-9_.-]+$'
    $surPlace = $true

    $preuves = @($Mission.preuves)
    foreach ($preuve in $preuves) {
        if (($typesLot2 + $typesLot3) -notcontains $preuve.type) {
            Write-Warning "Initialize-TraceEvidence : type de preuve inconnu '$($preuve.type)', ignoré."
        }
    }

    foreach ($preuve in ($preuves | Where-Object { $_.type -eq 'evenement' })) {
        $source = [string]$preuve.source
        $id = [int]$preuve.id
        if ($source -notmatch $motifNom) {
            throw "Initialize-TraceEvidence : nom de source invalide '$source' (lettres, chiffres, _ . - uniquement)."
        }
        if (($id -lt 0) -or ($id -gt 65535)) {
            throw "Initialize-TraceEvidence : identifiant d'événement invalide $id (0 à 65535)."
        }

        if (-not [System.Diagnostics.EventLog]::SourceExists($source)) {
            New-EventLog -LogName Application -Source $source
            Register-Evidence -Dossier $Dossier -Kind source_evenement -Data @{ journal = 'Application'; source = $source }
        }

        # Une source toute neuve peut mettre un instant à être reconnue : trois essais.
        $ecrit = $false
        for ($essai = 1; ($essai -le 3) -and (-not $ecrit); $essai++) {
            try {
                Write-EventLog -LogName Application -Source $source -EventId $id -EntryType Information -Message ([string]$preuve.message) -ErrorAction Stop
                $ecrit = $true
            }
            catch {
                if ($essai -eq 3) { throw }
                Start-Sleep -Milliseconds 500
            }
        }

        # On vérifie que l'événement est lisible (5 secondes au maximum).
        $vu = $null
        for ($i = 0; ($i -lt 10) -and (-not $vu); $i++) {
            $vu = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = $source; Id = $id } -MaxEvents 1 -ErrorAction SilentlyContinue
            if (-not $vu) { Start-Sleep -Milliseconds 500 }
        }
        if (-not $vu) {
            Write-Warning "Initialize-TraceEvidence : l'événement $id de la source '$source' n'est pas lisible dans le journal."
            $surPlace = $false
        }
    }

    foreach ($preuve in ($preuves | Where-Object { $_.type -eq 'fichier_cache' })) {
        $profil = [string]$preuve.dossier
        $nom = [string]$preuve.nom
        foreach ($morceau in $profil, $nom) {
            if (($morceau -notmatch $motifNom) -or ($morceau -eq '.') -or ($morceau -eq '..')) {
                throw "Initialize-TraceEvidence : nom de dossier ou de fichier invalide '$morceau' (lettres, chiffres, _ . - uniquement)."
            }
        }

        $dossierProfil = Join-Path (Join-Path $Dossier 'profils') $profil
        Register-Evidence -Dossier $Dossier -Kind chemin -Data @{ chemin = $dossierProfil }
        New-Item -ItemType Directory -Path $dossierProfil -Force | Out-Null

        $fichier = Join-Path $dossierProfil $nom
        Set-Content -LiteralPath $fichier -Value ([string]$preuve.contenu) -Encoding UTF8 -Force
        (Get-Item -LiteralPath $fichier -Force).Attributes = [System.IO.FileAttributes]::Hidden

        $cree = Get-Item -LiteralPath $fichier -Force -ErrorAction SilentlyContinue
        if (-not ($cree -and ($cree.Attributes -band [System.IO.FileAttributes]::Hidden))) {
            Write-Warning "Initialize-TraceEvidence : le fichier caché $fichier n'est pas en place."
            $surPlace = $false
        }
    }

    $surPlace
}
