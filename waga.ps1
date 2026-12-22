#dla Ctrl-c
[console]::TreatControlCAsInput = $true

$minPomiar = 300

$tcpClient = New-Object System.Net.Sockets.TCPClient

$tcpClient.Connect("192.168.IP.237",8080)

$clientStream = $tcpClient.GetStream()

$reader = New-Object System.IO.StreamReader($clientStream)

$daneStare = ""
$pomiarIStare = 0

$dane = $reader.ReadLine()

$vlc = "C:\Program Files\VideoLAN\VLC\vlc.exe"

 While ($true) {
   if ($tcpClient.Connected) {
     $dane = $reader.ReadLine()
	 $dane = $dane -replace "`t|`n|`r",""
   } else {Write-Output "port zamkniêty" >> waga_error.log; break}
  if ($dane -ne $daneStare) {
  
    $a = Get-Date
    $afile = Get-Date -Format "yyyy.mm.dd_HH-mm-ss"
    $afile = $afile -replace ":","-"
    #echo $a ";" $dane
	#$a >> waga.log
    #Add-Content waga.log -Value $a -NoNewLine
	#Write-Output """$a"",""$dane""" >>waga.log
    
    Write-Output "$a $dane" >> waga.log
    
    #Write-Output ("$a $dane") | Out-File -Path waga.log -Append	
    if ($dane -Match "\&") {
      $pomiar = $dane.Substring(2,6)
      $pomiarI = $pomiar -as [Int]
      if ( ($pomiarI -gt 300) -and ( [Math]::Abs( $pomiarI - $pomiarIStare ) -gt 30 ) ) {
        Write-Output ("$a "+$pomiar) >> waga_stabilne.log 
        &$vlc "rtsp://admin:PASSOWRD@192.168.IP.220:554/cam/realmonitor?channel=16&subtype=1" --video-filter scene --scene-format="png" --scene-prefix=$afile$pomiar --scene-path="C:\usr\waga" --scene-replace --stop-time=1 --vout=dummy vlc://quit --intf=dummy
      #Write-Output ("$a $dane") | Out-File -Path  waga_stabilne.log -Append
    #  $portOut.WriteLine("$dane")
      }
    }
    
	#$dane >> waga.log
	
	$daneStare = $dane
    $pomiarIStare = $pomiarI
   }
  


  #dla Ctrl-c
      if ([console]::KeyAvailable)
    {
        $key = [system.console]::readkey($true)
        if (($key.modifiers -band [consolemodifiers]"control") -and ($key.key -eq "C"))
        {
            Add-Type -AssemblyName System.Windows.Forms
            if ([System.Windows.Forms.MessageBox]::Show("Are you sure you want to exit?", "Exit Script?", [System.Windows.Forms.MessageBoxButtons]::YesNo) -eq "Yes")
            {
                "Terminating..."
                break
            }
        }
    }
	#koniec dla Ctrl-C
 }


  $tcpClient.Close()