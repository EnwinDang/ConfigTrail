@{
    # Het scriptbestand dat geladen wordt bij Import-Module
    RootModule        = 'ConfigTrail.psm1'

    # Versie van de module (Major.Minor.Patch)
    ModuleVersion     = '0.1.0'

    # Unieke ID van deze module
    GUID              = '1e783390-fd32-4a6d-bd91-10d46a9e79b6'

    Author            = 'EnwinDang'
    Description       = 'Legt Active Directory en DNS vast als JSON in Git, toont wijzigingen en kan eenvoudige wijzigingen terugdraaien.'

    # Minimaal PowerShell 7
    PowerShellVersion = '7.0'

    # Alleen deze functies zijn zichtbaar voor de gebruiker.
    # Elke nieuwe functie uit Public/ voegen we hier toe.
    FunctionsToExport = @('New-ConfigTrailSnapshot')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
}
