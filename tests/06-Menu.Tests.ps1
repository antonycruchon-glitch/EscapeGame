# Tests du lot 6 - Menu et affichage (Pester 5)
# Les saisies sont simulées avec Mock Read-Host ; l'affichage est vérifié à la main (voir README, tests manuels).
# Lancer :  Invoke-Pester .\tests\06-Menu.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\06-Menu.ps1')

    # Les lots 5 et 7 ne sont pas chargés ici : on déclare leurs fonctions pour pouvoir les simuler.
    function Get-CurrentClue { param($Etat) }
    function Get-RemainingTime { param($Etat) }

    # Fait répondre Read-Host avec une suite de saisies ; une saisie de trop fait échouer le test (pas de boucle infinie).
    function Set-Saisies {
        param([string[]]$Valeurs)
        $script:Saisies = New-Object System.Collections.Queue
        foreach ($v in $Valeurs) { $script:Saisies.Enqueue($v) }
    }
}

Describe 'Lot 6 - Select-Mission' {
    BeforeEach {
        Mock Write-Host { }
        Mock Read-Host { $script:Saisies.Dequeue() }
    }

    BeforeAll {
        $script:Missions = @(
            [pscustomobject]@{ Id = 'a'; Titre = 'Mission A'; Fichier = 'a.json' },
            [pscustomobject]@{ Id = 'b'; Titre = 'Mission B'; Fichier = 'b.json' }
        )
    }

    It 'retourne l''Id de la mission dont le joueur tape le numéro' {
        Set-Saisies '2'
        Select-Mission -Missions $script:Missions | Should -Be 'b'
    }

    It 'fonctionne avec une seule mission' {
        Set-Saisies '1'
        Select-Mission -Missions @($script:Missions[0]) | Should -Be 'a'
    }

    It 'redemande après une saisie invalide, sans planter' {
        Set-Saisies 'abc', '0', '3', '', '1'
        Select-Mission -Missions $script:Missions | Should -Be 'a'
        Should -Invoke Read-Host -Times 5 -Exactly
    }

    It 'retourne $null si le joueur choisit de quitter' {
        Set-Saisies 'q'
        Select-Mission -Missions $script:Missions | Should -BeNullOrEmpty
    }

    It 'retourne *scores* si le joueur demande le classement, puis on peut encore choisir' {
        Set-Saisies 's'
        Select-Mission -Missions $script:Missions | Should -Be '*scores*'
    }

    It 'affiche le titre de chaque mission' {
        Set-Saisies '1'
        Select-Mission -Missions $script:Missions | Out-Null
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*Mission B*' }
    }
}

Describe 'Lot 6 - Show-Story' {
    BeforeEach {
        Mock Write-Host { }
        Mock Read-Host { $script:Saisies.Dequeue() }
    }

    It 'affiche le titre et l''histoire' {
        $mission = [pscustomobject]@{ titre = 'Titre test'; histoire = 'Histoire test' }
        Show-Story -Mission $mission
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*Titre test*' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'Histoire test' }
    }
}

