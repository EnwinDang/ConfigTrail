Function Invoke-ConfigTrailGit {
    <#
    .SYNOPSIS
        Voert één git-commando uit in de snapshotrepository.
    .DESCRIPTION
        Alle git-aanroepen van ConfigTrail lopen via deze functie. Zo staat de
        foutcontrole op één plek en kunnen we git makkelijk mocken in Pester.
        Deze functie beslist zelf niet of er iets gewijzigd mag worden:
        de functie die haar aanroept, doet de -WhatIf-controle (ShouldProcess).
    .PARAMETER RepositoryPath
        De map van de snapshotrepository (meestal $config.SnapshotPath). Moet bestaan.
    .PARAMETER Argument
        De argumenten voor git, als lijst. Bijvoorbeeld: 'status', '--porcelain'.
    .EXAMPLE
        Invoke-ConfigTrailGit -RepositoryPath $config.SnapshotPath -Argument 'status', '--porcelain'
    .EXAMPLE
        Invoke-ConfigTrailGit -RepositoryPath $config.SnapshotPath -Argument 'commit', '-m', 'Snapshot' -Verbose
    .OUTPUTS
        PSCustomObject met Argument (het uitgevoerde commando), ExitCode en Output (de regels die git teruggaf).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -Path $_ -PathType Container })]
        [string]$RepositoryPath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Argument
    )

    # Eerst controleren of git geïnstalleerd is.
    $gitCommand = Get-Command -Name 'git' -CommandType Application -ErrorAction SilentlyContinue
    if ($null -eq $gitCommand) {
        throw 'Git is niet gevonden. Installeer Git en controleer of het in PATH staat.'
    }

    $commandText = "git $($Argument -join ' ')"
    Write-Verbose "Uitvoeren in ${RepositoryPath}: $commandText"

    # -C: git voert het commando uit alsof we in die map staan.
    # @Argument: elk element van de lijst wordt een apart argument voor git.
    # 2>&1: ook de foutmeldingen van git (stderr) opvangen.
    $rawOutput = & git -C $RepositoryPath @Argument 2>&1
    $exitCode = $LASTEXITCODE

    # Elke regel omzetten naar gewone tekst (foutregels komen binnen als ErrorRecord).
    $lines = @()
    foreach ($item in $rawOutput) {
        $lines += [string]$item
    }

    # Git geeft exit code 0 als alles goed ging, iets anders bij een fout.
    if ($exitCode -ne 0) {
        throw "Git-commando '$commandText' mislukt (exit code $exitCode): $($lines -join ' ')"
    }

    [PSCustomObject]@{
        Argument = $commandText
        ExitCode = $exitCode
        Output   = $lines
    }
}
