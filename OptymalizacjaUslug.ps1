#Requires -RunAsAdministrator

# powershell -ExecutionPolicy Bypass -File .\OptymalizacjaUslug.ps1

# Import-Csv "Backup_Uslug_Win11_yyyyMMdd_HHmmss.csv" | ForEach-Object {
#     Set-Service -Name $_.Name -StartupType $_.StartType -ErrorAction SilentlyContinue
#     Write-Host "[START] $($_.Name) -> $($_.StartType)" -ForegroundColor Green
# }

# 1. KOPIA ZAPASOWA OBECNEGO STANU US£UG
function Set-SaveBackup {
    $backupPath = "Backup_Uslug_Win11_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
    Get-Service | Select-Object Name, DisplayName, Status, StartType | Export-Csv -Path $backupPath -NoTypeInformation -Encoding UTF8
    Write-Host "Zapisano kopiê zapasow¹ us³ug w: $backupPath`n" -ForegroundColor Cyan
}

# Set-SaveBackup

# exit

# Funkcja bezpiecznie zmieniaj¹ca tryb uruchomienia (obs³uguje te¿ us³ugi per-user z sufiksem)
function Set-SafeService {
    param (
        [string]$ServiceName,
        [ValidateSet("Manual", "Disabled")] [string]$StartupType,
        [switch]$StopNow
    )

    $services = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue

    if (-not $services) {
        Write-Host "[POMINIÊTO] Nie znaleziono: $ServiceName" -ForegroundColor DarkGray
        return
    }

    foreach ($svc in $services) {
        try {
            if ($StopNow -and $svc.Status -eq 'Running') {
                # Stop-Service -Name $svc.Name -Force -ErrorAction SilentlyContinue
            }
            # Set-Service -Name $svc.Name -StartupType $StartupType -ErrorAction Stop
            Write-Host "[OK] $($svc.Name) -> $StartupType" -ForegroundColor Green
        }
        catch {
            # Fallback przez rejestr dla us³ug per-user (Start: 3 = Manual, 4 = Disabled)
            $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($svc.Name)"
            if (Test-Path $regPath) {
                try {
                    $regValue = if ($StartupType -eq "Disabled") { 4 } else { 3 }
                    # Set-ItemProperty -Path $regPath -Name "Start" -Value $regValue -Type DWord -ErrorAction Stop
                    Write-Host "[OK - Rejestr] $($svc.Name) -> $StartupType (wymaga restartu)" -ForegroundColor Cyan
                }
                catch {
                    Write-Host "[CHRONIONA] $($svc.Name) - zablokowana przed modyfikacj¹ przez Windows" -ForegroundColor Yellow
                }
            }
        }
    }
}

# Nie wykonuje -StopNow i wymaga to restartu Windows:
# - DoSvc                   (Optymalizacja dostarczania)
# - CDPUserSvc*             (Us³uga u¿ytkownika platformy pod³¹czonych urz¹dzeñ_172f09)
# - WinHttpAutoProxySvc     (Us³uga autowykrywania serwera proxy w sieci Web WinHTTP)
# 172f09 - Indeksowanie i magazyn danych dla wbudowanej aplikacji Poczta, Kalendarz i Kontakty
# - PimIndexMaintenanceSvc* (Dane kontaktowe_172f09)
# - UnistoreSvc*            (Magazyn danych u¿ytkownika_172f09)
# - UserDataSvc*            (Dostêp do danych u¿ytkownika_172f09)

Write-Host "`n=== 1. TELEMETRIA I DIAGNOSTYKA (WINDOWS + INTEL) ===" -ForegroundColor White
Set-SafeService -ServiceName "DiagTrack" -StartupType Disabled -StopNow                       # Œrodowiska i telemetria po³¹czonego u¿ytkownika (G³ówna us³uga telemetrii Microsoftu. Bezpieczna do wy³¹czenia)
Set-SafeService -ServiceName "whesvc"    -StartupType Disabled -StopNow                       # Kondycja systemu Windows i zoptymalizowane œrodowiska (Telemetria kondycji systemu. Mo¿na wy³¹czyæ)

