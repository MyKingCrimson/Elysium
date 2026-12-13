# Builds ..\install\install_skills.lua from the sources in this folder.
$d = $PSScriptRoot
$t = [IO.File]::ReadAllText("$d\install-template.lua")
$names = 'SkillConfig','SkillData','CreatureModels','SkillService','HuntingService','SpellService','SkillTests','SkillServer','SkillsClient'
foreach ($n in $names) {
  $src = [IO.File]::ReadAllText("$d\$n.lua").TrimStart([char]0xFEFF)
  if ($src.Contains(']==========]')) { throw "$n contains the long-string closer" }
  $t = $t.Replace("__${n}__", $src)
}
if ($t -match '__[A-Z][A-Za-z]+__') { throw "unreplaced placeholder $($Matches[0])" }
[IO.File]::WriteAllText("$d\..\install\install_skills.lua", $t, (New-Object Text.UTF8Encoding $false))
"built install_skills.lua ($($t.Length) chars)"
