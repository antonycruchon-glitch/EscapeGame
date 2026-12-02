# Tests du lot 8 - Assemblage (Pester 5)
# À lancer sur la VM de test, en administrateur (Windows PowerShell 5.1), une fois les lots 1 à 7 intégrés.
# Les parties interactives (Ctrl+C, partie complète au clavier) sont des tests manuels : voir le README.
# Lancer :  Invoke-Pester .\tests\08-Start-EscapeGame.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\Start-EscapeGame.ps1')
}

Describe 'Lot 8 - Start-EscapeGame' {
    It 'refuse de se lancer hors administrateur ou hors Windows PowerShell 5.1, avec un message clair' -Skip { }
    It 'nettoie tout après une erreur levée au milieu de la partie' -Skip { }
    It 'peut être lancé deux fois de suite sans erreur' -Skip { }
}

Describe 'Lot 8 - ajout d''une mission' {
    # Entrée : une 2e mission de test d'un seul indice, copiée depuis missions\_modele.json.
    It 'la mission déposée dans missions\ apparaît dans le choix sans modifier le code' -Skip { }
    It 'la mission est jouable de bout en bout et nettoyée ensuite' -Skip { }
}
