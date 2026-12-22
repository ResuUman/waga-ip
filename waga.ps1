# Zrzuty obrazu z kamer i wartoœci z wagi 
# wersja: 2022-11-29
# 
# Program œledzi przebieg wa¿enia i rejestruje wartoœci wskazania na wadze.
# Dodatkowo zapisuje obraz z kamery/kamer i wartoœæ ustabilizowanego wa¿enia
#
# Ekotexbud sp. z o.o. 2022 r.
# autor: Radek
#
# Do zrobienia: 
# - UDP aby odci¹¿yæ urz¹dzenie RS232->TCP
# - szyfrowane pobieranie zdjêæ
# - dodanie ostatniego przypadku nietypowego wa¿enia.
# Pomys³y:
# - OCR tablic 

$DEBUG = 0
$BACKUP = 1

Function Polaczenie {
 DO {
  $reader.Dispose()
  $clientStream.Close()
  $tcpClient.Close()
  $script:dane = ""
  $script:daneStare = ""
  $script:pomiarIStare = 0
  
  if ($start) {$script:start = 0
    $fdata = Get-Date
    $adir = $fdata.ToString("yyyy-MM")
    Write-Output "$fdata START" >> "$adir.log"
    Write-Output "$fdata start" >> backup.log
  } else {start-sleep -s 3} # by³o 240s
  $data = Get-Date
 # Write-Output "$data wznawiam" >> waga.log
  $script:tcpClient = New-Object System.Net.Sockets.TCPClient
  $script:tcpClient.Connect("192.168.IP.237",8080)
 } Until ($tcpClient.Connected)
  $script:tcpClient.NoDelay = $True #poco to?
  $script:clientStream = $tcpClient.GetStream()
  $script:reader = New-Object System.IO.StreamReader($clientStream)
  $data = Get-Date
 # Write-Output "$data start" >> waga_stabilne.log
 # Write-Output "$data start" >> waga.log
  start-sleep -m 500
}

Function CzytajLinie {
  do {
    $zonk = -1
    do {
      $zonk = $zonk + 1
      if ($zonk -gt 0) { 
        start-sleep -m 200
        $data = Get-Date
        if ($zonk -eq 10) { Write-Output "$data czekam $zonk" >> backup.log }
      }
      if ($zonk -gt 25) { Polaczenie }
    } Until ($clientStream.CanRead -and $clientStream.DataAvailable)
    $odczyt = $reader.ReadLine() 
    #Write-Output "$odczyt" >> waga.log
    $odczyt = $odczyt -replace "`t|`n|`r","" #m¹droœci z internetu
  } Until ( $odczyt.Length -eq 20 )
  return $odczyt
}




$katalog = "D:\sieciowe\biuro\ZdjeciaWaga\"
#$katalog = "C:\usr\waga\"

cd $katalog

$user = 'admin'
$pass = 'PASSWORD'
$secpasswd = ConvertTo-SecureString $pass -AsPlainText -Force
$credential = New-Object System.Management.Automation.PSCredential($user, $secpasswd)
$headers = @{ Authorization = "Basic Zm9vOmJhcg==" }  

$PSDefaultParameterValues = @{
    'Out-File:Encoding' = 'ascii'
    
} #czasem dodaj¹ siê NULLe a czasem chiñskie znaczki

$dane = ""
$daneStare = ""
$pomiarIStare = 0
$aStare = Get-Date

$vlc = "C:\Program Files\VideoLAN\VLC\vlc.exe"

$start = 1

function NowaWaga {
  Polaczenie
  return [pscustomobject]@{
    Status = "INIT"
    maxSzybkiBil = 0 #maksymalna uchwycona wartoœæ wagi pojazdu
    czasSzybkiBil = Get-Date -Date 2022-01-01
    ostPstryk = Get-Date -Date 2022-01-01
    minZjazd = 0 #minimalna wartoœæ wagi pomiêdzy pojazdami - typowo '0'
    Zero = 2200 #kg wartoœæ do której uznajemy brak pojazdu, by³o 500
    czasCiszyGranica = 13 #sec. powy¿ej, której wa¿ymy od nowa
    zmianaIst = 22 #procent, by³o 7%
    odczytTXT = ""
    odczytTXTstare = ""
    pomiar = 0
    pomiarStare = 0
    czas = Get-Date
    czasStare = Get-Date -Date 2022-01-01
  }
}

function WagaZerwal {
  Param ([PSCustomObject]$fwaga)
  $adir = $fwaga.czas.ToString("yyyy-MM")
  Write-Output "$($fwaga.czas) PRZERWA $([Math]::Ceiling(($fwaga.czas - $fwaga.czasStare).TotalSeconds)) sekund" >> "$adir.log"
  if ($BACKUP) { Write-Output "$($fwaga.czas) PRZERWA od $($fwaga.czasStare)" >> backup.log }
}

