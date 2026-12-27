<#
galaxie-release.ps1: updates a Galaxie Blog on Windows (IIS, Adobe ColdFusion) to a release tag from Git. The Windows twin of
tools/release/galaxie-release (bash); tools/release/README.md says how it works.

    galaxie-release.ps1 setup                  once: makes the Git folder (outside the website) and points it at GitHub
    galaxie-release.ps1 adopt <tag>            once: checks every file of the blog against <tag> and records it as the blog's release
    galaxie-release.ps1 adopt <tag> -Repair    the same, but first writes <tag>'s version of every file that differs or is missing
    galaxie-release.ps1 verify <tag>           compares every file of the blog with <tag>; changes nothing
    galaxie-release.ps1 check <tag>            what an update to <tag> would change, and whether it is safe; changes nothing
    galaxie-release.ps1 apply <tag>            back up, update the files, stamp the build, clear the files from the template cache, smoke test
    galaxie-release.ps1 rollback               go back to the release before the current one (the same checks, backwards)
    galaxie-release.ps1 finish                 replaces or deletes the files an apply or rollback left because the server had them open
    galaxie-release.ps1 status                 the blog's release and its history
    galaxie-release.ps1 quick [hours]          quick mode: the next approval needs no code or passkey, for 1 hour (or up to 24); good once
    galaxie-release.ps1 quick off              quick mode off now
    galaxie-release.ps1 latest                 the releases this blog may take (with -Channel) and the newest; apply latest takes it
    galaxie-release.ps1 precheck <tag>         the pre-checks only: leftovers, the site around the blog (-Root), disk space, the blog's errors
    galaxie-release.ps1 sites list             every blog in sites.conf (multi-site management), with its release
    galaxie-release.ps1 sites check <tag>      the pre-checks and check on every blog in sites.conf, in order, and a summary; changes nothing
    galaxie-release.ps1 sites apply <tag>      apply on every blog in order; stops at the first problem, rolls back a blog whose post-checks fail
    galaxie-release.ps1 postcheck              the post-checks only (apply runs them): home page, newest post, admin, the site around it, status
    galaxie-release.ps1 sites add <name> <folder> <address> [root folder]   adds a blog to sites.conf (and sets up its release folder)
    galaxie-release.ps1 sites check|apply <tag> -SiteName <name>, sites rollback -SiteName <name>   the same for one blog
    galaxie-release.ps1 agent-setup -AgentUrl <the blog with the Sites window>   once: keeps this server's agent token (encrypted)
    galaxie-release.ps1 agent                  every minute (a scheduled task): runs the jobs the Sites window queued for this server
    galaxie-release.ps1 signed <tag>           whether <tag> is signed with a key in -Signers

