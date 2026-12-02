# Tests du lot 5 - Vérification des réponses et aides (Pester 5)
# Lancer :  Invoke-Pester .\tests\05-Verification.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\05-Verification.ps1')
    # Mission de test construite à la main, sans passer par le lot 1.
    $script:Mission = [pscustomobject]@{
        id      = 'test'
        indices = @(
            [pscustomobject]@{ enonce = 'Q1'; reponse = 'sys_helper'; aides = @('a1', 'a2') },
            [pscustomobject]@{ enonce = 'Q2'; reponse = @('127.66.6.6:4444', '127.66.6.6 4444'); aides = @('b1', 'b2') }
        )
    }
}

Describe 'Lot 5 - New-GameState' {
    It 'prend 45 minutes par défaut' {
        (New-GameState -Mission $script:Mission).DureeMaxMinutes | Should -Be 45
    }

    It 'crée un état avec les compteurs à zéro et la durée demandée' {
        $etat = New-GameState -Mission $script:Mission -DureeMaxMinutes 20
        $etat.IndiceCourant | Should -Be 0
        $etat.IndicesValides | Should -Be 0
        $etat.Aides | Should -Be 0
        $etat.Erreurs | Should -Be 0
        $etat.DureeMaxMinutes | Should -Be 20
        $etat.Abandon | Should -BeFalse
    }
}

Describe 'Lot 5 - Set-ClueOrder' {
    BeforeEach {
        $script:Dix = 1..10 | ForEach-Object { [pscustomobject]@{ enonce = "Q$_"; reponse = "r$_"; aides = @('a', 'b') } }
    }

    It 'garde l''ordre du fichier quand ordreAleatoire est absent' {
        $mission = [pscustomobject]@{ indices = $script:Dix }
        Set-ClueOrder -Mission $mission
        ($mission.indices | ForEach-Object enonce) -join ',' | Should -Be ((1..10 | ForEach-Object { "Q$_" }) -join ',')
    }

    It 'garde l''ordre du fichier quand ordreAleatoire vaut false' {
        $mission = [pscustomobject]@{ ordreAleatoire = $false; indices = $script:Dix }
        Set-ClueOrder -Mission $mission
        ($mission.indices | ForEach-Object enonce) -join ',' | Should -Be ((1..10 | ForEach-Object { "Q$_" }) -join ',')
    }

    It 'garde tous les indices, sans doublon, quand ordreAleatoire vaut true' {
        $mission = [pscustomobject]@{ ordreAleatoire = $true; indices = $script:Dix }
        Set-ClueOrder -Mission $mission
        @($mission.indices).Count | Should -Be 10
        (($mission.indices | ForEach-Object enonce | Sort-Object) -join ',') | Should -Be ((1..10 | ForEach-Object { "Q$_" } | Sort-Object) -join ',')
    }

    It 'change l''ordre d''une partie à l''autre' {
        $ordres = 1..15 | ForEach-Object {
            $mission = [pscustomobject]@{ ordreAleatoire = $true; indices = $script:Dix }
            Set-ClueOrder -Mission $mission
            ($mission.indices | ForEach-Object enonce) -join ','
        }
        @($ordres | Select-Object -Unique).Count | Should -BeGreaterThan 1
    }

    It 'fonctionne avec un seul indice' {
        $mission = [pscustomobject]@{ ordreAleatoire = $true; indices = @($script:Dix[0]) }
        { Set-ClueOrder -Mission $mission } | Should -Not -Throw
        @($mission.indices).Count | Should -Be 1
    }

    It 'l''état de partie suit l''ordre mélangé' {
        $mission = [pscustomobject]@{ ordreAleatoire = $true; indices = $script:Dix }
        Set-ClueOrder -Mission $mission
        $premier = $mission.indices[0]
        $etat = New-GameState -Mission $mission
        (Get-CurrentClue -Etat $etat).enonce | Should -Be $premier.enonce
    }
}