Describe 'Lot 6 - effets et ambiance' {
    BeforeEach {
        Mock Write-Host { }
        Mock Start-Sleep { }
        $script:EnvAvant = $env:ESCAPEGAME_SANS_EFFETS
        $env:ESCAPEGAME_SANS_EFFETS = $null
    }
    AfterEach {
        $env:ESCAPEGAME_SANS_EFFETS = $script:EnvAvant
    }

    It 'Test-EffectsEnabled est vrai par défaut et faux avec ESCAPEGAME_SANS_EFFETS=1' {
        Test-EffectsEnabled | Should -BeTrue
        $env:ESCAPEGAME_SANS_EFFETS = '1'
        Test-EffectsEnabled | Should -BeFalse
    }

    It 'Invoke-GameSound joue des notes quand les effets sont actifs' {
        Mock Send-Beep { }
        Invoke-GameSound -Type Victoire
        Should -Invoke Send-Beep -Times 4 -Exactly
    }

    It 'Invoke-GameSound joue une seule note pour une erreur' {
        Mock Send-Beep { }
        Invoke-GameSound -Type Erreur
        Should -Invoke Send-Beep -Times 1 -Exactly -ParameterFilter { $Frequence -eq 220 }
    }

    It 'Invoke-GameSound reste muet sans effets' {
        Mock Send-Beep { }
        $env:ESCAPEGAME_SANS_EFFETS = '1'
        Invoke-GameSound -Type Succes
        Should -Invoke Send-Beep -Times 0 -Exactly
    }

    It 'Invoke-GameSound ne plante pas si la machine n''a pas de son' {
        Mock Send-Beep { throw 'pas de carte son' }
        { Invoke-GameSound -Type Record } | Should -Not -Throw
    }

    It 'Invoke-GameSound refuse un type inconnu' {
        { Invoke-GameSound -Type 'Autre' } | Should -Throw
    }

    It 'Write-Typewriter écrit le texte lettre par lettre puis passe à la ligne' {
        Write-Typewriter -Texte 'ab' -DelaiMs 1
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'a' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'b' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq '' }
    }

    It 'Write-Typewriter gère un texte sur plusieurs lignes et un texte vide' {
        { Write-Typewriter -Texte "l1`nl2" -DelaiMs 1 } | Should -Not -Throw
        { Write-Typewriter -Texte '' } | Should -Not -Throw
    }

    It 'Get-ProgressBar remplit la barre selon l''avancement' {
        Get-ProgressBar -Fait 0 -Total 4 | Should -Be '[....]'
        Get-ProgressBar -Fait 2 -Total 4 | Should -Be '[##..]'
        Get-ProgressBar -Fait 4 -Total 4 | Should -Be '[####]'
    }

    It 'Get-ProgressBar plafonne la largeur et supporte un total nul ou un dépassement' {
        (Get-ProgressBar -Fait 6 -Total 30).Length | Should -Be 22
        Get-ProgressBar -Fait 1 -Total 0 | Should -Be '[]'
        Get-ProgressBar -Fait 9 -Total 3 | Should -Be '[###]'
    }

    It 'Show-Banner affiche le titre du jeu' {
        Show-Banner
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*E S C A P E*' }
    }

    It 'Show-Banner n''attend pas quand les effets sont coupés' {
        $env:ESCAPEGAME_SANS_EFFETS = '1'
        Show-Banner
        Should -Invoke Start-Sleep -Times 0 -Exactly
    }

    It 'Show-Story -Effets écrit l''histoire avec la machine à écrire' {
        Show-Story -Mission ([pscustomobject]@{ titre = 'T'; histoire = 'xy' }) -Effets
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'x' }
    }
}

Describe 'Lot 6 - Show-Menu' {
    BeforeAll {
        $script:Etat = [pscustomobject]@{
            Mission       = [pscustomobject]@{ indices = @(1, 2, 3) }
            IndiceCourant = 1
            Aides         = 2
        }
    }

    BeforeEach {
        Mock Write-Host { }
        Mock Read-Host { $script:Saisies.Dequeue() }
        Mock Get-CurrentClue { [pscustomobject]@{ enonce = 'Question test' } }
        Mock Get-RemainingTime { [timespan]::FromSeconds(754) }
    }

    It 'retourne la réponse tapée directement, sans passer par R' {
        Set-Saisies '  PHOENIX '
        $choix = Show-Menu -Etat $script:Etat
        $choix.Action | Should -Be 'Repondre'
        $choix.Reponse | Should -Be 'PHOENIX'
    }

    It 'A donne l''aide et Q quitte, en majuscules ou minuscules' {
        Set-Saisies 'a'
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Aide'
        Set-Saisies 'A'
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Aide'
        Set-Saisies ' q '
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Quitter'
    }

    It 'une réponse qui contient A ou Q sans être A ou Q reste une réponse' {
        Set-Saisies 'abc'
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Repondre'
        Set-Saisies 'qq'
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Repondre'
    }

    It 'redemande après une saisie vide, sans la compter comme réponse' {
        Set-Saisies '', '   ', 'Q'
        (Show-Menu -Etat $script:Etat).Action | Should -Be 'Quitter'
        Should -Invoke Read-Host -Times 3 -Exactly
    }

    It 'affiche l''énoncé, le numéro de salle et le temps restant' {
        Set-Saisies 'Q'
        Show-Menu -Etat $script:Etat | Out-Null
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'Question test' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like 'Salle 2/3*' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*12 min 34 s*' }
    }

    It 'affiche la barre de progression des salles' {
        Set-Saisies 'Q'
        Show-Menu -Etat $script:Etat | Out-Null
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like 'Salle 2/3  [[]#..]*' }
    }

    It 'passe le temps restant en rouge sous 5 minutes et en jaune sous 10' {
        Mock Get-RemainingTime { [timespan]::FromSeconds(200) }
        Set-Saisies 'Q'
        Show-Menu -Etat $script:Etat | Out-Null
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*3 min 20 s*' -and $ForegroundColor -eq 'Red' }
        Mock Get-RemainingTime { [timespan]::FromSeconds(500) }
        Set-Saisies 'Q'
        Show-Menu -Etat $script:Etat | Out-Null
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*8 min 20 s*' -and $ForegroundColor -eq 'Yellow' }
    }

    It 'ne plante pas quand il n''y a plus d''indice courant' {
        Mock Get-CurrentClue { $null }
        Set-Saisies 'Q'
        { Show-Menu -Etat $script:Etat } | Should -Not -Throw
    }
}