Settings (parameters; the defaults are gregoryalexander.com's):
    -Site        the blog's folder         C:\inetpub\wwwroot\gregoryalexander.com\blog
    -Url         the blog's address        https://www.gregoryalexander.com/blog
    -HomeDir     where the Git folder, backups and state live (never inside -Site)   C:\galaxie-release
    -Remote      where releases come from  https://github.com/GregoryAlexander77/Galaxie-Blog.git
    -CfAdminUser if the ColdFusion Administrator asks for a user name as well as a password
    -ApprovalMinutes how long apply and rollback wait for approval in the blog   15
    -Channel     a customer blog: the list of releases it may take, eg https://updates.galaxieblog.org/releases.txt (empty: any tag)
    -Root        the site around the blog, when the blog is in a subfolder: precheck reads its pages
    -StatusToken an API token with the Site status part: precheck reads the blog's errors from GET /status (optional)
    -SitesConf   the list of blogs for  sites ...   C:\galaxie-release\sites.conf
    -Signers     the keys a release tag may be signed with (Git's allowed signers file)   C:\galaxie-release\allowed_signers
    -RequireSigned  apply refuses a tag that isn't signed with one of them (a remote job always requires it)
    -AgentReleases  the promoted builds a remote job may apply to a live blog   https://updates.galaxieblog.org/releases.txt
Options: -NoWeb (no cache clearing or smoke test), -Yes (don't ask; only with -NoApproval), -Repair (adopt only),
    -NoApproval (don't wait for approval in the blog: when the blog is down or a fix must go out now; for apply and rollback.
    Who used it goes in the history and state\no-approval.log).
Approval (2026-12-19): before apply or rollback writes a file, it asks the blog. It writes config\releaseRequest.ini.cfm, the blog
shows it in the admin, and someone with Approve Releases approves or cancels it in the admin's approval window, after a code or a
passkey. Only when the blog has releaseUpdater=yes under [default] in config\galaxie.ini.cfm; otherwise apply asks y/N here as before. Cancelled, or no answer in time: nothing is changed. A hold set there (config\releaseHold.ini.cfm) refuses every apply.
Needs Git for Windows (git.exe on the PATH). Run it in PowerShell as an administrator:
    powershell -ExecutionPolicy Bypass -File C:\galaxie-release\galaxie-release.ps1 check build-20261219a
#>
param(
	[Parameter(Position = 0)][string]$Command = 'help',
	[Parameter(Position = 1)][string]$Tag = '',
	[string]$Site = 'C:\inetpub\wwwroot\gregoryalexander.com\blog',
	[string]$Url = 'https://www.gregoryalexander.com/blog',
	[string]$HomeDir = 'C:\galaxie-release',
	[string]$Remote = 'https://github.com/GregoryAlexander77/Galaxie-Blog.git',
	[string]$CfAdminUser = '',
	[switch]$NoWeb,
	[switch]$Yes,
	[switch]$Repair,
	[switch]$NoApproval,
	[int]$ApprovalMinutes = 15,
	[string]$Channel = '',
	[string]$Root = '',
	[string]$StatusToken = '',
	[string]$SitesConf = 'C:\galaxie-release\sites.conf',
	[string]$SiteName = '',
	[string]$Signers = 'C:\galaxie-release\allowed_signers',
	[switch]$RequireSigned,
	[string]$AgentUrl = '',
	[string]$AgentReleases = 'https://updates.galaxieblog.org/releases.txt',
	[Parameter(ValueFromRemainingArguments = $true)][string[]]$More = @()
)
$ErrorActionPreference = 'Stop'
$Site = $Site.TrimEnd('\', '/')
$script:Bound = @{} + $PSBoundParameters   # the settings given on the command line (agent-setup repeats them in the task's command)
# With -HomeDir and no -SitesConf, the site list is the one in that folder
if ($script:Bound.ContainsKey('HomeDir') -and -not $script:Bound.ContainsKey('SitesConf')) { $SitesConf = Join-Path $HomeDir 'sites.conf' }
$GitDir = Join-Path $HomeDir 'galaxie.git'
$State = Join-Path $HomeDir 'state'
$Backups = Join-Path $HomeDir 'backups'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function To-Native([string]$p) { return $p.Replace('/', [IO.Path]::DirectorySeparatorChar) }
function Stop-Release([string]$why) { Write-Host "STOP: $why" -ForegroundColor Red; exit 1 }

# ---------- git
function Invoke-Git([string[]]$GitArgs, [switch]$Bytes, [switch]$Quiet) {
	# Runs git with its output read as bytes, so a picture's bytes are never changed on the way.
	$psi = New-Object Diagnostics.ProcessStartInfo
	$psi.FileName = 'git'
	$psi.Arguments = (@("--git-dir=`"$GitDir`"") + ($GitArgs | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } })) -join ' '
	$psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
	try { $p = [Diagnostics.Process]::Start($psi) } catch { Stop-Release 'git.exe was not found. Install Git for Windows (https://git-scm.com/download/win), then open a new PowerShell window.' }
	$err = $p.StandardError.ReadToEndAsync()
	$ms = New-Object IO.MemoryStream
	$p.StandardOutput.BaseStream.CopyTo($ms)
	$p.WaitForExit()
	$script:GitExit = $p.ExitCode
	$script:GitErr = $err.Result
	if ($p.ExitCode -ne 0 -and -not $Quiet) { Write-Host $err.Result.Trim() -ForegroundColor DarkGray }
	if ($Bytes) { return , $ms.ToArray() }
	return [Text.Encoding]::UTF8.GetString($ms.ToArray())
}
function Get-Lines([string]$text) { return @($text -split "`n" | Where-Object { $_ -ne '' }) }

function Get-Release([string]$t) {
	# Fetches one tag (only that commit) and refuses a tag that has moved since it was first seen. Returns its commit.
	$c = (Invoke-Git @('rev-parse', '-q', '--verify', "refs/tags/$t^{commit}") -Quiet).Trim()
	if (-not $c) {
		Invoke-Git @('fetch', '-q', '--depth', '1', '--no-tags', $Remote, "refs/tags/${t}:refs/tags/$t") | Out-Null
		if ($script:GitExit -ne 0) { Stop-Release "could not fetch $t from $Remote" }
		$c = (Invoke-Git @('rev-parse', "refs/tags/$t^{commit}")).Trim()
	}
	if (-not $c) { Stop-Release "$t is not a release" }
	$tagsFile = Join-Path $State 'tags'
	$known = ''
	if (Test-Path -LiteralPath $tagsFile) { foreach ($l in Get-Content -LiteralPath $tagsFile) { $f = $l -split ' '; if ($f[0] -eq $t) { $known = $f[1] } } }
	if ($known -and $known -ne $c) { Stop-Release "$t was $known when first fetched and is $c now: a moved tag is never applied" }
	if (-not $known) { Add-Content -LiteralPath $tagsFile -Value "$t $c $((Get-Date).ToUniversalTime().ToString('s'))Z" }
	return $c
}
# ---------- signed releases (2026-12-22, multi-site management): a tag signed with the owner's SSH key, checked against -Signers
# (Git's allowed signers file: one line per key,  * namespaces="git" ssh-ed25519 AAAA...). Fetching a tag fetches its signature.
function Test-Signed([string]$t) {
	if (-not (Test-Path -LiteralPath $Signers)) { $script:SignedText = "no $Signers (the keys release tags may be signed with)"; return $false }
	Invoke-Git @('-c', 'gpg.format=ssh', '-c', 'gpg.ssh.program=ssh-keygen', '-c', "gpg.ssh.allowedSignersFile=$($Signers.Replace('\', '/'))", 'verify-tag', $t) -Quiet | Out-Null
	$script:SignedText = "$($script:GitErr)".Trim()
	return ($script:GitExit -eq 0)
}
function Assert-Signed([string]$t) {
	# With -RequireSigned, and always for a remote job (GALAXIE_AGENT_JOB, set only by the agent)
	if (-not $RequireSigned -and $env:GALAXIE_AGENT_JOB -ne '1') { return }
	if (-not (Test-Signed $t)) { Stop-Release "$t isn't signed with a key in $Signers, so it isn't applied: $($script:SignedText -replace '\s+', ' ')" }
	Write-Host "signed: $(@($script:SignedText -split "`n" | Where-Object { $_ -match 'good' })[0])"
}
function Get-Tree([string]$c) {
	# path -> blob id, for every file of a commit
	$map = @{}
	foreach ($l in Get-Lines (Invoke-Git @('-c', 'core.quotePath=false', 'ls-tree', '-r', $c))) {
		$tab = $l.IndexOf("`t"); $meta = $l.Substring(0, $tab) -split ' '
		if ($meta[1] -eq 'blob') { $map[$l.Substring($tab + 1)] = $meta[2] }
	}
	return $map
}
function Get-Current { $f = Join-Path $State 'current'; if (Test-Path -LiteralPath $f) { return ((Get-Content -LiteralPath $f -TotalCount 1) -split ' ')[0] } return '' }

# ---------- excludes (tools/release/exclude.txt of the releases, the owner's files below, plus HomeDir\exclude.local)
# The owner's files are always kept (2026-12-23): a release as old as v5.2 has no exclude.txt, so adopt -Repair or a rollback to
# it would have written its blank copies of the settings files over the blog's own.
$OwnerFiles = @('/robots.txt', '/server.json', '/.cfconfig.json', '/.env', '/config/galaxie.ini.cfm', '/org/camden/blog/blog.ini.cfm', '/config/builds/', '/tools/release/')
function Read-Excludes([string[]]$commits) {
	$lines = @($OwnerFiles)
	foreach ($c in @($commits | Where-Object { $_ })) { $lines += @(Get-Lines (Invoke-Git @('show', "${c}:tools/release/exclude.txt") -Quiet)) }
	$local = Join-Path $HomeDir 'exclude.local'
	if (Test-Path -LiteralPath $local) { $lines += @(Get-Content -LiteralPath $local) }
	$script:Excl = @($lines | ForEach-Object { ($_ -replace '#.*$', '').Trim() } | Where-Object { $_ })
}
# A jSoup jar that is already on the site is never deleted or replaced (2026-12-23, owner: "we may want to ignore it for
# everything"): ColdFusion keeps it open for as long as it runs (this.javaSettings). One that is missing is still added, as the
# blog loads its own copy from lib/jSoup. A new jSoup version comes under a new file name.
function Test-KeptJar([string]$p) { return (($p -match '(?i)(^|/)jsoup[^/]*\.jar$') -and (Test-Path -LiteralPath (Join-Path $Site (To-Native $p)))) }
function Test-Excluded([string]$p) {
	foreach ($pat in $script:Excl) {
		if ($pat.EndsWith('/')) { if ($p.StartsWith($pat.TrimStart('/'))) { return $true } }
		elseif ($pat.Contains('/')) {
			$r = $pat.TrimStart('/')
			if (($p -like $r) -and (($p.Split('/').Count) -eq ($r.Split('/').Count))) { return $true }
		}
		elseif ($p.Split('/')[-1] -like $pat) { return $true }
	}
	return $false
}

# ---------- hashing (git's blob ids, worked out here: no git process per file)
$sha1 = [Security.Cryptography.SHA1]::Create()
function Get-BlobId([byte[]]$b) {
	$head = [Text.Encoding]::ASCII.GetBytes("blob $($b.Length)" + [char]0)
	$all = New-Object byte[] ($head.Length + $b.Length)
	[Array]::Copy($head, $all, $head.Length); [Array]::Copy($b, 0, $all, $head.Length, $b.Length)
	return (-join ($sha1.ComputeHash($all) | ForEach-Object { $_.ToString('x2') }))
}
# The blog rewrites the long text columns of these entities for its database (models/DatabaseOrmTypes.cfc); the release has SQL
# Server's types. For comparing, the blog's copy is put back to SQL Server's types: varchar(max) up to build-20261222b, nvarchar(max)
# from 5.35 on (2026-12-23), so both are tried. The names are today's and the ones from before the 2026-12 renames (Comment became
# CommentString, ContentOutput ContentOutputHtml), so an older blog compares too.
$LongText = @{
	'Comment' = 'Comment|CommentString'; 'Container' = 'ContainerContent'; 'ContentOutput' = 'ContentOutput|ContentOutputHtml|ContentOutputMobile'
	'CustomWindowContent' = 'Content'; 'ErrorLog' = 'Stacktrace'; 'Post' = 'JsonLd|PostHeader|CSS|JavaScript|Body|MoreBody'
	'Product' = 'Description'; 'Users' = 'Biography'; 'WebFormSubmission' = 'ValuesJson'
}
$latin1 = [Text.Encoding]::GetEncoding(28591)
$BinaryExt = '\.(jpe?g|png|gif|webp|ico|bmp|tiff?|woff2?|ttf|otf|eot|pdf|zip|gz|mp4|mp3|wav|webm|mmdb|swf|psd)$'
function Get-FileState([string]$p, [string[]]$want) {
	# "-" when there's no file; one of the wanted blob ids when the file is that version, also with Windows line ends or the
	# blog's own long text types; otherwise the file's own id
	$f = Join-Path $Site (To-Native $p)
	if (-not [IO.File]::Exists($f)) { return '-' }
	$b = [IO.File]::ReadAllBytes($f)
	$h = Get-BlobId $b
	if ($want -contains $h) { return $h }
	$isEntity = $p -match '^models/entities/([^/]+)\.cfc$'
	$entity = if ($isEntity) { $Matches[1] } else { '' }
	if ($isEntity -or (($p -notmatch $BinaryExt) -and ([Array]::IndexOf($b, [byte]13) -ge 0))) {
		# Latin-1 turns each byte into one character and back, so nothing but the CRs changes.
		$text = $latin1.GetString($b).Replace("`r", '')
		$types = if ($isEntity -and $LongText.ContainsKey($entity)) { @('varchar(max)', 'nvarchar(max)') } else { @('') }
		foreach ($type in $types) {
			$t2 = $text
			if ($type) {
				$rx = '(property\s+name="(?:' + $LongText[$entity] + ')"\s+)ormtype="[^"]*"(\s+sqltype="[^"]*")?'
				$t2 = [regex]::Replace($text, $rx, '${1}ormtype="string" sqltype="' + $type + '"')
			}
			$h2 = Get-BlobId ($latin1.GetBytes($t2))
			if ($want -contains $h2) { return $h2 }
		}
	}
	return $h
}

# ---------- verify, check
function Invoke-Verify([string]$t, [string]$c) {
	Read-Excludes $c
	New-Item -ItemType Directory -Force -Path $Backups | Out-Null
	$report = Join-Path $Backups ("verify-$t-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.txt')
	Write-Host "Comparing $Site with $t ($c)"
	$tree = Get-Tree $c; $same = 0; $skip = 0; $script:BadPaths = @(); $lines = @(); $nd = 0; $nm = 0
	foreach ($p in ($tree.Keys | Sort-Object)) {
		if ((Test-Excluded $p) -or (Test-KeptJar $p)) { $skip++; continue }
		$h = Get-FileState $p @($tree[$p])
		if ($h -eq $tree[$p]) { $same++ }
		elseif ($h -eq '-') { $nm++; $script:BadPaths += $p; $lines += "MISSING   $p" }
		else { $nd++; $script:BadPaths += $p; $lines += "DIFFERENT $p" }
	}
	$lines | ForEach-Object { Write-Host $_ }
	[IO.File]::WriteAllLines($report, [string[]]$lines)
	Write-Host '----'
	Write-Host "same: $same   DIFFERENT: $nd   MISSING: $nm   (not checked, kept or for developers: $skip)"
	Write-Host "The list is in $report"
	$script:VerifyBad = $nd + $nm
}
function Invoke-Check([string]$from, [string]$to) {
	Read-Excludes @($from, $to)
	$old = Get-Tree $from; $new = Get-Tree $to
	$script:PlanW = @(); $script:PlanD = @(); $script:Bad = 0
	# Every file that differs between the two releases (2026-12-23): the template cache is cleared for all of them, so a second run
	# after one that stopped halfway also clears the files the first run had written (those count as "new" here).
	$script:Changed = @()
	$n = @{ new = 0; old = 0; add = 0; del = 0; gone = 0; kept = 0 }
	foreach ($l in Get-Lines (Invoke-Git @('-c', 'core.quotePath=false', 'diff-tree', '-r', '--no-renames', '--name-status', $from, $to))) {
		$p = $l.Substring($l.IndexOf("`t") + 1)
		if (Test-Excluded $p) { $n.kept++; Write-Host "kept      $p (changed in the release, not written: it's the blog's own)"; continue }
		if (Test-KeptJar $p) { $n.kept++; Write-Host "kept      $p (a jSoup jar already on the site: never deleted or replaced)"; continue }
		$o = if ($old.ContainsKey($p)) { $old[$p] } else { '-' }
		$w = if ($new.ContainsKey($p)) { $new[$p] } else { '-' }
		$h = Get-FileState $p @($o, $w)
		$script:Changed += $p
		if ($w -eq '-') {
			if ($h -eq '-') { $n.gone++; Write-Host "gone      $p" }
			elseif ($h -eq $o) { $n.del++; $script:PlanD += $p; Write-Host "to-delete $p" }
			else { $script:Bad++; Write-Host "DIFFERENT $p (the release deletes it, but it was changed on the server)" -ForegroundColor Red }
		}
		elseif ($h -eq $w) { $n.new++; Write-Host "new       $p" }
		elseif ($h -eq '-' -and $o -eq '-') { $n.add++; $script:PlanW += $p; Write-Host "to-add    $p" }
		elseif ($h -eq $o) { $n.old++; $script:PlanW += $p; Write-Host "old-ok    $p" }
		elseif ($h -eq '-') { $script:Bad++; Write-Host "MISSING   $p (the release changes it, but the server has none)" -ForegroundColor Red }
		elseif ($o -eq '-') { $script:Bad++; Write-Host "DIFFERENT $p (a new file in the release, but the server already has another one)" -ForegroundColor Red }
		else { $script:Bad++; Write-Host "DIFFERENT $p" -ForegroundColor Red }
	}
	Write-Host '----'
	Write-Host ("new: {0}   old-ok: {1}   to-add: {2}   to-delete: {3}   gone: {4}   kept: {5}   DIFFERENT or MISSING: {6}" -f $n.new, $n.old, $n.add, $n.del, $n.gone, $n.kept, $script:Bad)
	# database steps the release brings (installer/updates/steps, 2026-12-18): the blog runs them itself on the reinit
	$steps = @(Get-Lines (Invoke-Git @('diff-tree', '-r', '--no-renames', '--diff-filter=A', '--name-only', $from, $to, '--', 'installer/updates/steps/')) | Where-Object { $_ -like '*.cfm' })
	$script:Steps = @($steps | ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension($_) })
	if ($steps.Count -gt 0) {
		Write-Host 'database steps the blog runs on its reinit:'
		foreach ($s in $steps) { Write-Host ('  ' + [System.IO.Path]::GetFileNameWithoutExtension($s)) }
	}
}

# ---------- backup, write, stamp
function New-Backup([string]$name, [string[]]$paths) {
	New-Item -ItemType Directory -Force -Path $Backups | Out-Null
	$zip = Join-Path $Backups ($name + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip')
	$z = [IO.Compression.ZipFile]::Open($zip, 'Create')
	try {
		foreach ($p in $paths) {
			$f = Join-Path $Site (To-Native $p)
			if ([IO.File]::Exists($f)) { [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f, $p) | Out-Null }
		}
	} finally { $z.Dispose() }
	[IO.File]::WriteAllLines("$zip.written.txt", [string[]]$paths)
	Write-Host "backup: $zip"
	return $zip
}
function Write-Release([string]$c) {
	$tree = Get-Tree $c
	# The blog's own Application.cfc goes last (2026-12-20): a new date in its application name starts a fresh application with a
	# fresh ORM mapping, and a visitor in between would start it on the old entity files.
	foreach ($p in (@($script:PlanW | Where-Object { $_ -ne 'Application.cfc' }) + @($script:PlanW | Where-Object { $_ -eq 'Application.cfc' }))) {
		$f = Join-Path $Site (To-Native $p)
		New-Item -ItemType Directory -Force -Path (Split-Path $f) | Out-Null
		$bytes = Invoke-Git @('cat-file', 'blob', $tree[$p]) -Bytes
		if ($script:GitExit -ne 0) { Stop-Release "could not read $p from the release (the backup has the old files)" }
		[IO.File]::WriteAllBytes("$f.galaxie-new", $bytes)
		try { Move-Item -LiteralPath "$f.galaxie-new" -Destination $f -Force }
		catch { Add-Locked 'W' $p $_.Exception.Message }   # the new copy stays next to it as .galaxie-new
	}
	foreach ($p in $script:PlanD) {
		$f = Join-Path $Site (To-Native $p)
		try { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } } catch { Add-Locked 'D' $p $_.Exception.Message }
	}
	Save-Locked
}
<#  Files in use (2026-12-23, gregorysblog.org: ColdFusion had the old version's jsoup jar open, from this.javaSettings, and the
    delete stopped the update halfway). A file that can't be replaced or deleted doesn't stop the update: it is listed, written
    down in state\locked, and done by the next apply, rollback or  galaxie-release.ps1 finish  (after a ColdFusion restart, it
    can always be done). A replacement waits next to the file as <name>.galaxie-new. #>
$script:Locked = @()
function Add-Locked([string]$kind, [string]$p, [string]$why) {
	$script:Locked += "$kind`t$p"
	Write-Host "IN USE    $p ($(if ($kind -eq 'W') { 'not replaced' } else { 'not deleted' }): $($why.Split([char]10)[0].Trim()))" -ForegroundColor Yellow
}
function Save-Locked {
	$f = Join-Path $State 'locked'
	$lines = @($script:Locked | Select-Object -Unique)
	if ($lines.Count -eq 0) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }; return }
	Set-Content -LiteralPath $f -Value $lines
	Write-Host "$($lines.Count) file(s) are in use by the server and were left as they are (listed in $f). The update went on." -ForegroundColor Yellow
	Write-Host '  They are done by the next apply or rollback, or by  galaxie-release.ps1 finish  (restart ColdFusion first if they are still in use).' -ForegroundColor Yellow
}
function Complete-Locked {
	# What an earlier run couldn't replace or delete: done now if the files are free.
	$f = Join-Path $State 'locked'
	if (-not (Test-Path -LiteralPath $f)) { return }
	$script:Locked = @()
	foreach ($l in @(Get-Content -LiteralPath $f | Where-Object { $_ })) {
		$kind, $p = $l -split "`t", 2
		$t = Join-Path $Site (To-Native $p)
		try {
			if ($kind -eq 'W') { if (Test-Path -LiteralPath "$t.galaxie-new") { Move-Item -LiteralPath "$t.galaxie-new" -Destination $t -Force }; Write-Host "replaced  $p (in use before)" }
			else { if (Test-Path -LiteralPath $t) { Remove-Item -LiteralPath $t -Force }; Write-Host "deleted   $p (in use before)" }
		} catch { Add-Locked $kind $p $_.Exception.Message }
	}
	Save-Locked
}
function Write-Stamp([string]$t) {
	# build-20261219a -> config\builds\20261219a-build-20261219a.ini.cfm (what the admin home and Blog Updates read)
	if ($t -notmatch '^build-(\d{8}[a-z]?)$') { return }
	$b = $Matches[1]; $dir = Join-Path $Site (To-Native 'config/builds')
	New-Item -ItemType Directory -Force -Path $dir | Out-Null
	foreach ($f in Get-ChildItem -LiteralPath $dir -Filter '*-build-*.ini.cfm' -File) {   # after a rollback, the later releases' stamps go (only ours)
		$txt = Get-Content -LiteralPath $f.FullName
		if (($txt -contains 'from=git') -and (($txt | Where-Object { $_ -like 'build=*' } | Select-Object -First 1) -replace '^build=', '') -gt $b) { Remove-Item -LiteralPath $f.FullName }
	}
	$c = (Invoke-Git @('rev-parse', "refs/tags/$t^{commit}")).Trim()
	$label = (Invoke-Git @('tag', '-l', '--format=%(contents:subject)', $t)).Trim()
	$version = ''
	if ((Invoke-Git @('show', "${c}:models/Galaxie.cfc") -Quiet) -match '(?m)^\s*version = "([^"]*)";') { $version = $Matches[1] }
	$stamp = @('<!--- Galaxie build stamp, written by galaxie-release from a Git tag. config/Application.cfc answers 404 to any request here. --->',
		"build=$b", "package=$t", "version=$version", "label=$(if ($label) { $label } else { $t })", "commit=$($c.Substring(0, 8))", 'from=git')
	[IO.File]::WriteAllLines((Join-Path $dir "$b-$t.ini.cfm"), [string[]]$stamp)
}

# ---------- the template cache and the smoke test
function Clear-TemplateCache([string[]]$paths) {
	$cf = @($paths | Where-Object { $_ -match '\.(cfm|cfc|cfml)$' })
	if ($cf.Count -eq 0) { Write-Host 'template cache: no ColdFusion files changed, nothing to clear'; return }
	if ($env:GALAXIE_CFADMIN_PASSWORD) { $password = $env:GALAXIE_CFADMIN_PASSWORD; if ($password -eq '-') { $password = '' } }   # sites apply asked once for every blog
	else {
		$secure = Read-Host 'ColdFusion Administrator password, to clear these files from the template cache (Enter to skip)' -AsSecureString
		$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
		$password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr); [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
	}
	if (-not $password) { Write-Host 'template cache: NOT cleared (skipped). If Trusted cache is on, click Clear Template Cache Now in the ColdFusion Administrator.' -ForegroundColor Yellow; return }
	# The same one-time page as apply-files-to-server.ps1: answers only a POST with this run's key, signs in to the Administrator
	# API, clears the listed templates and the component cache, and is deleted straight after.
	# 2026-12-23 (savewoodcreek): the page is in a folder of its own with an Application.cfc of its own. In the blog's folder it ran
	# the blog's Application.cfc, so when the blog couldn't start (new code still cached against the files a rollback had put
	# back) the page never ran and the cache wasn't cleared.
	$dirName = '_galaxieClearCache_' + [guid]::NewGuid().ToString('N')
	$dirPath = Join-Path $Site $dirName
	$pageName = $dirName + '/c.cfm'
	$pagePath = Join-Path $dirPath 'c.cfm'
	$key = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
	$page = @'
<cfsetting enablecfoutputonly="true" showdebugoutput="false" requesttimeout="600">
<cfif cgi.request_method neq "POST" or not structKeyExists(form, "k") or form.k neq "@@KEY@@"><cfheader statuscode="404"><cfabort></cfif>
<cftry>
	<cfset galaxieCcAdmin = createObject("component", "cfide.adminapi.administrator")>
	<cfif len(form.u ?: "")><cfset galaxieCcIn = galaxieCcAdmin.login(form.p, form.u)><cfelse><cfset galaxieCcIn = galaxieCcAdmin.login(form.p)></cfif>
	<cfif not galaxieCcIn><cfoutput>LOGIN-FAILED</cfoutput><cfabort></cfif>
	<cfset galaxieCcRuntime = createObject("component", "cfide.adminapi.runtime")>
	<cfset galaxieCcBatch = "">
	<cfloop list="#form.t#" index="galaxieCcOne">
		<cfif len(galaxieCcBatch) and len(galaxieCcBatch) + len(galaxieCcOne) + 1 gt 3900>
			<cfset galaxieCcRuntime.clearTrustedCache(templateList = galaxieCcBatch)>
			<cfset galaxieCcBatch = "">
		</cfif>
		<cfset galaxieCcBatch = listAppend(galaxieCcBatch, galaxieCcOne)>
	</cfloop>
	<cfif len(galaxieCcBatch)><cfset galaxieCcRuntime.clearTrustedCache(templateList = galaxieCcBatch)></cfif>
	<cftry><cfset galaxieCcRuntime.clearComponentCache()><cfcatch type="any"></cfcatch></cftry>
	<cfoutput>CLEARED #listLen(form.t)#</cfoutput>
	<cfcatch type="any"><cfoutput>ERROR #cfcatch.message#</cfoutput></cfcatch>
</cftry>
'@
	try {
		New-Item -ItemType Directory -Path $dirPath | Out-Null
		[IO.File]::WriteAllText((Join-Path $dirPath 'Application.cfc'), "component { this.name = `"$dirName`"; this.applicationTimeout = createTimeSpan(0, 0, 1, 0); this.sessionManagement = false; }")
		[IO.File]::WriteAllText($pagePath, $page.Replace('@@KEY@@', $key))
		[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
		$list = ($cf | ForEach-Object { Join-Path $Site (To-Native $_) }) -join ','
		$answer = Invoke-WebRequest -Uri ($Url.TrimEnd('/') + '/' + $pageName) -Method Post -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 660 -Body @{ k = $key; p = $password; u = $CfAdminUser; t = $list }
		$text = ([string]$answer.Content).Trim()
		if ($text -like 'CLEARED*') { Write-Host "template cache: cleared $($cf.Count) file(s)" -ForegroundColor Green }
		elseif ($text -like 'LOGIN-FAILED*') { Write-Host 'template cache: NOT cleared, the password was not accepted. Clear Template Cache Now in the ColdFusion Administrator.' -ForegroundColor Red }
		else { Write-Host "template cache: NOT cleared ($text)" -ForegroundColor Red }
	} catch {
		Write-Host "template cache: NOT cleared, the one-time page didn't answer ($($_.Exception.Message)). Check -Url, or Clear Template Cache Now in the ColdFusion Administrator." -ForegroundColor Red
	} finally {
		if (Test-Path -LiteralPath $dirPath) { Remove-Item -LiteralPath $dirPath -Recurse -Force }
		$password = $null
	}
}
function Test-Smoke {
	$bad = $false
	foreach ($u in @('/', '/rss.cfm', '/admin/')) {
		try { $code = [int](Invoke-WebRequest -Uri ($Url.TrimEnd('/') + $u) -UseBasicParsing -TimeoutSec 60).StatusCode } catch { $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch {} }
		if ($code -ge 200 -and $code -lt 400) { Write-Host "smoke test: $u $code" } else { Write-Host "smoke test: $u $code  <- look at this" -ForegroundColor Red; $bad = $true }
	}
	if ($bad) { Write-Host "smoke test: a page failed. Open $Url/?startupDebug=1, or go back with: galaxie-release.ps1 rollback" -ForegroundColor Red } else { Write-Host 'smoke test: OK' -ForegroundColor Green }
}
function Finish-Web([string[]]$paths) { if (-not $NoWeb) { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Clear-TemplateCache $paths; Test-Smoke } }
function Confirm-Step([string]$q) { if ($Yes) { return }; $a = Read-Host "$q [y/N]"; if ($a -ne 'y') { Stop-Release 'not done; nothing was changed' } }

# ---------- approval in the blog (2026-12-19; models/services/ReleaseApproval.cfc)
$ConfigDir = Join-Path $Site 'config'
$ReqFile = Join-Path $ConfigDir 'releaseRequest.ini.cfm'; $AnsFile = Join-Path $ConfigDir 'releaseAnswer.ini.cfm'; $HoldFile = Join-Path $ConfigDir 'releaseHold.ini.cfm'
$script:Approver = ''; $script:Skipped = ''
function Test-ApprovalOn {
	$ini = Join-Path $ConfigDir 'galaxie.ini.cfm'
	if (-not (Test-Path -LiteralPath $ini)) { return $false }
	# releaseUpdater=yes under [default], the only place the blog reads it (models/services/ReleaseApproval.cfc)
	$inDefault = $false
	foreach ($l in [IO.File]::ReadAllLines($ini)) {
		if ($l -match '^\s*\[(.*)\]\s*$') { $inDefault = ($Matches[1].Trim() -eq 'default'); continue }
		if ($inDefault -and $l -match '^\s*releaseUpdater\s*=\s*yes\s*$') { return $true }
	}
	return $false
}
function Test-AsksBlog { return ((-not $NoApproval) -and (Test-Path -LiteralPath (Join-Path (Join-Path (Join-Path $Site 'models') 'services') 'ReleaseApproval.cfc')) -and (Test-ApprovalOn)) }
function Test-Held { return ((Test-ApprovalOn) -and (Test-Path -LiteralPath $HoldFile)) }
function Read-Ini([string]$path) {
	$h = @{}
	if (Test-Path -LiteralPath $path) { foreach ($l in [IO.File]::ReadAllLines($path)) { if ($l -match '^([a-z]+)=(.*)$') { if (-not $h.ContainsKey($Matches[1])) { $h[$Matches[1]] = $Matches[2].Trim() } } } }
	return $h
}
function Remove-Approval { foreach ($f in @($ReqFile, $AnsFile)) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } } }
function Add-QuickHistory([string]$text) {
	New-Item -ItemType Directory -Force -Path $State | Out-Null
	Add-Content -LiteralPath (Join-Path $State 'history') -Value "quick - $((Get-Date).ToUniversalTime().ToString('s'))Z $text"
}
function Clear-QuickMode {
	# A quick-mode approval is good once: take releaseApprovalRelaxedUntil out of galaxie.ini.cfm (owner, 2026-12-19: "and clear the date").
	# Read and written as Latin-1, so every other byte of the file stays as it was.
	$ini = Join-Path $ConfigDir 'galaxie.ini.cfm'
	if (-not (Test-Path -LiteralPath $ini)) { return }
	$enc = [Text.Encoding]::GetEncoding(28591)
	$text = [IO.File]::ReadAllText($ini, $enc)
	$new = [regex]::Replace($text, '(?im)^[ \t]*releaseApprovalRelaxedUntil[ \t]*=[^\r\n]*(\r?\n|$)', '')
	if ($new -eq $text) { return }
	New-Item -ItemType Directory -Force -Path $Backups | Out-Null
	$copy = Join-Path $Backups ('galaxie.ini.cfm-' + (Get-Date).ToString('yyyyMMdd-HHmmss'))
	Copy-Item -LiteralPath $ini -Destination $copy
	[IO.File]::WriteAllText($ini, $new, $enc)
	Add-QuickHistory "quick mode used by $(if ($script:Approver) { $script:Approver } else { '?' }) and taken out of galaxie.ini.cfm"
	Write-Host "quick mode: used, so releaseApprovalRelaxedUntil is taken out of config\galaxie.ini.cfm (a copy is in $copy)"
}
function Get-ClockTime([string]$utc) {
	# The same moment on this server's clock, such as "1:16 PM"; the text itself when it isn't a time
	$inv = [Globalization.CultureInfo]::InvariantCulture
	try { return [DateTime]::ParseExact($utc, 'yyyy-MM-dd"T"HH:mm:ss"Z"', $inv, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal').ToLocalTime().ToString('h:mm tt', $inv) } catch { return $utc }
}
function Wait-Approval([string]$what, [string]$ft, [string]$tt, [string]$tc) {
	if ($NoApproval) {
		$script:Skipped = if ($env:GALAXIE_AUTO_REASON) { $env:GALAXIE_AUTO_REASON } else { "$([Environment]::UserDomainName)\$([Environment]::UserName)" }
		Write-Host "approval: not asked (-NoApproval, by $($script:Skipped); written to the history and state\no-approval.log)" -ForegroundColor Yellow
		Add-Content -LiteralPath (Join-Path $State 'no-approval.log') -Value "$((Get-Date).ToUniversalTime().ToString('s'))Z $what $ft -> $tt by $($script:Skipped)"
		return
	}
	if (-not (Test-Path -LiteralPath (Join-Path (Join-Path (Join-Path $Site 'models') 'services') 'ReleaseApproval.cfc'))) { Write-Host "approval: this blog has no approval window yet, so it isn't asked (it comes with the release that brings it)"; return }
	if (-not (Test-ApprovalOn)) { Write-Host "approval: not switched on in this blog (releaseUpdater=yes in config\galaxie.ini.cfm), so it isn't asked"; return }
	$old = Read-Ini $ReqFile
	if ($old['until'] -and ((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd"T"HH:mm:ss"Z"') -le $old['until'])) { Stop-Release "another update is already waiting for approval (until $(Get-ClockTime $old['until'])); answer or stop that one first" }
	$bytes = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
	$id = -join ($bytes | ForEach-Object { $_.ToString('x2') })
	$untilUtc = (Get-Date).ToUniversalTime().AddMinutes($ApprovalMinutes)
	$until = $untilUtc.ToString('yyyy-MM-dd"T"HH:mm:ss"Z"')
	if (Test-Path -LiteralPath $AnsFile) { Remove-Item -LiteralPath $AnsFile -Force }
	$lines = @(';<cfabort>', '[release]', "id=$id", "action=$what", "from=$ft", "to=$tt", "commit=$tc", "written=$($script:PlanW.Count)", "deleted=$($script:PlanD.Count)",
		"steps=$($script:Steps -join ',')", "requested=$((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd"T"HH:mm:ss"Z"'))", "until=$until")
	[IO.File]::WriteAllText($ReqFile, (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
	# The time to answer comes first (2026-12-27: "within 15 seconds", how soon the window opens, read as the time to approve)
	Write-Host "Waiting for your approval. You have $ApprovalMinutes minutes, until $(Get-ClockTime $until) on this server's clock." -ForegroundColor Cyan
	Write-Host "  The approval window opens by itself in the blog's admin home. If it doesn't, go to $($Url.TrimEnd('/'))/admin/?approveRelease=1"
	Write-Host '  Ctrl+C stops with nothing changed.'
	$answered = $false
	try {
		while ((Get-Date).ToUniversalTime() -lt $untilUtc) {
			$a = Read-Ini $AnsFile
			if ($a['id'] -eq $id) {
				$answered = $true
				if ($a['answer'] -eq 'approved' -and $a['commit'] -eq $tc) { $script:Approver = $a['user']; $script:Rid = $id; $script:Rto = $tt; Write-Host "approved by $($a['user']) at $($a['at'])" -ForegroundColor Green; if ($a['quick'] -eq 'yes') { Clear-QuickMode }; return }
				Stop-Release "cancelled in the blog by $($a['user']); nothing was changed"
			}
			Start-Sleep -Seconds 2
		}
		$answered = $true
		Stop-Release "no answer in $ApprovalMinutes minutes; nothing was changed"
	} finally {
		Remove-Approval
		if (-not $answered) { Write-Host 'STOP: stopped while waiting for approval; nothing was changed' -ForegroundColor Red }
	}
}

function Move-Leftovers([string]$c) {
	# Application.cfc/.cfm files on the site that the release doesn't have (2026-12-20, savewoodcreek.org: an older version's
	# admin\Application.cfc stayed after an upgrade and took over /admin/). Offers to move them to the backups.
	$tree = Get-Tree $c; $names = @{}
	foreach ($k in $tree.Keys) { $names[$k.ToLowerInvariant()] = $true }
	$left = @()
	foreach ($f in @(Get-ChildItem -LiteralPath $Site -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^application\.cf[cm]$' })) {
		$rel = $f.FullName.Substring($Site.TrimEnd('\', '/').Length + 1).Replace('\', '/')
		if (Test-Excluded $rel) { continue }
		if ($rel.ToLowerInvariant() -eq 'org/camden/blog/application.cfm') { continue }   # the old settings folder's guard: harmless, and the blog keeps it
		if (-not $names.ContainsKey($rel.ToLowerInvariant())) { $left += $rel }
	}
	if ($left.Count -eq 0) { return }
	Write-Host "LEFTOVERS: $($left.Count) Application file(s) from an older version are still on the site. Each one takes over its folder:" -ForegroundColor Yellow
	$left | ForEach-Object { Write-Host "  $_" }
	$dest = Join-Path $Backups ('leftovers-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
	if (-not $Yes) { if ((Read-Host "Move them to ${dest}? [y/N]") -ne 'y') { Write-Host 'left where they are'; return } }
	foreach ($rel in $left) {
		$to = Join-Path $dest ($rel.Replace('/', '\'))
		New-Item -ItemType Directory -Force -Path (Split-Path $to) | Out-Null
		try { Move-Item -LiteralPath (Join-Path $Site ($rel.Replace('/', '\'))) -Destination $to } catch { Write-Host "  not moved, in use: $rel" -ForegroundColor Yellow }
	}
	Write-Host "moved to $dest"
}

$script:Rid = ''; $script:Rto = ''; $script:WrittenAt = ''
function Set-ReleaseProgress([string]$phase) {
	# What the approval window follows (config\releaseProgress.ini.cfm, 2026-12-23; ReleaseApproval.cfc progress()): writing, written,
	# reinitialized or reinit-failed, then done or checks-failed. Only after an approval in the blog.
	if (-not $script:Rid) { return }
	$now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd"T"HH:mm:ss"Z"')
	if ($phase -eq 'written') { $script:WrittenAt = $now }
	$lines = @(';<cfabort>', '[release]', "id=$($script:Rid)", "to=$($script:Rto)", "phase=$phase", "at=$now", "writtenat=$($script:WrittenAt)")
	try { [IO.File]::WriteAllText((Join-Path $ConfigDir 'releaseProgress.ini.cfm'), (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false)) } catch { }
}
function Move-Release([string]$ft, [string]$tt, [string]$why) {
	$fc = Get-Release $ft; $tc = Get-Release $tt
	Write-Host "${why}: $ft -> $tt"
	Complete-Locked
	Invoke-Check $fc $tc
	if ($script:Bad -gt 0) { Stop-Release "$($script:Bad) file(s) are not what $ft has. Paste this output to Claude; nothing was changed." }
	if ($why -eq 'apply' -and (Test-Held)) { Stop-Release "updates are on hold in the blog (Blog Updates). Lift the hold at $($Url.TrimEnd('/'))/admin/?approveRelease=1 (or, with the blog down, remove $HoldFile); nothing was changed." }
	$all = @($script:PlanW) + @($script:PlanD)
	if ($all.Count -eq 0) { Write-Host "Nothing to write: the files are already $tt." }
	else {
		if (-not (Test-AsksBlog)) { Confirm-Step "Update $($script:PlanW.Count) file(s) and delete $($script:PlanD.Count)?" }
		Wait-Approval $why $ft $tt $tc
		Set-ReleaseProgress 'writing'
		Save-ErrorsBefore   # the blog's error count now (with a status token), for the post-checks
		New-Backup "before-$tt" $all | Out-Null
		Write-Release $tc
		Write-Host "written: $($script:PlanW.Count)   deleted: $($script:PlanD.Count)"
	}
	Add-Content -LiteralPath (Join-Path $State 'history') -Value ("$tt $tc $((Get-Date).ToUniversalTime().ToString('s'))Z $why from $ft" + $(if ($script:Approver) { " approved by $($script:Approver)" } else { '' }) + $(if ($script:Skipped) { " NO APPROVAL (-NoApproval) by $($script:Skipped)" } else { '' }))
	Set-Content -LiteralPath (Join-Path $State 'current') -Value "$tt $tc"
	Write-Stamp $tt
	Set-ReleaseProgress 'written'
	Move-Leftovers $tc
	$script:Reinit = $false
	if (-not $NoWeb) {
		[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
		Clear-TemplateCache @($script:Changed); Invoke-Reinit
		if ($script:Reinit) { Set-ReleaseProgress 'reinitialized' } else { Set-ReleaseProgress 'reinit-failed' }
		Test-Smoke
		if (Invoke-Postcheck $tt) { Set-ReleaseProgress 'done' }
		else { Set-ReleaseProgress 'checks-failed'; Write-Host 'The post-checks failed: look at the lines above, or go back with  galaxie-release.ps1 rollback' -ForegroundColor Red }
	}
	if ($script:Reinit) { Write-Host "The blog is at $tt." -ForegroundColor Cyan } else { Write-Host "The blog is at $tt. Sign in and open $Url/index.cfm?reinit=1 once." -ForegroundColor Cyan }
}
function Assert-Setup { if (-not (Test-Path -LiteralPath $GitDir)) { Stop-Release 'no Git folder yet: run  galaxie-release.ps1 setup  first' } }
# The release list (2026-12-19, owner chose "Release list only"): galaxieblog.org promotes a release once it has run on its own
# blogs (galaxie-release promote, on that server), by adding it to releases.txt on updates.galaxieblog.org. A customer blog with
# -Channel only takes a listed release; the files still come from GitHub. A line: <tag> <commit> <when promoted, UTC>.
function Get-ChannelList {
	try { $text = (Invoke-WebRequest -Uri $Channel -UseBasicParsing -TimeoutSec 30).Content } catch { Stop-Release "could not read the release list $Channel" }
	if ($text -is [byte[]]) { $text = [Text.Encoding]::UTF8.GetString($text) }
	return @($text -split "`r?`n" | Where-Object { $_ -match '^[A-Za-z0-9._-]+ [0-9a-f]{40}( |$)' })
}
function Assert-Channel([string]$t, [string]$c) {
	if (-not $Channel) { return }
	$listed = ''
	foreach ($l in Get-ChannelList) { $f = $l -split ' '; if ($f[0] -eq $t) { $listed = $f[1] } }
	if (-not $listed) { Stop-Release "$t isn't released to this blog yet (not in $Channel). See  galaxie-release.ps1 latest" }
	if ($listed -ne $c) { Stop-Release "$t is $c here but $listed in ${Channel}: nothing was changed" }
}
function Resolve-Latest {
	if ($script:Tag -ne 'latest') { return }
	if (-not $Channel) { Stop-Release 'latest needs -Channel (the release list)' }
	$list = @(Get-ChannelList)
	if ($list.Count -eq 0) { Stop-Release "the release list $Channel is empty" }
	$script:Tag = ($list[-1] -split ' ')[0]
	Write-Host "latest: $($script:Tag)"
}
function Assert-Tag { if (-not $Tag) { Stop-Release "which release? for example: galaxie-release.ps1 $Command build-20261219a" } }

# ---------- pre-checks (2026-12-22): what broke savewoodcreek.org on 2026-12-20, found before anything is written. -Root is the
# site around the blog (optional), -StatusToken a token with the Site status part (optional). Exit 1 on a STOP.
function Invoke-Precheck([string]$t) {
	$tc = Get-Release $t; $tree = Get-Tree $tc; $cur = Get-Current; $curTree = @{}
	if ($cur) { $curTree = Get-Tree (Get-Release $cur) }
	Read-Excludes @($tc, $(if ($cur) { Get-Release $cur } else { '' }))
	$script:PStops = 0; $script:PWarns = 0
	function PStop([string]$m) { Write-Host "PRECHECK STOP: $m" -ForegroundColor Red; $script:PStops++ }
	function PWarn([string]$m) { Write-Host "PRECHECK WARN: $m" -ForegroundColor Yellow; $script:PWarns++ }
	# Leftovers: Application files the release doesn't have (apply offers to move them; here they're only listed)
	$names = @{}; foreach ($k in $tree.Keys) { $names[$k.ToLowerInvariant()] = $true }
	foreach ($f in @(Get-ChildItem -LiteralPath $Site -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^application\.cf[cm]$' })) {
		$rel = $f.FullName.Substring($Site.Length + 1).Replace('\', '/')
		if ((Test-Excluded $rel) -or $rel.ToLowerInvariant() -eq 'org/camden/blog/application.cfm') { continue }
		if (-not $names.ContainsKey($rel.ToLowerInvariant())) { PWarn "leftover ${rel}: an Application file from an older version takes over its folder (apply offers to move it)" }
	}
	# The site around the blog
	$r = $Root.TrimEnd('\', '/')
	if ($r -and $r -ne $Site) {
		$sep = [IO.Path]::DirectorySeparatorChar
		if (-not ($Site + $sep).StartsWith($r + $sep, [StringComparison]::OrdinalIgnoreCase)) { PWarn "root $r doesn't hold the blog's folder ${Site}: its pages aren't checked" }
		else {
			$rel = $Site.Substring($r.Length + 1).Replace('\', '/'); $relRx = [regex]::Escape($rel)
			$outside = @(Get-ChildItem -LiteralPath $r -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.FullName + $sep).StartsWith($Site + $sep, [StringComparison]::OrdinalIgnoreCase) })
			foreach ($f in @($outside | Where-Object { $_.Name -match '^(application\.cf[cm]|applicationproxyreference\.cfc)$' })) {
				$text = [IO.File]::ReadAllText($f.FullName)
				if ($text -match ('(?i)ApplicationProxyReference|extends\s*=\s*["'']?[^"'' >]*\b' + [regex]::Escape($rel.Replace('/', '.')) + '\.application\b|include[^>]*' + $relRx + '/application\.cf')) {
					PStop "$($f.FullName.Substring($r.Length + 1).Replace('\', '/')) extends or includes the blog's Application file: every page there runs the blog's start-up. Give it its own Application.cfc with its own name."
				}
			}
			$rx = '(?:https?://[^/"'' )]+)?[/"''(=]' + $relRx + '/([A-Za-z0-9_./-]+\.[A-Za-z0-9]{1,5})'
			foreach ($f in @($outside | Where-Object { $_.Extension -match '^\.(cfm|cfc|htm|html|css|js)$' -and $_.Length -lt 2MB })) {
				$page = $f.FullName.Substring($r.Length + 1).Replace('\', '/'); $seen = @{}
				foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), $rx)) {
					$ref = $m.Groups[1].Value
					if ($seen.ContainsKey($ref)) { continue }; $seen[$ref] = $true
					if ($tree.ContainsKey($ref) -or (Test-Excluded $ref)) { continue }
					if ($curTree.ContainsKey($ref)) { PStop "$page uses /$rel/$ref, which $t moves or deletes: change that page first" }
					elseif (-not (Test-Path -LiteralPath (Join-Path $Site (To-Native $ref)))) { PWarn "$page uses /$rel/$ref, which isn't there now either (already a 404; not this release)" }
				}
			}
		}
	}
	# Disk space for the backup and the new files
	try {
		$free = [int64]((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Site)))).AvailableFreeSpace / 1MB)
		if ($free -lt 200) { PStop "only $free MB free where the blog is" } elseif ($free -lt 1024) { PWarn "only $free MB free where the blog is" }
	} catch { }
	# The blog's own report (GET /status, with a token that has the Site status part)
	if ($StatusToken) {
		$u = "$($Url.TrimEnd('/'))/api/v1/index.cfm/status"
		try {
			[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
			$js = Invoke-RestMethod -Uri $u -Headers @{ Authorization = "Bearer $StatusToken" } -TimeoutSec 30
			$n = [int]$js.data.errors.last24Hours
			if ($n -gt 20) { PWarn "$n errors in the last 24 hours: the site may already be broken (see Blog Updates and the error log)" }
			Write-Host "PRECHECK ok: the blog answers; errors in the last 24 hours: $n"
		} catch { PWarn "the blog's status ($u) didn't answer: is the site up, and is the token right?" }
	}
	Write-Host "PRECHECK: stops $($script:PStops), warnings $($script:PWarns)"
	if ($script:PStops -gt 0) { exit 1 }
}

# ---------- multi-site management (2026-12-22, step 3): every Galaxie blog on this server, listed in sites.conf (-SitesConf)
# A block per site:              [savewoodcreek]
#   path        = the blog's folder (-Site)                     C:\inetpub\wwwroot\savewoodcreek.org\blog
#   url         = the blog's address (-Url)                     https://www.savewoodcreek.org/blog
#   root        = the site around the blog, if it has one       C:\inetpub\wwwroot\savewoodcreek.org
#   home        = its release folder (-HomeDir), one per site   C:\galaxie-release-swc
#   channel     = early, live or hold (hold: skipped)           live
#   order       = lower goes first                              30
#   token       = a read-only API token with the Site status part (optional): the pre-checks then read its errors
#   releases    = its release list (-Channel), for a customer blog (optional)
#   cfadminuser = -CfAdminUser, if its ColdFusion Administrator asks for a user name
function Read-Sites {
	if (-not (Test-Path -LiteralPath $SitesConf)) { Stop-Release "no $SitesConf yet: add a blog with  galaxie-release.ps1 sites add <name> <folder> <address> [root folder]" }
	$sites = @(); $s = $null
	foreach ($l in [IO.File]::ReadAllLines($SitesConf)) {
		$l = $l.Trim()
		if (-not $l -or $l -match '^[#;]') { continue }
		if ($l -match '^\[([^\]]+)\]$') { if ($s) { $sites += $s }; $s = [ordered]@{ name = $Matches[1]; path = ''; url = ''; root = ''; home = ''; channel = 'live'; order = 50; token = ''; releases = ''; cfadminuser = ''; remote = 'off' }; continue }
		if ($s -and $l -match '^([A-Za-z]+)\s*=\s*(.*?)\s*(\s#.*)?$') { $k = $Matches[1].ToLowerInvariant(); if ($s.Contains($k)) { $s[$k] = $Matches[2] } }
	}
	if ($s) { $sites += $s }
	foreach ($x in $sites) { if (-not $x.home) { $x.home = Join-Path (Join-Path (Split-Path $SitesConf) 'sites') $x.name }; $x.order = [int]$x.order; if ($x.remote -notin @('check', 'apply')) { $x.remote = 'off' } }
	# -SiteName: only that blog (sites check, apply and rollback for one blog)
	if ($SiteName) { $sites = @($sites | Where-Object { $_.name -eq $SiteName }); if ($sites.Count -eq 0) { Stop-Release "there's no blog called $SiteName in $SitesConf" } }
	return @($sites | Sort-Object { $_.order }, { $_.name })
}
function Invoke-ForSite($x, [string[]]$what) {
	# Runs this script for one site, in a PowerShell of its own, and returns its output (also shown)
	$exe = (Get-Process -Id $PID).Path
	$a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath) + $what + @('-Site', $x.path, '-Url', $x.url, '-HomeDir', $x.home, '-Remote', $Remote, '-SitesConf', $SitesConf, '-Signers', $Signers)
	if ($x.root) { $a += @('-Root', $x.root) }; if ($x.token) { $a += @('-StatusToken', $x.token) }
	if ($x.releases) { $a += @('-Channel', $x.releases) }; if ($x.cfadminuser) { $a += @('-CfAdminUser', $x.cfadminuser) }
	if ($NoWeb) { $a += '-NoWeb' }
	$lines = New-Object Collections.Generic.List[string]
	& $exe @a 2>&1 | ForEach-Object {   # shown as it comes (an apply may wait for approval)
		$l = "$_"
		if ($script:HideOk -and $l -like 'OK to apply*') { $l = 'NOT OK to apply: the files are fine, but the pre-checks above said STOP' }
		Write-Host $l; $lines.Add($l)
	}
	$script:ChildExit = $LASTEXITCODE
	return $lines.ToArray()   # callers wrap it in @( ): no leading comma, or it would be an array inside an array
}
# ---------- after an update (2026-12-22, multi-site management): the blog reinitializes itself, then the post-checks
function Invoke-Reinit {
	# Opens ?reinit=1 with a one-time key the blog reads from config\reinitKey.ini.cfm (Application.cfc reinitKeyMatches)
	$f = Join-Path $ConfigDir 'reinitKey.ini.cfm'
	$script:Reinit = $false
	if (-not (Test-Path -LiteralPath $ConfigDir -PathType Container)) { Write-Host "reinit: no config folder in $Site. Sign in and open $($Url.TrimEnd('/'))/index.cfm?reinit=1 once."; return }
	$bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
	$key = -join ($bytes | ForEach-Object { $_.ToString('x2') })
	try { [IO.File]::WriteAllText($f, ";<cfabort>`r`n[default]`r`nkey=$key`r`n") } catch { Write-Host "reinit: couldn't write $f ($($_.Exception.Message)). Sign in and open $($Url.TrimEnd('/'))/index.cfm?reinit=1 once."; return }
	try { Invoke-WebRequest -Uri "$($Url.TrimEnd('/'))/index.cfm?reinit=1&reinitKey=$key" -UseBasicParsing -TimeoutSec 300 | Out-Null } catch { }
	if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force; $script:Reinit = $false; Write-Host "reinit: the blog didn't take the key (a release before 5.35 doesn't know it). Sign in and open $($Url.TrimEnd('/'))/index.cfm?reinit=1 once."; return }
	# 2026-12-23 (savewoodcreek): when the release starts a new application (a new application name), the keyed reinit is its first
	# request, and build-20261223a and older then keep this request's address, query string and all, as the site's address: every
	# page answers 503. A second reinit reads it from galaxie.ini.cfm and puts it right.
	$code = 0
	try { $code = [int](Invoke-WebRequest -Uri "$($Url.TrimEnd('/'))/index.cfm" -UseBasicParsing -TimeoutSec 300).StatusCode } catch { if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode } }
	if ($code -ge 500 -or $code -eq 0) {
		Write-Host "reinit: the home page answered $code after the restart, so the blog is restarted once more"
		$bytes = New-Object byte[] 24; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
		$key = -join ($bytes | ForEach-Object { $_.ToString('x2') })
		try { [IO.File]::WriteAllText($f, ";<cfabort>`r`n[default]`r`nkey=$key`r`n") } catch { }
		try { Invoke-WebRequest -Uri "$($Url.TrimEnd('/'))/index.cfm?reinit=1&reinitKey=$key" -UseBasicParsing -TimeoutSec 300 | Out-Null } catch { }
		if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }
	}
	$script:Reinit = $true; Write-Host 'reinit: done'
}
function Get-Status {
	# The blog's own report, GET /status, with a token that has the Site status part; $null without a token or an answer
	if (-not $StatusToken) { return $null }
	try { return (Invoke-RestMethod -Uri "$($Url.TrimEnd('/'))/api/v1/index.cfm/status" -Headers @{ Authorization = "Bearer $StatusToken" } -TimeoutSec 30) } catch { return $null }
}
function Save-ErrorsBefore {
	$f = Join-Path $State 'errors-before'
	$js = Get-Status
	if ($js) { Set-Content -LiteralPath $f -Value ([int]$js.data.errors.last24Hours) } elseif (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }
}
$ErrorPage = 'An unexpected error occurred'   # the blog's error page (Application.cfc onError) answers 200
function Get-Page([string]$u) {
	# @{ code; ms; text } for one address (a page that answers with an error still gives its code). A 5xx is asked again twice,
	# 5 seconds apart, before it counts: on the first start after a build that adds an ORM column, two blogs sharing a database
	# can both try the same alter table, and one request gets a 503 while the next one works (2026-12-22).
	for ($try = 1; $try -le 3; $try++) {
		$sw = [Diagnostics.Stopwatch]::StartNew()
		try { $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 60; $page = @{ code = [int]$r.StatusCode; ms = $sw.ElapsedMilliseconds; text = [string]$r.Content } }
		catch { $c = 0; try { $c = [int]$_.Exception.Response.StatusCode } catch {}; $page = @{ code = $c; ms = $sw.ElapsedMilliseconds; text = '' } }
		if ($page.code -lt 500 -or $try -eq 3) { return $page }
		Start-Sleep -Seconds 5
	}
}
function Invoke-Postcheck([string]$t) {
	# The blog really works after an update. POSTCHECK lines; returns $true when nothing failed
	[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
	$script:PFails = 0; $script:PWarns = 0
	function PFail([string]$m) { Write-Host "POSTCHECK FAIL: $m" -ForegroundColor Red; $script:PFails++ }
	function PWarn2([string]$m) { Write-Host "POSTCHECK WARN: $m" -ForegroundColor Yellow; $script:PWarns++ }
	$homeUrl = "$($Url.TrimEnd('/'))/"
	Get-Page $homeUrl | Out-Null   # the first page after a reinit builds the caches: not timed
	$p = Get-Page $homeUrl
	if ($p.code -ne 200) { PFail "the home page answers $($p.code)" }
	elseif ($p.text -match 'This site is being updated|This site is not available right now') { PFail 'the home page shows the being updated or not available page' }
	elseif ($p.text -match $ErrorPage) { PFail "the home page shows the blog's error page ($([regex]::Match($p.text, 'Error [0-9A-F]{6}').Value))" }
	else {
		if ($p.ms -gt 3000) { PFail "the home page took $($p.ms) ms (more than 3 seconds)" } else { Write-Host "POSTCHECK ok: home page $($p.ms) ms" }
		$msFile = Join-Path $State 'home-ms'
		if (Test-Path -LiteralPath $msFile) { $last = [int](Get-Content -LiteralPath $msFile -TotalCount 1); if ($p.ms -gt ($last * 1.5) -and $p.ms -gt 300) { PWarn2 "the home page took $($p.ms) ms, more than 1.5 times the last post-check's $last ms" } }
		Set-Content -LiteralPath $msFile -Value $p.ms
	}
	$rss = Get-Page "$($Url.TrimEnd('/'))/rss.cfm"
	if ($rss.code -ne 200) { PFail "the RSS feed answers $($rss.code)" }
	else {
		$m = [regex]::Match($rss.text, '(?s)<item>.*?<link>([^<]+)</link>')
		if ($m.Success) {
			$pp = Get-Page $m.Groups[1].Value.Trim()
			if ($pp.code -ne 200) { PFail "the newest post ($($m.Groups[1].Value.Trim())) answers $($pp.code)" }
			elseif ($pp.text -match $ErrorPage) { PFail "the newest post ($($m.Groups[1].Value.Trim())) shows the blog's error page" }
			else { Write-Host 'POSTCHECK ok: the newest post answers 200' }
		}
	}
	$pa = Get-Page "$($Url.TrimEnd('/'))/admin/"
	if ($pa.code -ne 200) { PFail "the admin sign-in page answers $($pa.code)" }
	elseif ($pa.text -match $ErrorPage) { PFail "the admin sign-in page shows the blog's error page" }
	else { Write-Host 'POSTCHECK ok: the admin sign-in page answers 200' }
	# The site around the blog: its front page, and every script and stylesheet it loads from the same site
	$r = $Root.TrimEnd('\', '/'); $sep = [IO.Path]::DirectorySeparatorChar
	if ($r -and $r -ne $Site -and ($Site + $sep).StartsWith($r + $sep, [StringComparison]::OrdinalIgnoreCase)) {
		$rel = $Site.Substring($r.Length + 1).Replace('\', '/')
		$rootUrl = $Url.TrimEnd('/'); if ($rootUrl.EndsWith('/' + $rel, [StringComparison]::OrdinalIgnoreCase)) { $rootUrl = $rootUrl.Substring(0, $rootUrl.Length - $rel.Length - 1) }
		$hostUrl = [regex]::Match($rootUrl, '^https?://[^/]+').Value
		$front = Get-Page "$rootUrl/"
		if ($front.code -ne 200) { PFail "the site's front page ($rootUrl/) answers $($front.code)" }
		else {
			$refs = @([regex]::Matches($front.text, '(?i)<script[^>]+src=["'']([^"'']+)') | ForEach-Object { $_.Groups[1].Value })
			$refs += @([regex]::Matches($front.text, '(?i)<link[^>]*rel=["'']?stylesheet[^>]*>') | ForEach-Object { [regex]::Match($_.Value, '(?i)href=["'']([^"'']+)').Groups[1].Value } | Where-Object { $_ })
			$n = 0; $f0 = $script:PFails
			foreach ($ref in @($refs | Select-Object -Unique | Select-Object -First 60)) {
				if ($ref.StartsWith('//')) { $ref = $hostUrl.Split(':')[0] + ':' + $ref } elseif ($ref.StartsWith('/')) { $ref = $hostUrl + $ref } elseif ($ref -notmatch '^https?://') { $ref = "$rootUrl/$ref" }
				if (-not $ref.StartsWith($hostUrl + '/', [StringComparison]::OrdinalIgnoreCase)) { continue }   # another site's file: not ours to check
				$n++; $c = (Get-Page $ref).code
				if ($c -ne 200) { PFail "the site's front page loads $($ref.Substring($hostUrl.Length)), which answers $c" }
			}
			if ($script:PFails -eq $f0) { Write-Host "POSTCHECK ok: the site's front page answers 200 ($n of its scripts and stylesheets checked)" }
		}
	}
	# The blog's own report: the new build, and no new errors
	if ($StatusToken) {
		$js = Get-Status
		if (-not $js) { PFail "the blog's status ($($Url.TrimEnd('/'))/api/v1/index.cfm/status) doesn't answer" }
		else {
			$b = [string]$js.data.build.package
			if ($t -match '^build-' -and $b -ne $t) { PFail "the blog reports build $(if ($b) { $b } else { 'none' }), not $t" } else { Write-Host "POSTCHECK ok: the blog reports $(if ($b) { $b } else { 'its build' })" }
			$f = Join-Path $State 'errors-before'
			if (Test-Path -LiteralPath $f) {
				$before = [int](Get-Content -LiteralPath $f -TotalCount 1); $now = [int]$js.data.errors.last24Hours
				if ($now -gt $before) { PFail "$($now - $before) new error(s) since the update: $([string]$js.data.errors.latest.message)" }
			}
		}
	}
	Write-Host "POSTCHECK: fails $($script:PFails), warnings $($script:PWarns)"
	return ($script:PFails -eq 0)
}
function Start-SitesApply([string]$t) {
	# apply on every blog in order; stops at the first problem, and rolls back a blog whose post-checks fail
	$all = @(Read-Sites); $go = @($all | Where-Object { $_.channel -ne 'hold' })
	if ($go.Count -eq 0) { Stop-Release "every blog in $SitesConf is on hold" }
	Write-Host "sites apply $t, in this order: $(($go | ForEach-Object { $_.name }) -join ', ')"
	Write-Host 'Each blog still asks for approval in its admin when it has releaseUpdater=yes. A blog whose post-checks fail is rolled back'
	Write-Host 'at once and the run stops there. Leftover Application files are moved to that blog''s backups.'
	Confirm-Step 'Go?'
	if (-not $NoWeb -and -not $env:GALAXIE_CFADMIN_PASSWORD) {
		$secure = Read-Host 'ColdFusion Administrator password, asked once for every blog, to clear the template cache (Enter to skip)' -AsSecureString
		$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
		$env:GALAXIE_CFADMIN_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr); [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
		if (-not $env:GALAXIE_CFADMIN_PASSWORD) { $env:GALAXIE_CFADMIN_PASSWORD = '-' }   # skipped: the blogs don't ask again
	}
	$summary = @(); $stopped = $false
	try {
		foreach ($x in $all) {
			Write-Host ''; Write-Host "==== $($x.name) ($($x.url))" -ForegroundColor Cyan
			if ($x.channel -eq 'hold') { Write-Host 'on hold (channel = hold): skipped'; $summary += "$($x.name): on hold, skipped"; continue }
			$out = @(Invoke-ForSite $x @('precheck', $t))
			if (@($out | Where-Object { $_ -match '^PRECHECK STOP' }).Count -gt 0) { $summary += "$($x.name): STOP before the update (pre-checks); nothing changed"; $stopped = $true; break }
			$out = @(Invoke-ForSite $x @('apply', $t, '-Yes'))
			$stop = @($out | Where-Object { $_ -match '^STOP' })
			if ($script:ChildExit -ne 0 -or $stop.Count -gt 0) { $summary += "$($x.name): STOP, not updated: $(if ($stop.Count) { $stop[0].Substring(6) } else { "exit $($script:ChildExit)" })"; $stopped = $true; break }
			$fails = @($out | Where-Object { $_ -match '^POSTCHECK FAIL' }).Count
			if ($fails -gt 0) {
				Write-Host "The post-checks failed: rolling $($x.name) back" -ForegroundColor Red
				$env:GALAXIE_AUTO_REASON = 'sites apply, after the post-checks failed'
				try { Invoke-ForSite $x @('rollback', '-Yes', '-NoApproval') | Out-Null } finally { Remove-Item Env:\GALAXIE_AUTO_REASON -ErrorAction SilentlyContinue }
				$summary += "$($x.name): FAILED the post-checks and was rolled back ($fails failure(s))"; $stopped = $true; break
			}
			$res = if (@($out | Where-Object { $_ -match '^Already at' }).Count) { "already at $t" } else { "updated to $t" }
			$w = @($out | Where-Object { $_ -match '^POSTCHECK WARN' }).Count
			$summary += "$($x.name): $res$(if ($w) { ", with $w warning(s)" })"
		}
	} finally { Remove-Item Env:\GALAXIE_CFADMIN_PASSWORD -ErrorAction SilentlyContinue }
	Write-Host ''; Write-Host "==== Summary for $t" -ForegroundColor Cyan; $summary | ForEach-Object { Write-Host "  $_" }
	if ($stopped) { Write-Host $(if ($SiteName) { 'Stopped.' } else { "Stopped: the blogs after it weren't touched." }) -ForegroundColor Red; exit 1 }
	Write-Host 'Every blog is done.' -ForegroundColor Green
}
function Start-SitesRollback {
	# One blog (-SiteName) back to the release before its current one, with the post-checks
	foreach ($x in Read-Sites) {
		Write-Host "==== $($x.name) ($($x.url)): rollback" -ForegroundColor Cyan
		$out = @(Invoke-ForSite $x @('rollback', '-Yes'))
		if ($script:ChildExit -ne 0 -or @($out | Where-Object { $_ -match '^STOP' }).Count -gt 0) { Write-Host "==== $($x.name): STOP, not rolled back" -ForegroundColor Red; exit 1 }
		$fails = @($out | Where-Object { $_ -match '^POSTCHECK FAIL' }).Count
		if ($fails -gt 0) { Write-Host "==== $($x.name): rolled back, but the post-checks failed ($fails): look at the lines above" -ForegroundColor Red; exit 1 }
		Write-Host "==== $($x.name): rolled back" -ForegroundColor Green
	}
}

# ---------- remote jobs (2026-12-22, multi-site management: plan "Managing every server from one place"). Every minute, from a
# scheduled task that runs as the account that ran agent-setup (tools/release/README.md, Remote jobs). The agent tells the blog with
# the Sites window which blogs this server has (names, addresses, releases and what remote jobs may do: never their folders), asks
# for jobs with this server's agent token, and runs one job a minute with the local commands. A job only names an action (check,
# apply, rollback), a blog and a tag. This server decides what it lets a job do (remote = off, check or apply for each blog in
# sites.conf), applies only a tag signed with a key in -Signers, and on a live blog only one on the promoted list (-AgentReleases).
# The agent's token and the ColdFusion Administrator password are kept in agent.xml, encrypted by Windows (DPAPI) for that account
# on this computer only. Every job and its output go in agent-jobs\.
function Get-AgentFile { return (Join-Path $HomeDir 'agent.xml') }
function To-Plain($secure) {
	if (-not $secure) { return '' }
	$b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
	try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function Set-Agent {
	if ($AgentUrl -notmatch '^https?://') { Stop-Release 'agent-setup -AgentUrl <the address of the blog with the Sites window, eg https://galaxieblog.org>' }
	$tok = Read-Host 'This server''s agent token (from the Sites window)' -AsSecureString
	if ((To-Plain $tok) -notmatch '^gxa_[a-f0-9]{56}$') { Stop-Release 'that is not an agent token (gxa_ and 56 letters and digits)' }
	$cf = Read-Host 'ColdFusion Administrator password, to clear the template cache after an update (Enter to skip)' -AsSecureString
	New-Item -ItemType Directory -Force -Path $HomeDir | Out-Null
	[pscustomobject]@{ url = $AgentUrl.TrimEnd('/'); token = $tok; cfadmin = $cf; user = "$env:USERDOMAIN\$env:USERNAME" } | Export-Clixml -LiteralPath (Get-AgentFile)
	Write-Host "Kept in $(Get-AgentFile), readable only by $env:USERDOMAIN\$env:USERNAME on this computer."
	Write-Host 'Next, the scheduled task (as this same account):'
	# The task's command carries every setting given here that isn't the default, so the task finds the same folders
	$more = ''
	foreach ($k in @('HomeDir', 'SitesConf', 'Remote', 'Signers', 'AgentReleases')) { if ($script:Bound.ContainsKey($k)) { $v = "$((Get-Variable $k).Value)"; if ($v -match '\s') { $v = '\"' + $v + '\"' }; $more += " -$k $v" } }
	$tr = "powershell -NoProfile -ExecutionPolicy Bypass -File $(if ($PSCommandPath -match '\s') { '\"' + $PSCommandPath + '\"' } else { $PSCommandPath }) agent$more"
	Write-Host 'Paste it in a Command Prompt (cmd), not in PowerShell, which reads the \" in it differently:'
	Write-Host "  schtasks /Create /TN ""Galaxie agent"" /SC MINUTE /MO 1 /RU $env:USERDOMAIN\$env:USERNAME /RP * /TR ""$tr"""
	if ($tr.Length -gt 261) { Write-Host "  The task's command is $($tr.Length) characters and schtasks takes at most 261: make the task in Task Scheduler instead (Action: Start a program, powershell, with the arguments after powershell above, without the \ before each quote)." -ForegroundColor Yellow }
}
function Invoke-AgentCall([hashtable]$a, [string]$op, [hashtable]$body) {
	$u = "$($a.url)/api/sitesAgent.cfm?op=$op"
	$h = @{ Authorization = "Bearer $($a.tokenText)" }
	[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
	if ($body) { $r = Invoke-WebRequest -Uri $u -Method Post -Headers $h -Body $body -UseBasicParsing -TimeoutSec 60 }
	else { $r = Invoke-WebRequest -Uri $u -Headers $h -UseBasicParsing -TimeoutSec 60 }
	return "$($r.Content)".Trim()
}
function Invoke-Job($x, [string]$action, [string]$t) {
	# Returns 0 done, 3 refused here, anything else failed; the output goes to the host (the agent captures it)
	if ($action -eq 'check' -or $action -eq 'apply') { if ($t -notmatch '^[A-Za-z0-9._-]+$') { Write-Host "REFUSED: $action needs a tag"; return 3 } }
	if ($x.remote -eq 'off') { Write-Host "REFUSED: remote jobs are off for $($x.name) (remote = off in $SitesConf)"; return 3 }
	if ($x.remote -eq 'check' -and $action -ne 'check') { Write-Host "REFUSED: remote jobs may only check $($x.name) (remote = check in $SitesConf)"; return 3 }
	if ($x.channel -eq 'hold' -and $action -ne 'check') { Write-Host "REFUSED: $($x.name) is on hold (channel = hold)"; return 3 }
	if ($action -eq 'apply' -and $x.channel -eq 'live' -and $AgentReleases) {
		try { $u = [Uri]$AgentReleases; $list = if ($u.IsFile) { [IO.File]::ReadAllText($u.LocalPath) } else { (Invoke-WebRequest -Uri $AgentReleases -UseBasicParsing -TimeoutSec 30).Content } } catch { Write-Host "STOP: could not read the promoted builds $AgentReleases"; return 1 }
		if (-not (@("$list" -split "`n" | Where-Object { ($_.Trim() -split '\s+')[0] -eq $t }).Count)) { Write-Host "REFUSED: $t isn't promoted yet ($AgentReleases), and $($x.name) is a live blog"; return 3 }
	}
	$exe = (Get-Process -Id $PID).Path
	$a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, 'sites')
	switch ($action) {
		'check' { $a += @('check', $t) }
		'apply' { $a += @('apply', $t, '-Yes') }
		'rollback' { $a += @('rollback') }
		default { Write-Host 'REFUSED: a job here is check, apply or rollback (promote runs only on the Linux server of galaxieblog.org)'; return 3 }
	}
	$a += @('-SiteName', $x.name, '-SitesConf', $SitesConf, '-Remote', $Remote, '-Signers', $Signers, '-HomeDir', $HomeDir)
	if ($NoWeb) { $a += '-NoWeb' }
	& $exe @a 2>&1 | ForEach-Object { Write-Host "$_" }
	return $LASTEXITCODE
}
function Start-Agent {
	$f = Get-AgentFile
	if (-not (Test-Path -LiteralPath $f)) { Stop-Release "no $f yet: run  galaxie-release.ps1 agent-setup -AgentUrl <the blog with the Sites window>  as the account the scheduled task runs as" }
	$saved = Import-Clixml -LiteralPath $f
	$a = @{ url = $saved.url; tokenText = (To-Plain $saved.token) }
	if (-not $a.tokenText) { Stop-Release "$f can't be read by $env:USERDOMAIN\$env:USERNAME (it was made by $($saved.user)): run agent-setup again as the task's account" }
	# One run at a time: a job can take longer than a minute (an approval in the blog waits up to 15 minutes)
	$mutex = New-Object Threading.Mutex($false, 'Global\GalaxieReleaseAgent')
	if (-not $mutex.WaitOne(0)) { Write-Host 'agent: the last run is still going'; return }
	try {
		$sites = @(Read-Sites)
		$report = ($sites | ForEach-Object {
			$cf = Join-Path (Join-Path $_.home 'state') 'current'
			$cur = if (Test-Path -LiteralPath $cf) { ((Get-Content -LiteralPath $cf -TotalCount 1) -split ' ')[0] } else { '' }
			"$($_.name)|$($_.url)|$($_.channel)|$($_.order)|$cur|$($_.remote)"
		}) -join "`n"
		try { Invoke-AgentCall $a 'hello' @{ sites = $report } | Out-Null } catch { Write-Host "agent: $($a.url) didn't take the report (is the token right, and sitesPage=yes there?): $($_.Exception.Message)"; exit 1 }
		$jobs = Invoke-AgentCall $a 'jobs' $null
		if (-not $jobs) { return }
		$f5 = ($jobs -split "`n")[0].Trim() -split "`t"
		if ($f5[0] -ne 'job' -or $f5[1] -notmatch '^[a-z0-9]+$') { return }
		$id = $f5[1]; $name = $f5[2]; $action = $f5[3]; $t = if ($f5.Count -gt 4) { $f5[4] } else { '' }
		if ((Invoke-AgentCall $a 'start' @{ id = $id }) -ne 'ok') { return }
		$dir = Join-Path $HomeDir 'agent-jobs'; New-Item -ItemType Directory -Force -Path $dir | Out-Null
		$log = Join-Path $dir ("$((Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss'))-$id-$action-$name.txt")
		Write-Host "agent: job $id, $action $name $t"
		$x = @($sites | Where-Object { $_.name -eq $name })
		$env:GALAXIE_AGENT_JOB = '1'
		$pw = To-Plain $saved.cfadmin; $env:GALAXIE_CFADMIN_PASSWORD = $(if ($pw) { $pw } else { '-' })
		try {
			$rc = 1
			$text = & {
				"Job $id from $($a.url) at $((Get-Date).ToUniversalTime().ToString('s'))Z: $action $name $t"
				if ($x.Count -eq 0) { "REFUSED: there's no blog called $name in $SitesConf"; $script:JobRc = 3 }
				else { $script:JobRc = Invoke-Job $x[0] $action $t }
			} 6>&1 | ForEach-Object { "$_" }
			$rc = @($script:JobRc)[-1]; if ($rc -isnot [int]) { $rc = [int]"$rc" }
			$text = @($text) + "(exit $rc)"
			Set-Content -LiteralPath $log -Value $text
		} finally { Remove-Item Env:\GALAXIE_AGENT_JOB, Env:\GALAXIE_CFADMIN_PASSWORD -ErrorAction SilentlyContinue }
		Write-Host "agent: job $id finished with $rc ($log)"
		$all = [IO.File]::ReadAllText($log); if ($all.Length -gt 20000) { $all = $all.Substring($all.Length - 20000) }
		try { Invoke-AgentCall $a 'result' @{ id = $id; rc = "$rc"; output = $all } | Out-Null } catch { Write-Host "agent: the result of job $id couldn't be sent; it's in $log" }
	} finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}

function Show-Sites {
	'{0,-5} {1,-18} {2,-7} {3,-22} {4}' -f 'order', 'site', 'channel', 'release', 'address' | Write-Host
	foreach ($x in Read-Sites) {
		$f = Join-Path (Join-Path $x.home 'state') 'current'
		$cur = if (Test-Path -LiteralPath $f) { ((Get-Content -LiteralPath $f -TotalCount 1) -split ' ')[0] } else { '(not adopted)' }
		'{0,-5} {1,-18} {2,-7} {3,-22} {4}' -f $x.order, $x.name, $x.channel, $cur, $x.url | Write-Host
	}
}
function Test-Sites([string]$t) {
	# The pre-checks and check on every site, in order; changes nothing
	$summary = @(); $worst = 0
	foreach ($x in Read-Sites) {
		Write-Host ''; Write-Host "==== $($x.name) ($($x.url))" -ForegroundColor Cyan
		if ($x.channel -eq 'hold') { Write-Host 'on hold (channel = hold): skipped'; $summary += "$($x.name): on hold, skipped"; continue }
		$out = @(Invoke-ForSite $x @('precheck', $t))
		$script:HideOk = (@($out | Where-Object { $_ -match '^PRECHECK STOP' }).Count -gt 0)
		try { $out += @(Invoke-ForSite $x @('check', $t)) } finally { $script:HideOk = $false }
		$stops = @($out | Where-Object { $_ -match '^(PRECHECK )?STOP' }).Count; $warns = @($out | Where-Object { $_ -match '^PRECHECK WARN' }).Count
		if ($stops -gt 0) { $summary += "$($x.name): STOP ($stops)"; $worst = 1 } elseif ($warns -gt 0) { $summary += "$($x.name): OK, with $warns warning(s)" } else { $summary += "$($x.name): OK" }
	}
	Write-Host ''; Write-Host "==== Summary for $t" -ForegroundColor Cyan; $summary | ForEach-Object { Write-Host "  $_" }
	if ($worst -eq 0) { Write-Host 'Every site is OK to apply.' -ForegroundColor Green }
	else { Write-Host 'STOP: fix the sites marked STOP first (paste this output to Claude). Nothing was changed.' -ForegroundColor Red; exit 1 }
}
function Add-Site([string]$n, [string]$p, [string]$u, [string]$r) {
	if ($n -notmatch '^[A-Za-z0-9_-]+$') { Stop-Release "a site's name is letters, digits, - and _ (eg savewoodcreek)" }
	if (-not (Test-Path -LiteralPath $p -PathType Container)) { Stop-Release "no folder $p" }
	$last = 0
	if (Test-Path -LiteralPath $SitesConf) {
		$all = @(Read-Sites)
		if (@($all | Where-Object { $_.name -eq $n }).Count -gt 0) { Stop-Release "$n is already in $SitesConf" }
		if ($all.Count -gt 0) { $last = $all[-1].order }
	} else {
		New-Item -ItemType Directory -Force -Path (Split-Path $SitesConf) | Out-Null
		Set-Content -LiteralPath $SitesConf -Value '# Galaxie blogs on this server, for  galaxie-release.ps1 sites ...  (tools/release/README.md, multi-site management)'
	}
	$h = Join-Path (Join-Path (Split-Path $SitesConf) 'sites') $n
	$block = @('', "[$n]", "path    = $p", "url     = $u") + $(if ($r) { @("root    = $r") } else { @() }) + @("home    = $h", 'channel = live', "order   = $($last + 10)")
	Add-Content -LiteralPath $SitesConf -Value $block
	Write-Host "Added $n to ${SitesConf}:"; $block | Select-Object -Skip 1 | ForEach-Object { Write-Host "  $_" }
	Write-Host "Its release folder is $h. To use an existing one (eg C:\galaxie-release for the first blog), change home there."
	if (-not (Test-Path -LiteralPath (Join-Path $h 'galaxie.git'))) { Invoke-ForSite ([ordered]@{ path = $p; url = $u; home = $h; root = $r; token = ''; releases = ''; cfadminuser = '' }) @('setup') | Out-Null }
	Write-Host 'Next:  galaxie-release.ps1 sites check <tag>   (adopt it first if it says no release is recorded:'
	Write-Host "       galaxie-release.ps1 adopt <the tag that matches it> -Site '$p' -Url '$u' -HomeDir '$h')"
}

switch ($Command) {
	'setup' {
		if (Test-Path -LiteralPath $GitDir) { Write-Host "Already set up: $GitDir"; break }
		$sep = [IO.Path]::DirectorySeparatorChar
		if (([IO.Path]::GetFullPath($HomeDir) + $sep).StartsWith([IO.Path]::GetFullPath($Site) + $sep, [StringComparison]::OrdinalIgnoreCase)) { Stop-Release '-HomeDir must be outside the website folder' }
		New-Item -ItemType Directory -Force -Path $State, $Backups | Out-Null
		$out = & git init -q --bare $GitDir 2>&1
		if ($LASTEXITCODE -ne 0) { Stop-Release "git init failed: $out (is Git for Windows installed?)" }
		Write-Host "Set up $GitDir (releases from $Remote). Next: galaxie-release.ps1 adopt <the tag that matches this blog>"
	}
	'verify' { Assert-Setup; Assert-Tag; $c = Get-Release $Tag; Invoke-Verify $Tag $c }
	'finish' { Assert-Setup; if (-not (Test-Path -LiteralPath (Join-Path $State 'locked'))) { Write-Host 'Nothing left: no file was in use.' } else { Complete-Locked } }
	'adopt' {
		Assert-Setup; Assert-Tag; $c = Get-Release $Tag; Invoke-Verify $Tag $c
		$repaired = @()
		if ($script:VerifyBad -gt 0 -and -not $Repair) { Stop-Release "the blog's files are not exactly $Tag. Paste the output to Claude; nothing was recorded." }
		if ($script:VerifyBad -gt 0) {
			Confirm-Step "Write $Tag's version of these $($script:VerifyBad) file(s), after a backup?"
			$repaired = @($script:BadPaths)
			New-Backup "before-repair-$Tag" $repaired | Out-Null
			$script:PlanW = $repaired; $script:PlanD = @(); Write-Release $c
			Write-Host "repaired: $($repaired.Count)"
			Invoke-Verify $Tag $c | Out-Null
			if ($script:VerifyBad -gt 0) { Stop-Release "$($script:VerifyBad) file(s) still differ after the repair (see the newest verify list in $Backups)" }
		}
		Add-Content -LiteralPath (Join-Path $State 'history') -Value "$Tag $c $((Get-Date).ToUniversalTime().ToString('s'))Z adopted"
		Set-Content -LiteralPath (Join-Path $State 'current') -Value "$Tag $c"
		Write-Stamp $Tag
		Write-Host "Recorded: this blog is at $Tag. From now on:  galaxie-release.ps1 check <next tag>" -ForegroundColor Cyan
		Move-Leftovers $c
		if ($repaired.Count -gt 0) { Finish-Web $repaired; Write-Host "Sign in and open $Url/index.cfm?reinit=1 once." }
	}
	'check' {
		Assert-Setup; Assert-Tag; Resolve-Latest; $cur = Get-Current; if (-not $cur) { Stop-Release 'no release recorded yet: run  galaxie-release.ps1 adopt <tag>' }
		$fc = Get-Release $cur; $tc = Get-Release $Tag; Assert-Channel $Tag $tc
		Write-Host "The blog is at $cur. Checking an update to $Tag (changes nothing)"
		Invoke-Check $fc $tc
		if (Test-Held) { Write-Host "NOTE: updates are on hold in the blog; apply refuses until the hold is lifted at $($Url.TrimEnd('/'))/admin/?approveRelease=1" }
		if ($script:Bad -gt 0) { Write-Host 'STOP: paste this output to Claude' -ForegroundColor Red } else { Write-Host "OK to apply:  galaxie-release.ps1 apply $Tag" -ForegroundColor Green }
	}
	'apply' {
		Assert-Setup; Assert-Tag; Resolve-Latest; $cur = Get-Current; if (-not $cur) { Stop-Release 'no release recorded yet: run  galaxie-release.ps1 adopt <tag>' }
		if ($cur -eq $Tag) { Write-Host "Already at $Tag."; break }
		Assert-Channel $Tag (Get-Release $Tag); Assert-Signed $Tag
		Move-Release $cur $Tag 'apply'
	}
	'rollback' {
		Assert-Setup; $cur = Get-Current; if (-not $cur) { Stop-Release 'no release recorded yet' }
		$prev = ''
		foreach ($l in Get-Content -LiteralPath (Join-Path $State 'history')) { $t = ($l -split ' ')[0]; if ($t -ne $cur -and $t -ne 'quick' -and $t -ne 'promote') { $prev = $t } }   # quick-mode and promote lines aren't releases
		if ($Tag) { $prev = $Tag }
		if (-not $prev) { Stop-Release "there is no release before $cur in the history" }
		Move-Release $cur $prev 'rollback'
	}
	'status' {
		$cur = Get-Current
		Write-Host "Blog: $Site ($Url)"; Write-Host "Release: $(if ($cur) { $cur } else { 'none recorded' })"
		if (Test-Held) { Write-Host 'Updates: on hold in the blog' }
		$h = Join-Path $State 'history'
		if (Test-Path -LiteralPath $h) { Write-Host 'History (newest last):'; Get-Content -LiteralPath $h -Tail 10 | ForEach-Object { Write-Host "  $_" } }
	}
	'latest' {
		if (-not $Channel) { Stop-Release 'no -Channel (release list): this blog may take any tag' }
		$list = @(Get-ChannelList)
		Write-Host "Releases this blog may take ($Channel), newest last:"; $list | ForEach-Object { Write-Host "  $_" }
		Write-Host "This blog is at: $(Get-Current)"
	}
	'quick' {
		# Quick mode (owner, 2026-12-19: "we probably can turn quick approval mode on via powershell too, right?"). Read and written
		# as Latin-1, so every other byte of galaxie.ini.cfm stays as it was.
		$h = if ($Tag) { $Tag } else { '1' }
		if ($h -ne 'off' -and -not ($h -match '^\d+$' -and [int]$h -ge 1 -and [int]$h -le 24)) { Stop-Release 'quick takes a number of hours from 1 to 24, or off' }
		$ini = Join-Path $ConfigDir 'galaxie.ini.cfm'
		if (-not (Test-Path -LiteralPath $ini)) { Stop-Release "no $ini" }
		if (-not (Test-ApprovalOn)) { Write-Host "NOTE: releaseUpdater=yes isn't in $ini, so the blog doesn't ask for approval and quick mode changes nothing" -ForegroundColor Yellow }
		$enc = [Text.Encoding]::GetEncoding(28591)
		$text = [IO.File]::ReadAllText($ini, $enc)
		New-Item -ItemType Directory -Force -Path $Backups | Out-Null
		Copy-Item -LiteralPath $ini -Destination (Join-Path $Backups ('galaxie.ini.cfm-' + (Get-Date).ToString('yyyyMMdd-HHmmss')))
		$text = [regex]::Replace($text, '(?im)^[ \t]*releaseApprovalRelaxedUntil[ \t]*=[^\r\n]*(\r?\n|$)', '')
		$who = "$([Environment]::UserDomainName)\$([Environment]::UserName)"
		if ($h -eq 'off') { [IO.File]::WriteAllText($ini, $text, $enc); Add-QuickHistory "quick mode off by $who"; Write-Host 'quick mode: off'; break }
		$until = (Get-Date).ToUniversalTime().AddHours([int]$h).ToString('yyyy-MM-dd HH:mm')
		$nl = if ($text -match "`r`n") { "`r`n" } else { "`n" }
		$m = [regex]::Match($text, '(?im)^[ \t]*\[default\][ \t]*(\r?\n|$)')
		if ($m.Success) { $text = $text.Insert($m.Index + $m.Length, "releaseApprovalRelaxedUntil=$until$nl") }
		else { $text = $text + $nl + "[default]$nl" + "releaseApprovalRelaxedUntil=$until$nl" }
		[IO.File]::WriteAllText($ini, $text, $enc)
		$used = Join-Path $ConfigDir 'releaseRelaxedUsed.ini.cfm'
		if (Test-Path -LiteralPath $used) { Remove-Item -LiteralPath $used -Force }
		Add-QuickHistory "quick mode on until $until UTC by $who"
		Write-Host "quick mode: on until $until UTC, for one approval (no code or passkey). Turn it off sooner:  .\galaxie-release.ps1 quick off"
	}
	'precheck' { Assert-Setup; Assert-Tag; Resolve-Latest; Invoke-Precheck $script:Tag }
	'postcheck' { Assert-Setup; $t = if ($Tag) { $Tag } else { Get-Current }; if (-not (Invoke-Postcheck $t)) { exit 1 } }
	'sites' {
		switch ($Tag) {
			'list' { Show-Sites }
			'apply' { if ($More.Count -lt 1) { Stop-Release 'which release? for example: galaxie-release.ps1 sites apply build-20261222b' }; Start-SitesApply $More[0] }
			'check' { if ($More.Count -lt 1) { Stop-Release 'which release? for example: galaxie-release.ps1 sites check build-20261222b' }; Test-Sites $More[0] }
			'add' { if ($More.Count -lt 3) { Stop-Release 'galaxie-release.ps1 sites add <name> <the blog''s folder> <its address> [the site''s root folder]' }; Add-Site $More[0] $More[1] $More[2] $(if ($More.Count -gt 3) { $More[3] } else { '' }) }
			'rollback' { if (-not $SiteName) { Stop-Release 'which blog? for example: galaxie-release.ps1 sites rollback -SiteName savewoodcreek' }; Start-SitesRollback }
			default { Stop-Release 'galaxie-release.ps1 sites list | sites check <tag> | sites apply <tag> | sites rollback -SiteName <name> | sites add <name> <folder> <address> [root]' }
		}
	}
	'agent-setup' { Set-Agent }
	'agent' { Start-Agent }
	'signed' {
		Assert-Setup; Assert-Tag; Get-Release $Tag | Out-Null
		if (Test-Signed $Tag) { Write-Host $script:SignedText; Write-Host "$Tag is signed with a key in $Signers" -ForegroundColor Green } else { Write-Host $script:SignedText; Stop-Release "$Tag isn't signed with a key in $Signers" }
	}
	default { Get-Content -LiteralPath $PSCommandPath -TotalCount 49 | Select-Object -Skip 1 | ForEach-Object { Write-Host $_ } }
}
