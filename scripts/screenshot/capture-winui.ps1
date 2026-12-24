$ErrorActionPreference = 'Stop'

$SkyRoot = $null
$Exe = $null
$Out = $null
$Only = @()
$SceneAll = $false
$ListScenes = $false
$Replace = $false
for ($i = 0; $i -lt $args.Count; $i++) {
    $arg = [string]$args[$i]
    switch ($arg) {
        '--sky-root' { $i++; $SkyRoot = [string]$args[$i]; break }
        '-SkyRoot' { $i++; $SkyRoot = [string]$args[$i]; break }
        '--exe' { $i++; $Exe = [string]$args[$i]; break }
        '-Exe' { $i++; $Exe = [string]$args[$i]; break }
        '--out' { $i++; $Out = [string]$args[$i]; break }
        '-Out' { $i++; $Out = [string]$args[$i]; break }
        '--only' { $i++; $Only += ([string]$args[$i]) -split ','; break }
        '-Only' { $i++; $Only += ([string]$args[$i]) -split ','; break }
        '--scene' { $i++; $Only += ([string]$args[$i]) -split ','; break }
        '-Scene' { $i++; $Only += ([string]$args[$i]) -split ','; break }
        '--all' { $SceneAll = $true; break }
        '-All' { $SceneAll = $true; break }
        '--list' { $ListScenes = $true; break }
        '--list-scenes' { $ListScenes = $true; break }
        '-List' { $ListScenes = $true; break }
        '--replace' { $Replace = $true; break }
        '-Replace' { $Replace = $true; break }
        { $_ -in @('--help', '-h') } { Write-Output 'Usage: capture-winui.ps1 [--all | --only slug,slug | --scene slug,slug | --list] [--sky-root <dir>] [--exe <path>] [--out <dir>] [--replace]'; exit 0 }
        default { throw "Unknown argument: $arg" }
    }
}
$Only = @($Only | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ } | Select-Object -Unique)
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if (-not $Out) { $Out = Join-Path $repoRoot 'temp\screenshot\auto' }
$Out = [System.IO.Path]::GetFullPath($Out)
$docsPreviewDir = Join-Path $repoRoot 'docs\images\preview'

$scenes = @(
    @{ Slug = 'owl-hair'; Search = 'hair_ap05'; Model = 'Hair_AP05Director_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm'; Mode = 'WhiteModeButton'; Arrows = $false; OnlyIcons = $false; OpenIcons = $false; Zoom = 1.45; Width = 1180; Height = 1040 },
    @{ Slug = 'sunflower-pot'; Search = 'sunfl'; Model = 'CharSkyKid_Prop_Sunflower'; Mode = 'ColorModeButton'; Arrows = $false; OnlyIcons = $false; OpenIcons = $false; Zoom = 1.4; Width = 1180; Height = 1040 },
    @{ Slug = 'kizunaai-tv'; Search = 'kizu'; Model = 'Prop_KizunaAiTVBorder_CompOcc'; Mode = 'WireModeButton'; Arrows = $false; OnlyIcons = $false; OpenIcons = $false; Zoom = 1.4; Width = 1180; Height = 1040 },
    @{ Slug = 'rainbow-cape'; Search = 'rainbow'; Model = 'Wing_RainbowLight_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm'; Mode = 'CompareHorizontalModeButton'; Arrows = $false; OnlyIcons = $false; OpenIcons = $false; Zoom = 1.6; Width = 1880; Height = 1020 },
    @{ Slug = 'deer-head'; Search = 'deer'; Model = 'Mask_AP02Deer_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm'; Mode = 'CompareVerticalModeButton'; Arrows = $false; OnlyIcons = $false; OpenIcons = $false; Zoom = 1.9; Width = 980; Height = 1020 },
    @{ Slug = 'icons'; Search = 'Body_AP05ActorPants'; Model = 'Body_AP05ActorPants_StripAnim_CompOcc_ZipPos_ZipUvs_StripNorm'; Mode = 'CompareHorizontalModeButton'; Arrows = $true; OnlyIcons = $true; OpenIcons = $true; Zoom = 1.4; Width = 1880; Height = 1020 }
)

