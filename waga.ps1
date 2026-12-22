# Zrzuty obrazu z kamer i wartoœci z wagi 
# wersja: 2022-10-25
# 
# Program rejestruje ka¿d¹ zmianê wartoœci wskazania na wadze.
# Dodatkowo zapisuje obraz z kamery/kamer i wartoœæ ustabilizowanego wa¿enia
#
# Ekotexbud sp. z o.o. 2022 r.
# autor: Radek
#
# Do zrobienia: 
# - UDP aby odci¹¿yæ urz¹dzenie RS232->TCP
# - szyfrowane pobieranie zdjêæ
# Pomys³y:
# - OCR tablic 
# - grupowanie wa¿eñ (jednakowy wynik/b³¹d pomiaru, z kierowc¹ i bez)

Function Pstryk {
  $adir = Get-Date -Format "yyyy-MM"
  if (Test-Path -Path $adir) {} else {mkdir $adir}
  Write-Output ("$a "+$pomiar) >> waga_stabilne.log 
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=16" -OutFile $katalog$adir\$afile$pomiar-F.jpg
  Invoke-WebRequest -AllowUnencryptedAuthentication -Credential $credential -Headers $headers -Uri "http://192.168.IP.220/cgi-bin/snapshot.cgi?channel=15" -OutFile $katalog$adir\$afile$pomiar-B.jpg
  #&$vlc "rtsp://admin:PASSWORD@192.168.IP.220:554/cam/realmonitor?channel=16&subtype=1" --video-filter scene --scene-format="jpg" --scene-prefix=$afile$pomiar --scene-path=$katalog$adir --scene-replace --stop-time=1 --vout=dummy vlc://quit --intf=dummy
}

Function Polaczenie {
 DO {
  $reader.Dispose()
  $clientStream.Close()
  $tcpClient.Close()
  $script:dane = ""
  $script:daneStare = ""
  $script:pomiarIStare = 0
  
  if ($start) {$script:start = 0} else {start-sleep -s 3} # by³o 240s
  $data = Get-Date
  Write-Output "$data wznawiam" >> waga.log
  $script:tcpClient = New-Object System.Net.Sockets.TCPClient
  $script:tcpClient.Connect("192.168.IP.237",8080)
 } Until ($tcpClient.Connected)
  $script:tcpClient.NoDelay = $True #poco to?
  $script:clientStream = $tcpClient.GetStream()
  $script:reader = New-Object System.IO.StreamReader($clientStream)
  $data = Get-Date
  Write-Output "$data start" >> waga_stabilne.log
  Write-Output "$data start" >> waga.log
  start-sleep -m 500
}

Function ZapiszZmiane {
  Write-Output "$a $dane" >> waga.log
}

Function CzytajLinie {
  do {
    $zonk = -1
    do {
      $zonk = $zonk + 1
      if ($zonk -gt 0) { 
        start-sleep -m 200
        $data = Get-Date
        if ($zonk -eq 10) { Write-Output "$data czekam $zonk" >> waga.log }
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

Polaczenie

 While ($true) {
   #start-sleep -m 200
   $dane = CzytajLinie
  if ( $dane -ne $daneStare ) {
    $a = Get-Date
    $afile = Get-Date -Format "yyyy.MM.dd_HH-mm-ss"
    # $afile = $afile -replace ":","-"
    ZapiszZmiane
    if ($dane -Match "\&") {
      $pomiar = $dane.Substring(2,6)
      $pomiarI = $pomiar -as [Int]
      $aDelta = ($a - $aStare).TotalSeconds
      if ( ($pomiarI -gt 340) -and ( [Math]::Abs( $pomiarI - $pomiarIStare ) -gt 30 ) -and ( $aDelta -gt 4 ) ) {
        Pstryk
      } #czy nowy pomiar jest istotny (nie ludzie > 340; nie waha siê o 20kg; czêœæ duplikatów > 4s)
      $pomiarIStare = $pomiarI
      $aStare = $a
    } #czy jest ustablizowane
	$daneStare = $dane
   }
  }


  $tcpClient.Close()