@{
    # Map met de snapshots (JSON). Dit is een APARTE Git-repository, buiten deze repo.
    SnapshotPath            = 'C:\ConfigTrail\Snapshots'

    # Map voor de logbestanden, ook buiten deze repo.
    LogPath                 = 'C:\ConfigTrail\Logs'

    # Hoe vaak de Scheduled Task een snapshot neemt (in minuten).
    SnapshotIntervalMinutes = 60

    # Welke onderdelen we exporteren.
    Components              = @('Users', 'Groups', 'OUs', 'DNS')

    # Domeincontroller voor de AD-commando's (-Server).
    DomainController        = 'localhost'

    # DNS-server en de zones die we vastleggen.
    DnsServer               = 'localhost'
    DnsZones                = @('configtrail.local')

    # Wijzigingen aan deze groepen worden gemarkeerd in het rapport.
    SensitiveGroups         = @('Domain Admins', 'Enterprise Admins', 'Schema Admins', 'Administrators', 'DnsAdmins')
}