$allSlugs = @($scenes | ForEach-Object { $_.Slug })
if ($ListScenes) {
    Write-Output 'Available scenes (default: all):'
    foreach ($scene in $scenes) {
        Write-Output ("  {0,-16} {1,-10} search={2} model={3}" -f $scene.Slug, $scene.Mode, $scene.Search, $scene.Model)
    }
    exit 0
}
if ($SceneAll -and $Only.Count -gt 0) { throw 'Use either --all or --only/--scene, not both.' }
$unknown = @($Only | Where-Object { $allSlugs -notcontains $_ })
if ($unknown.Count -gt 0) {
    throw "Unknown scene(s): $($unknown -join ', '). Available: $($allSlugs -join ', ')"
}
if (-not $SceneAll -and $Only.Count -gt 0) {
    $scenes = @($scenes | Where-Object { $Only -contains $_.Slug })
    if ($scenes.Count -eq 0) {
        throw "No matching scenes. Available: $($allSlugs -join ', ')"
    }
}

if ($Replace) {
    New-Item -ItemType Directory -Force -Path $docsPreviewDir | Out-Null
    $replaced = 0
    $total = $scenes.Count
    foreach ($scene in $scenes) {
        $file = "preview.winui.vortice.d3d11.$($scene.Slug).png"
        $source = Join-Path $Out $file
        $target = Join-Path $docsPreviewDir $file
        if (-not (Test-Path -LiteralPath $source)) {
            Write-Output "Missing image: $file ($($scene.Slug))"
            continue
        }
        try {
            Copy-Item -LiteralPath $source -Destination $target -Force
            Write-Output "Replaced $file"
            $replaced++
        } catch {
            Write-Output "Failed to replace ${file}: $($_.Exception.Message)"
        }
    }
    Write-Output "Replaced $replaced/$total images."
    if ($replaced -eq 0) { Write-Output "No images were replaced: all requested files are missing from $Out" }
    exit 0
}

function Read-DefaultSkyRoot {
    $local = Join-Path $repoRoot 'AGENTS.LOCAL.md'
    if (Test-Path -LiteralPath $local) {
        $text = Get-Content -LiteralPath $local -Raw -Encoding UTF8
        $match = [regex]::Match($text, '#\s*光遇国际服路径[\s\S]*?```(?:text)?\s*([^\r\n`]+)[\s\S]*?```')
        if ($match.Success -and $match.Groups[1].Value.Trim()) { return $match.Groups[1].Value.Trim() }
    }
    return $null
}

if (-not $SkyRoot) { $SkyRoot = Read-DefaultSkyRoot }
if (-not $SkyRoot -or -not (Test-Path -LiteralPath $SkyRoot)) {
    throw "Sky root not found. Pass -SkyRoot <dir>. Tried: $SkyRoot"
}
$SkyRoot = (Resolve-Path -LiteralPath $SkyRoot).Path

