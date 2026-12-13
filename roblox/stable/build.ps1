# Builds stable-install.lua (one command-bar script) from the files in this folder.
$dir = $PSScriptRoot
$t = [IO.File]::ReadAllText("$dir\install-template.lua")
$map = @{ "__HORSEDATA__" = "HorseData.lua"; "__HORSELOOK__" = "HorseLook.lua"; "__SERVER__" = "StableServer.lua"; "__CLIENT__" = "StableClient.lua"; "__RIDESTYLES__" = "RideStyles.lua"; "__RIDINGANIM__" = "RidingAnim.lua"; "__HORSEGAIT__" = "HorseGait.lua"; "__HORSEHAIR__" = "HorseHair.lua"; "__HORSEFX__" = "HorseFX.lua"; "__MOUNTCLIENT__" = "MountClient.lua" }
foreach ($k in $map.Keys) {
  $src = [IO.File]::ReadAllText("$dir\" + $map[$k])
  if ($src.Contains("]==]")) { throw "$($map[$k]) contains ]==]" }
  $t = $t.Replace($k, $src)
}
[IO.File]::WriteAllText((Join-Path (Split-Path $dir) "stable-install.lua"), $t, (New-Object Text.UTF8Encoding $false))
"built " + $t.Length
