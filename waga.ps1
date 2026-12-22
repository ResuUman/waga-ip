Function Pstryk {
  Write-Output ("$a "+$pomiar) >> waga_stabilne.log 
  &$vlc "rtsp://admin:PASSWORD@192.168.IP.220:554/cam/realmonitor?channel=16&subtype=1" --video-filter scene --scene-format="jpg" --scene-prefix=$afile$pomiar --scene-path=$katalog$adir --scene-replace --stop-time=1 --vout=dummy vlc://quit --intf=dummy
}

Function Polaczenie {
  $tcpClient.Close()
  $reader.Dispose()
  $tcpClient.Dispose()
  start-sleep -m 200
  Write-Output "³¹cze" >> waga.log
  $script:tcpClient = New-Object System.Net.Sockets.TCPClient
  $script:tcpClient.Connect("192.168.IP.237",8080)
  $script:tcpClient.NoDelay = $True
  $script:clientStream = $tcpClient.GetStream()
  $script:reader = New-Object System.IO.StreamReader($clientStream)
  $script:zonk = 0
}

Function ZapiszZmiane {
  $script:a = Get-Date
  $script:afile = Get-Date -Format "yyyy.MM.dd_HH-mm-ss"
  $script:afile = $afile -replace ":","-"
  $script:adir = Get-Date -Format "yyyy-MM"
  if (Test-Path -Path $adir) {} else {mkdir $adir}
  Write-Output "$a $dane" >> waga.log
}

Function CzytajLinie {
  if ($clientStream.DataAvailable) {
    $odczyt = $reader.ReadLine() 
    $odczyt = $odczyt -replace "`t|`n|`r",""
    $script:zonk = 0
  } else {
    start-sleep -m 1000
    $script:zonk = $zonk + 1
    if ($zonk -gt 5) {
      Polaczenie
      $odczyt = CzytajLinie
    }
  } #else czekanie
  return $odczyt
}

$katalog = "D:\sieciowe\biuro\ZdjeciaWaga\"

cd $katalog


$PSDefaultParameterValues = @{
#    'Out-Default:OutVariable' = 'LastResult'
    'Out-File:Encoding' = 'ascii'
    #'Encoding' = 'ascii'
#    'Export-Csv:NoTypeInformation' = $true
 #   'ConvertTo-Csv:NoTypeInformation' = $true
  #  'Receive-Job:Keep' = $true
   # 'Install-Module:AllowClobber' = $true
 #   'Install-Module:Force' = $true
  #  'Install-Module:SkipPublisherCheck' = $true
}

$dane = ""
$daneStare = ""
$pomiarIStare = 0

$vlc = "C:\Program Files\VideoLAN\VLC\vlc.exe"


 While ($true) {
   start-sleep -m 200
   if ($tcpClient.Connected) {
     $dane = CzytajLinie
   } else {
     start-sleep -m 1000
     Polaczenie 
   } #czy po³¹czony
  if ( ($dane -ne $daneStare) -and ($dane.Length -eq 20) ) {
    ZapiszZmiane
    if ($dane -Match "\&") {
      $pomiar = $dane.Substring(2,6)
      $pomiarI = $pomiar -as [Int]
      if ( ($pomiarI -gt 340) -and ( [Math]::Abs( $pomiarI - $pomiarIStare ) -gt 30 ) ) {
        Pstryk
      } #czy nowy pomiar jest istotny
      $pomiarIStare = $pomiarI
    } #czy jest ustablizowane
	$daneStare = $dane
   }
  }


  $tcpClient.Close()