if (-not $Exe) {
    $candidate = Join-Path $repoRoot 'SkyModel.Viewer\bin\Release\net10.0-windows10.0.19041.0\win-x64\SkyModel.Viewer.exe'
    if (Test-Path -LiteralPath $candidate) { $Exe = $candidate }
    else {
        $found = Get-ChildItem -Path (Join-Path $repoRoot 'SkyModel.Viewer\bin') -Recurse -Filter 'SkyModel.Viewer.exe' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($found) { $Exe = $found.FullName }
    }
}
if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { throw "WinUI executable not found. Pass -Exe <path>." }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
$exeDir = Split-Path -Parent $Exe

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class ScreenshotNative
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hWnd, int cmd);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")] static extern IntPtr SetFocus(IntPtr hWnd);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT rect, int size);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool SetCursorPos(int X, int Y);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadKeyboardLayout(string pwszKLID, uint flags);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll")] static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extraInfo);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);

    public static void MoveCursorAway(IntPtr hwnd)
    {
        try
        {
            int[] b = GetBounds(hwnd);
            SetCursorPos(b[0] + b[2] / 2, b[1] + b[3] - 18);
        }
        catch { }
    }

    public static void ClickAt(int x, int y)
    {
        SetCursorPos(x, y);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }

    public static void WheelAt(int x, int y, int delta)
    {
        SetCursorPos(x, y);
        mouse_event(0x0800, 0, 0, unchecked((uint)delta), UIntPtr.Zero);
    }

    public static void MiddleDrag(int x1, int y1, int x2, int y2)
    {
        SetCursorPos(x1, y1);
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0020, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(80);
        int dx = x2 - x1;
        int dy = y2 - y1;
        int sw = Math.Max(1, GetSystemMetrics(0) - 1);
        int sh = Math.Max(1, GetSystemMetrics(1) - 1);
        const int steps = 16;
        for (int i = 1; i <= steps; i++)
        {
            int tx = x1 + dx * i / steps;
            int ty = y1 + dy * i / steps;
            uint ax = (uint)Math.Max(0, Math.Min(65535, tx * 65535 / sw));
            uint ay = (uint)Math.Max(0, Math.Min(65535, ty * 65535 / sh));
            mouse_event(0x8001, ax, ay, 0, UIntPtr.Zero);
            System.Threading.Thread.Sleep(16);
        }
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0040, 0, 0, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(80);
    }

    public static void UseEnglishInput(IntPtr hwnd)
    {
        try
        {
            IntPtr hkl = LoadKeyboardLayout("00000409", 1);
            if (hkl != IntPtr.Zero) PostMessage(hwnd, 0x0050, IntPtr.Zero, hkl);
        }
        catch { }
    }

    public static void EnableDpiAwareness() { try { SetProcessDPIAware(); } catch { } }

    public static int[] GetBounds(IntPtr hwnd)
    {
        RECT r;
        int hr = DwmGetWindowAttribute(hwnd, 9, out r, Marshal.SizeOf(typeof(RECT)));
        if (hr != 0 || r.Right <= r.Left || r.Bottom <= r.Top) GetWindowRect(hwnd, out r);
        return new[] { r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top };
    }

    public static void Resize(IntPtr hwnd, int x, int y, int width, int height)
    {
        ShowWindow(hwnd, 9);
        SetWindowPos(hwnd, IntPtr.Zero, x, y, width, height, 0x0004);
        SetForegroundWindow(hwnd);
        BringWindowToTop(hwnd);
    }

    public static void Focus(IntPtr hwnd)
    {
        ShowWindow(hwnd, 9);
        SetForegroundWindow(hwnd);
        BringWindowToTop(hwnd);
    }

    public static void ClearFocus(IntPtr hwnd) { try { SetFocus(hwnd); } catch { } }

    public static string Capture(IntPtr hwnd, string path)
    {
        RECT r;
        int hr = DwmGetWindowAttribute(hwnd, 9, out r, Marshal.SizeOf(typeof(RECT)));
        if (hr != 0 || r.Right <= r.Left || r.Bottom <= r.Top) GetWindowRect(hwnd, out r);
        int width = r.Right - r.Left, height = r.Bottom - r.Top;
        using (var bitmap = new Bitmap(width, height, PixelFormat.Format32bppArgb))
        using (var graphics = Graphics.FromImage(bitmap))
        {
            graphics.CopyFromScreen(r.Left, r.Top, 0, 0, new Size(width, height), CopyPixelOperation.SourceCopy);
            bitmap.Save(path, ImageFormat.Png);
        }
        return string.Format("{0}x{1} at {2},{3}", width, height, r.Left, r.Top);
    }
}
'@
[ScreenshotNative]::EnableDpiAwareness()

$AE = [System.Windows.Automation.AutomationElement]
$TS = [System.Windows.Automation.TreeScope]
$Walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
$script:proc = $null
$script:arrowsState = $true

function Get-Root {
    if (-not $script:proc) { throw 'WinUI process has not started.' }
    $script:proc.Refresh()
    if ($script:proc.MainWindowHandle -eq [IntPtr]::Zero) { throw 'WinUI main window handle is unavailable.' }
    return $AE::FromHandle($script:proc.MainWindowHandle)
}