Set-SafeService -ServiceName "ESRV_SVC_QUEENCREEK"   -StartupType Disabled -StopNow           # Energy Server Service queencreek (Sk³adnik Intel Driver & Support Assistant monitoruj¹cy zu¿ycie energii; czêsto obci¹¿a CPU w tle)
Set-SafeService -ServiceName "IntelCollectorService" -StartupType Disabled -StopNow           # Intel(R) Collector Service (Telemetria sprzêtowa firmy Intel)
Set-SafeService -ServiceName "IntelTelemetryAgent"   -StartupType Disabled -StopNow           # Intel(R) Telemetry Agent Service (Wysy³anie danych diagnostycznych do firmy Intel)
Set-SafeService -ServiceName "SystemUsageReportSvc_QUEENCREEK" -StartupType Disabled -StopNow # Intel(R) System Usage Report Service SystemUsageReportSvc_QUEENCREEK (Raportowanie u¿ycia systemu dla narzêdzi Intela)
Set-SafeService -ServiceName "DSAService"       -StartupType Manual -StopNow                  # Intel(R) Driver & Support Assistant
Set-SafeService -ServiceName "DSAUpdateService" -StartupType Manual -StopNow                  # Intel(R) Driver & Support Assistant Updater
Set-SafeService -ServiceName "DoSvc"            -StartupType Manual                           # Optymalizacja dostarczania (Wysy³a pobrane aktualizacje Windows innym komputerom w sieci (P2P). Warto przestawiæ na Rêczny)
Set-SafeService -ServiceName "InventorySvc"     -StartupType Manual -StopNow                  # Us³uga oceny spisu i zgodnoœci (Zbiera dane o zainstalowanych programach i sprzêcie pod k¹tem zgodnoœci/telemetrii)

Write-Host "`n=== 2. US£UGI SIECIOWE I UDOSTÊPNIANIE W LAN ===" -ForegroundColor White
Set-SafeService -ServiceName "WMPNetworkSvc" -StartupType Disabled -StopNow                   # Us³uga udostêpniania w sieci programu Windows Media Player
Write-Host ""
Set-SafeService -ServiceName "CDPSvc" -StartupType Manual -StopNow                            # Us³uga platformy pod³¹czonych urz¹dzeñ
Set-SafeService -ServiceName "CDPUserSvc*" -StartupType Manual                                # Us³uga u¿ytkownika platformy pod³¹czonych urz¹dzeñ_172f09
Set-SafeService -ServiceName "WinHttpAutoProxySvc" -StartupType Manual                        # Us³uga autowykrywania serwera proxy w sieci Web WinHTTP

Set-SafeService -ServiceName "SSDPSRV"      -StartupType Manual -StopNow                      # 1.Odnajdywanie SSDP
Set-SafeService -ServiceName "upnphost"     -StartupType Manual -StopNow                      # 1.Host urz¹dzenia UPnP
Set-SafeService -ServiceName "SharedAccess" -StartupType Manual -StopNow                      # Udostêpnianie po³¹czenia internetowego (ICS)
Set-SafeService -ServiceName "wcncsvc"      -StartupType Manual -StopNow                      # Po³¹cz teraz w systemie Windows — Rejestrator konfiguracji (przycisk WPS)
Set-SafeService -ServiceName "lmhosts"      -StartupType Manual -StopNow                      # Pomoc TCP/IP NetBIOS (Przestarza³e)
Set-SafeService -ServiceName "iphlpsvc"     -StartupType Manual -StopNow                      # Pomoc IP (Tunelowanie IPv6 - Zbêdne na standardowym ³¹czu domowym)

# Zakomentuj poni¿sze, jeœli udostêpniasz foldery w sieci domowej lub u¿ywasz wbudowanego VPN Windows:
Write-Host ""
Set-SafeService -ServiceName "LanmanServer"  -StartupType Manual -StopNow                     # Serwer
Set-SafeService -ServiceName "RasMan"        -StartupType Manual -StopNow                     # 2.Mened¿er po³¹czeñ us³ugi Dostêp zdalny (Wbudowana obs³uga po³¹czeñ VPN. Zbêdna, jeœli nie u¿ywasz wbudowanego klienta VPN Windows)
Set-SafeService -ServiceName "SstpSvc"       -StartupType Manual -StopNow                     # 2.Us³uga Protokó³ SSTP
Set-SafeService -ServiceName "IKEEXT"        -StartupType Manual -StopNow                     # 2.Modu³y obs³ugi kluczy IPsec IKE i AuthIP

