# test_vagrant_lifecycle.ps1 - kiem thu phan he Vagrant tren Windows (TC05, TC06, NFR01) va luu bang chung.
#   TC05  snapshot: luu, tao tep thu, khoi phuc -> tep thu bien mat; khoi phuc ten sai -> bao loi
#   TC06  box cuc bo: them box tu catalog file:// (khong can Internet); checksum sai -> bi tu choi
#   NFR01 thoi gian "vagrant up" khi may ao da tao (vagrant halt roi vagrant up)
# Chay trong thu muc repo (PowerShell):  powershell -ExecutionPolicy Bypass -File .\tests\test_vagrant_lifecycle.ps1
param([switch]$BoQuaNFR01)
$ErrorActionPreference = 'Continue'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo
$ev = Join-Path $repo 'docs\evidence'
$csv = Join-Path $ev 'so_lieu_do.csv'
if (-not (Test-Path $csv)) { 'tc,lan,che_do,gia_tri,don_vi,thoi_diem,commit' | Out-File -Encoding ascii $csv }
$commit = (git rev-parse --short HEAD) 2>$null
function Ghi($tep, $s) { $s; Add-Content -Path $tep -Value $s -Encoding UTF8 }  # UTF-8 (Tee-Object cua PowerShell 5 ghi UTF-16, GitHub coi la tep nhi phan)
function SoLieu($dong) { "$dong,$(Get-Date -Format s),$commit" | Out-File -Encoding ascii -Append $csv }

# ---------- TC05 ----------
$f = Join-Path $ev 'TC05_snapshot.log'; '' | Out-File -Encoding utf8 $f
Ghi $f "# TC05 - snapshot save / restore / restore ten sai ($(Get-Date -Format s), commit $commit)"
$ok = $true
Ghi $f (vagrant snapshot save tc05-truoc 2>&1 | Out-String)
vagrant ssh -c "touch /home/vagrant/tep-thu-tc05 && ls -l /home/vagrant/tep-thu-tc05" 2>&1 | ForEach-Object { Ghi $f $_ }
Ghi $f (vagrant snapshot restore tc05-truoc --no-provision 2>&1 | Out-String)
$con = vagrant ssh -c "test -e /home/vagrant/tep-thu-tc05 && echo CON || echo MAT" 2>$null
Ghi $f "Sau khi khoi phuc, tep thu: $con"
if ($con -notmatch 'MAT') { $ok = $false }
$sai = vagrant snapshot restore ten-khong-ton-tai 2>&1 | Out-String
Ghi $f "Khoi phuc ten sai (exit $LASTEXITCODE): $sai"
if ($LASTEXITCODE -eq 0) { $ok = $false }
Ghi $f (vagrant status 2>&1 | Out-String)
Ghi $f (vagrant snapshot delete tc05-truoc 2>&1 | Out-String)
Ghi $f "=> TC05: $(if ($ok) {'PASS'} else {'FAIL'})"

# ---------- TC06 ----------
$f = Join-Path $ev 'TC06_box_cuc_bo.log'; '' | Out-File -Encoding utf8 $f
Ghi $f "# TC06 - them box tu catalog cuc bo (file://), checksum sai bi tu choi ($(Get-Date -Format s))"
$ok = $true
$meta = Get-Content (Join-Path $repo 'boxes\metadata.json') -Raw | ConvertFrom-Json
$boxUrl = $meta.versions[0].providers[0].url
Ghi $f "Box: $boxUrl"
$tmp = Join-Path $env:TEMP 'kiem-thu-box'; New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$enc = New-Object System.Text.UTF8Encoding($false)
$meta.name = 'kiem-thu/box_cuc_bo'
[IO.File]::WriteAllText((Join-Path $tmp 'dung.json'), ($meta | ConvertTo-Json -Depth 8), $enc)
$meta.name = 'kiem-thu/checksum-sai'; $meta.versions[0].providers[0].checksum = ('0' * 64)
[IO.File]::WriteAllText((Join-Path $tmp 'sai.json'), ($meta | ConvertTo-Json -Depth 8), $enc)
$t = Measure-Command { $o = vagrant box add (Join-Path $tmp 'dung.json') 2>&1 | Out-String }
Ghi $f "Them box checksum dung (exit $LASTEXITCODE, $([math]::Round($t.TotalSeconds,1)) s): $o"
if ($LASTEXITCODE -ne 0) { $ok = $false }
$o = vagrant box add (Join-Path $tmp 'sai.json') 2>&1 | Out-String
Ghi $f "Them box checksum sai (exit $LASTEXITCODE): $o"
if ($LASTEXITCODE -eq 0) { $ok = $false; vagrant box remove kiem-thu/checksum-sai --force | Out-Null }
Ghi $f (vagrant box list 2>&1 | Out-String)
vagrant box remove kiem-thu/box_cuc_bo --force 2>&1 | ForEach-Object { Ghi $f $_ }
Remove-Item -Recurse -Force $tmp
Ghi $f "=> TC06: $(if ($ok) {'PASS'} else {'FAIL'})"

# ---------- NFR01 (lan sau) ----------
if (-not $BoQuaNFR01) {
  $f = Join-Path $ev 'NFR01_vagrant-up-lan-sau.log'; '' | Out-File -Encoding utf8 $f
  Ghi $f "# NFR01 - vagrant halt roi do thoi gian vagrant up ($(Get-Date -Format s))"
  vagrant halt 2>&1 | ForEach-Object { Ghi $f $_ }
  $t = Measure-Command { vagrant up 2>&1 | ForEach-Object { Ghi $f $_ } }
  $s = [math]::Round($t.TotalSeconds, 1)
  Ghi $f "Thoi gian vagrant up (may ao da tao): $s s (chi tieu <= 120 s)"
  SoLieu "NFR01,1,vagrant-up-lan-sau,$s,s"
}
