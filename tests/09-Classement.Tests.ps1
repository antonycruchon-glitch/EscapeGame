# Tests du lot 9 - Classement (Pester 5)
# Lancer :  Invoke-Pester .\tests\09-Classement.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\09-Classement.ps1')

    # Les lots 6 et 7 ne sont pas chargés ici : on déclare leurs fonctions pour pouvoir les simuler.
    function Show-Message { param($Texte, $Type) }
    function Get-Verdict { param($Etat) }
    function Get-Score { param($Etat) }
    function Invoke-GameSound { param($Type) }
}

Describe 'Lot 9 - Get-ScoreBoard' {
    BeforeEach {
        $script:Fichier = Join-Path $env:TEMP ('scores9-' + [guid]::NewGuid().ToString('N') + '.json')
    }
    AfterEach {
        Remove-Item -Path ($script:Fichier + '*') -Force -ErrorAction SilentlyContinue
    }

    It 'ne retourne rien si le fichier n''existe pas' {
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 0
    }

    It 'ne retourne rien si le fichier est vide' {
        Set-Content -LiteralPath $script:Fichier -Value '' -Encoding UTF8
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 0
    }

    It 'lit les scores, accents compris, même avec un seul score' {
        Set-Content -LiteralPath $script:Fichier -Encoding UTF8 -Value '[{"joueur":"Éloïse","mission":"m","score":80,"date":"2026-12-02 10:00"}]'
        $liste = @(Get-ScoreBoard -Fichier $script:Fichier)
        $liste.Count | Should -Be 1
        $liste[0].Joueur | Should -Be 'Éloïse'
        $liste[0].Score | Should -Be 80
    }

    It 'ignore une entrée incomplète ou dont le score n''est pas un nombre' {
        Set-Content -LiteralPath $script:Fichier -Encoding UTF8 -Value '[{"joueur":"a","mission":"m","score":"abc","date":"d"},{"joueur":"b","mission":"m"},{"joueur":"c","mission":"m","score":50,"date":"d"}]'
        $liste = @(Get-ScoreBoard -Fichier $script:Fichier)
        $liste.Count | Should -Be 1
        $liste[0].Joueur | Should -Be 'c'
    }

    It 'lève une erreur claire si le JSON est illisible' {
        Set-Content -LiteralPath $script:Fichier -Value '{pas du json' -Encoding UTF8
        { Get-ScoreBoard -Fichier $script:Fichier } | Should -Throw '*illisible*'
    }
}

Describe 'Lot 9 - Add-Score' {
    BeforeEach {
        $script:Fichier = Join-Path $env:TEMP ('scores9-' + [guid]::NewGuid().ToString('N') + '.json')
    }
    AfterEach {
        Remove-Item -Path ($script:Fichier + '*') -Force -ErrorAction SilentlyContinue
    }

    It 'crée le fichier et signale un premier score comme record perso et collectif' {
        $r = Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70
        $r.Perso | Should -BeTrue
        $r.Collectif | Should -BeTrue
        $r.AncienCollectif | Should -BeNullOrEmpty
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 1
    }

    It 'garde tous les scores précédents (liste d''un seul élément puis plusieurs)' {
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 60 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 50 | Out-Null
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 3
    }

    It 'bat le record collectif seulement avec un score strictement supérieur' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 80 | Out-Null
        $egal = Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 80
        $egal.Collectif | Should -BeFalse
        $egal.Perso | Should -BeTrue
        $mieux = Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 90
        $mieux.Collectif | Should -BeTrue
        $mieux.AncienCollectif | Should -Be 80
        $mieux.AncienDetenteur | Should -BeIn 'Anthony', 'Steven'
    }

    It 'distingue record perso et record collectif' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 90 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 50 | Out-Null
        $r = Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 60
        $r.Perso | Should -BeTrue
        $r.Collectif | Should -BeFalse
        $r.AncienPerso | Should -Be 50
        $r.AncienCollectif | Should -Be 90
        $r.AncienDetenteur | Should -Be 'Anthony'
    }

    It 'ne mélange pas les missions' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm1' -Score 99 | Out-Null
        (Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm2' -Score 10).Collectif | Should -BeTrue
    }

    It 'compare les noms sans tenir compte de la casse' {
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70 | Out-Null
        (Add-Score -Fichier $script:Fichier -Joueur 'STEVEN' -Mission 'm' -Score 60).Perso | Should -BeFalse
    }

    It 'conserve un fichier illisible sous un autre nom et repart d''un fichier neuf' {
        Set-Content -LiteralPath $script:Fichier -Value '{pas du json' -Encoding UTF8
        $r = Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70 -WarningAction SilentlyContinue
        $r.Collectif | Should -BeTrue
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 1
        @(Get-ChildItem -Path ($script:Fichier + '.corrompu-*')).Count | Should -Be 1
    }

    It 'ne laisse pas de fichier temporaire' {
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70 | Out-Null
        Test-Path -LiteralPath ($script:Fichier + '.tmp') | Should -BeFalse
    }
}

