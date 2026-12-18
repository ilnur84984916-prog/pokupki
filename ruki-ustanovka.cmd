@echo off
rem Ruki Masterskoy: install with self-update. Double click = the Win+R line from the Masterskaya README.
powershell -ep bypass -c "[Net.ServicePointManager]::SecurityProtocol='Tls12';iex([Text.Encoding]::UTF8.GetString((New-Object Net.WebClient).DownloadData('https://ilnur84984916-prog.github.io/pokupki/ruki-ustanovka.ps1')))"
