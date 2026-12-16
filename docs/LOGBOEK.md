# ConfigTrail – Logboek

Wat er per stap gedaan is, waarom, en welke bronnen gebruikt zijn.
Nieuwste stap bovenaan.

## MVP-voortgang

| # | Onderdeel | Status |
|---|---|---|
| 1 | Exporters: gebruikers, groepen, OU's, DNS | ✅ klaar |
| 2 | Opslaan in Git, alleen bij wijzigingen | ✅ klaar |
| 3 | Rapport van wijzigingen, gevoelige groepen markeren | ⏳ |
| 4 | Terugdraaien (groepslidmaatschap, DNS-record) | ⏳ |
| 5 | Configuratie (config.psd1) en logging | ✅ klaar |
| 6 | Scheduled Task | ⏳ |
| 7 | Pester-tests met mocks | 🔄 doorlopend (71 tests) |

---

## 2026-12-08 – `New-ConfigTrailSnapshot` (MVP 2, stap 4/4) → MVP 2 klaar

**Bestanden:** `Public/New-ConfigTrailSnapshot.ps1`, `Tests/New-ConfigTrailSnapshot.Tests.ps1`,
`ConfigTrail.psd1` (`FunctionsToExport = @('New-ConfigTrailSnapshot')`)

**Wat:** de eerste publieke functie. Config lezen → per onderdeel uit `Components` de exporter
aanroepen → JSON opslaan → committen als er iets veranderd is → alles loggen.

**Keuzes:**
- `-ConfigPath` alleen doorgeven als de gebruiker het opgaf (`$PSBoundParameters.ContainsKey` +
  splatting van een hashtable) → anders geldt de standaard van `Get-ConfigTrailConfig`.
- `switch` op de naam van het onderdeel → elk onderdeel zijn eigen exporter en bestandsnaam;
  `default` gooit een fout bij een onbekende naam in de config.
- `@(...)` rond elke exporter → een exporter die niets vindt, geeft `$null`; met `@()` wordt dat een
  lege lijst, zodat `Save-ConfigTrailJson` `[]` schrijft.
- `try/catch` **per onderdeel** → als DNS faalt, gaan Users/Groups/OUs gewoon door. Het oude
  `dns.json` blijft staan (niet leegmaken), anders zou het lijken alsof alle records verwijderd zijn.
- Commitfout wordt gelogd en opnieuw gegooid (`throw`) → dat is ernstig, de gebruiker/taak moet het zien.
- Geen commit als de snapshotmap niet bestaat (bv. eerste keer met `-WhatIf`).
- `-WhatIf` gaat vanzelf door naar `Save-ConfigTrailJson` en `Save-ConfigTrailCommit`
  (via `$WhatIfPreference`).
- `[WhatIf] ` vooraan elke logregel tijdens `-WhatIf` → het log beweert niet dat er iets opgeslagen is.
  (Gevonden bij de proefrun: zonder dit stond er "Users: 2 objecten opgeslagen" terwijl er niets gebeurde.)

**Tests (13):** alle bestanden aangemaakt, aantallen per onderdeel, juiste servers naar de exporters,
alleen onderdelen uit `Components`, `[]` bij lege exporter, commit + resultaat, `-ConfigPath` doorgegeven,
falend onderdeel (andere gaan door / oud bestand blijft / fout gelogd), falende commit (gelogd + opnieuw
gegooid), `-WhatIf` (niets geschreven, geen commit, `[WhatIf]` in log).
Resultaat: 71/71 geslaagd.

**Proefrun (echte Git, nagebootste AD/DNS):** run 1 → commit; run 2 zonder wijziging → geen commit;
run 3 met `-WhatIf` → niets geschreven; run 4 met nieuwe gebruiker → commit van alleen `users.json`.

**Bronnen:**
- Microsoft Learn – about_Splatting (hashtable): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_splatting
- Microsoft Learn – about_Automatic_Variables (`$PSBoundParameters`): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_automatic_variables
- Microsoft Learn – about_Switch: https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_switch
- Microsoft Learn – about_Preference_Variables (`$WhatIfPreference`): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_preference_variables
- Microsoft Learn – Write-Progress: https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/write-progress

