function Get-ConfigTrailOU {
    <#
    .SYNOPSIS
        Haalt alle organisatie-eenheden (OU's) op.
    .PARAMETER Server
        De domeincontroller die we bevragen (meestal $config.DomainController).
    .EXAMPLE
        $ous = Get-ConfigTrailOU -Server $config.DomainController -Verbose
    .OUTPUTS
        PSCustomObject per OU: Name, DistinguishedName, ProtectedFromAccidentalDeletion.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Server
    )

    Write-Verbose "OU's ophalen van $Server"
    try {
        # ProtectedFromAccidentalDeletion zit niet in de standaardeigenschappen, dus vragen we die extra op.
        $adOUs = Get-ADOrganizationalUnit -Filter * -Server $Server -Properties ProtectedFromAccidentalDeletion -ErrorAction Stop
    }
    catch {
        throw "Kon OU's niet ophalen van '$Server': $_"
    }

    $adOUs = @($adOUs | Sort-Object -Property DistinguishedName)
    $total = $adOUs.Count
    $counter = 0

    $result = foreach ($ou in $adOUs) {
        $counter++
        $percent = ($counter / $total) * 100
        Write-Progress -Activity "OU's exporteren" -Status $ou.Name -PercentComplete $percent

        [PSCustomObject]@{
            Name                            = $ou.Name
            DistinguishedName               = $ou.DistinguishedName
            ProtectedFromAccidentalDeletion = $ou.ProtectedFromAccidentalDeletion
        }
    }

    Write-Progress -Activity "OU's exporteren" -Completed
    Write-Verbose "$total OU's opgehaald"
    return $result
}
