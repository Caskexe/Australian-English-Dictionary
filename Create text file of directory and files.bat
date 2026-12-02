:: Counts the total number of files and folders.
:: Shows the file and folder counts on the first line of the report.
:: Lists all folders and files recursively, with file extensions.
:: Uses a tree layout with box-drawing connectors.
:: Shows only the folder name at the top, never the full path.
:: Saves the report in the same folder as the .bat file.
:: Excludes the generated report from its own listing.
:: The tree is built by PowerShell code held at the bottom of this file.

@echo off
setlocal
cd /d "%~dp0"

:: Values passed to the PowerShell section
set "ROOT=%~dp0"
set "SELF=%~f0"
set "OUTPUT=Files.txt"

echo.
:: Reads this file and runs everything after the marker line as PowerShell
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:SELF); iex $s.Substring($s.LastIndexOf('#PS'+'BEGIN'))"
echo.

pause
exit /b

#PSBEGIN
$root = $env:ROOT.TrimEnd('\')
$out = Join-Path $root $env:OUTPUT
$name = Split-Path $root -Leaf
if (-not $name) { $name = $root }

# Box-drawing pieces built from code points so the script stays plain ASCII
$h = [string][char]0x2500
$v = [string][char]0x2502
$tee = ([string][char]0x251C) + $h + $h + ' '
$elbow = ([string][char]0x2514) + $h + $h + ' '

$count = @{ Files = 0; Folders = 0 }
$lines = New-Object System.Collections.Generic.List[string]

function Walk([string]$path, [string]$prefix) {
	# Folders first, then files, each sorted by name
	$items = @(Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $out })
	$dirs = @($items | Where-Object { $_.PSIsContainer } | Sort-Object Name)
	$files = @($items | Where-Object { -not $_.PSIsContainer } | Sort-Object Name)
	$all = @($dirs) + @($files)

	for ($i = 0; $i -lt $all.Count; $i++) {
		$item = $all[$i]
		$last = ($i -eq $all.Count - 1)
		if ($last) { $branch = $elbow } else { $branch = $tee }

		if ($item.PSIsContainer) {
			$count.Folders++
			$lines.Add($prefix + $branch + $item.Name)

			# Junctions and symlinks are listed but not followed, to avoid loops
			if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }

			$before = $lines.Count
			if ($last) { $next = $prefix + '    ' } else { $next = $prefix + $v + '   ' }
			Walk $item.FullName $next

			# Spacer line after a populated folder that has siblings below it
			if ((-not $last) -and ($lines.Count -gt $before)) { $lines.Add($prefix + $v) }
		}
		else {
			$count.Files++
			$lines.Add($prefix + $branch + $item.Name)
		}
	}
}

Walk $root ''

# Header first, then the root folder name, then the tree
$bar = '=' * 48
$report = New-Object System.Collections.Generic.List[string]
$report.Add($bar)
$report.Add(('FILES: {0}  |  FOLDERS: {1}' -f $count.Files, $count.Folders))
$report.Add($bar)
$report.Add('')
$report.Add($name)
$report.AddRange($lines)

[IO.File]::WriteAllLines($out, $report, (New-Object System.Text.UTF8Encoding $true))

Write-Host 'Directory structure successfully generated!'
Write-Host ('Files: ' + $count.Files)
Write-Host ('Folders: ' + $count.Folders)
Write-Host ('Output: ' + $env:OUTPUT)