function WagaOdczyt {
  Param ([PSCustomObject]$fwaga)
  $fwaga.odczytTXTStare = $fwaga.odczytTXT
  $fwaga.odczytTXT = CzytajLinie
  $fwaga.czasStare = $fwaga.czas
  $fwaga.czas = Get-Date
  $fwaga.pomiarStare = $fwaga.pomiar
  $fwaga.pomiar = $fwaga.odczytTXT.Substring(2,6) -as [INT]
  if ( ($fwaga.czas - $fwaga.czasStare).TotalSeconds -gt $fwaga.czasCiszyGranica ) {
    $fwaga.Status = "ZJECHAL"
    WagaZerwal $fwaga
  }
  if ($backup) { 
    if ( -not ( $($waga.odczytTXT) -eq $($waga.odczytTXTStare)) ) {
      Write-Output "$($fwaga.czas) $($fwaga.odczytTXT)" >> backup.log
    }
  }
}

function WagaJakaZmiana {
  Param (
    [PSCustomObject]$fwaga, 
    $odniesienie
  )
  return 100 * ( $fwaga.pomiar - $odniesienie) / $odniesienie
}

function WagaPstryk {
  Param ($data, $pomiar)
  $adir = $data.ToString("yyyy-MM")
  $afile = $data.ToString("yyyy.MM.dd_HH-mm-ss_")
  $afile = $afile+("{0,6}"-f $pomiar)
  if (Test-Path -Path $adir) {} else {mkdir $adir}
  Write-Output ("$data{0,7}"-f $pomiar ) >> "$adir.log"
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=16" -OutFile $katalog$adir\$afile-F.jpg
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=15" -OutFile $katalog$adir\$afile-B.jpg
  del F.jpg
  del B.jpg
}

function WstecznyPstryk {
  Param ($data, $pomiar)
  $adir = $data.ToString("yyyy-MM")
  $afile = $data.ToString("yyyy.MM.dd_HH-mm-ss_")
  $afile = $afile+("{0,6}"-f $pomiar)
  if (Test-Path -Path $adir) {} else {mkdir $adir}
  Write-Output ("$data{0,7}"-f $pomiar ) >> "$adir.log"
  copy F.jpg $katalog$adir\$afile-FS.jpg
  copy B.jpg $katalog$adir\$afile-BS.jpg
  del F.jpg
  del B.jpg
}

function WstecznyBufor {
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=16" -OutFile F.jpg
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=15" -OutFile B.jpg
}

$waga = NowaWaga
WagaOdczyt $waga
$waga.Status = "ZJECHAL"


while ($true) { #kolejnoœæ: inicjalizacja wymaganych zmiennych, WagaOdczyt, break
    switch ($waga.Status) {
      "ZJECHAL" { 
        if ( $waga.pomiar -gt $waga.Zero ) { 
          $waga.maxSzybkiBil = $waga.pomiar; $waga.czasSzybkiBil = $waga.czas; 
          if ( ( $waga.czasSzybkiBil - $waga.ostPstryk ).Seconds -gt 2 ) { WstecznyBufor ; $waga.ostPstryk = $waga.czasSzybkiBil }
          $waga.Status = "WAZY"; break }
        else { WagaOdczyt $waga; break }
      }
      "WAZY" {
        if ($waga.odczytTXT -Match "\&") { $waga.Status = "PSTRYK"; break }
        elseif ( ( WagaJakaZmiana $waga $waga.maxSzybkiBil ) -lt -$waga.zmianaIst ) { $waga.minZjazd = $waga.pomiar; $waga.Status = "WSTECZNY"; break}
        else { 
          if ( $waga.maxSzybkiBil -lt $waga.pomiar ) { 
            $waga.maxSzybkiBil = $waga.pomiar ; $waga.czasSzybkiBil = $waga.czas
            if ( ( $waga.czasSzybkiBil - $waga.ostPstryk ).Seconds -gt 2 ) { WstecznyBufor ; $waga.ostPstryk = $waga.czasSzybkiBil }
          } 
          WagaOdczyt $waga; break 
        }
      }
      "WSTECZNY" {
        WstecznyPstryk $waga.czasSzybkiBil $waga.maxSzybkiBil
        $waga.minZjazd = $waga.pomiar
        $waga.Status = "ZJEZDZA"
        WagaOdczyt $waga
        break
      }
      "ZJEZDZA" {
        if ($waga.pomiar -gt $waga.Zero) {
          if ( ( wagaJakaZmiana $waga $waga.minZjazd ) -gt $waga.zmianaIst ) {
            $waga.maxSzybkiBil = $waga.pomiar
            $waga.Status = "WAZY"
            WagaOdczyt $waga; break
          } else { $waga.minZjazd = [Math]::Min( $waga.minZjazd, $waga.pomiar); WagaOdczyt $waga; break }
        } else { $waga.Status = "ZJECHAL"; break }
      }
      "PSTRYK" {
        WagaPstryk $waga.czas $waga.pomiar
        $waga.status = "ZJEZDZA"
        $waga.minZjazd = $waga.pomiar
        WagaOdczyt $waga
        break
      }
      Default { "B³¹d du¿y" }
    }
    if ($DEBUG) { Write-Output $waga >> debug.log; Write-Output " " >> debug.log }
}

  $tcpClient.Close()
  Remove-Variable $waga