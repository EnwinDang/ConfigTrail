function Get-ConfigTrailDns {
    <#
    .SYNOPSIS
        Haalt de DNS-records van een of meer zones op.
    .DESCRIPTION
        Ondersteunde recordtypes: A, AAAA, CNAME, MX, NS, PTR, SRV en TXT.
        Andere types (zoals SOA, waarvan het serienummer bij elke wijziging verhoogt)
        worden overgeslagen. De Timestamp van dynamische records bewaren we niet,
        omdat die vanzelf verandert.
    .PARAMETER Server
        De DNS-server die we bevragen (meestal $config.DnsServer).
    .PARAMETER ZoneName
        Een of meer zones (meestal $config.DnsZones).
    .EXAMPLE
        $dns = Get-ConfigTrailDns -Server $config.DnsServer -ZoneName $config.DnsZones -Verbose
    .OUTPUTS
        PSCustomObject per record: Zone, HostName, RecordType, TimeToLive (seconden), Data.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Server,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$ZoneName
    )

    $total = $ZoneName.Count
    $counter = 0

    $result = foreach ($zone in $ZoneName) {
        $counter++
        $percent = ($counter / $total) * 100
        Write-Progress -Activity 'DNS exporteren' -Status $zone -PercentComplete $percent
        Write-Verbose "DNS-records ophalen van zone $zone op $Server"

        try {
            $records = Get-DnsServerResourceRecord -ZoneName $zone -ComputerName $Server -ErrorAction Stop
        }
        catch {
            throw "Kon DNS-records van zone '$zone' niet ophalen van '$Server': $_"
        }

        foreach ($record in $records) {
            $rd = $record.RecordData
            $data = $null

            # Elk recordtype bewaart zijn gegevens in een andere eigenschap.
            switch ($record.RecordType) {
                'A'     { $data = [string]$rd.IPv4Address }
                'AAAA'  { $data = [string]$rd.IPv6Address }
                'CNAME' { $data = $rd.HostNameAlias }
                'MX'    { $data = "$($rd.Preference) $($rd.MailExchange)" }
                'NS'    { $data = $rd.NameServer }
                'PTR'   { $data = $rd.PtrDomainName }
                'SRV'   { $data = "$($rd.Priority) $($rd.Weight) $($rd.Port) $($rd.DomainName)" }
                'TXT'   { $data = $rd.DescriptiveText }
            }

            if ($null -eq $data) {
                Write-Verbose "Overgeslagen: $($record.HostName) ($($record.RecordType))"
                continue
            }

            [PSCustomObject]@{
                Zone       = $zone
                HostName   = $record.HostName
                RecordType = $record.RecordType
                TimeToLive = [int]$record.TimeToLive.TotalSeconds
                Data       = $data
            }
        }
    }

    Write-Progress -Activity 'DNS exporteren' -Completed

    $result = @($result | Sort-Object -Property Zone, HostName, RecordType, Data)
    Write-Verbose "$($result.Count) DNS-records opgehaald"
    return $result
}