Describe 'Lot 5 - Get-CurrentClue' {
    It 'retourne le premier indice au départ' {
        $etat = New-GameState -Mission $script:Mission
        (Get-CurrentClue -Etat $etat).enonce | Should -Be 'Q1'
    }

    It 'retourne $null quand tous les indices sont validés' {
        $etat = New-GameState -Mission $script:Mission
        $etat.IndiceCourant = 2
        Get-CurrentClue -Etat $etat | Should -BeNullOrEmpty
    }
}

Describe 'Lot 5 - Test-Answer' {
    BeforeEach {
        $script:Etat = New-GameState -Mission $script:Mission
    }

    It 'accepte la bonne réponse et passe à l''indice suivant' {
        Test-Answer -Etat $script:Etat -Reponse 'sys_helper' | Should -BeTrue
        $script:Etat.IndicesValides | Should -Be 1
        $script:Etat.IndiceCourant | Should -Be 1
        $script:Etat.Erreurs | Should -Be 0
    }

    It 'ignore la casse et les espaces autour de la réponse' {
        Test-Answer -Etat $script:Etat -Reponse '   SYS_Helper  ' | Should -BeTrue
    }

    It 'réduit les espaces multiples' {
        $script:Etat.IndiceCourant = 1
        Test-Answer -Etat $script:Etat -Reponse '127.66.6.6    4444' | Should -BeTrue
    }

    It 'accepte chacune des réponses d''une liste' {
        $script:Etat.IndiceCourant = 1
        Test-Answer -Etat $script:Etat -Reponse '127.66.6.6:4444' | Should -BeTrue
        $autre = New-GameState -Mission $script:Mission
        $autre.IndiceCourant = 1
        Test-Answer -Etat $autre -Reponse '127.66.6.6 4444' | Should -BeTrue
    }

    It 'refuse une mauvaise réponse et ajoute 1 à Erreurs' {
        Test-Answer -Etat $script:Etat -Reponse 'autre chose' | Should -BeFalse
        $script:Etat.Erreurs | Should -Be 1
        $script:Etat.IndiceCourant | Should -Be 0
        $script:Etat.IndicesValides | Should -Be 0
    }

    It 'refuse une réponse vide ou $null sans pénalité et sans planter' {
        Test-Answer -Etat $script:Etat -Reponse '' | Should -BeFalse
        Test-Answer -Etat $script:Etat -Reponse $null | Should -BeFalse
        Test-Answer -Etat $script:Etat -Reponse '   ' | Should -BeFalse
        $script:Etat.Erreurs | Should -Be 0
    }

    It 'retourne $false sans planter quand tous les indices sont validés' {
        $script:Etat.IndiceCourant = 2
        Test-Answer -Etat $script:Etat -Reponse 'sys_helper' | Should -BeFalse
        $script:Etat.Erreurs | Should -Be 0
    }

    It 'remet AidesIndice à 0 après une bonne réponse' {
        $script:Etat.AidesIndice = 2
        Test-Answer -Etat $script:Etat -Reponse 'sys_helper' | Out-Null
        $script:Etat.AidesIndice | Should -Be 0
    }
}

Describe 'Lot 5 - Get-Hint' {
    BeforeEach {
        $script:Etat = New-GameState -Mission $script:Mission
    }

    It 'sert la première puis la deuxième aide, en comptant chacune dans Aides' {
        Get-Hint -Etat $script:Etat | Should -Be 'a1'
        Get-Hint -Etat $script:Etat | Should -Be 'a2'
        $script:Etat.Aides | Should -Be 2
    }

    It 'retourne $null sans pénalité quand il n''y a plus d''aide' {
        Get-Hint -Etat $script:Etat | Out-Null
        Get-Hint -Etat $script:Etat | Out-Null
        Get-Hint -Etat $script:Etat | Should -BeNullOrEmpty
        $script:Etat.Aides | Should -Be 2
    }

    It 'repart de la première aide après un indice validé' {
        Get-Hint -Etat $script:Etat | Out-Null
        Test-Answer -Etat $script:Etat -Reponse 'sys_helper' | Out-Null
        Get-Hint -Etat $script:Etat | Should -Be 'b1'
        $script:Etat.Aides | Should -Be 2
    }
}
