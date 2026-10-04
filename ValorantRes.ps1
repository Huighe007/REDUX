# ValorantRes v6 - simple Valorant resolution changer ("true stretch", no black bars)
# - keeps your monitor devices disabled (so Valorant cannot read the screen size and stretches any res)
# - in a match (after you press W) -> match res; in lobby / game closed -> default res
# - RESTORE DEFAULT re-enables the monitors and goes back to the default res
# - closing the app (or shutting down Windows) does the same restore automatically first
# - colours are NOT handled here: use the "Open NVIDIA Control Panel" button
# - everything is logged to debug.log (fresh file every launch)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$LogFile = Join-Path $PSScriptRoot 'debug.log'
Set-Content -Path $LogFile -Value "=== start $(Get-Date)"

Add-Type -TypeDefinition @'
using System;
using System.Net;
using System.Runtime.InteropServices;

public class Disp {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
    public int dmFields;
    public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
    public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels;
    public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
    public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
  }
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] static extern int ChangeDisplaySettings(ref DEVMODE dm, int flags);
  [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool ShutdownBlockReasonCreate(IntPtr h, string reason);
  [DllImport("user32.dll")] public static extern bool ShutdownBlockReasonDestroy(IntPtr h);

  static DEVMODE Current() {
    DEVMODE dm = new DEVMODE();
    dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
    EnumDisplaySettings(null, -1, ref dm);
    return dm;
  }
  public static string Cur() { DEVMODE dm = Current(); return dm.dmPelsWidth + "x" + dm.dmPelsHeight; }

  // Asks for full-screen STRETCH first (no black bars); if the driver refuses, retries without it.
  public static int Set(int w, int h, out bool stretched) {
    stretched = false;
    DEVMODE dm = Current();
    dm.dmPelsWidth = w; dm.dmPelsHeight = h;
    dm.dmDisplayFixedOutput = 1;                               // DMDFO_STRETCH
    dm.dmFields = 0x80000 | 0x100000 | 0x400000 | 0x20000000;  // width | height | frequency | fixed-output
    int rc = ChangeDisplaySettings(ref dm, 0);
    if (rc == 0) { stretched = true; return 0; }
    DEVMODE d2 = Current();
    d2.dmPelsWidth = w; d2.dmPelsHeight = h;
    d2.dmFields = 0x80000 | 0x100000 | 0x400000;
    return ChangeDisplaySettings(ref d2, 0);
  }

  public static bool WDown() { return (GetAsyncKeyState(0x57) & 0x8000) != 0; }   // read-only key state

  public static void TrustAll() {
    ServicePointManager.ServerCertificateValidationCallback = delegate { return true; };
    ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
  }
}
'@
[Disp]::TrustAll()

function Log($m) { try { Add-Content -Path $LogFile -Value "$(Get-Date -f 'HH:mm:ss') $m" } catch {} }

# ---------------- monitors ----------------
$script:monEnabled = '?'
function Ensure-MonitorsDisabled {
  $changed = 0
  try {
    $mons = @(Get-PnpDevice -Class Monitor -ErrorAction Stop)
    $on = @($mons | Where-Object { $_.Status -eq 'OK' })
    foreach ($m in $on) {
      try { Disable-PnpDevice -InstanceId $m.InstanceId -Confirm:$false -ErrorAction Stop | Out-Null; $changed++ }
      catch { Log "monitor disable FAILED [$($m.FriendlyName)]: $($_.Exception.Message)" }
    }
    $script:monEnabled = $on.Count - $changed
    if ($changed -gt 0) { Log "disabled $changed monitor device(s); still enabled: $script:monEnabled"; Start-Sleep -Milliseconds 1500 }
  } catch { Log "monitor query error: $($_.Exception.Message)" }
  return $changed
}
function Enable-Monitors {
  try {
    # the 'DEFAULT_MONITOR' entry is a ghost that can never be enabled, so it is skipped
    foreach ($m in @(Get-PnpDevice -Class Monitor -ErrorAction Stop | Where-Object { $_.Status -ne 'OK' -and $_.InstanceId -notlike '*DEFAULT_MONITOR*' })) {
      try { Enable-PnpDevice -InstanceId $m.InstanceId -Confirm:$false -ErrorAction Stop | Out-Null }
      catch { Log "monitor enable FAILED [$($m.FriendlyName)]: $($_.Exception.Message)" }
    }
    $script:monEnabled = 'all'
    Log 'monitors enabled'
  } catch { Log "monitor enable error: $($_.Exception.Message)" }
}