Describe 'Lot 6 - nom du joueur' {
    BeforeEach {
        Mock Write-Host { }
        Mock Read-Host { $script:Saisies.Dequeue() }
    }

    It 'ConvertTo-PlayerName garde lettres accentuées, chiffres, espace et _ . -' {
        ConvertTo-PlayerName -Nom '  Éloïse_2.0 - x ' | Should -Be 'Éloïse_2.0 - x'
    }

    It 'ConvertTo-PlayerName retire les caractères spéciaux et coupe à 20 caractères' {
        ConvertTo-PlayerName -Nom 'a<b>"c|d;e' | Should -Be 'abcde'
        (ConvertTo-PlayerName -Nom ('x' * 50)).Length | Should -Be 20
    }

    It 'ConvertTo-PlayerName accepte une valeur vide ou nulle' {
        ConvertTo-PlayerName -Nom '' | Should -Be ''
        ConvertTo-PlayerName -Nom $null | Should -Be ''
    }

    It 'Read-PlayerName retourne le nom saisi, nettoyé' {
        Set-Saisies ' Steven<> '
        Read-PlayerName | Should -Be 'Steven'
    }

    It 'Read-PlayerName retourne un nom non vide si le joueur tape seulement Entrée' {
        Set-Saisies ''
        Read-PlayerName | Should -Not -BeNullOrEmpty
    }
}

Describe 'Lot 6 - Read-PlayerAnswer et Show-Message' {
    BeforeEach {
        Mock Write-Host { }
        Mock Read-Host { $script:Saisies.Dequeue() }
    }

    It 'Read-PlayerAnswer retourne le texte saisi' {
        Set-Saisies '  sys_helper '
        Read-PlayerAnswer | Should -Be '  sys_helper '
    }

    It 'Read-PlayerAnswer retourne une chaîne vide si la saisie est vide' {
        Set-Saisies ''
        Read-PlayerAnswer | Should -Be ''
    }

    It 'Read-PlayerAnswer affiche l''invite demandée' {
        Set-Saisies 'x'
        Read-PlayerAnswer -Invite 'Mon invite' | Out-Null
        Should -Invoke Read-Host -ParameterFilter { $Prompt -eq 'Mon invite' }
    }

    It 'Wait-ReturnToMenu attend une saisie puis rend la main' {
        Set-Saisies ''
        { Wait-ReturnToMenu } | Should -Not -Throw
        Should -Invoke Read-Host -Times 1 -Exactly
    }

    It 'Show-Message refuse un Type inconnu' {
        { Show-Message -Texte 'x' -Type 'Bizarre' } | Should -Throw
    }

    It 'Show-Message utilise une couleur par type' {
        Show-Message -Texte 'i' -Type Info
        Show-Message -Texte 's' -Type Succes
        Show-Message -Texte 'e' -Type Erreur
        Should -Invoke Write-Host -ParameterFilter { $ForegroundColor -eq 'Cyan' -and "$Object" -eq 'i' }
        Should -Invoke Write-Host -ParameterFilter { $ForegroundColor -eq 'Green' -and "$Object" -eq 's' }
        Should -Invoke Write-Host -ParameterFilter { $ForegroundColor -eq 'Red' -and "$Object" -eq 'e' }
    }
}