function Find-ById {
    param([string]$Id, [int]$TimeoutSec = 20, $Scope = $null)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $root = if ($Scope) { $Scope } else { Get-Root }
            $cond = New-Object System.Windows.Automation.PropertyCondition($AE::AutomationIdProperty, $Id)
            $found = $root.FindFirst($TS::Descendants, $cond)
            if ($found) { return $found }
        } catch { }
        Start-Sleep -Milliseconds 200
    }
    throw "UI element not found: $Id"
}

function Find-ByName {
    param([string]$Name, [int]$TimeoutSec = 20, $Scope = $null)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $root = if ($Scope) { $Scope } else { Get-Root }
            $cond = New-Object System.Windows.Automation.PropertyCondition($AE::NameProperty, $Name)
            $found = $root.FindFirst($TS::Descendants, $cond)
            if ($found) { return $found }
        } catch { }
        Start-Sleep -Milliseconds 200
    }
    throw "UI element not found by name: $Name"
}

function Get-ElName($el) {
    try { return $el.Current.Name } catch { return '' }
}

function Invoke-Control($el) {
    $pattern = $null
    if ($el.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$pattern)) {
        $pattern.Invoke()
        return
    }
    if ($el.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) {
        $pattern.Toggle()
        return
    }
    if ($el.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$pattern)) {
        $pattern.Select()
        return
    }
    throw ("No invokable pattern for element: " + (Get-ElName $el))
}

function Set-ToggleState {
    param($Element, [bool]$On)
    $pattern = $null
    if (-not $Element.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) {
        throw ("Element has no TogglePattern: " + (Get-ElName $Element))
    }
    $state = $pattern.Current.ToggleState
    $isOn = ($state -eq [System.Windows.Automation.ToggleState]::On)
    if ($isOn -ne $On) { $pattern.Toggle() }
}

function Set-Search([string]$Text) {
    $box = Find-ById 'SearchBox'
    $vp = $null
    if (-not $box.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$vp)) {
        throw 'SearchBox does not support ValuePattern.'
    }
    $vp.SetValue($Text)
    Start-Sleep -Milliseconds 450
}

function Wait-BusyIdle {
    param([int]$TimeoutSec = 120)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    Start-Sleep -Milliseconds 200
    while ((Get-Date) -lt $deadline) {
        try {
            $search = Find-ById 'SearchBox' 2
            $renderText = Get-ElName (Find-ById 'RenderButtonText' 2)
            if ($search.Current.IsEnabled -and $renderText -ne '渲染中…' -and $renderText -ne 'Rendering...') {
                Start-Sleep -Milliseconds 700
                return
            }
        } catch { }
        Start-Sleep -Milliseconds 250
    }
    throw 'Timed out waiting for WinUI operation to become idle.'
}

function Wait-Indexed {
    param([int]$TimeoutSec = 240)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $search = Find-ById 'SearchBox' 2
            $count = Get-ElName (Find-ById 'MeshCountText' 2)
            if ($search.Current.IsEnabled -and $count -match '共\s*[\d,]+\s*个模型' -and $count -notmatch '共\s*0\s*个模型') {
                Start-Sleep -Milliseconds 800
                return $count
            }
        } catch { }
        Start-Sleep -Milliseconds 500
    }
    throw 'Timed out waiting for WinUI asset indexing.'
}

function Select-Model {
    param([string]$Model, [int]$TimeoutSec = 30)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $list = Find-ById 'MeshList' 2
            $cond = New-Object System.Windows.Automation.PropertyCondition($AE::NameProperty, $Model)
            $text = $list.FindFirst($TS::Descendants, $cond)
            if ($text) {
                $item = $text
                while ($item -and $item.Current.ControlType -ne [System.Windows.Automation.ControlType]::ListItem) {
                    $item = $Walker.GetParent($item)
                }
                if (-not $item) { throw 'Could not locate ListItem ancestor.' }
                $pattern = $null
                if ($item.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$pattern)) {
                    $pattern.Select()
                } else {
                    Invoke-Control $item
                }
                Start-Sleep -Milliseconds 300
                return
            }
        } catch { }
        Start-Sleep -Milliseconds 250
    }
    throw "Model not found in WinUI list: $Model"
}