# ---------------- resolution ----------------
function Apply-Res($res) {
  if ($res -notmatch '^(\d+)x(\d+)$') { Log "bad res text '$res'"; return -98 }
  $st = $false
  $rc = [Disp]::Set([int]$Matches[1], [int]$Matches[2], [ref]$st)
  Log "set res $res -> code $rc, stretch=$st, now=$([Disp]::Cur())"
  return $rc
}
function Do-ResChange($res) {
  $null = Ensure-MonitorsDisabled
  $rc = Apply-Res $res
  Start-Sleep -Milliseconds 800
  $null = Ensure-MonitorsDisabled
  return $rc
}
# match res only after W was pressed (if that option is on); everything else = default res straight away
function Want-ResTarget {
  if ($script:state -eq 'match' -and ($script:wPressed -or -not $chkW.Checked)) { return $matchBox.Text.Trim() }
  return $combo.SelectedItem
}
function Sync-Res {
  $target = Want-ResTarget
  if ($target -ne $script:resWanted) { $script:resWanted = $target; $script:resDone = $false; $script:resTries = 0 }
  if ($script:resDone) { return }
  if ([Disp]::Cur() -eq $target) { $script:resDone = $true; return }
  if ($script:resTries -ge 3) { return }
  $script:resTries++
  if ((Do-ResChange $target) -eq 0) { $script:resDone = $true }
}

# restore = monitors back on + default res (used by the RESTORE button and when the app closes)
function Restore-All {
  $timer.Stop(); $wTimer.Stop(); $script:auto = $false
  Enable-Monitors; Start-Sleep -Seconds 2
  if ([Disp]::Cur() -ne $combo.SelectedItem) { $null = Apply-Res $combo.SelectedItem }
  Reset-Auto
}

# ---------------- NVIDIA Control Panel ----------------
function Open-Nvcp {
  $classic = @("$env:ProgramFiles\NVIDIA Corporation\Control Panel Client\nvcplui.exe", "${env:ProgramFiles(x86)}\NVIDIA Corporation\Control Panel Client\nvcplui.exe")
  foreach ($p in $classic) { if (Test-Path $p) { Start-Process $p; Log 'opened NVIDIA Control Panel (classic)'; return } }
  try {
    if (Get-AppxPackage -Name 'NVIDIACorp.NVIDIAControlPanel' -ErrorAction SilentlyContinue) {
      Start-Process 'explorer.exe' 'shell:AppsFolder\NVIDIACorp.NVIDIAControlPanel_56jybvy8sckqj!NVIDIACorp.NVIDIAControlPanel'
      Log 'opened NVIDIA Control Panel (store app)'; return
    }
  } catch { Log "open NVIDIA Control Panel error: $($_.Exception.Message)" }
  [void][Windows.Forms.MessageBox]::Show("Could not open it automatically.`nRight-click the desktop > NVIDIA Control Panel > Display > Adjust desktop color settings.", 'NVIDIA Control Panel')
}