**Volgende stap:** MVP 3 – rapport van de wijzigingen tussen twee snapshots, gevoelige groepen gemarkeerd.

---

## 2026-12-08 – `Save-ConfigTrailCommit` (MVP 2, stap 3/4)

**Bestanden:** `Private/Save-ConfigTrailCommit.ps1`, `Tests/Save-ConfigTrailCommit.Tests.ps1`

**Wat:** commit de snapshotrepository, maar alleen als er iets veranderd is.
Geeft `Committed`, `CommitId` en `ChangedFiles` terug.

**Werking:**
1. Geen `.git`-map → `git init`.
2. `git status --porcelain` → lege output = niets veranderd = niet committen.
3. Anders `git add --all`, `git commit`, en `git rev-parse --short HEAD` voor de commit-ID.

**Keuzes:**
- Eerst `status`, pas daarna `add` → met `-WhatIf` zie je welke bestanden gecommit zouden worden,
  zonder dat er iets aan de repo verandert.
- `SupportsShouldProcess` op twee plekken: `git init` en `add + commit`.
- `-c user.name=ConfigTrail -c user.email=configtrail@localhost` bij de commit → werkt ook onder een
  account zonder Git-instellingen (de Scheduled Task draait bv. als SYSTEM). Geldt alleen voor dat ene commando.
- Bestandsnaam uit porcelain-regel met `.Substring(3)`: 2 tekens status + 1 spatie.
- `try/catch` rond alles → één duidelijke foutboodschap met de repositorymap erbij.

**Tests (9):** 5 met bestaande repo (gemockt): geen wijziging → geen commit, wijziging → commit + ID +
bestanden, eigen boodschap, `-WhatIf` → geen add/commit, fout bij falende git.
2 zonder repo (gemockt): `git init`, `-WhatIf` → geen init.
2 met echte git: eerste keer commit / tweede keer niet, opnieuw commit na wijziging.
Resultaat: 58/58 geslaagd.

**Bronnen:**
- Git-documentatie – `git status` (porcelain-formaat): https://git-scm.com/docs/git-status#_short_format
- Git-documentatie – `git -c` (instelling voor één commando): https://git-scm.com/docs/git#Documentation/git.txt--cltnamegtltvaluegt
- Git-documentatie – `git rev-parse --short`: https://git-scm.com/docs/git-rev-parse
- Microsoft Learn – about_Functions_CmdletBindingAttribute (SupportsShouldProcess): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_functions_cmdletbindingattribute
- Pester – Mock met ParameterFilter: https://pester.dev/docs/usage/mocking

**Volgende stap:** `New-ConfigTrailSnapshot` (Public): config lezen, exporters draaien, JSON opslaan, committen, loggen.

---

## 2026-12-08 – `Invoke-ConfigTrailGit` (MVP 2, stap 2/4)

**Bestanden:** `Private/Invoke-ConfigTrailGit.ps1`, `Tests/Invoke-ConfigTrailGit.Tests.ps1`

**Wat:** voert één git-commando uit in de snapshotrepository en geeft een object terug
met `Argument`, `ExitCode` en `Output`.

**Keuzes:**
- Alle git-aanroepen via één functie → foutcontrole op één plek, makkelijk te mocken.
- `git -C <map>` → geen `Set-Location` nodig, de huidige map van de gebruiker blijft ongemoeid.
- `@Argument` (splatting van een array) → elk element wordt een apart argument; veilig bij spaties.
- `2>&1` → ook de foutmeldingen van git opvangen, zodat die in de foutboodschap komen.
- `$LASTEXITCODE` controleren → git is een extern programma, `try/catch` vangt zijn fouten niet op.
- `Get-Command git` vooraf → duidelijke fout als Git niet geïnstalleerd is.
- Geen `SupportsShouldProcess` hier: de functie voert ook alleen-lezen commando's uit (`status`, `diff`).
  De aanroepende functie (bv. `Save-ConfigTrailCommit`) doet de `-WhatIf`-controle.

