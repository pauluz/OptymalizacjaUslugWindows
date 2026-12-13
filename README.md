*pauluZ: 12.12.2026*

## Generowanie Services w moim Windows.txt

```PowerShell
Get-Service | Select-Object Status, Name, DisplayName > Services.txt