Write-Host "`n=== 3. PERYFERIA I FUNKCJE DODATKOWE ===" -ForegroundColor White
Set-SafeService -ServiceName "StiSvc"        -StartupType Manual -StopNow                     # Windows Image Acquisition (WIA) (Obs³uga fizycznych skanerów i starszych aparatów.)
Set-SafeService -ServiceName "TapiSrv"       -StartupType Manual -StopNow                     # Telefonia (relikt w domowym PC)
Set-SafeService -ServiceName "lfsvc"         -StartupType Manual -StopNow                     # Us³uga geolokalizacji
Set-SafeService -ServiceName "TrkWks"        -StartupType Manual -StopNow                     # Klient œledzenia linków rozproszonych
Set-SafeService -ServiceName "midisrv"       -StartupType Manual -StopNow                     # Us³ugi MIDI systemu Windows
Set-SafeService -ServiceName "WSAIFabricSvc" -StartupType Manual -StopNow                     # Host sk³adników AI systemu Windows
Set-SafeService -ServiceName "DusmSvc"       -StartupType Manual -StopNow                     # Zu¿ycie danych

Set-SafeService -ServiceName "PimIndexMaintenanceSvc*" -StartupType Manual                    # Dane kontaktowe_172f09 (172f09 - Indeksowanie i magazyn danych dla wbudowanej aplikacji Poczta, Kalendarz i Kontakty)
Set-SafeService -ServiceName "UnistoreSvc*"            -StartupType Manual                    # Magazyn danych u¿ytkownika_172f09
Set-SafeService -ServiceName "UserDataSvc*"            -StartupType Manual                    # Dostêp do danych u¿ytkownika_172f09

# Odkomentuj poni¿sz¹ liniê TYLKO jeœli nie masz drukarki i nie u¿ywasz "Microsoft Print to PDF":
# Set-SafeService -ServiceName "Spooler" -StartupType Manual -StopNow                         # Bufor wydruku

Write-Host "`n=== 4. WIRTUALIZACJA (WSL / HYPER-V) ===" -ForegroundColor White
# Odkomentuj poni¿sze linie, jeœli NIE u¿ywasz Linuksa (WSL), Dockera ani maszyn wirtualnych Hyper-V:
Set-SafeService -ServiceName "WSLService"  -StartupType Manual -StopNow                     # 1.WSL Service
Set-SafeService -ServiceName "vmcompute"   -StartupType Manual -StopNow                     # 2.Us³uga obliczeniowa hosta funkcji Hyper-V
Set-SafeService -ServiceName "vmms"        -StartupType Manual -StopNow                     # 2.Zarz¹dzanie maszynami wirtualnymi funkcji Hyper-V
Set-SafeService -ServiceName "HvHost"      -StartupType Manual -StopNow                     # 3.Us³uga hosta funkcji HV
Set-SafeService -ServiceName "hns"         -StartupType Manual -StopNow                     # 3.Us³uga sieciowa hosta
Set-SafeService -ServiceName "nvagent"     -StartupType Manual -StopNow                     # 3.Us³uga wirtualizacji sieci

Write-Host "`n=== 5. APLIKACJE FIRM TRZECICH W TLE ===" -ForegroundColor White
Set-SafeService -ServiceName "AnyDesk"                    -StartupType Manual -StopNow        # AnyDesk Service
Set-SafeService -ServiceName "Chemtable Startup Checking" -StartupType Manual -StopNow        # Chemtable Startup Checking (modu³ programu Reg Organizer)

Set-SafeService -ServiceName "Box Edit Upgrade Service"   -StartupType Manual -StopNow        # Box Edit Upgrade Service
Set-SafeService -ServiceName "Box Local Com Windows Service.exe" -StartupType Manual -StopNow # Box Local Com Service
Set-SafeService -ServiceName "BoxUpdateSvc"               -StartupType Manual -StopNow        # Box Update Service
Set-SafeService -ServiceName "DbxSvc"                     -StartupType Manual -StopNow        # DbxSvc (Dropbox)

Set-SafeService -ServiceName "FoxitReaderUpdateService"   -StartupType Manual -StopNow        # Foxit PDF Reader Update Service
Set-SafeService -ServiceName "PresentMonSharedService"    -StartupType Manual -StopNow        # PresentMon Shared Service (nak³adka pomiaru wydajnoœci GPU Intela)
Set-SafeService -ServiceName "SQLWriter"                  -StartupType Manual -StopNow        # SQL Server VSS Writer

Write-Host "`nGotowe! Uruchom ponownie komputer, aby zastosowaæ wszystkie zmiany." -ForegroundColor Green
Write-Host ""