# ---------------- Valorant state ----------------
$script:why = ''; $script:lastApiLog = ''
function Call-Riot($url, $auth) {
  $r = [Net.HttpWebRequest]::Create($url)
  $r.Headers.Add('Authorization', $auth); $r.Timeout = 2500
  $resp = $r.GetResponse()
  $txt = (New-Object IO.StreamReader($resp.GetResponseStream())).ReadToEnd()
  $resp.Close()
  return $txt | ConvertFrom-Json
}
# returns: closed | lobby | match | nodata
function Get-ValState {
  $proc = Get-Process 'VALORANT-Win64-Shipping' -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $proc) { $script:why = 'no game process'; return 'closed' }
  try {
    $lock = "$env:LOCALAPPDATA\Riot Games\Riot Client\Config\lockfile"
    $fs = [IO.File]::Open($lock, 'Open', 'Read', 'ReadWrite')
    $t = (New-Object IO.StreamReader($fs)).ReadToEnd(); $fs.Close()
    $p = $t.Split(':')
    $auth = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("riot:$($p[3])"))
    $base = "https://127.0.0.1:$($p[2])"
    $me = Call-Riot "$base/chat/v1/session" $auth
    $pres = Call-Riot "$base/chat/v4/presences" $auth
    $mine = $pres.presences | Where-Object { $_.puuid -eq $me.puuid -and $_.product -eq 'valorant' } | Select-Object -First 1
    if (-not ($mine -and $mine.private)) { $script:why = 'api: no presence yet'; return 'nodata' }
    $priv = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($mine.private)) | ConvertFrom-Json
    $loop = "$($priv.matchPresenceData.sessionLoopState)"
    if (-not $loop) { $loop = "$($priv.partyPresenceData.partyOwnerSessionLoopState)" }
    $flow = "$($priv.provisioningFlow)"
    $script:why = "loop=$loop flow=$flow"
    if ($script:why -ne $script:lastApiLog) { Log "api: $script:why map=$($priv.matchPresenceData.matchMap) queue=$($priv.queueId)"; $script:lastApiLog = $script:why }
    if ($loop -eq 'INGAME') { return 'match' }
    if ($loop) { return 'lobby' }
    return 'nodata'
  } catch {
    $script:why = 'api error'
    if ($script:lastApiLog -ne 'err') { Log "api error: $($_.Exception.Message)"; $script:lastApiLog = 'err' }
    return 'nodata'
  }
}

# ---------------- GUI ----------------
$f = New-Object Windows.Forms.Form
$f.Text = 'Valorant Res Changer'; $f.Size = '380,470'; $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
function Add-Ctl($c, $x, $y, $w, $h, $t) { $c.Location = "$x,$y"; $c.Size = "$w,$h"; $c.Text = $t; $f.Controls.Add($c); $c }

$null = Add-Ctl (New-Object Windows.Forms.Label) 15 15 120 20 'Lobby/default res:'
$combo = Add-Ctl (New-Object Windows.Forms.ComboBox) 140 12 200 24 ''
$combo.DropDownStyle = 'DropDownList'
$null = $combo.Items.AddRange(@('1920x1080', '1920x1200'))
$combo.SelectedIndex = 0
$null = Add-Ctl (New-Object Windows.Forms.Label) 15 50 120 20 'Match res:'
$matchBox = Add-Ctl (New-Object Windows.Forms.TextBox) 140 47 200 24 '1440x1080'
$chkW   = Add-Ctl (New-Object Windows.Forms.CheckBox) 15 78 340 22 'In a match: wait for W key before changing res'
$chkW.Checked = $true
$status = Add-Ctl (New-Object Windows.Forms.Label) 15 108 345 58 'Status: idle'

$bAuto    = Add-Ctl (New-Object Windows.Forms.Button) 15 172 340 32 'Start auto mode'
$bStop    = Add-Ctl (New-Object Windows.Forms.Button) 15 208 340 28 'Stop auto mode'
$bMatch   = Add-Ctl (New-Object Windows.Forms.Button) 15 242 165 28 'Match res now'
$bLobby   = Add-Ctl (New-Object Windows.Forms.Button) 190 242 165 28 'Default res now'
$bRestore = Add-Ctl (New-Object Windows.Forms.Button) 15 278 340 40 'RESTORE DEFAULT (monitors + res)'
$bRestore.BackColor = [Drawing.Color]::LightGreen
$bNvcp    = Add-Ctl (New-Object Windows.Forms.Button) 15 324 340 28 'Open NVIDIA Control Panel (colours)'
$null = Add-Ctl (New-Object Windows.Forms.Label) 15 360 345 80 ("Disables your monitors so Valorant stretches any res with no black bars. Match res is used in a match (after W), Default res in the lobby.`n`nWindows resets colours on every res change, so set them again in NVIDIA Control Panel after each change. Closing the app restores monitors + Default res first.")

