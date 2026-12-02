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

Describe 'Lot 5 - Get-CurrentClue' {
    It 'retourne le premier indice au départ' -Skip { }
    It 'retourne $null quand tous les indices sont validés' -Skip { }
}

Describe 'Lot 5 - Test-Answer' {
    It 'accepte la bonne réponse et passe à l''indice suivant' -Skip { }
    It 'ignore la casse et les espaces autour de la réponse' -Skip { }
    It 'accepte chacune des réponses d''une liste' -Skip { }
    It 'refuse une mauvaise réponse et ajoute 1 à Erreurs' -Skip { }
    It 'refuse une réponse vide ou $null sans pénalité et sans planter' -Skip { }
}

Describe 'Lot 5 - Get-Hint' {
    It 'sert la première puis la deuxième aide, en comptant chacune dans Aides' -Skip { }
    It 'retourne $null sans pénalité quand il n''y a plus d''aide' -Skip { }
    It 'repart de la première aide après un indice validé' -Skip { }
}
