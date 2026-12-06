# ConfigTrail.psm1
# Laadt alle functies van de module via dot-sourcing.
# Welke functies zichtbaar zijn voor de gebruiker, staat in ConfigTrail.psd1 (FunctionsToExport).

$folders = @('Private', 'Exporters', 'Public')

foreach ($folder in $folders) {
    $folderPath = Join-Path -Path $PSScriptRoot -ChildPath $folder

    if (-not (Test-Path -Path $folderPath)) {
        Write-Verbose "Map niet gevonden, overgeslagen: $folderPath"
        continue
    }

    $files = Get-ChildItem -Path $folderPath -Filter '*.ps1' -File

    foreach ($file in $files) {
        try {
            . $file.FullName
            Write-Verbose "Geladen: $($file.Name)"
        }
        catch {
            Write-Error "Kon $($file.FullName) niet laden: $_"
        }
    }
}