Describe 'Lot 9 - Show-RecordAnimation' {
    BeforeEach {
        Mock Write-Host { }
        Mock Start-Sleep { }
    }

    It 'affiche le texte du record collectif, en plusieurs images' {
        Show-RecordAnimation -Type Collectif
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*NOUVEAU RECORD COLLECTIF*' }
        Should -Invoke Start-Sleep -Times 2
    }

    It 'affiche le texte du record personnel' {
        Show-RecordAnimation -Type Perso
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*NOUVEAU RECORD PERSONNEL*' }
    }

    It 'refuse un type inconnu' {
        { Show-RecordAnimation -Type 'Autre' } | Should -Throw
    }
}

Describe 'Lot 9 - Save-GameScore' {
    BeforeEach {
        Mock Write-Host { }
        Mock Show-Message { }
        Mock Show-RecordAnimation { }
        Mock Invoke-GameSound { }
        Mock Get-Verdict { 'Resolu' }
        Mock Get-Score { 75 }
        $script:Fichier = Join-Path $env:TEMP ('scores9-' + [guid]::NewGuid().ToString('N') + '.json')
        $script:Etat = [pscustomobject]@{ Mission = [pscustomobject]@{ id = 'm'; classement = $true } }
    }
    AfterEach {
        Remove-Item -Path ($script:Fichier + '*') -Force -ErrorAction SilentlyContinue
    }

    It 'enregistre une partie réussie et joue l''animation du record collectif' {
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 1
        Should -Invoke Show-RecordAnimation -Times 1 -Exactly -ParameterFilter { $Type -eq 'Collectif' }
    }

    It 'joue l''animation perso quand seul le record personnel est battu' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 90 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 50 | Out-Null
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        Should -Invoke Show-RecordAnimation -Times 1 -Exactly -ParameterFilter { $Type -eq 'Perso' }
    }

    It 'pas d''animation si aucun record n''est battu, mais le score est enregistré' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 90 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 80 | Out-Null
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        Should -Invoke Show-RecordAnimation -Times 0 -Exactly
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 3
    }

    It 'n''enregistre rien si la partie n''est pas réussie' {
        Mock Get-Verdict { 'Echec' }
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        Test-Path -LiteralPath $script:Fichier | Should -BeFalse
    }

    It 'n''enregistre rien pour une mission avec classement false (tutoriel)' {
        $script:Etat.Mission.classement = $false
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        Test-Path -LiteralPath $script:Fichier | Should -BeFalse
        Should -Invoke Show-RecordAnimation -Times 0 -Exactly
    }

    It 'enregistre une mission sans champ classement' {
        $script:Etat.Mission = [pscustomobject]@{ id = 'm' }
        Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier $script:Fichier
        @(Get-ScoreBoard -Fichier $script:Fichier).Count | Should -Be 1
    }

    It 'ne lève jamais d''erreur, même si le fichier ne peut pas être écrit' {
        { Save-GameScore -Etat $script:Etat -Joueur 'Steven' -Fichier (Join-Path $env:TEMP 'a|b\scores.json') } | Should -Not -Throw
    }
}

Describe 'Lot 9 - Show-ScoreBoard' {
    BeforeEach {
        Mock Write-Host { }
        Mock Show-Message { }
        $script:Fichier = Join-Path $env:TEMP ('scores9-' + [guid]::NewGuid().ToString('N') + '.json')
        $script:Missions = @([pscustomobject]@{ Id = 'm'; Titre = 'Ma mission'; Fichier = 'm.json'; Ordre = 100 })
    }
    AfterEach {
        Remove-Item -Path ($script:Fichier + '*') -Force -ErrorAction SilentlyContinue
    }

    It 'dit qu''il n''y a aucun score quand le fichier n''existe pas' {
        Show-ScoreBoard -Fichier $script:Fichier -Missions $script:Missions
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*Aucun score*' }
    }

    It 'affiche le titre de la mission, les joueurs triés du meilleur au moins bon, et le meilleur score perso' {
        Add-Score -Fichier $script:Fichier -Joueur 'Anthony' -Mission 'm' -Score 60 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 90 | Out-Null
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'm' -Score 70 | Out-Null
        Show-ScoreBoard -Fichier $script:Fichier -Missions $script:Missions -Joueur 'Steven'
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'Ma mission' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '  1. Steven*90*<- vous' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '  3. Anthony*60*' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*Votre meilleur score (Steven) : 90*' }
    }

    It 'limite l''affichage au nombre de lignes demandé' {
        1..4 | ForEach-Object { Add-Score -Fichier $script:Fichier -Joueur "J$_" -Mission 'm' -Score (10 * $_) | Out-Null }
        Show-ScoreBoard -Fichier $script:Fichier -Missions $script:Missions -Top 2
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '  3. *' } -Times 0 -Exactly
    }

    It 'utilise l''Id comme titre pour une mission inconnue' {
        Add-Score -Fichier $script:Fichier -Joueur 'Steven' -Mission 'ancienne' -Score 50 | Out-Null
        Show-ScoreBoard -Fichier $script:Fichier -Missions $script:Missions
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'ancienne' }
    }

    It 'signale un fichier illisible sans planter' {
        Set-Content -LiteralPath $script:Fichier -Value '{pas du json' -Encoding UTF8
        { Show-ScoreBoard -Fichier $script:Fichier } | Should -Not -Throw
        Should -Invoke Show-Message -ParameterFilter { $Type -eq 'Erreur' }
    }
}