function Set-PreviewMode([string]$ButtonId) {
    $button = Find-ById $ButtonId 10
    $pattern = $null
    if ($button.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) {
        if ($pattern.Current.ToggleState -ne [System.Windows.Automation.ToggleState]::On) { $pattern.Toggle() }
    } else {
        Invoke-Control $button
    }
    Start-Sleep -Milliseconds 500
    Wait-BusyIdle 120
}

function Set-OnlyIcons([bool]$On, [int]$TimeoutSec = 180) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $switch = Find-ById 'OnlyIconsSwitch' 2
            if ($switch.Current.IsEnabled) {
                Set-ToggleState $switch $On
                Start-Sleep -Milliseconds 500
                return
            }
        } catch { }
        Start-Sleep -Milliseconds 400
    }
    throw 'Timed out waiting for OnlyIconsSwitch to become available.'
}

function Set-ShowArrows([bool]$On) {
    if ($script:arrowsState -eq $On) { return }
    $settingsButton = Find-ById 'RenderSettingsButton' 10
    $pattern = $null
    if ($settingsButton.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) {
        if ($pattern.Current.ToggleState -ne [System.Windows.Automation.ToggleState]::On) { $pattern.Toggle() }
    } else {
        Invoke-Control $settingsButton
    }
    Start-Sleep -Milliseconds 600
    $root = Get-Root
    $viewGuidesLabel = Find-ByName '视角与辅助' 10 $root
    $target = $viewGuidesLabel
    while ($target -and $target.Current.ClassName -ne 'Microsoft.UI.Xaml.Controls.Expander') {
        $target = $Walker.GetParent($target)
    }
    if (-not $target) { throw 'Could not find View & guides expander in render settings.' }
    $ec = $null
    if (-not $target.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$ec)) {
        throw 'Expander has no ExpandCollapsePattern.'
    }
    if ($ec.Current.ExpandCollapseState -ne [System.Windows.Automation.ExpandCollapseState]::Expanded) {
        $ec.Expand()
        Start-Sleep -Milliseconds 400
    }
    $arrows = Find-ById 'ShowArrowsSwitch' 10
    Set-ToggleState $arrows $On
    Start-Sleep -Milliseconds 300
    $close = Find-ById 'RenderSettingsClose' 10
    Invoke-Control $close
    Start-Sleep -Milliseconds 600
    $script:arrowsState = $On
}

function Get-PreviewCenter {
    try {
        $panel = Find-ById 'PreviewPanel' 2
        $rect = $panel.Current.BoundingRectangle
        if ($rect.Width -gt 0 -and $rect.Height -gt 0) {
            return @([int]($rect.Left + $rect.Width / 2), [int]($rect.Top + $rect.Height / 2))
        }
    } catch { }
    $b = [ScreenshotNative]::GetBounds($script:proc.MainWindowHandle)
    return @([int]($b[0] + 320 + 24 + ($b[2] - 344) / 2), [int]($b[1] + 52 + ($b[3] - 52) / 2))
}