$timer = New-Object Windows.Forms.Timer;  $timer.Interval = 2000
$wTimer = New-Object Windows.Forms.Timer; $wTimer.Interval = 30

function Reset-Auto {
  $script:auto = $false; $script:firstTick = $true
  $script:state = 'lobby'; $script:pending = ''; $script:pendN = 0; $script:tick = 0
  $script:resWanted = ''; $script:resDone = $false; $script:resTries = 0; $script:wPressed = $false
}
Reset-Auto

$timer.Add_Tick({
  $timer.Stop()
  try {
    $script:tick++
    $raw = Get-ValState
    if ($raw -eq 'nodata') { $raw = $script:state }                 # no data -> keep last state
    if ($raw -eq $script:pending) { $script:pendN++ } else { $script:pending = $raw; $script:pendN = 1 }
    if ($script:firstTick) { $script:state = $raw; $script:firstTick = $false; $script:wPressed = $false; Log "initial state $raw ($script:why)" }
    elseif ($script:pendN -ge 2 -and $raw -ne $script:state) { Log "state $($script:state) -> $raw ($script:why)"; $script:state = $raw; $script:wPressed = $false }

    if ($script:tick % 5 -eq 0) { $null = Ensure-MonitorsDisabled }
    Sync-Res

    $wait = if ($script:state -eq 'match' -and $chkW.Checked -and -not $script:wPressed) { ' | waiting for W' } else { '' }
    $status.Text = "State: $($script:state) ($script:why)`nRes: $([Disp]::Cur())$wait`nMonitors still on: $script:monEnabled"
  } catch { Log "tick error: $($_.Exception.Message)" }
  finally { if ($script:auto) { $timer.Start() } }
})

# fast poll: only while a match is running and we are waiting for W
$wTimer.Add_Tick({
  if ($script:auto -and $script:state -eq 'match' -and $chkW.Checked -and -not $script:wPressed) {
    if ([Disp]::WDown()) {
      $script:wPressed = $true
      Log 'W pressed -> applying match res'
      try { Sync-Res; $status.Text = "State: match`nRes: $([Disp]::Cur())" } catch { Log "W error: $($_.Exception.Message)" }
    }
  }
})

$bAuto.Add_Click({
  $timer.Stop(); Reset-Auto; $script:auto = $true
  $status.Text = 'Starting...'; $f.Refresh()
  Log "auto mode started (wait-for-W=$($chkW.Checked))"
  $null = Ensure-MonitorsDisabled
  Start-Sleep -Milliseconds 1500
  $timer.Start(); $wTimer.Start()
})
$bStop.Add_Click({ $timer.Stop(); $wTimer.Stop(); $script:auto = $false; $status.Text = 'Status: auto mode stopped'; Log 'auto mode stopped' })
$bMatch.Add_Click({ $timer.Stop(); $wTimer.Stop(); $script:auto = $false; $null = Do-ResChange $matchBox.Text.Trim(); $status.Text = "Res: $([Disp]::Cur())" })
$bLobby.Add_Click({ $timer.Stop(); $wTimer.Stop(); $script:auto = $false; $null = Do-ResChange $combo.SelectedItem; $status.Text = "Res: $([Disp]::Cur())" })
$bRestore.Add_Click({
  $status.Text = 'Restoring...'; $f.Refresh()
  Restore-All
  $status.Text = "Restored. Res: $([Disp]::Cur())"
})
$bNvcp.Add_Click({ Open-Nvcp })
# closing the window or shutting down Windows: restore first, then close (Windows is told to wait)
$f.Add_FormClosing({
  $f.Text = 'Restoring... please wait'; $f.Refresh()
  [void][Disp]::ShutdownBlockReasonCreate($f.Handle, 'Restoring monitors and resolution')
  try { Restore-All; Log 'closing: monitors enabled + default res restored' } catch { Log "close restore error: $($_.Exception.Message)" }
  [void][Disp]::ShutdownBlockReasonDestroy($f.Handle)
})

[void]$f.ShowDialog()
