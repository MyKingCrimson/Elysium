# Builds normalize-v2.lua from the template and the export's rig and colour files.
$dir = $PSScriptRoot
$exp = Join-Path (Split-Path $dir) "horse-styles\roblox-export-v2"
$inv = [Globalization.CultureInfo]::InvariantCulture
$sb = New-Object Text.StringBuilder
[void]$sb.Append("{`n")
foreach ($rig in Get-ChildItem $exp -Filter *.rig.txt) {
  $name = $rig.Name -replace '\.rig\.txt$', ''
  [void]$sb.Append("  [`"$name`"] = { J = {`n")
  $M = New-Object Text.StringBuilder
  foreach ($line in Get-Content $rig.FullName) {
    $f = $line -split ' '
    if ($f[0] -eq 'J') { [void]$sb.Append("    [`"$($f[1])`"] = { parent = `"$($f[2])`", p = Vector3.new($($f[3]), $($f[4]), $($f[5])) },`n") }
    elseif ($f[0] -eq 'M') { [void]$M.Append("    [`"$($f[1])`"] = { c = Vector3.new($($f[2]), $($f[3]), $($f[4])), e = Vector3.new($($f[5]), $($f[6]), $($f[7])) },`n") }
  }
  [void]$sb.Append("  }, M = {`n").Append($M.ToString()).Append("  }, C = {`n")
  foreach ($line in Get-Content (Join-Path $exp "$name.txt")) {
    $k, $v = $line -split '=', 2
    $c = $v -split ','
    $kind = if ($c.Count -gt 4) { $c[4] } else { "" }
    [void]$sb.Append("    [`"$k`"] = { $($c[0]), $($c[1]), $($c[2]), $($c[3]), `"$kind`" },`n")
  }
  [void]$sb.Append("  } },`n")
}
[void]$sb.Append("}")
$t = [IO.File]::ReadAllText("$dir\normalize-v2-template.lua").Replace("__DATA__", $sb.ToString())
[IO.File]::WriteAllText("$dir\normalize-v2.lua", $t, (New-Object Text.UTF8Encoding $false))
"built normalize-v2.lua " + $t.Length