function Rotate-Preview180 {
    [ScreenshotNative]::Focus($script:proc.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 300
    $center = Get-PreviewCenter
    $cx = $center[0]
    $cy = $center[1]
    # Orbit changes yaw by -deltaX * 0.01 rad. Total 315 px left = pi radians.
    for ($i = 0; $i -lt 3; $i++) {
        [ScreenshotNative]::MiddleDrag($cx, $cy, $cx - 105, $cy)
    }
    [ScreenshotNative]::MoveCursorAway($script:proc.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 300
}

function Zoom-Preview([double]$Factor) {
    if ($Factor -le 1.0001) { return }
    $delta = [int][Math]::Round([Math]::Log($Factor) / 0.0012)
    $x = $null
    $y = $null
    try {
        $panel = Find-ById 'PreviewPanel' 2
        $rect = $panel.Current.BoundingRectangle
        if ($rect.Width -gt 0 -and $rect.Height -gt 0) {
            $x = [int]($rect.Left + $rect.Width / 2)
            $y = [int]($rect.Top + $rect.Height / 2)
        }
    } catch { }
    if ($null -eq $x -or $null -eq $y) {
        $b = [ScreenshotNative]::GetBounds($script:proc.MainWindowHandle)
        $x = [int]($b[0] + 320 + 24 + ($b[2] - 344) / 2)
        $y = [int]($b[1] + 52 + ($b[3] - 52) / 2)
    }
    [ScreenshotNative]::WheelAt($x, $y, $delta)
    Start-Sleep -Milliseconds 500
    [ScreenshotNative]::MoveCursorAway($script:proc.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 300
}

function Wait-NotificationGone {
    $deadline = (Get-Date).AddSeconds(10)
    while ((Get-Date) -lt $deadline) {
        try {
            $root = Get-Root
            $cond = New-Object System.Windows.Automation.PropertyCondition($AE::AutomationIdProperty, 'OperationNotificationBar')
            $bar = $root.FindFirst($TS::Descendants, $cond)
            if (-not $bar) { return }
            $rect = $bar.Current.BoundingRectangle
            if ($bar.Current.IsOffscreen -or $rect.IsEmpty -or $rect.Width -le 0) { return }
        } catch { return }
        Start-Sleep -Milliseconds 300
    }
}

function Stop-App {
    if ($script:proc -and -not $script:proc.HasExited) {
        try { $script:proc.CloseMainWindow() | Out-Null } catch { }
        Start-Sleep -Milliseconds 700
        if (-not $script:proc.HasExited) { try { Stop-Process -Id $script:proc.Id -Force -ErrorAction SilentlyContinue } catch { } }
    }
    $script:proc = $null
}

$settingsPath = Join-Path $exeDir 'settings.yaml'
$backupPath = $settingsPath + '.screenshot-backup'
$hadSettings = Test-Path -LiteralPath $settingsPath
if ($hadSettings) {
    if (Test-Path -LiteralPath $backupPath) { Remove-Item -LiteralPath $backupPath -Force }
    Copy-Item -LiteralPath $settingsPath -Destination $backupPath -Force
}

function Write-SettingsFile {
    $path = $SkyRoot.Replace("'", "''")
    $isNetease = Test-Path -LiteralPath (Join-Path $SkyRoot 'pak\initial.pak')
    $client = if ($isNetease) { 'netease' } else { 'steam' }
    $pathKey = if ($isNetease) { 'neteaseInstallPath' } else { 'steamInstallPath' }
    $yaml = @"
theme: Dark
themeVersion: 1
${pathKey}: '$path'
lastClient: $client
clientPathVersion: 1
meshPageSize: 100
autoLoadSavedPath: true
autoRenderOnSelection: true
onlyShowIcons: false
designFont: true
locale: zh-CN
autoRenderVersion: 1
windowWidth: $($scenes[0].Width)
windowHeight: $($scenes[0].Height)
windowSizeVersion: 2
"@
    Set-Content -LiteralPath $settingsPath -Value $yaml -Encoding UTF8
}

$exitCode = 0
try {
    New-Item -ItemType Directory -Force -Path $Out | Out-Null
    Write-SettingsFile

    Write-Output "Launching WinUI: $Exe"
    Write-Output "Using Sky root: $SkyRoot"
    $script:proc = Start-Process -FilePath $Exe -WorkingDirectory $exeDir -PassThru
    $deadline = (Get-Date).AddSeconds(60)
    while ((Get-Date) -lt $deadline) {
        $script:proc.Refresh()
        if ($script:proc.MainWindowHandle -ne [IntPtr]::Zero) { break }
        if ($script:proc.HasExited) { throw 'WinUI exited before showing a window.' }
        Start-Sleep -Milliseconds 300
    }
    if ($script:proc.MainWindowHandle -eq [IntPtr]::Zero) { throw 'Timed out waiting for WinUI main window.' }
    [ScreenshotNative]::UseEnglishInput($script:proc.MainWindowHandle) | Out-Null
    $count = Wait-Indexed
    Write-Output "Index ready: $count"

    $runScenes = @($scenes | Where-Object { $_.OpenIcons }) + @($scenes | Where-Object { -not $_.OpenIcons })
    foreach ($scene in $runScenes) {
        Write-Output ("Capturing {0}..." -f $scene.Slug)
        $hwnd = $script:proc.MainWindowHandle
        [ScreenshotNative]::Resize($hwnd, 0, 0, $scene.Width, $scene.Height) | Out-Null
        Start-Sleep -Milliseconds 700
        Set-ShowArrows ([bool]$scene.Arrows)

        Set-OnlyIcons ([bool]$scene.OnlyIcons)
        Set-Search $scene.Search
        Select-Model $scene.Model
        Wait-BusyIdle 180
        if ($scene.OpenIcons) {
            Set-Search ''
            Start-Sleep -Milliseconds 400
        }
        Set-PreviewMode $scene.Mode
        Wait-BusyIdle 180
        Zoom-Preview ([double]$scene.Zoom)
        if ($scene.OpenIcons) {
            Set-Search ''
            [ScreenshotNative]::UseEnglishInput($script:proc.MainWindowHandle) | Out-Null
            [ScreenshotNative]::Focus($script:proc.MainWindowHandle) | Out-Null
            Start-Sleep -Milliseconds 300
            $icons = Find-ById 'IconsButton' 10
            $iconRect = $icons.Current.BoundingRectangle
            if ($iconRect.Width -gt 0 -and $iconRect.Height -gt 0) {
                [ScreenshotNative]::ClickAt([int]($iconRect.Left + $iconRect.Width / 2), [int]($iconRect.Top + $iconRect.Height / 2))
            } else {
                Invoke-Control $icons
            }
            $deadline = (Get-Date).AddSeconds(180)
            $ready = $false
            while ((Get-Date) -lt $deadline) {
                try {
                    $grid = Find-ById 'IconGrid' 2
                    $status = Get-ElName (Find-ById 'IconStatusText' 2)
                    $children = $grid.FindAll($TS::Children, [System.Windows.Automation.Condition]::TrueCondition)
                    if ($children.Count -gt 0 -and $status -and $status -notmatch '正在|Loading') {
                        $ready = $true
                        break
                    }
                } catch { }
                Start-Sleep -Milliseconds 500
            }
            if (-not $ready) { throw 'Timed out waiting for WinUI icon overlay.' }
            [ScreenshotNative]::UseEnglishInput($script:proc.MainWindowHandle) | Out-Null
            [ScreenshotNative]::MoveCursorAway($script:proc.MainWindowHandle) | Out-Null
            Start-Sleep -Seconds 2
        }
        Wait-NotificationGone

        [ScreenshotNative]::MoveCursorAway($script:proc.MainWindowHandle) | Out-Null
        [ScreenshotNative]::Focus($script:proc.MainWindowHandle) | Out-Null
        Start-Sleep -Milliseconds 1200
        $file = "preview.winui.vortice.d3d11.$($scene.Slug).png"
        $target = Join-Path $Out $file
        $size = [ScreenshotNative]::Capture($script:proc.MainWindowHandle, $target)
        Write-Output ("Saved {0} ({1})" -f $target, $size)
        if ($scene.OpenIcons) {
            try { Invoke-Control (Find-ById 'IconCloseButton' 3) } catch { }
            Start-Sleep -Milliseconds 500
        }
    }
} catch {
    Write-Error $_
    $exitCode = 1
} finally {
    Stop-App
    if ($hadSettings -and (Test-Path -LiteralPath $backupPath)) {
        Move-Item -LiteralPath $backupPath -Destination $settingsPath -Force
    } elseif (-not $hadSettings -and (Test-Path -LiteralPath $settingsPath)) {
        Remove-Item -LiteralPath $settingsPath -Force -ErrorAction SilentlyContinue
    }
}
exit $exitCode