**Tests (6):** exit code 0 + output met echte repo in TestDrive, lege output zonder wijzigingen,
commando als tekst, fout bij een map die geen repo is, ongeldige map, Git niet geïnstalleerd
(mock op `Get-Command`). Resultaat: 49/49 geslaagd.

**Bronnen:**
- Microsoft Learn – about_Automatic_Variables (`$LASTEXITCODE`): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_automatic_variables
- Microsoft Learn – about_Redirection (`2>&1`): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_redirection
- Microsoft Learn – about_Splatting: https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_splatting
- Git-documentatie – `git -C`: https://git-scm.com/docs/git#Documentation/git.txt--Cltpathgt
- Git-documentatie – `git status --porcelain`: https://git-scm.com/docs/git-status

**Volgende stap:** `Save-ConfigTrailCommit` (Private): `git add`, controleren of er iets veranderd is, alleen dan committen.

---

## 2026-12-08 – `Save-ConfigTrailJson` (MVP 2, stap 1/4)

**Bestanden:** `Private/Save-ConfigTrailJson.ps1`, `Tests/Save-ConfigTrailJson.Tests.ps1`

**Wat:** schrijft de output van één exporter naar `<SnapshotPath>/<naam>.json`
(users, groups, ous of dns).

**Keuzes:**
- Eén bestand per onderdeel → `git diff` toont meteen welk onderdeel veranderd is.
- `ConvertTo-Json -InputObject @(...)` in plaats van de pipeline → altijd een JSON-array,
  ook bij 0 of 1 object.
- `-Depth 5` → de standaard (2) kan geneste gegevens afkappen.
- Geen datum in het bestand → anders ziet Git bij elke run een wijziging.
- `[AllowEmptyCollection()]` → een lege lijst (bv. geen DNS-records) mag, ondanks `Mandatory`.
- `SupportsShouldProcess` → `-WhatIf` werkt, want de functie schrijft een bestand.

**Tests (9):** bestand aangemaakt, terug te lezen, array bij 1 object, `[]` bij 0,
geneste leden bewaard, output-object, `-WhatIf` schrijft niets, ongeldige naam,
duidelijke fout bij schrijffout (mock op `Set-Content`).
Resultaat: 43/43 geslaagd.

**Bronnen:**
- Microsoft Learn – ConvertTo-Json: https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/convertto-json
- Microsoft Learn – Set-Content: https://learn.microsoft.com/powershell/module/microsoft.powershell.management/set-content
- Microsoft Learn – about_Functions_Advanced_Parameters (AllowEmptyCollection): https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters
- Pester – TestDrive: https://pester.dev/docs/usage/testdrive

**Volgende stap:** `Invoke-ConfigTrailGit` (Private), één git-commando uitvoeren en fouten opvangen.

---

## 2026-12-08 – PowerShell geüpdatet naar 7.6.10 (LTS)

- Was 7.5.4 via Homebrew. De Homebrew-cask `powershell` wordt niet meer bijgewerkt,
  dus overgestapt op het officiële `.pkg`-bestand (`powershell-7.6.10-osx-arm64.pkg`).
- Gekozen voor LTS (7.6) in plaats van 7.7.0: langer ondersteund, en geen nieuwe features nodig.
- Manifest blijft `PowerShellVersion = '7.0'` (minimum, niet onnodig verhogen).
- Alle 34 bestaande tests slaagden op de nieuwe versie.
- Bronnen: Microsoft Learn – Installing PowerShell on macOS; PowerShell Support Lifecycle.

---

## 2026-12-07 – AD- en DNS-exporters (commit `f53a7ed`)

`Get-ConfigTrailUser`, `Get-ConfigTrailGroup`, `Get-ConfigTrailOU`, `Get-ConfigTrailDns` + tests.

## 2026-12-07 – Configuratie- en logginghelpers (commit `7150743`)

`Get-ConfigTrailConfig`, `Write-ConfigTrailLog` + tests, `config.psd1`.

## 2026-12-06 – Modulebasis (commit `f794c32`)

`ConfigTrail.psd1`, `ConfigTrail.psm1` (dot-sourcing), mappenstructuur.
