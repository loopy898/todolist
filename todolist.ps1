#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Globalization;
using System.Runtime.InteropServices;

public class TodoItem : INotifyPropertyChanged
{
    private string _id;
    private string _text;
    private bool _done;
    private bool _crossed;
    private int _priority;
    private string _due;
    private bool _pinned;
    private bool _memo;
    private bool _editing;
    private string _note;

    public TodoItem()
    {
        _note = "";
        Children = new ObservableCollection<TodoItem>();
    }

    public ObservableCollection<TodoItem> Children { get; private set; }

    public event PropertyChangedEventHandler PropertyChanged;

    private void Raise(string name)
    {
        PropertyChangedEventHandler h = PropertyChanged;
        if (h != null) { h(this, new PropertyChangedEventArgs(name)); }
    }

    private bool TryGetDue(out DateTime day, out int diff)
    {
        day = DateTime.MinValue;
        diff = 0;
        if (string.IsNullOrEmpty(_due)) { return false; }
        if (!DateTime.TryParseExact(_due, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out day)) { return false; }
        diff = (day.Date - DateTime.Today).Days;
        return true;
    }

    public string Id { get { return _id; } set { _id = value; } }

    public string Text { get { return _text; } set { _text = value; Raise("Text"); } }

    public bool Done
    {
        get { return _done; }
        set
        {
            if (value && _memo) { value = false; }
            _done = value;
            if (value && _crossed) { _crossed = false; Raise("Crossed"); }
            Raise("Done");
            Raise("DueLabel");
            Raise("DueColor");
            Raise("DueBg");
            Raise("IsOverdue");
        }
    }

    public bool Crossed
    {
        get { return _crossed; }
        set
        {
            if (value && _memo) { value = false; }
            _crossed = value;
            if (value && _done) { _done = false; Raise("Done"); }
            Raise("Crossed");
            Raise("DueLabel");
            Raise("DueColor");
            Raise("DueBg");
            Raise("IsOverdue");
        }
    }

    public bool Memo
    {
        get { return _memo; }
        set
        {
            _memo = value;
            if (value)
            {
                if (_done) { _done = false; Raise("Done"); }
                if (_crossed) { _crossed = false; Raise("Crossed"); }
            }
            Raise("Memo");
            Raise("MemoLabel");
            Raise("HasMeta");
            Raise("IsOverdue");
        }
    }

    public string MemoLabel { get { return _memo ? "备忘" : "＋备忘"; } }

    public bool IsEditing
    {
        get { return _editing; }
        set
        {
            if (_editing == value) { return; }
            _editing = value;
            Raise("IsEditing");
        }
    }

    public int Priority
    {
        get { return _priority; }
        set
        {
            _priority = value;
            Raise("Priority");
            Raise("PriorityLabel");
            Raise("PriorityColor");
            Raise("PriorityBg");
            Raise("HasPriority");
            Raise("HasMeta");
            Raise("HasSubMeta");
        }
    }

    public bool HasPriority { get { return _priority > 0; } }

    public bool HasDue { get { return !string.IsNullOrEmpty(_due); } }

    public bool HasSubMeta { get { return _priority > 0 || !string.IsNullOrEmpty(_due); } }

    public string Due
    {
        get { return _due; }
        set
        {
            _due = value;
            Raise("Due");
            Raise("DueLabel");
            Raise("DueColor");
            Raise("DueBg");
            Raise("HasDue");
            Raise("HasMeta");
            Raise("HasSubMeta");
            Raise("IsOverdue");
        }
    }

    public string Note
    {
        get { return _note ?? ""; }
        set
        {
            string v = value ?? "";
            if ((_note ?? "") == v) { return; }
            _note = v;
            Raise("Note");
            Raise("NoteLabel");
            Raise("HasNote");
        }
    }

    public bool HasNote { get { return !string.IsNullOrEmpty(Note); } }

    public string NoteLabel { get { return string.IsNullOrEmpty(Note) ? "＋标注" : "标注"; } }

    public bool HasMeta { get { return _memo || _priority > 0 || !string.IsNullOrEmpty(_due); } }

    public bool Pinned
    {
        get { return _pinned; }
        set
        {
            _pinned = value;
            Raise("Pinned");
            Raise("PinColor");
        }
    }

    public string PinColor { get { return _pinned ? "#FF0A84FF" : "#FFB8B8BD"; } }

    public bool IsOverdue
    {
        get
        {
            DateTime d;
            int diff;
            if (_memo || _done || _crossed || !TryGetDue(out d, out diff)) { return false; }
            return diff < 0;
        }
    }

    public string PriorityLabel
    {
        get
        {
            if (_priority > 0) { return "重要"; }
            return "＋重要";
        }
    }

    public string PriorityColor
    {
        get
        {
            if (_priority > 0) { return "#FFFF3B30"; }
            return "#FFAEAEB2";
        }
    }

    public string PriorityBg
    {
        get
        {
            if (_priority > 0) { return "#1FFF3B30"; }
            return "#0D000000";
        }
    }

    public string DueLabel
    {
        get
        {
            DateTime d;
            int diff;
            if (!TryGetDue(out d, out diff)) { return string.IsNullOrEmpty(_due) ? "＋日期" : _due; }
            if (diff < 0) { return "已过期 " + d.ToString("M/d", CultureInfo.InvariantCulture); }
            if (diff == 0) { return "今天"; }
            if (diff == 1) { return "明天"; }
            if (diff == 2) { return "后天"; }
            return d.ToString("M/d", CultureInfo.InvariantCulture);
        }
    }

    public string DueColor
    {
        get
        {
            DateTime d;
            int diff;
            if (!TryGetDue(out d, out diff) || _done || _crossed) { return "#FFAEAEB2"; }
            if (diff < 0) { return "#FFFF3B30"; }
            if (diff <= 1) { return "#FFFF9500"; }
            return "#FF8E8E93";
        }
    }

    public string DueBg
    {
        get
        {
            DateTime d;
            int diff;
            if (!TryGetDue(out d, out diff) || _done || _crossed) { return "#0D000000"; }
            if (diff < 0) { return "#1FFF3B30"; }
            if (diff <= 1) { return "#1FFF9500"; }
            return "#14000000";
        }
    }
}

public static class Dpi
{
    [DllImport("shcore.dll")]
    public static extern int SetProcessDpiAwareness(int awareness);
}

public static class WinZ
{
    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    public static void AssertTopmost(IntPtr h)
    {
        if (h != IntPtr.Zero) { SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x13); }
    }

    public static void ClearTopmost(IntPtr h)
    {
        if (h != IntPtr.Zero) { SetWindowPos(h, new IntPtr(-2), 0, 0, 0, 0, 0x13); }
    }
}
'@

[void][Dpi]::SetProcessDpiAwareness(1)

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$BALL_SIZE = 58
$BALL_R = 29
$PANEL_W = 360
$PANEL_H = 500
$PANEL_R = 26
$PAD = 14
$RING_C = 138.23
$DEFAULT_PANEL_W = 360
$DEFAULT_PANEL_H = 500
$LARGE_PANEL_W = 610
$LARGE_PANEL_H = 750
$MIN_PANEL_W = 290
$MIN_PANEL_H = 340

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'todolist', [ref]$created)
if (-not $created) { return }

$dataDir = Join-Path $env:APPDATA 'todolist'
$dataFile = Join-Path $dataDir 'todos.json'
$settingsFile = Join-Path $dataDir 'settings.json'
$imagesDir = Join-Path $dataDir 'images'
$canvasFile = Join-Path $dataDir 'canvas.json'
$imageExts = @('.png', '.jpg', '.jpeg', '.bmp', '.gif', '.tif', '.tiff', '.ico', '.webp')
$todos = New-Object 'System.Collections.ObjectModel.ObservableCollection[TodoItem]'

function New-TodoItem {
  param([string]$Text, [bool]$Done = $false, [bool]$Crossed = $false, [string]$Id, [int]$Priority = 0, [string]$Due, [bool]$Pinned = $false, [string]$Note = '', [bool]$Memo = $false)
  if (-not $Id) { $Id = [Guid]::NewGuid().ToString('N') }
  $item = New-Object TodoItem
  $item.Id = $Id
  $item.Text = $Text
  $item.Memo = $Memo
  if ($Done) { $item.Done = $true } elseif ($Crossed) { $item.Crossed = $true }
  $item.Priority = $Priority
  $item.Due = $Due
  $item.Pinned = $Pinned
  $item.Note = $Note
  return $item
}

function Load-Todos {
  if (-not (Test-Path -LiteralPath $dataFile)) { return }
  try {
    $items = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($dataFile))
    $pinned = New-Object 'System.Collections.Generic.List[TodoItem]'
    $normal = New-Object 'System.Collections.Generic.List[TodoItem]'
    foreach ($t in @($items)) {
      if (-not $t) { continue }
      $text = [string]$t.Text
      if ([string]::IsNullOrWhiteSpace($text)) { continue }
      $prio = 0
      if ($null -ne $t.Priority) { $prio = [int]$t.Priority }
      if ($prio -gt 0) { $prio = 3 }
      $due = $null
      if ($t.Due) { $due = [string]$t.Due }
      $isDone = [bool]$t.Done
      $isCrossed = $false
      if (-not $isDone) { $isCrossed = [bool]$t.Crossed }
      $note = ''
      if ($null -ne $t.Note) { $note = [string]$t.Note }
      $isMemo = ($t.Memo -eq $true)
      if ($isMemo) { $isDone = $false; $isCrossed = $false }
      $item = New-TodoItem -Text $text -Done $isDone -Crossed $isCrossed -Id ([string]$t.Id) -Priority $prio -Due $due -Pinned ([bool]$t.Pinned) -Note $note -Memo $isMemo
      if ($null -ne $t.Children) {
        foreach ($c in @($t.Children)) {
          if (-not $c) { continue }
          $ct = [string]$c.Text
          if ([string]::IsNullOrWhiteSpace($ct)) { continue }
          $cDone = [bool]$c.Done
          $cCrossed = $false
          if (-not $cDone) { $cCrossed = [bool]$c.Crossed }
          $cPrio = 0
          if ($null -ne $c.Priority) { $cPrio = [int]$c.Priority }
          if ($cPrio -gt 0) { $cPrio = 3 }
          $cDue = $null
          if ($c.Due) { $cDue = [string]$c.Due }
          $cNote = ''
          if ($null -ne $c.Note) { $cNote = [string]$c.Note }
          $cMemo = ($c.Memo -eq $true)
          if ($cMemo) { $cDone = $false; $cCrossed = $false }
          $item.Children.Add((New-TodoItem -Text $ct -Done $cDone -Crossed $cCrossed -Id ([string]$c.Id) -Priority $cPrio -Due $cDue -Note $cNote -Memo $cMemo))
        }
      }
      if ($item.Pinned) { $pinned.Add($item) } else { $normal.Add($item) }
    }
    foreach ($x in $pinned) { $todos.Add($x) }
    foreach ($x in $normal) { $todos.Add($x) }
  } catch { }
}

function Save-Todos {
  try {
    if (-not (Test-Path -LiteralPath $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
    $data = @($todos | ForEach-Object {
      $kids = @($_.Children | ForEach-Object { [pscustomobject]@{ Id = $_.Id; Text = $_.Text; Done = $_.Done; Crossed = $_.Crossed; Priority = $_.Priority; Due = $_.Due; Memo = $_.Memo; Note = $_.Note } })
      [pscustomobject]@{ Id = $_.Id; Text = $_.Text; Done = $_.Done; Crossed = $_.Crossed; Priority = $_.Priority; Due = $_.Due; Pinned = $_.Pinned; Memo = $_.Memo; Note = $_.Note; Children = $kids }
    })
    $json = ConvertTo-Json -InputObject $data -Depth 5
    [System.IO.File]::WriteAllText($dataFile, $json, (New-Object System.Text.UTF8Encoding($false)))
  } catch { }
}

function Load-Settings {
  $script:ballLeft = $null
  $script:ballTop = $null
  if (-not (Test-Path -LiteralPath $settingsFile)) { return }
  try {
    $s = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($settingsFile))
    $script:stayOpen = ($s.StayOpen -eq $true)
    $themeName = [string]$s.Theme
    if ($themeName -eq 'qoder' -or $themeName -eq 'kraft') { $script:theme = 'qoder' } else { $script:theme = 'glass' }
    $pw = 0.0
    $ph = 0.0
    if ($null -ne $s.PanelW) { $pw = [double]$s.PanelW }
    if ($null -ne $s.PanelH) { $ph = [double]$s.PanelH }
    if ($pw -le 0 -or $ph -le 0) {
      if ($s.LargePanel -eq $true) { $pw = $LARGE_PANEL_W; $ph = $LARGE_PANEL_H }
      else { $pw = $DEFAULT_PANEL_W; $ph = $DEFAULT_PANEL_H }
    }
    $script:panelW = [Math]::Max($MIN_PANEL_W, [Math]::Min($pw, 1600.0))
    $script:panelH = [Math]::Max($MIN_PANEL_H, [Math]::Min($ph, 1200.0))
    $script:largePanel = ($script:panelW -gt $DEFAULT_PANEL_W + 10 -or $script:panelH -gt $DEFAULT_PANEL_H + 10)
    if ($s -and $null -ne $s.Left -and $null -ne $s.Top) {
      $script:ballLeft = [double]$s.Left
      $script:ballTop = [double]$s.Top
    }
  } catch { }
}

function Save-Settings {
  try {
    if (-not (Test-Path -LiteralPath $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
    $json = ConvertTo-Json -InputObject ([pscustomobject]@{
      Left = [Math]::Round($script:ballLeft, 1)
      Top = [Math]::Round($script:ballTop, 1)
      PanelW = [Math]::Round($script:panelW, 1)
      PanelH = [Math]::Round($script:panelH, 1)
      Theme = $script:theme
      LargePanel = $script:largePanel
      StayOpen = $script:stayOpen
      AlwaysOnTop = $script:stayOpen
    })
    [System.IO.File]::WriteAllText($settingsFile, $json, (New-Object System.Text.UTF8Encoding($false)))
  } catch { }
}

function Clamp-Rect {
  param([double]$Left, [double]$Top, [double]$Width, [double]$Height)
  $minL = [System.Windows.SystemParameters]::VirtualScreenLeft + 8
  $minT = [System.Windows.SystemParameters]::VirtualScreenTop + 8
  $maxL = $minL + [System.Windows.SystemParameters]::VirtualScreenWidth - $Width - 16
  $maxT = $minT + [System.Windows.SystemParameters]::VirtualScreenHeight - $Height - 16
  if ($maxL -lt $minL) { $maxL = $minL }
  if ($maxT -lt $minT) { $maxT = $minT }
  return @([Math]::Min([Math]::Max($minL, $Left), $maxL), [Math]::Min([Math]::Max($minT, $Top), $maxT))
}

function Clamp-Ball {
  $pos = Clamp-Rect $script:ballLeft $script:ballTop $BALL_SIZE $BALL_SIZE
  $script:ballLeft = $pos[0]
  $script:ballTop = $pos[1]
}

$script:largePanel = $false
$script:stayOpen = $false
$script:menuOpen = $false
$script:lastDrop = [DateTime]::MinValue
$script:deletedCards = New-Object System.Collections.ArrayList
$script:panelW = $DEFAULT_PANEL_W
$script:panelH = $DEFAULT_PANEL_H
$script:theme = 'glass'
$script:panelResize = $null
Add-Type -AssemblyName System.Windows.Forms

function Get-WorkArea {
  $area = [System.Windows.SystemParameters]::WorkArea
  try {
    $handle = [System.Windows.Interop.WindowInteropHelper]::new($win).Handle
    $screen = [System.Windows.Forms.Screen]::FromHandle($handle).WorkingArea
    $matrix = [System.Windows.PresentationSource]::FromVisual($win).CompositionTarget.TransformFromDevice
    $area = [System.Windows.Rect]::new(($screen.Left*$matrix.M11),($screen.Top*$matrix.M22),($screen.Width*$matrix.M11),($screen.Height*$matrix.M22))
  } catch { }
  return $area
}

function Update-PanelScale {
  $r = [Math]::Min(($script:PANEL_W / 360.0), ($script:PANEL_H / 500.0))
  $sc = 1.0 + ($r - 1.0) * 0.45
  if ($sc -lt 0.80) { $sc = 0.80 }
  if ($sc -gt 1.55) { $sc = 1.55 }
  $panel.LayoutTransform = [System.Windows.Media.ScaleTransform]::new($sc, $sc)
}

function Get-PanelPos {
  $area = Get-WorkArea
  $script:PANEL_W = [Math]::Max($MIN_PANEL_W, [Math]::Min($script:panelW, ($area.Width - 24.0)))
  $script:PANEL_H = [Math]::Max($MIN_PANEL_H, [Math]::Min($script:panelH, ($area.Height - 24.0)))
  Update-PanelScale
  $left = $script:ballLeft
  if (($left + $BALL_SIZE/2) -gt ($area.Left + $area.Width/2)) { $left += $BALL_SIZE - $PANEL_W }
  $top = $script:ballTop + ($BALL_SIZE - $PANEL_H)/2
  $left = [Math]::Max(($area.Left+12.0),[Math]::Min($left,($area.Right-$PANEL_W-12.0)))
  $top = [Math]::Max(($area.Top+12.0),[Math]::Min($top,($area.Bottom-$PANEL_H-12.0)))
  return @($left,$top)
}

function Sync-PanelButtons {
  $p = $script:palette
  $isBig = ($script:panelW -gt $DEFAULT_PANEL_W + 10 -or $script:panelH -gt $DEFAULT_PANEL_H + 10)
  $sizeBtn.Content = if ($isBig) { '↙' } else { '↗' }
  $sizeBtn.ToolTip = if ($isBig) { '还原面板 (F11)' } else { '放大面板 (F11)' }
  if ($script:stayOpen) { $stayBtn.Foreground = ConvertTo-Brush $p.AccentBrush } else { $stayBtn.Foreground = ConvertTo-Brush $p.MutedFg }
  $stayBtn.ToolTip = if ($script:stayOpen) { '已固定：窗口置顶并保持展开，点击取消' } else { '固定：窗口置顶并保持展开，切换到其他窗口时自动收起' }
}

function Update-WindowTop {
  $on = [bool]$script:stayOpen
  try { $win.Topmost = $on } catch { }
  try {
    $h = [System.Windows.Interop.WindowInteropHelper]::new($win).Handle
    if ($on) { [WinZ]::AssertTopmost($h) } else { [WinZ]::ClearTopmost($h) }
  } catch { }
}

function Toggle-PanelSize {
  if (-not $script:isExpanded) { return }
  $isBig = ($script:panelW -gt $DEFAULT_PANEL_W + 10 -or $script:panelH -gt $DEFAULT_PANEL_H + 10)
  if ($isBig) {
    $script:panelW = $DEFAULT_PANEL_W
    $script:panelH = $DEFAULT_PANEL_H
  } else {
    $script:panelW = $LARGE_PANEL_W
    $script:panelH = $LARGE_PANEL_H
  }
  $script:largePanel = -not $isBig
  Sync-PanelButtons
  Set-Expanded -Open $true -Resize
  Save-Settings
}

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="todolist"
        WindowStyle="None" AllowsTransparency="True" Background="{x:Null}"
        Topmost="True" ShowInTaskbar="False" ResizeMode="NoResize"
        Width="86" Height="86"
        FontFamily="Microsoft YaHei UI" UseLayoutRounding="True">
  <Window.Resources>
    <Style x:Key="GhostButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource GhostFg}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="14" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="{DynamicResource GhostHover}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="{DynamicResource GhostPressed}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="AccentButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="14" Background="{DynamicResource AccentBrush}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="{DynamicResource AccentHover}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="{DynamicResource AccentPressed}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SoftButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource InkFg}"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="10" Background="{DynamicResource SoftBg}" BorderBrush="{DynamicResource SoftBorder}" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="{DynamicResource SoftHover}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="TabButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource MutedFg}"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="8" Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Opacity" Value="0.85"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BubbleCheck" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="Row" CornerRadius="14" Background="{DynamicResource RowBg}" BorderBrush="{DynamicResource RowBorder}" BorderThickness="1" Padding="16,9,12,9">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="56"/>
                </Grid.ColumnDefinitions>
                <Grid Grid.Column="0" Width="22" Height="22" VerticalAlignment="Top">
                  <Border x:Name="Ring" CornerRadius="11" BorderThickness="2" BorderBrush="{DynamicResource RingBorder}" Background="{DynamicResource RingBg}"/>
                  <Path x:Name="Tick" Data="M 5.5,11.5 L 9.5,15.5 L 16.5,7" Stroke="White" StrokeThickness="2.4"
                        StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"
                        StrokeDashArray="18" StrokeDashOffset="0" Opacity="0"/>
                  <Path x:Name="Cross" Data="M 7,7 L 15,15 M 15,7 L 7,15" Stroke="White" StrokeThickness="2.2"
                        StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0"/>
                  <TextBlock x:Name="MemoMark" Text="≡" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource MutedFg}" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-2,0,0" Visibility="Collapsed"/>
                </Grid>
                <StackPanel Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Top">
                  <TextBox x:Name="Text" Text="{TemplateBinding Content}" IsReadOnly="True" IsReadOnlyCaretVisible="False" TextWrapping="Wrap" FontSize="14" Foreground="{DynamicResource InkFg}" Cursor="IBeam" ToolTip="点击文字直接编辑 · 在文字上拖动选中一部分，再右键改为待办 / 备忘"
                           SelectionBrush="{DynamicResource AccentBrush}" Background="Transparent" BorderThickness="0" Padding="0" Margin="0" FocusVisualStyle="{x:Null}"
                           AcceptsReturn="True" IsTabStop="False" VerticalScrollBarVisibility="Disabled" HorizontalScrollBarVisibility="Disabled" ContextMenu="{x:Null}"/>
                  <TextBox x:Name="EditText" Text="{Binding Text, Mode=TwoWay, UpdateSourceTrigger=PropertyChanged}" TextWrapping="Wrap" FontSize="14" Foreground="{DynamicResource InkFg}"
                           SelectionBrush="{DynamicResource AccentBrush}" Background="Transparent" BorderThickness="0" Padding="0" Margin="0"
                           AcceptsReturn="True" IsTabStop="False" VerticalScrollBarVisibility="Disabled" HorizontalScrollBarVisibility="Disabled"
                           ContextMenu="{x:Null}" Visibility="Collapsed"/>
                  <TextBlock x:Name="NoteText" Text="{Binding Note}" TextWrapping="Wrap" FontSize="12" Foreground="{DynamicResource MutedFg}" Margin="0,4,0,0" Visibility="Collapsed"/>
                  <ItemsControl x:Name="SubList" ItemsSource="{Binding Children}" Margin="0,6,0,0" Focusable="False">
                    <ItemsControl.ItemTemplate>
                      <DataTemplate>
                        <Grid x:Name="SubRow" Background="Transparent" Cursor="Hand" Margin="0,1,0,1" ToolTip="点击圆圈切换状态 · 点击文字直接编辑 · 拖动选中一部分后右键改为待办 / 备忘 · 按住空白处拖动可移出或放入其他待办">
                          <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                          </Grid.ColumnDefinitions>
                          <Grid Grid.Column="0" Width="16" Height="16" VerticalAlignment="Top" Margin="0,2,0,0">
                            <Border x:Name="SubRing" CornerRadius="8" BorderThickness="1.6" BorderBrush="{DynamicResource RingBorder}" Background="{DynamicResource RingBg}"/>
                            <Path x:Name="SubTick" Data="M 4,8.2 L 7,11.2 L 12,5.2" Stroke="White" StrokeThickness="1.9"
                                  StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Opacity="0"/>
                            <Path x:Name="SubCross" Data="M 5,5 L 11,11 M 11,5 L 5,11" Stroke="White" StrokeThickness="1.8"
                                  StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0"/>
                            <TextBlock x:Name="SubMemoMark" Text="≡" FontSize="13" FontWeight="SemiBold" Foreground="{DynamicResource MutedFg}" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-2,0,0" Visibility="Collapsed"/>
                          </Grid>
                          <StackPanel Grid.Column="1" Margin="7,0,2,0">
                            <TextBox x:Name="SubText" Text="{Binding Text, Mode=OneWay}" IsReadOnly="True" IsReadOnlyCaretVisible="False" TextWrapping="Wrap" FontSize="13" Foreground="{DynamicResource InkFg}" Cursor="IBeam" ToolTip="点击文字直接编辑 · 在文字上拖动选中一部分，再右键改为待办 / 备忘"
                                     SelectionBrush="{DynamicResource AccentBrush}" Background="Transparent" BorderThickness="0" Padding="0" Margin="0" FocusVisualStyle="{x:Null}"
                                     AcceptsReturn="False" IsTabStop="False" VerticalScrollBarVisibility="Disabled" HorizontalScrollBarVisibility="Disabled" ContextMenu="{x:Null}"/>
                            <TextBox x:Name="SubEditText" Text="{Binding Text, Mode=TwoWay, UpdateSourceTrigger=PropertyChanged}" TextWrapping="Wrap" FontSize="13" Foreground="{DynamicResource InkFg}"
                                     SelectionBrush="{DynamicResource AccentBrush}" Background="Transparent" BorderThickness="0" Padding="0" Margin="0"
                                     AcceptsReturn="False" IsTabStop="False" VerticalScrollBarVisibility="Disabled" HorizontalScrollBarVisibility="Disabled"
                                     ContextMenu="{x:Null}" Visibility="Collapsed"/>
                            <WrapPanel x:Name="SubMeta" Margin="0,2,0,0" Visibility="Collapsed">
                              <Border x:Name="SubPriorityChip" CornerRadius="6" Padding="5,1" Margin="0,0,4,2" Background="{Binding PriorityBg}" Visibility="Collapsed" IsHitTestVisible="False">
                                <TextBlock Text="重要" FontSize="10" Foreground="{Binding PriorityColor}"/>
                              </Border>
                              <Border x:Name="SubDueChip" CornerRadius="6" Padding="5,1" Margin="0,0,4,2" Background="{Binding DueBg}" Visibility="Collapsed" IsHitTestVisible="False">
                                <TextBlock Text="{Binding DueLabel}" FontSize="10" Foreground="{Binding DueColor}"/>
                              </Border>
                            </WrapPanel>
                            <TextBlock x:Name="SubNote" Text="{Binding Note}" TextWrapping="Wrap" FontSize="11" Foreground="{DynamicResource MutedFg}" Margin="0,2,0,0" Visibility="Collapsed"/>
                          </StackPanel>
                          <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top">
                            <Border x:Name="SubNoteChip" CornerRadius="6" Padding="5,1" Margin="0,1,2,0" Background="{DynamicResource ChipBg}" Cursor="Hand" Opacity="0" VerticalAlignment="Top" ToolTip="给小条目加标注（标注…）">
                              <TextBlock Text="{Binding NoteLabel}" FontSize="10" Foreground="{DynamicResource MutedFg}" IsHitTestVisible="False"/>
                            </Border>
                            <Border x:Name="SubDelete" Width="20" Height="20" CornerRadius="10" Background="Transparent" VerticalAlignment="Top" Cursor="Hand" Opacity="0">
                              <TextBlock Text="×" FontSize="14" Foreground="#FFFF3B30" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-2,0,0" IsHitTestVisible="False"/>
                            </Border>
                          </StackPanel>
                        </Grid>
                        <DataTemplate.Triggers>
                          <Trigger SourceName="SubRow" Property="IsMouseOver" Value="True">
                            <Setter TargetName="SubDelete" Property="Opacity" Value="1"/>
                            <Setter TargetName="SubNoteChip" Property="Opacity" Value="1"/>
                          </Trigger>
                          <DataTrigger Binding="{Binding HasNote}" Value="True">
                            <Setter TargetName="SubNote" Property="Visibility" Value="Visible"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding HasSubMeta}" Value="True">
                            <Setter TargetName="SubMeta" Property="Visibility" Value="Visible"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding HasPriority}" Value="True">
                            <Setter TargetName="SubPriorityChip" Property="Visibility" Value="Visible"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding HasDue}" Value="True">
                            <Setter TargetName="SubDueChip" Property="Visibility" Value="Visible"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding Memo}" Value="True">
                            <Setter TargetName="SubRing" Property="Visibility" Value="Collapsed"/>
                            <Setter TargetName="SubMemoMark" Property="Visibility" Value="Visible"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding IsEditing}" Value="True">
                            <Setter TargetName="SubText" Property="Visibility" Value="Collapsed"/>
                            <Setter TargetName="SubEditText" Property="Visibility" Value="Visible"/>
                            <Setter TargetName="SubRow" Property="Background" Value="{DynamicResource SoftBg}"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding Done}" Value="True">
                            <Setter TargetName="SubRing" Property="Background" Value="{DynamicResource AccentBrush}"/>
                            <Setter TargetName="SubRing" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                            <Setter TargetName="SubTick" Property="Opacity" Value="1"/>
                            <Setter TargetName="SubText" Property="TextDecorations" Value="Strikethrough"/>
                            <Setter TargetName="SubText" Property="Foreground" Value="{DynamicResource MutedFg}"/>
                          </DataTrigger>
                          <DataTrigger Binding="{Binding Crossed}" Value="True">
                            <Setter TargetName="SubRing" Property="Background" Value="#FFFF3B30"/>
                            <Setter TargetName="SubRing" Property="BorderBrush" Value="#FFFF3B30"/>
                            <Setter TargetName="SubCross" Property="Opacity" Value="1"/>
                            <Setter TargetName="SubText" Property="Foreground" Value="{DynamicResource MutedFg}"/>
                          </DataTrigger>
                        </DataTemplate.Triggers>
                      </DataTemplate>
                    </ItemsControl.ItemTemplate>
                  </ItemsControl>
                  <WrapPanel x:Name="Meta" Margin="0,5,0,0" Visibility="Collapsed">
                    <Border x:Name="PriorityChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Visibility="Collapsed" IsHitTestVisible="False" Background="{Binding PriorityBg}">
                      <TextBlock Text="重要" FontSize="11" Foreground="{Binding PriorityColor}"/>
                    </Border>
                    <Border x:Name="DateChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Visibility="Collapsed" IsHitTestVisible="False" Background="{Binding DueBg}">
                      <TextBlock Text="{Binding DueLabel}" FontSize="11" Foreground="{Binding DueColor}"/>
                    </Border>
                    <Border x:Name="NoteChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Cursor="Hand" Background="{DynamicResource ChipBg}">
                      <TextBlock Text="{Binding NoteLabel}" FontSize="11" Foreground="{DynamicResource MutedFg}" IsHitTestVisible="False"/>
                    </Border>
                    <Border x:Name="SubChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Cursor="Hand" Background="{DynamicResource ChipBg}">
                      <TextBlock Text="＋小条目" FontSize="11" Foreground="{DynamicResource MutedFg}" IsHitTestVisible="False"/>
                    </Border>
                    <Border x:Name="MemoChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Cursor="Hand" Background="{DynamicResource ChipBg}" ToolTip="切换整条为待办 / 备忘（右键也有）">
                      <TextBlock x:Name="MemoChipText" Text="{Binding MemoLabel}" FontSize="11" Foreground="{DynamicResource MutedFg}" IsHitTestVisible="False"/>
                    </Border>
                    <Border x:Name="ConvertChip" CornerRadius="8" Padding="7,2" Margin="0,0,5,4" Cursor="Hand" Background="{DynamicResource SoftBg}" Visibility="Collapsed" ToolTip="在文字上拖动选中一部分，再点这里或右键改为一条新待办">
                      <TextBlock Text="改为待办" FontSize="11" Foreground="{DynamicResource AccentBrush}" IsHitTestVisible="False"/>
                    </Border>
                  </WrapPanel>
                </StackPanel>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <DataTrigger Binding="{Binding HasMeta}" Value="True">
                <Setter TargetName="Meta" Property="Visibility" Value="Visible"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding HasPriority}" Value="True">
                <Setter TargetName="PriorityChip" Property="Visibility" Value="Visible"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding HasDue}" Value="True">
                <Setter TargetName="DateChip" Property="Visibility" Value="Visible"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding HasNote}" Value="True">
                <Setter TargetName="NoteText" Property="Visibility" Value="Visible"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding Children.Count}" Value="0">
                <Setter TargetName="SubList" Property="Visibility" Value="Collapsed"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding Memo}" Value="True">
                <Setter TargetName="Ring" Property="Visibility" Value="Collapsed"/>
                <Setter TargetName="MemoMark" Property="Visibility" Value="Visible"/>
                <Setter TargetName="ConvertChip" Property="Visibility" Value="Visible"/>
                <Setter TargetName="MemoChipText" Property="Foreground" Value="{DynamicResource AccentBrush}"/>
                <Setter TargetName="MemoChip" Property="Background" Value="{DynamicResource SoftBg}"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding IsEditing}" Value="True">
                <Setter TargetName="Text" Property="Visibility" Value="Collapsed"/>
                <Setter TargetName="EditText" Property="Visibility" Value="Visible"/>
                <Setter TargetName="Row" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
              </DataTrigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Row" Property="Background" Value="{DynamicResource RowBgHover}"/>
                <Setter TargetName="Meta" Property="Visibility" Value="Visible"/>
              </Trigger>
              <DataTrigger Binding="{Binding Done}" Value="True">
                <Setter TargetName="Ring" Property="Background" Value="{DynamicResource AccentBrush}"/>
                <Setter TargetName="Ring" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                <Setter TargetName="Tick" Property="Opacity" Value="1"/>
                <Setter TargetName="Text" Property="TextDecorations" Value="Strikethrough"/>
                <Setter TargetName="Text" Property="Foreground" Value="{DynamicResource MutedFg}"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding Crossed}" Value="True">
                <Setter TargetName="Ring" Property="Background" Value="#FFFF3B30"/>
                <Setter TargetName="Ring" Property="BorderBrush" Value="#FFFF3B30"/>
                <Setter TargetName="Cross" Property="Opacity" Value="1"/>
                <Setter TargetName="Text" Property="Foreground" Value="{DynamicResource MutedFg}"/>
              </DataTrigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <DataTemplate x:Key="TodoTemplate">
      <Grid x:Name="RowGrid" Margin="0,0,0,8" Background="Transparent">
        <CheckBox x:Name="Check" Style="{StaticResource BubbleCheck}" Content="{Binding Text}" ToolTip="点击圆圈切换状态 · 点击文字直接编辑 · 在文字上拖动选中一部分后右键可改为待办 / 备忘 · 按住空白处拖动排序，拖到另一条中间可放入其中"/>
        <Button x:Name="Pin" Content="&#xE718;" FontFamily="Segoe MDL2 Assets" FontSize="11" Style="{StaticResource GhostButton}"
                Width="24" Height="24" Padding="0" Foreground="{Binding PinColor}" HorizontalAlignment="Right" VerticalAlignment="Top"
                Margin="0,5,36,0" Opacity="0" ToolTip="置顶此条"/>
        <Button x:Name="Delete" Content="×" Style="{StaticResource GhostButton}" Width="24" Height="24" Padding="0" FontSize="16"
                Foreground="#FFFF3B30" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,5,8,0" Opacity="0" ToolTip="删除此条"/>
        <Border x:Name="DropHighlight" CornerRadius="14" BorderThickness="2" BorderBrush="{DynamicResource AccentBrush}" Background="{DynamicResource RingBg}"
                Opacity="0.72" Visibility="Collapsed" IsHitTestVisible="False"/>
      </Grid>
      <DataTemplate.Triggers>
        <DataTrigger Binding="{Binding Pinned}" Value="True">
          <Setter TargetName="Pin" Property="Opacity" Value="1"/>
        </DataTrigger>
        <Trigger SourceName="RowGrid" Property="IsMouseOver" Value="True">
          <Setter TargetName="Delete" Property="Opacity" Value="1"/>
          <Setter TargetName="Pin" Property="Opacity" Value="1"/>
        </Trigger>
      </DataTemplate.Triggers>
    </DataTemplate>
  </Window.Resources>

  <Border x:Name="Shell" Margin="14" CornerRadius="29" BorderThickness="1">
    <Border.Background>
      <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
        <GradientStop Color="#D0FFFFFF" Offset="0"/>
        <GradientStop Color="#B4FFFFFF" Offset="1"/>
      </LinearGradientBrush>
    </Border.Background>
    <Border.BorderBrush>
      <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
        <GradientStop Color="#FFFFFFFF" Offset="0"/>
        <GradientStop Color="#33000000" Offset="1"/>
      </LinearGradientBrush>
    </Border.BorderBrush>
    <Border.Effect>
      <DropShadowEffect BlurRadius="22" ShadowDepth="4" Direction="270" Opacity="0.26" Color="#FF1C1C1E"/>
    </Border.Effect>
    <Grid>
      <Grid x:Name="Ball" Background="Transparent" Cursor="Hand">
        <Ellipse x:Name="Gloss" Width="26" Height="26" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="7,6,0,0" IsHitTestVisible="False">
          <Ellipse.Fill>
            <RadialGradientBrush GradientOrigin="0.35,0.3" Center="0.35,0.3" RadiusX="0.8" RadiusY="0.8">
              <GradientStop Color="#B3FFFFFF" Offset="0"/>
              <GradientStop Color="#00FFFFFF" Offset="1"/>
            </RadialGradientBrush>
          </Ellipse.Fill>
        </Ellipse>
        <Ellipse x:Name="RingBg" Width="44" Height="44" Stroke="{DynamicResource BallRing}" StrokeThickness="3"/>
        <Ellipse x:Name="RingFg" Width="44" Height="44" Stroke="{DynamicResource AccentBrush}" StrokeThickness="3"
                 StrokeDashArray="138.23" StrokeDashOffset="138.23" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                 RenderTransformOrigin="0.5,0.5" Opacity="0">
          <Ellipse.RenderTransform>
            <RotateTransform Angle="-90"/>
          </Ellipse.RenderTransform>
        </Ellipse>
        <TextBlock x:Name="Badge" Text="0" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource MutedFg}"
                   HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Grid>

      <Grid ClipToBounds="True" x:Name="Panel" Visibility="Collapsed" Margin="16,14,16,12">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Grid x:Name="Header" Grid.Row="0" Background="Transparent" Cursor="SizeAll">
          <TextBlock Text="todolist" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource InkFg}" VerticalAlignment="Center" Margin="4,0,0,0"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <TextBlock x:Name="Summary" FontSize="12" Foreground="{DynamicResource MutedFg}" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <Button x:Name="ThemeBtn" Content="&#xE790;" FontFamily="Segoe MDL2 Assets" Style="{StaticResource GhostButton}" Width="28" Height="28" Padding="0" FontSize="13" ToolTip="切换主题：毛玻璃 / Qoder 浅色"/>
            <Button x:Name="StayBtn" Style="{StaticResource GhostButton}" Height="28" Padding="8,0" FontSize="12">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE718;" FontFamily="Segoe MDL2 Assets" FontSize="11" VerticalAlignment="Center" Margin="0,0,5,0"/>
                <TextBlock Text="固定" FontSize="12" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
            <Button x:Name="SizeBtn" Content="↗" Style="{StaticResource GhostButton}" Width="30" Height="28" Padding="0" FontSize="17"/>
            <Button x:Name="CollapseBtn" Content="–" Style="{StaticResource GhostButton}" Width="28" Height="28" Padding="0" FontSize="16"/>
          </StackPanel>
        </Grid>

        <Border Grid.Row="1" Margin="0,8,0,0" Height="28" CornerRadius="10" Background="{DynamicResource TabTrackBg}">
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>
            <Button x:Name="TabTodo" Grid.Column="0" Content="待办清单" Style="{StaticResource TabButton}" Margin="2"/>
            <Button x:Name="TabCanvas" Grid.Column="1" Content="图片画布" Style="{StaticResource TabButton}" Margin="2"/>
          </Grid>
        </Border>

        <Grid x:Name="InputRow" Grid.Row="2" Margin="0,8,0,0">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" CornerRadius="14" Background="{DynamicResource InputBg}" BorderBrush="{DynamicResource InputBorder}" BorderThickness="1" MinHeight="38" MaxHeight="120">
            <Grid>
              <TextBlock x:Name="Placeholder" Text="添加待办…（Shift+Enter 换行）" Foreground="{DynamicResource HintFg}" FontSize="14" Margin="12,0,0,0"
                         VerticalAlignment="Center" IsHitTestVisible="False"/>
              <TextBox x:Name="Input" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource InkFg}" CaretBrush="{DynamicResource AccentBrush}"
                       FontSize="14" Margin="12,6,12,6" VerticalContentAlignment="Center" MaxLength="1000"
                       AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
            </Grid>
          </Border>
          <Button x:Name="AddKindBtn" Grid.Column="1" Content="待办" Style="{StaticResource SoftButton}" Width="52" Height="38" VerticalAlignment="Top" Margin="8,0,0,0" FontSize="12" ToolTip="当前添加待办，点击切换为备忘"/>
          <Button x:Name="AddBtn" Grid.Column="2" Content="添加" Style="{StaticResource AccentButton}" Width="64" Height="38" VerticalAlignment="Top" Margin="8,0,0,0" FontSize="14"/>
        </Grid>

        <Grid x:Name="ItemsRow" Grid.Row="3" Margin="0,10,0,0">
          <ScrollViewer x:Name="Scroller" VerticalScrollBarVisibility="Hidden" HorizontalScrollBarVisibility="Disabled">
            <ItemsControl x:Name="Items" ItemTemplate="{StaticResource TodoTemplate}"/>
          </ScrollViewer>
          <TextBlock x:Name="EmptyHint" Text="还没有待办" Foreground="{DynamicResource MutedFg}" FontSize="14"
                     HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
          <Border x:Name="DropHint" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Top" Margin="0,6,0,0"
                  Padding="10,4" CornerRadius="9" Background="{DynamicResource PopupBg}" BorderBrush="{DynamicResource PopupBorder}" BorderThickness="1"
                  IsHitTestVisible="False">
            <TextBlock x:Name="DropHintText" FontSize="12" Foreground="{DynamicResource AccentBrush}"/>
          </Border>
        </Grid>

        <Grid x:Name="FooterRow" Grid.Row="4" Margin="0,8,0,0">
          <Button x:Name="QuitBtn" Content="退出" Style="{StaticResource GhostButton}" HorizontalAlignment="Left"
                  Height="28" Padding="10,0" FontSize="12" Foreground="{DynamicResource MutedFg}"/>
          <Button x:Name="ClearBtn" Content="清除已完成" Style="{StaticResource GhostButton}" HorizontalAlignment="Right"
                  Height="28" Padding="10,0" Margin="0,0,20,0" FontSize="12" Foreground="{DynamicResource AccentBrush}" Visibility="Collapsed"/>
        </Grid>

        <Grid x:Name="CanvasHost" Grid.Row="2" Grid.RowSpan="3" Margin="0,8,0,0" Visibility="Collapsed" AllowDrop="True" Background="Transparent">
          <Border CornerRadius="14" Background="{DynamicResource CanvasBg}" BorderBrush="{DynamicResource CanvasBorder}" BorderThickness="1" ClipToBounds="True">
            <Grid x:Name="CanvasViewport" Focusable="True" Background="Transparent" ClipToBounds="True">
              <Canvas x:Name="CanvasBoard" Background="Transparent">
                <Canvas.RenderTransform>
                  <TransformGroup>
                    <ScaleTransform x:Name="CanvasScale" ScaleX="1" ScaleY="1"/>
                    <TranslateTransform x:Name="CanvasTranslate" X="0" Y="0"/>
                  </TransformGroup>
                </Canvas.RenderTransform>
              </Canvas>
              <TextBlock x:Name="CanvasHint" Text="Ctrl+V 粘贴截图 / 拖入图片文件&#x0a;滚轮缩放单图 · 空白处拖动平移&#x0a;双击预览 · Ctrl+0 显示全部" TextAlignment="Center" FontSize="12" Foreground="{DynamicResource HintFg}" LineHeight="20" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>
            </Grid>
          </Border>
          <Button x:Name="UndoBtn" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,8" Visibility="Collapsed" Content="↶  撤销删除   Ctrl+Z" Background="#FF1565C0" Foreground="White" BorderThickness="0" Padding="10,5" FontSize="12" Cursor="Hand"/>
        </Grid>

        <Grid x:Name="Picker" Grid.Row="0" Grid.RowSpan="5" Visibility="Collapsed" Background="{DynamicResource OverlayBg}">
          <Border Width="268" VerticalAlignment="Center" HorizontalAlignment="Center" CornerRadius="18" Background="{DynamicResource PopupBg}"
                  BorderBrush="{DynamicResource PopupBorder}" BorderThickness="1" Padding="16">
            <Border.Effect>
              <DropShadowEffect BlurRadius="18" ShadowDepth="3" Direction="270" Opacity="0.2" Color="#FF1C1C1E"/>
            </Border.Effect>
            <StackPanel>
              <TextBlock Text="截止日期" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource InkFg}"/>
              <TextBlock x:Name="PickerItem" FontSize="12" Foreground="{DynamicResource MutedFg}" Margin="0,3,0,12" TextTrimming="CharacterEllipsis"/>
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Grid.RowDefinitions>
                  <RowDefinition Height="Auto"/>
                  <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Button x:Name="DueToday" Grid.Row="0" Grid.Column="0" Content="今天" Style="{StaticResource SoftButton}"/>
                <Button x:Name="DueTomorrow" Grid.Row="0" Grid.Column="1" Content="明天" Style="{StaticResource SoftButton}" Margin="0,0,0,8"/>
                <Button x:Name="DueNextWeek" Grid.Row="1" Grid.Column="0" Content="下周" Style="{StaticResource SoftButton}"/>
                <Button x:Name="DueNone" Grid.Row="1" Grid.Column="1" Content="不设置" Style="{StaticResource SoftButton}" Margin="0,0,0,8"/>
              </Grid>
              <Grid Margin="0,4,0,0">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Grid.Column="0" CornerRadius="10" Background="{DynamicResource SoftBg}" BorderBrush="{DynamicResource SoftBorder}" BorderThickness="1" Height="34">
                  <Grid>
                    <TextBlock x:Name="DuePlaceholder" Text="2026-12-25" Foreground="{DynamicResource HintFg}" FontSize="13" Margin="10,0,0,0"
                               VerticalAlignment="Center" IsHitTestVisible="False"/>
                    <TextBox x:Name="DueInput" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource InkFg}" CaretBrush="{DynamicResource AccentBrush}"
                             FontSize="13" Margin="10,0,10,0" VerticalContentAlignment="Center"/>
                  </Grid>
                </Border>
                <Button x:Name="DueApply" Grid.Column="1" Content="确定" Style="{StaticResource AccentButton}" Width="56" Height="34" Margin="8,0,0,0" FontSize="13"/>
              </Grid>
              <TextBlock x:Name="PickerHint" Text="日期格式：2026-12-25" FontSize="11" Foreground="#FFFF3B30" Margin="0,6,0,0" Visibility="Collapsed"/>
              <Button x:Name="DueCancel" Content="取消" Style="{StaticResource GhostButton}" Height="28" Margin="0,8,0,0" FontSize="12" Foreground="{DynamicResource MutedFg}"/>
            </StackPanel>
          </Border>
        </Grid>

        <Grid x:Name="NoteEditor" Grid.Row="0" Grid.RowSpan="5" Visibility="Collapsed" Background="{DynamicResource OverlayBg}">
          <Border Width="288" VerticalAlignment="Center" HorizontalAlignment="Center" CornerRadius="18" Background="{DynamicResource PopupBg}"
                  BorderBrush="{DynamicResource PopupBorder}" BorderThickness="1" Padding="16">
            <Border.Effect>
              <DropShadowEffect BlurRadius="18" ShadowDepth="3" Direction="270" Opacity="0.2" Color="#FF1C1C1E"/>
            </Border.Effect>
            <StackPanel>
              <TextBlock Text="标注" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource InkFg}"/>
              <TextBlock x:Name="NoteItem" FontSize="12" Foreground="{DynamicResource MutedFg}" Margin="0,3,0,10" TextTrimming="CharacterEllipsis"/>
              <Border CornerRadius="10" Background="{DynamicResource InputBg}" BorderBrush="{DynamicResource InputBorder}" BorderThickness="1">
                <Grid>
                  <TextBlock x:Name="NotePlaceholder" Text="写点备注、说明或补充…" Foreground="{DynamicResource HintFg}" FontSize="13" Margin="10,7,10,0"
                             VerticalAlignment="Top" IsHitTestVisible="False"/>
                  <TextBox x:Name="NoteInput" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource InkFg}" CaretBrush="{DynamicResource AccentBrush}"
                           FontSize="13" Margin="9,6,9,6" MaxLength="2000" AcceptsReturn="True" TextWrapping="Wrap"
                           VerticalScrollBarVisibility="Auto" MinHeight="86" MaxHeight="180"/>
                </Grid>
              </Border>
              <TextBlock Text="支持多行，留空保存可清除标注" FontSize="11" Foreground="{DynamicResource HintFg}" Margin="0,6,0,0"/>
              <Grid Margin="0,10,0,0">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Button x:Name="NoteCancel" Grid.Column="0" Content="取消" Style="{StaticResource SoftButton}" Height="34" Margin="0,0,4,0"/>
                <Button x:Name="NoteSave" Grid.Column="1" Content="保存" Style="{StaticResource AccentButton}" Height="34" Margin="4,0,0,0" FontSize="13"/>
              </Grid>
            </StackPanel>
          </Border>
        </Grid>

        <Grid x:Name="SubPicker" Grid.Row="0" Grid.RowSpan="5" Visibility="Collapsed" Background="{DynamicResource OverlayBg}">
          <Border Width="288" VerticalAlignment="Center" HorizontalAlignment="Center" CornerRadius="18" Background="{DynamicResource PopupBg}"
                  BorderBrush="{DynamicResource PopupBorder}" BorderThickness="1" Padding="16">
            <Border.Effect>
              <DropShadowEffect BlurRadius="18" ShadowDepth="3" Direction="270" Opacity="0.2" Color="#FF1C1C1E"/>
            </Border.Effect>
            <StackPanel>
              <TextBlock Text="添加小条目" FontSize="15" FontWeight="SemiBold" Foreground="{DynamicResource InkFg}"/>
              <TextBlock x:Name="SubParent" FontSize="12" Foreground="{DynamicResource MutedFg}" Margin="0,3,0,4" TextTrimming="CharacterEllipsis"/>
              <TextBlock x:Name="SubHint" Text="回车添加并继续输入，Esc 完成" FontSize="11" Foreground="{DynamicResource HintFg}" Margin="0,0,0,8"/>
              <Border CornerRadius="10" Background="{DynamicResource InputBg}" BorderBrush="{DynamicResource InputBorder}" BorderThickness="1" Height="36">
                <Grid>
                  <TextBlock x:Name="SubPlaceholder" Text="小条目内容…" Foreground="{DynamicResource HintFg}" FontSize="13" Margin="10,0,0,0"
                             VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <TextBox x:Name="SubInput" Background="Transparent" BorderThickness="0" Foreground="{DynamicResource InkFg}" CaretBrush="{DynamicResource AccentBrush}"
                           FontSize="13" Margin="10,0,10,0" VerticalContentAlignment="Center" MaxLength="200"/>
                </Grid>
              </Border>
              <Grid Margin="0,10,0,0">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Button x:Name="SubCancel" Grid.Column="0" Content="完成" Style="{StaticResource SoftButton}" Height="34" Margin="0,0,4,0"/>
                <Button x:Name="SubAdd" Grid.Column="1" Content="添加" Style="{StaticResource AccentButton}" Height="34" Margin="4,0,0,0" FontSize="13"/>
              </Grid>
            </StackPanel>
          </Border>
        </Grid>

        <Grid x:Name="ImageViewer" Grid.Row="0" Grid.RowSpan="5" Visibility="Collapsed" Background="#B3000000" Cursor="Hand">
          <Border Background="#F21C1C1E" CornerRadius="14" Margin="10,10,10,28" Padding="6">
            <Image x:Name="ViewerImage" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
          </Border>
          <TextBlock Text="点击任意处关闭" FontSize="11" Foreground="#CCFFFFFF" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,9" IsHitTestVisible="False"/>
        </Grid>
      </Grid>

      <Border x:Name="ResizeGripTL" Width="20" Height="20" HorizontalAlignment="Left" VerticalAlignment="Top"
              Background="Transparent" Cursor="SizeNWSE" ToolTip="拖动调整面板大小" Visibility="Collapsed">
        <Path Data="M 6,14 L 14,6 M 6,17 L 17,6" Stroke="{DynamicResource GripDot}" StrokeThickness="1.8"
              StrokeStartLineCap="Round" StrokeEndLineCap="Round" IsHitTestVisible="False"/>
      </Border>
      <Border x:Name="ResizeGripTR" Width="20" Height="20" HorizontalAlignment="Right" VerticalAlignment="Top"
              Background="Transparent" Cursor="SizeNESW" ToolTip="拖动调整面板大小" Visibility="Collapsed">
        <Path Data="M 14,14 L 6,6 M 14,17 L 3,6" Stroke="{DynamicResource GripDot}" StrokeThickness="1.8"
              StrokeStartLineCap="Round" StrokeEndLineCap="Round" IsHitTestVisible="False"/>
      </Border>
      <Border x:Name="ResizeGripBL" Width="20" Height="20" HorizontalAlignment="Left" VerticalAlignment="Bottom"
              Background="Transparent" Cursor="SizeNESW" ToolTip="拖动调整面板大小" Visibility="Collapsed">
        <Path Data="M 6,6 L 14,14 M 6,3 L 17,14" Stroke="{DynamicResource GripDot}" StrokeThickness="1.8"
              StrokeStartLineCap="Round" StrokeEndLineCap="Round" IsHitTestVisible="False"/>
      </Border>
      <Border x:Name="ResizeGripBR" Width="20" Height="20" HorizontalAlignment="Right" VerticalAlignment="Bottom"
              Background="Transparent" Cursor="SizeNWSE" ToolTip="拖动调整面板大小" Visibility="Collapsed">
        <Path Data="M 14,6 L 6,14 M 14,3 L 3,14" Stroke="{DynamicResource GripDot}" StrokeThickness="1.8"
              StrokeStartLineCap="Round" StrokeEndLineCap="Round" IsHitTestVisible="False"/>
      </Border>
    </Grid>
  </Border>
</Window>
'@

$win = [System.Windows.Markup.XamlReader]::Parse($xaml)
$shell = $win.FindName('Shell')
$ball = $win.FindName('Ball')
$panel = $win.FindName('Panel')
$ringFg = $win.FindName('RingFg')
$badge = $win.FindName('Badge')
$summary = $win.FindName('Summary')
$collapseBtn = $win.FindName('CollapseBtn')
$placeholder = $win.FindName('Placeholder')
$inputBox = $win.FindName('Input')
$addBtn = $win.FindName('AddBtn')
$addKindBtn = $win.FindName('AddKindBtn')
$scroller = $win.FindName('Scroller')
$items = $win.FindName('Items')
$emptyHint = $win.FindName('EmptyHint')
$quitBtn = $win.FindName('QuitBtn')
$clearBtn = $win.FindName('ClearBtn')
$picker = $win.FindName('Picker')
$pickerItem = $win.FindName('PickerItem')
$dueToday = $win.FindName('DueToday')
$dueTomorrow = $win.FindName('DueTomorrow')
$dueNextWeek = $win.FindName('DueNextWeek')
$dueNone = $win.FindName('DueNone')
$dueInput = $win.FindName('DueInput')
$duePlaceholder = $win.FindName('DuePlaceholder')
$dueApply = $win.FindName('DueApply')
$dueCancel = $win.FindName('DueCancel')
$pickerHint = $win.FindName('PickerHint')
$tabTodo = $win.FindName('TabTodo')
$tabCanvas = $win.FindName('TabCanvas')
$inputRow = $win.FindName('InputRow')
$itemsRow = $win.FindName('ItemsRow')
$footerRow = $win.FindName('FooterRow')
$canvasHost = $win.FindName('CanvasHost')
$canvasViewport = $win.FindName('CanvasViewport')
$canvasBoard = $win.FindName('CanvasBoard')
$canvasScale = $win.FindName('CanvasScale')
$canvasTranslate = $win.FindName('CanvasTranslate')
$canvasHint = $win.FindName('CanvasHint')
$imageViewer = $win.FindName('ImageViewer')
$viewerImage = $win.FindName('ViewerImage')
$noteEditor = $win.FindName('NoteEditor')
$noteItemLabel = $win.FindName('NoteItem')
$noteInput = $win.FindName('NoteInput')
$notePlaceholder = $win.FindName('NotePlaceholder')
$noteCancel = $win.FindName('NoteCancel')
$noteSave = $win.FindName('NoteSave')
$subPicker = $win.FindName('SubPicker')
$subParent = $win.FindName('SubParent')
$subHint = $win.FindName('SubHint')
$subInput = $win.FindName('SubInput')
$subPlaceholder = $win.FindName('SubPlaceholder')
$subCancel = $win.FindName('SubCancel')
$subAdd = $win.FindName('SubAdd')
$dropHint = $win.FindName('DropHint')
$dropHintText = $win.FindName('DropHintText')

$items.ItemsSource = $todos

$script:win = $win
$script:anim = $null
$script:isExpanded = $false
$script:radius = $BALL_R
$script:dragItem = $null
$script:dragIndex = -1
$script:dragKind = ''
$script:dragParent = $null
$script:dragMoved = $false
$script:dragNestTarget = $null
$script:dragHl = $null
$script:dragChildEl = $null
$script:dragDrop = $null
$script:rowPress = $null
$script:pickItem = $null
$script:noteItem = $null
$script:subItem = $null
$script:subCount = 0
$script:addMemo = $false
$script:editItem = $null
$script:editBox = $null
$script:editOriginal = $null
$script:editIsChild = $false
$script:ctxTarget = $null
$script:ctxBox = $null
$script:ctxSel = ''
$script:ctxEndEdit = $false
$script:ctxMenu = $null
$script:rclickBox = $null
$script:rclickStart = 0
$script:rclickLen = 0
$script:rclickSel = ''
$script:view = 'todo'
$script:cards = New-Object System.Collections.ArrayList
$script:zoom = 1.0
$script:canvasDrag = $null
$script:canvasPan = $null
$script:resizeGrips = @($win.FindName('ResizeGripTL'), $win.FindName('ResizeGripTR'), $win.FindName('ResizeGripBL'), $win.FindName('ResizeGripBR'))

function ConvertTo-Brush {
  param([string]$Hex)
  return ([System.Windows.Media.BrushConverter]::new()).ConvertFromString($Hex)
}

$script:palettes = @{
  glass = @{
    ShellBg0 = '#D0FFFFFF'; ShellBg1 = '#B4FFFFFF'
    ShellBorder0 = '#FFFFFFFF'; ShellBorder1 = '#33000000'
    ShadowColor = '#FF1C1C1E'; ShadowOpacity = 0.26; ShadowBlur = 22.0; ShadowDepth = 4.0
    InkFg = '#FF1C1C1E'; MutedFg = '#FF8E8E93'; HintFg = '#FFAEAEB2'
    AccentBrush = '#FF0A84FF'; AccentHover = '#FF3A9BFF'; AccentPressed = '#FF0070D8'
    BallRing = '#1F000000'; ChipBg = '#0D000000'
    GhostFg = '#FF3A3A3C'; GhostHover = '#14000000'; GhostPressed = '#24000000'
    TabTrackBg = '#14000000'; TabActiveBg = '#FFFFFFFF'
    InputBg = '#FFFFFFFF'; InputBorder = '#1F000000'
    RowBg = '#F2FFFFFF'; RowBorder = '#1A000000'; RowBgHover = '#F5FFFFFF'
    RingBg = '#FFFFFFFF'; RingBorder = '#FFC7C7CC'
    GripDot = '#FFB8B8BD'
    CanvasBg = '#E8FFFFFF'; CanvasBorder = '#1A000000'
    OverlayBg = '#B3FFFFFF'; PopupBg = '#FFFFFFFF'; PopupBorder = '#1A000000'
    SoftBg = '#FFF2F2F7'; SoftHover = '#FFE5E5EA'; SoftBorder = '#14000000'
  }
  qoder = @{
    ShellBg0 = '#FFFFFFFF'; ShellBg1 = '#FFF7F8FA'
    ShellBorder0 = '#FFE8EAED'; ShellBorder1 = '#FFDFE2E6'
    ShadowColor = '#FF1A1C1F'; ShadowOpacity = 0.20; ShadowBlur = 26.0; ShadowDepth = 5.0
    InkFg = '#FF1A1C1F'; MutedFg = '#FF6E7278'; HintFg = '#FF9AA0A6'
    AccentBrush = '#FFC96442'; AccentHover = '#FFD67550'; AccentPressed = '#FFB4573A'
    BallRing = '#FFD8DBDF'; ChipBg = '#FFF0F1F3'
    GhostFg = '#FF3C4046'; GhostHover = '#FFEDEEF1'; GhostPressed = '#FFE1E3E7'
    TabTrackBg = '#FFEDEEF1'; TabActiveBg = '#FFFFFFFF'
    InputBg = '#FFF7F8F9'; InputBorder = '#FFE3E5E8'
    RowBg = '#FFFFFFFF'; RowBorder = '#FFE6E8EB'; RowBgHover = '#FFF7F8FA'
    RingBg = '#FFFFFFFF'; RingBorder = '#FFC9CDD2'
    GripDot = '#FFB6BBC1'
    CanvasBg = '#FFF7F8FA'; CanvasBorder = '#FFE3E5E8'
    OverlayBg = '#B8FFFFFF'; PopupBg = '#FFFFFFFF'; PopupBorder = '#FFE3E5E8'
    SoftBg = '#FFF2F3F5'; SoftHover = '#FFE9EBEE'; SoftBorder = '#FFE3E5E8'
  }
}
$script:palette = $script:palettes.glass

function Apply-Theme {
  $name = if ($script:theme -eq 'qoder') { 'qoder' } else { 'glass' }
  $script:theme = $name
  $p = $script:palettes[$name]
  $script:palette = $p
  foreach ($k in @('InkFg', 'MutedFg', 'HintFg', 'AccentBrush', 'AccentHover', 'AccentPressed', 'BallRing', 'ChipBg', 'GhostFg', 'GhostHover', 'GhostPressed', 'TabTrackBg', 'TabActiveBg', 'InputBg', 'InputBorder', 'RowBg', 'RowBorder', 'RowBgHover', 'RingBg', 'RingBorder', 'GripDot', 'CanvasBg', 'CanvasBorder', 'OverlayBg', 'PopupBg', 'PopupBorder', 'SoftBg', 'SoftHover', 'SoftBorder')) {
    $win.Resources[$k] = ConvertTo-Brush $p[$k]
  }
  $bg = New-Object System.Windows.Media.LinearGradientBrush
  $bg.StartPoint = [System.Windows.Point]::new(0, 0)
  $bg.EndPoint = [System.Windows.Point]::new(0, 1)
  $g1 = New-Object System.Windows.Media.GradientStop
  $g1.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($p.ShellBg0)
  $g1.Offset = 0
  $bg.GradientStops.Add($g1)
  $g2 = New-Object System.Windows.Media.GradientStop
  $g2.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($p.ShellBg1)
  $g2.Offset = 1
  $bg.GradientStops.Add($g2)
  $shell.Background = $bg
  $br = New-Object System.Windows.Media.LinearGradientBrush
  $br.StartPoint = [System.Windows.Point]::new(0, 0)
  $br.EndPoint = [System.Windows.Point]::new(0, 1)
  $b1 = New-Object System.Windows.Media.GradientStop
  $b1.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($p.ShellBorder0)
  $b1.Offset = 0
  $br.GradientStops.Add($b1)
  $b2 = New-Object System.Windows.Media.GradientStop
  $b2.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($p.ShellBorder1)
  $b2.Offset = 1
  $br.GradientStops.Add($b2)
  $shell.BorderBrush = $br
  $fx = New-Object System.Windows.Media.Effects.DropShadowEffect
  $fx.BlurRadius = $p.ShadowBlur
  $fx.ShadowDepth = $p.ShadowDepth
  $fx.Direction = 270
  $fx.Opacity = $p.ShadowOpacity
  $fx.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($p.ShadowColor)
  $shell.Effect = $fx
  Update-AddKindBtn
}

function Update-AddKindBtn {
  $p = $script:palette
  if ($script:addMemo) {
    $addKindBtn.Content = '备忘'
    $addKindBtn.Foreground = ConvertTo-Brush $p.AccentBrush
    $addKindBtn.ToolTip = '当前添加备忘：点击切回待办（备忘不显示勾选圆圈）'
    $placeholder.Text = '添加备忘…（Shift+Enter 换行）'
  } else {
    $addKindBtn.Content = '待办'
    $addKindBtn.Foreground = ConvertTo-Brush $p.InkFg
    $addKindBtn.ToolTip = '当前添加待办：点击切换为备忘'
    $placeholder.Text = '添加待办…（Shift+Enter 换行）'
  }
}

$script:timer = New-Object System.Windows.Threading.DispatcherTimer
$script:timer.Interval = [TimeSpan]::FromMilliseconds(16)
$script:timer.Add_Tick({
  $a = $script:anim
  if (-not $a) { $script:timer.Stop(); return }
  $p = [Math]::Min(1.0, $a.clock.Elapsed.TotalMilliseconds / $a.duration)
  $e = 1 - [Math]::Pow(1 - $p, 3)
  $script:win.Width = $a.w0 + ($a.w1 - $a.w0) * $e
  $script:win.Height = $a.h0 + ($a.h1 - $a.h0) * $e
  $script:win.Left = $a.l0 + ($a.l1 - $a.l0) * $e
  $script:win.Top = $a.t0 + ($a.t1 - $a.t0) * $e
  $rad = $a.r0 + ($a.r1 - $a.r0) * $e
  $shell.CornerRadius = New-Object System.Windows.CornerRadius($rad)
  $script:radius = $rad
  if ($a.opening) { $panel.Opacity = [Math]::Max(0.0,[Math]::Min(1.0,($p-0.22)/0.58)) }
  if (-not $script:isExpanded) { $ball.Opacity = [Math]::Min(1.0,$p*1.8) }
  if ($p -ge 1) {
    $script:anim = $null
    $script:timer.Stop()
  }
})

function Set-Expanded {
  param([bool]$Open,[switch]$Resize)
  if ($script:isExpanded -eq $Open -and -not $Resize) { return }
  $script:foldTimer.Stop()
  $duration = if ($Open) { 190.0 } else { 148.0 }
  if ($Resize) { $duration = 165.0 }
  if (-not [System.Windows.SystemParameters]::ClientAreaAnimation) { $duration = 1.0 }
  if ($Open) { $panel.Opacity = if ($Resize) { 1.0 } else { 0.0 } }
  else { $ball.Opacity = 0.0 }
  $script:isExpanded = $Open

  if ($Open) {
    $pos = Get-PanelPos
    $w = $PANEL_W + 2 * $PAD
    $h = $PANEL_H + 2 * $PAD
    $left = $pos[0] - $PAD
    $top = $pos[1] - $PAD
    $r = $PANEL_R
    $ball.Visibility = [System.Windows.Visibility]::Collapsed
    $panel.Visibility = [System.Windows.Visibility]::Visible
    Update-ResizeGrips
    if (-not $Resize) { Update-WindowTop }
  } else {
    Clamp-Ball
    if ($script:ctxMenu -and $script:ctxMenu.IsOpen) { $script:ctxMenu.IsOpen = $false }
    Finish-ItemEdit -Commit $true
    Hide-Picker
    Hide-NoteEditor
    Hide-SubPicker
    Close-ImageViewer
    Reset-RowDrag
    if ($script:canvasDrag) {
      $cd = Get-Card $script:canvasDrag.Id
      $cMoved = $script:canvasDrag.Moved
      $script:canvasDrag = $null
      if ($cd -and $cd.El -and $cd.El.IsMouseCaptured) { $cd.El.ReleaseMouseCapture() }
      if ($cMoved) { Save-Canvas }
    }
    if ($canvasViewport.IsMouseCaptured) { $canvasViewport.ReleaseMouseCapture() }
    $script:canvasPan = $null
    $w = $BALL_SIZE + 2 * $PAD
    $h = $BALL_SIZE + 2 * $PAD
    $left = $script:ballLeft - $PAD
    $top = $script:ballTop - $PAD
    $r = $BALL_R
    $panel.Visibility = [System.Windows.Visibility]::Collapsed
    $ball.Visibility = [System.Windows.Visibility]::Visible
    Update-ResizeGrips
  }

  $script:anim = @{
    clock = [System.Diagnostics.Stopwatch]::StartNew()
    opening = ($Open -and -not $Resize); duration = $duration
    w0 = $win.Width; w1 = $w
    h0 = $win.Height; h1 = $h
    l0 = $win.Left; l1 = $left
    t0 = $win.Top; t1 = $top
    r0 = $script:radius; r1 = $r
  }

  $script:timer.Start()

  if ($Open -and $win.IsVisible -and -not $Resize) {
    if ($script:view -eq 'canvas') { [void]$canvasViewport.Focus() } else { [void]$inputBox.Focus() }
  }
}

function Update-Summary {
  $left = 0
  $done = 0
  $overdue = 0
  $total = 0
  foreach ($t in $todos) {
    if ($t.Memo) { continue }
    $total++
    if ($t.Done) { $done++ } else { $left++ }
    if ($t.IsOverdue) { $overdue++ }
  }

  $summary.Text = if ($overdue -gt 0) { "未完成 $left · 逾期 $overdue" } else { "未完成 $left" }

  if ($total -eq 0) {
    $badge.Text = '0'
    $badge.Foreground = ConvertTo-Brush $script:palette.MutedFg
  } elseif ($left -eq 0) {
    $badge.Text = [char]0x2713
    $badge.Foreground = ConvertTo-Brush $script:palette.AccentBrush
  } else {
    $badge.Text = [string]$left
    $badge.Foreground = ConvertTo-Brush $script:palette.InkFg
  }

  $progress = if ($total -gt 0) { $done / $total } else { 0 }
  $ringFg.StrokeDashOffset = $RING_C * (1 - $progress)
  $ringFg.Opacity = if ($progress -gt 0) { 1 } else { 0 }

  $emptyHint.Visibility = if ($todos.Count -eq 0) { 'Visible' } else { 'Collapsed' }
  $clearBtn.Visibility = if ($done -gt 0) { 'Visible' } else { 'Collapsed' }
}

function Add-FromInput {
  $text = $inputBox.Text.Trim()
  $text = ($text -replace "`r`n", "`n") -replace "`r", "`n"
  if (-not $text) { return }
  $inputBox.Text = ''
  $todos.Add((New-TodoItem -Text $text -Memo $script:addMemo))
  $script:addMemo = $false
  Update-AddKindBtn
  Save-Todos
  Update-Summary
  $scroller.ScrollToEnd()
}

function Toggle-TodoState {
  param([TodoItem]$Todo)
  if ($Todo.Memo) { return }
  if ($Todo.Done) {
    $Todo.Done = $false
    $Todo.Crossed = $true
  } elseif ($Todo.Crossed) {
    $Todo.Crossed = $false
  } else {
    $Todo.Done = $true
  }
  Save-Todos
  Update-Summary
}

function Save-Canvas {
  try {
    if (-not (Test-Path -LiteralPath $dataDir)) { New-Item -ItemType Directory -Path $dataDir | Out-Null }
    $data = @($script:cards | ForEach-Object {
      [pscustomobject]@{ Id = $_.Id; File = $_.File; X = [Math]::Round($_.X, 1); Y = [Math]::Round($_.Y, 1); W = [Math]::Round($_.W, 1); H = [Math]::Round($_.H, 1) }
    })
    $json = ConvertTo-Json -InputObject $data -Depth 3
    [System.IO.File]::WriteAllText($canvasFile, $json, (New-Object System.Text.UTF8Encoding($false)))
    $script:canvasWriteFailed = $false
  } catch { $script:canvasWriteFailed = $true; [System.Media.SystemSounds]::Beep.Play() }
}

function Update-CanvasHint {
  $canvasHint.Visibility = if ($script:cards.Count -eq 0) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
}

function Get-Card {
  param([string]$Id)
  foreach ($c in $script:cards) {
    if ($c.Id -eq $Id) { return $c }
  }
  return $null
}

function Get-CanvasPoint {
  param([System.Windows.Point]$P)
  $sx = $canvasScale.ScaleX
  $sy = $canvasScale.ScaleY
  if ($sx -lt 0.009) { $sx = 1 }
  if ($sy -lt 0.009) { $sy = 1 }
  return [System.Windows.Point]::new((($P.X - $canvasTranslate.X) / $sx), (($P.Y - $canvasTranslate.Y) / $sy))
}

function Load-BitmapSource {
  param([string]$Path)
  $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
  $bmp.BeginInit()
  $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
  $bmp.CreateOptions = [System.Windows.Media.Imaging.BitmapCreateOptions]::IgnoreImageCache
  $bmp.UriSource = New-Object System.Uri($Path)
  $bmp.EndInit()
  $bmp.Freeze()
  return $bmp
}

function Add-CanvasCard {
  param([hashtable]$Rec)
  $card = New-Object System.Windows.Controls.Border
  $card.Width = $Rec.W
  $card.CornerRadius = New-Object System.Windows.CornerRadius(10)
  $card.Background = [System.Windows.Media.Brushes]::White
  $card.BorderBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(0x22, 0, 0, 0))
  $card.BorderThickness = New-Object System.Windows.Thickness(1)
  $card.Tag = [string]$Rec.Id
  $card.Cursor = [System.Windows.Input.Cursors]::SizeAll
  $card.AllowDrop = $true
  $fx = New-Object System.Windows.Media.Effects.DropShadowEffect
  $fx.BlurRadius = 12
  $fx.ShadowDepth = 3
  $fx.Direction = 270
  $fx.Opacity = 0.22
  $fx.Color = [System.Windows.Media.Color]::FromRgb(0x1C, 0x1C, 0x1E)
  $card.Effect = $fx

  $g = New-Object System.Windows.Controls.Grid
  $img = New-Object System.Windows.Controls.Image
  $img.Source = $Rec.Source
  $img.Width = [Math]::Max(1, ($Rec.W - 2))
  $img.Height = [Math]::Max(1, ($Rec.H - 2))
  $img.Stretch = [System.Windows.Media.Stretch]::Uniform
  $img.IsHitTestVisible = $false
  [void]$g.Children.Add($img)

  $del = New-Object System.Windows.Controls.Border
  $del.Width = 22
  $del.Height = 22
  $del.CornerRadius = New-Object System.Windows.CornerRadius(11)
  $del.Background = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(0xCC, 0x1C, 0x1C, 0x1E))
  $del.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
  $del.VerticalAlignment = [System.Windows.VerticalAlignment]::Top
  $del.Margin = New-Object System.Windows.Thickness(0, 5, 5, 0)
  $del.Cursor = [System.Windows.Input.Cursors]::Hand
  $del.Tag = [string]$Rec.Id
  $del.AllowDrop = $true
  $dt = New-Object System.Windows.Controls.TextBlock
  $dt.Text = '×'
  $dt.FontSize = 15
  $dt.Foreground = [System.Windows.Media.Brushes]::White
  $dt.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
  $dt.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
  $dt.Margin = New-Object System.Windows.Thickness(0, -2, 0, 0)
  $dt.IsHitTestVisible = $false
  $del.Child = $dt
  $del.Add_MouseLeftButtonDown({
    param($s, $e)
    $e.Handled = $true
    Remove-CanvasCard ([string]$s.Tag)
  })
  [void]$g.Children.Add($del)
  $card.Child = $g

  $card.Add_MouseLeftButtonDown({
    param($s, $e)
    $id = [string]$s.Tag
    if ($e.ClickCount -eq 2) {
      $script:canvasDrag = $null
      if ($s.IsMouseCaptured) { $s.ReleaseMouseCapture() }
      Open-ImageViewer $id
      $e.Handled = $true
      return
    }
    $rec = Get-Card $id
    if (-not $rec) { return }
    $cp = Get-CanvasPoint ($e.GetPosition($canvasViewport))
    $script:canvasDrag = @{ Id = $id; StartX = $cp.X; StartY = $cp.Y; X0 = $rec.X; Y0 = $rec.Y; Moved = $false }
    [void]$s.CaptureMouse()
    $e.Handled = $true
  })
  $card.Add_MouseMove({
    param($s, $e)
    $d = $script:canvasDrag
    if (-not $d -or $d.Id -ne [string]$s.Tag) { return }
    $cp = Get-CanvasPoint ($e.GetPosition($canvasViewport))
    $dx = $cp.X - $d.StartX
    $dy = $cp.Y - $d.StartY
    if (-not $d.Moved) {
      if (([Math]::Abs($dx) + [Math]::Abs($dy)) * $script:zoom -lt 3) { return }
      $d.Moved = $true
    }
    $rec = Get-Card $d.Id
    if (-not $rec) { return }
    $rec.X = $d.X0 + $dx
    $rec.Y = $d.Y0 + $dy
    [System.Windows.Controls.Canvas]::SetLeft($rec.El, $rec.X)
    [System.Windows.Controls.Canvas]::SetTop($rec.El, $rec.Y)
  })
  $card.Add_MouseLeftButtonUp({
    param($s, $e)
    $d = $script:canvasDrag
    if (-not $d) { return }
    $script:canvasDrag = $null
    $s.ReleaseMouseCapture()
    $e.Handled = $true
    if ($d.Moved) { Save-Canvas }
  })
  $card.Add_LostMouseCapture({
    $d = $script:canvasDrag
    if (-not $d) { return }
    $script:canvasDrag = $null
    if ($d.Moved) { Save-Canvas }
  })
  $card.Height = $Rec.H
  $card.ClipToBounds = $true
  $del.Visibility = 'Collapsed'
  $card.Add_MouseEnter({ param($sender,$evt) $sender.Child.Children[1].Visibility = 'Visible' })
  $card.Add_MouseLeave({ param($sender,$evt) $sender.Child.Children[1].Visibility = 'Collapsed' })
  $card.ToolTip = '滚轮缩放 · 双击预览 · 右键操作'
  $menu = New-Object System.Windows.Controls.ContextMenu
  $menu.Add_Opened({ $script:menuOpen = $true })
  $menu.Add_Closed({ $script:menuOpen = $false })
  foreach ($label in @('预览图片','复制图片','删除图片')) {
    $entry = New-Object System.Windows.Controls.MenuItem
    $entry.Header = $label
    $entry.Tag = $Rec.Id
    $entry.Padding = [System.Windows.Thickness]::new(8,5,16,5)
    if ($label -eq '删除图片') { $entry.Foreground = [System.Windows.Media.Brushes]::Firebrick }
    $entry.Add_Click({
      param($sender,$evt)
      $evt.Handled = $true
      $target = Get-Card ([string]$sender.Tag)
      if (-not $target) { return }
      switch ($sender.Header) {
        '删除图片' { Remove-CanvasCard $target.Id }
        '预览图片' { Open-ImageViewer $target.Id }
        '复制图片' { try { [System.Windows.Clipboard]::SetImage($target.Source) } catch { [System.Media.SystemSounds]::Beep.Play() } }
      }
    })
    [void]$menu.Items.Add($entry)
  }
  $card.ContextMenu = $menu
  $card.Add_MouseWheel({
    param($s,$e)
    if ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control) { return }
    $e.Handled = $true
    if ($script:canvasDrag -or $script:canvasPan) { return }
    $r = Get-Card ([string]$s.Tag)
    if (-not $r) { return }
    $pt = $e.GetPosition($canvasBoard)
    $w0 = [Math]::Max(1.0, $r.W - 2.0)
    $h0 = [Math]::Max(1.0, $r.H - 2.0)
    $long = [Math]::Max($w0,$h0)
    $ratio = [Math]::Max(40.0,[Math]::Min(4096.0,$long * [Math]::Pow(1.12, $e.Delta / 120.0))) / $long
    $r.X = $pt.X - 1 - ($pt.X - $r.X - 1) * $ratio
    $r.Y = $pt.Y - 1 - ($pt.Y - $r.Y - 1) * $ratio
    $r.W = 2 + $w0 * $ratio
    $r.H = 2 + $h0 * $ratio
    $s.Width = $r.W
    $s.Height = $r.H
    $s.Child.Children[0].Width = $r.W - 2
    $s.Child.Children[0].Height = $r.H - 2
    [System.Windows.Controls.Canvas]::SetLeft($s,$r.X)
    [System.Windows.Controls.Canvas]::SetTop($s,$r.Y)
    $script:resizeTimer.Stop()
    $script:resizeTimer.Start()
  })
  return $card
}

function Normalize-ImageSource {
  param([System.Windows.Media.Imaging.BitmapSource]$Source)
  if (-not $Source) { return $null }
  $f = $Source.Format
  $alphaFmt = ($f -eq [System.Windows.Media.PixelFormats]::Bgra32 -or $f -eq [System.Windows.Media.PixelFormats]::Pbgra32 -or
               $f -eq [System.Windows.Media.PixelFormats]::Rgba64 -or $f -eq [System.Windows.Media.PixelFormats]::Prgba64 -or
               $f -eq [System.Windows.Media.PixelFormats]::Rgba128Float -or $f -eq [System.Windows.Media.PixelFormats]::Prgba128Float)
  if (-not $alphaFmt) { return $Source }
  $w = $Source.PixelWidth
  $h = $Source.PixelHeight
  if ($w -le 0 -or $h -le 0) { return $Source }
  $bgra = [System.Windows.Media.Imaging.FormatConvertedBitmap]::new($Source, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
  $stride = $w * 4
  $buf = New-Object byte[] ($stride * $h)
  $bgra.CopyPixels($buf, $stride, 0)
  $total = $w * $h
  $step = [Math]::Max(1, [int]($total / 4000))
  $hasAlpha = $false
  for ($i = 0; $i -lt $total; $i += $step) {
    if ($buf[$i * 4 + 3] -ne 0) { $hasAlpha = $true; break }
  }
  if (-not $hasAlpha) {
    $opaque = [System.Windows.Media.Imaging.FormatConvertedBitmap]::new($bgra, [System.Windows.Media.PixelFormats]::Bgr32, $null, 0)
    if ($opaque.CanFreeze -and -not $opaque.IsFrozen) { $opaque.Freeze() }
    return $opaque
  }
  return $Source
}

function Read-StreamImage {
  param($Data)
  if (-not $Data) { return $null }
  try {
    $ms = $null
    if ($Data -is [System.IO.Stream]) { $ms = $Data }
    elseif ($Data -is [byte[]]) { $ms = New-Object System.IO.MemoryStream(, $Data) }
    if (-not $ms) { return $null }
    if ($ms.CanSeek) { $ms.Position = 0 }
    $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
    $bmp.BeginInit()
    $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
    $bmp.StreamSource = $ms
    $bmp.EndInit()
    $bmp.Freeze()
    return $bmp
  } catch { return $null }
}

function Convert-DibToBmpStream {
  param([byte[]]$Dib)
  if (-not $Dib -or $Dib.Length -lt 40) { return $null }
  try {
    $biSize = [BitConverter]::ToInt32($Dib, 0)
    if ($biSize -lt 12 -or $biSize -gt $Dib.Length) { return $null }
    $bpp = [BitConverter]::ToInt16($Dib, 14)
    $clrUsed = 0
    if ($biSize -ge 36) { $clrUsed = [BitConverter]::ToInt32($Dib, 32) }
    $pal = 0
    if ($bpp -le 8) { if ($clrUsed -gt 0) { $pal = $clrUsed } else { $pal = 1 -shl $bpp } }
    $off = 14 + $biSize + $pal * 4
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([byte]0x42)
    $bw.Write([byte]0x4D)
    $bw.Write([int](14 + $Dib.Length))
    $bw.Write([int]0)
    $bw.Write([int]$off)
    $bw.Write($Dib)
    $bw.Flush()
    $ms.Position = 0
    return $ms
  } catch { return $null }
}

function Add-CanvasImage {
  param([System.Windows.Media.Imaging.BitmapSource]$Source)
  if (-not $Source) { return }
  $src = Normalize-ImageSource $Source
  $w = $src.PixelWidth
  $h = $src.PixelHeight
  if ($w -le 0 -or $h -le 0) { return }
  $maxDim = 3000
  if ($w -gt $maxDim -or $h -gt $maxDim) {
    $fs0 = [Math]::Min([double]$maxDim / $w, [double]$maxDim / $h)
    $tb = [System.Windows.Media.Imaging.TransformedBitmap]::new($src, (New-Object System.Windows.Media.ScaleTransform($fs0, $fs0)))
    $src = $tb
    $w = $src.PixelWidth
    $h = $src.PixelHeight
  }
  if (-not (Test-Path -LiteralPath $imagesDir)) { New-Item -ItemType Directory -Path $imagesDir -Force | Out-Null }
  $id = [Guid]::NewGuid().ToString('N')
  $file = $id + '.png'
  $pngPath = Join-Path $imagesDir $file
  $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($src))
  $fs = [System.IO.File]::Create($pngPath)
  try { $enc.Save($fs) } finally { $fs.Dispose() }

  try {
    $frozen = Load-BitmapSource $pngPath
  } catch {
    $frozen = $src
    if ($frozen.CanFreeze -and -not $frozen.IsFrozen) { $frozen.Freeze() }
  }

  $vw = $canvasViewport.ActualWidth
  $vh = $canvasViewport.ActualHeight
  if ($vw -lt 20) { $vw = 326 }
  if ($vh -lt 20) { $vh = 300 }
  $anchor = [System.Windows.Point]::new($vw / 2, $vh / 2)
  if ($null -ne $script:dropPoint) { $anchor = $script:dropPoint }
  $center = Get-CanvasPoint $anchor
  $scale = [Math]::Min(1.0, [Math]::Min(200.0 / $w, 170.0 / $h))
  $scale = [Math]::Max($scale, 40.0 / [Math]::Max($w,$h)) / $script:zoom
  $dw = 2.0 + [Math]::Max(1.0, $w * $scale)
  $dh = 2.0 + [Math]::Max(1.0, $h * $scale)
  $off = ($script:batchIndex % 6) * 18.0 / $script:zoom
  $script:batchIndex++
  $x = $center.X - $dw / 2 + $(if ($anchor.X -gt $vw/2) { -$off } else { $off })
  $y = $center.Y - $dh / 2 + $(if ($anchor.Y -gt $vh/2) { -$off } else { $off })
  $rec = @{ Id = $id; File = $file; X = [double]$x; Y = [double]$y; W = [double]$dw; H = [double]$dh; Source = $frozen }
  $el = Add-CanvasCard -Rec $rec
  $rec.El = $el
  [System.Windows.Controls.Canvas]::SetLeft($el, $rec.X)
  [System.Windows.Controls.Canvas]::SetTop($el, $rec.Y)
  [void]$canvasBoard.Children.Add($el)
  [void]$script:cards.Add($rec)
  Save-Canvas
  Update-CanvasHint
}

function Load-Canvas {
  $script:cards.Clear()
  $canvasBoard.Children.Clear()
  if (-not (Test-Path -LiteralPath $canvasFile)) { Update-CanvasHint; return }
  try {
    $items = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($canvasFile))
    foreach ($it in @($items)) {
      if (-not $it) { continue }
      $file = [string]$it.File
      if ([string]::IsNullOrWhiteSpace($file)) { continue }
      $p = Join-Path $imagesDir $file
      if (-not (Test-Path -LiteralPath $p)) { continue }
      try { $bmp = Load-BitmapSource $p } catch { continue }
      $orig = $bmp
      $bmp = Normalize-ImageSource $bmp
      if (-not [Object]::ReferenceEquals($orig, $bmp)) {
        try {
          $enc2 = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
          $enc2.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bmp))
          $fs2 = [System.IO.File]::Create($p)
          try { $enc2.Save($fs2) } finally { $fs2.Dispose() }
          $bmp = Load-BitmapSource $p
        } catch { }
      }
      $dw = 200.0
      $dh = 150.0
      if ($null -ne $it.W -and [double]$it.W -gt 0) { $dw = [double]$it.W }
      if ($null -ne $it.H -and [double]$it.H -gt 0) { $dh = [double]$it.H }
      $x = 0.0
      $y = 0.0
      if ($null -ne $it.X) { $x = [double]$it.X }
      if ($null -ne $it.Y) { $y = [double]$it.Y }
      $id = [string]$it.Id
      if (-not $id) { $id = [Guid]::NewGuid().ToString('N') }
      $rec = @{ Id = $id; File = $file; X = $x; Y = $y; W = $dw; H = $dh; Source = $bmp }
      $el = Add-CanvasCard -Rec $rec
      $rec.El = $el
      [System.Windows.Controls.Canvas]::SetLeft($el, $rec.X)
      [System.Windows.Controls.Canvas]::SetTop($el, $rec.Y)
      [void]$canvasBoard.Children.Add($el)
      [void]$script:cards.Add($rec)
    }
  } catch { }
  Update-CanvasHint
}

function Clear-DeletedCopy {
  param($Entry)
  if ($script:canvasWriteFailed -or $Entry.File -notmatch '^[a-fA-F0-9]{32}\.png$') { return }
  foreach ($c in $script:cards) { if ($c.File -eq $Entry.File) { return } }
  try {
    $path = Join-Path $imagesDir $Entry.File
    if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path -Force }
  } catch { }
}

function Remove-CanvasCard {
  param([string]$Id)
  $rec = Get-Card $Id
  if (-not $rec) { return }
  $index = $script:cards.IndexOf($rec)
  $script:cards.RemoveAt($index)
  [void]$canvasBoard.Children.Remove($rec.El)
  Save-Canvas
  if ($script:canvasWriteFailed) {
    $script:cards.Insert($index,$rec)
    $canvasBoard.Children.Insert($index,$rec.El)
    return
  }
  [void]$script:deletedCards.Add(@{Id=$Id; File=$rec.File; X=$rec.X; Y=$rec.Y; W=$rec.W; H=$rec.H; Index=$index})
  if ($script:deletedCards.Count -gt 10) {
    Clear-DeletedCopy $script:deletedCards[0]
    $script:deletedCards.RemoveAt(0)
  }
  $undoBtn.Visibility = 'Visible'
  Update-CanvasHint
}

function Undo-CardDeletion {
  $last = $script:deletedCards.Count - 1
  if ($last -lt 0) { return }
  $r = $script:deletedCards[$last]
  try {
    $r.Source = Load-BitmapSource (Join-Path $imagesDir $r.File)
    $r.El = Add-CanvasCard -Rec $r
    [System.Windows.Controls.Canvas]::SetLeft($r.El,$r.X)
    [System.Windows.Controls.Canvas]::SetTop($r.El,$r.Y)
  } catch { return }
  $at = [Math]::Min([int]$r.Index,$script:cards.Count)
  $canvasBoard.Children.Insert($at,$r.El)
  $script:cards.Insert($at,$r)
  $script:deletedCards.RemoveAt($last)
  if ($script:deletedCards.Count -eq 0) { $undoBtn.Visibility = 'Collapsed' }
  Update-CanvasHint
  Save-Canvas
}

function Open-ImageViewer {
  param([string]$Id)
  $rec = Get-Card $Id
  if (-not $rec) { return }
  $viewerImage.Source = $rec.Source
  $imageViewer.Visibility = [System.Windows.Visibility]::Visible
  Update-ResizeGrips
}

function Close-ImageViewer {
  $imageViewer.Visibility = [System.Windows.Visibility]::Collapsed
  $viewerImage.Source = $null
  Update-ResizeGrips
}

function Switch-View {
  param([string]$Name)
  if ($Name -ne 'canvas') { $Name = 'todo' }
  $script:view = $Name
  $isCanvas = ($Name -eq 'canvas')
  Hide-NoteEditor
  Hide-SubPicker
  $vis = if ($isCanvas) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
  $inputRow.Visibility = $vis
  $itemsRow.Visibility = $vis
  $footerRow.Visibility = $vis
  $canvasHost.Visibility = if ($isCanvas) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
  if (-not $isCanvas) {
    Hide-Picker
    Close-ImageViewer
  }
  $activeBg = ConvertTo-Brush $script:palette.TabActiveBg
  $activeFg = ConvertTo-Brush $script:palette.AccentBrush
  $idleFg = ConvertTo-Brush $script:palette.MutedFg
  $trans = [System.Windows.Media.Brushes]::Transparent
  if ($isCanvas) {
    $tabCanvas.Background = $activeBg
    $tabCanvas.Foreground = $activeFg
    $tabCanvas.FontWeight = [System.Windows.FontWeights]::SemiBold
    $tabTodo.Background = $trans
    $tabTodo.Foreground = $idleFg
    $tabTodo.FontWeight = [System.Windows.FontWeights]::Normal
    Update-CanvasHint
  } else {
    $tabTodo.Background = $activeBg
    $tabTodo.Foreground = $activeFg
    $tabTodo.FontWeight = [System.Windows.FontWeights]::SemiBold
    $tabCanvas.Background = $trans
    $tabCanvas.Foreground = $idleFg
    $tabCanvas.FontWeight = [System.Windows.FontWeights]::Normal
  }
  if ($script:isExpanded) {
    if ($isCanvas) { [void]$canvasViewport.Focus() } else { [void]$inputBox.Focus() }
  }
}

function Add-ImageFileList {
  param($Files)
  $added = 0
  foreach ($f in @($Files)) {
    if (-not $f) { continue }
    $fp = [string]$f
    if ($imageExts -notcontains [System.IO.Path]::GetExtension($fp).ToLowerInvariant()) { continue }
    if (-not (Test-Path -LiteralPath $fp)) { continue }
    try {
      $bmp = Load-BitmapSource $fp
      Add-CanvasImage $bmp
      $added++
    } catch { }
  }
  return $added
}

$script:resizeTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:resizeTimer.Interval = [TimeSpan]::FromMilliseconds(250)
$script:resizeTimer.Add_Tick({ $script:resizeTimer.Stop(); Save-Canvas })

function Fit-Board {
  $z = 1.0
  $tx = $ty = 0.0
  if ($script:cards.Count -gt 0) {
    $x1 = $y1 = [double]::PositiveInfinity
    $x2 = $y2 = [double]::NegativeInfinity
    foreach ($r in $script:cards) {
      $x1 = [Math]::Min($x1,$r.X)
      $x2 = [Math]::Max($x2,($r.X + $r.W))
      $y1 = [Math]::Min($y1,$r.Y)
      $y2 = [Math]::Max($y2,($r.Y + $r.H))
    }
    $vw = $canvasViewport.ActualWidth
    $vh = $canvasViewport.ActualHeight
    $z = [Math]::Max(0.01,[Math]::Min(1.0,[Math]::Min((($vw-28)/($x2-$x1)),(($vh-28)/($y2-$y1)))))
    $tx = ($vw - ($x1+$x2)*$z)/2
    $ty = ($vh - ($y1+$y2)*$z)/2
  }
  $script:zoom = $z
  $canvasScale.ScaleX = $z
  $canvasScale.ScaleY = $z
  $canvasTranslate.X = $tx
  $canvasTranslate.Y = $ty
}

function Import-Pictures {
  param($Data, $Point)
  $script:lastDrop = [DateTime]::UtcNow
  $script:dropPoint = $Point
  $script:batchIndex = 0
  if ($null -eq $Point) { $script:batchIndex = $script:cards.Count % 4 }
  $before = $script:cards.Count
  try { [void](Add-FromDataObject $Data) } catch { }
  finally { $script:dropPoint = $null }
  if ($script:cards.Count -le $before) { return $false }
  Hide-Picker
  Hide-NoteEditor
  Hide-SubPicker
  Close-ImageViewer
  if (-not $script:isExpanded) { Set-Expanded -Open $true }
  Switch-View 'canvas'
  [void]$win.Activate()
  [void]$canvasViewport.Focus()
  return $true
}

function Add-ClipboardImages {
  try {
    $obj = [System.Windows.Clipboard]::GetDataObject()
    if ($obj -and (Test-DragImageData $obj)) {
      if (Import-Pictures $obj $null) { return $true }
    }
    if ([System.Windows.Clipboard]::ContainsImage()) {
      $bitmap = [System.Windows.Clipboard]::GetImage()
      if ($bitmap) {
        $obj = New-Object System.Windows.DataObject
        $obj.SetImage($bitmap)
        return (Import-Pictures $obj $null)
      }
    }
  } catch { }
  return $false
}

function Test-DragImageData {
  param($Data)
  if (-not $Data) { return $false }
  try {
    if ($Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
      $files = $Data.GetData([System.Windows.DataFormats]::FileDrop)
      foreach ($f in @($files)) {
        if ($f -and ($imageExts -contains [System.IO.Path]::GetExtension([string]$f).ToLowerInvariant())) { return $true }
      }
    }
    foreach ($fmt in @('PNG', 'image/png', 'JFIF', 'image/jpeg', 'image/jpg', 'GIF', 'image/gif', 'image/bmp', 'image/tiff', 'Bitmap', 'DeviceIndependentBitmap')) {
      if ($Data.GetDataPresent($fmt)) { return $true }
    }
  } catch { }
  return $false
}

function Read-DragImage {
  param($Data, [string]$Fmt)
  $raw = $null
  try { $raw = $Data.GetData($Fmt) } catch { return $null }
  if (-not $raw) { return $null }
  if ($raw -is [System.IO.Stream] -and $raw.CanSeek) { $raw.Position = 0 }
  if ($raw -is [System.Windows.Media.Imaging.BitmapSource]) { return $raw }
  $img = Read-StreamImage $raw
  if (-not $img -and ($Fmt -eq 'DeviceIndependentBitmap' -or $Fmt -eq 'Bitmap')) {
    $bytes = $null
    if ($raw -is [System.IO.Stream]) {
      try {
        $raw.Position = 0
        $ms2 = New-Object System.IO.MemoryStream
        $raw.CopyTo($ms2)
        $bytes = $ms2.ToArray()
      } catch { }
    } elseif ($raw -is [byte[]]) { $bytes = $raw }
    if ($bytes) {
      $wrapped = Convert-DibToBmpStream $bytes
      if ($wrapped) { $img = Read-StreamImage $wrapped }
    }
  }
  return $img
}

function Add-FromDataObject {
  param($Data)
  if (-not $Data) { return 0 }
  $added = 0
  try {
    if ($Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
      $files = $Data.GetData([System.Windows.DataFormats]::FileDrop)
      $added = Add-ImageFileList $files
    }
  } catch { }
  if ($added -eq 0) {
    foreach ($fmt in @('PNG', 'image/png', 'JFIF', 'image/jpeg', 'image/jpg', 'GIF', 'image/gif', 'image/bmp', 'image/tiff', 'Bitmap', 'DeviceIndependentBitmap')) {
      try {
        if (-not $Data.GetDataPresent($fmt)) { continue }
        $img = Read-DragImage $Data $fmt
        if ($img) {
          if ($img.CanFreeze -and -not $img.IsFrozen) { $img.Freeze() }
          Add-CanvasImage $img
          $added++
          break
        }
      } catch { }
    }
  }
  return $added
}

function Update-ResizeGrips {
  $overlayOpen = ($picker.Visibility -eq [System.Windows.Visibility]::Visible -or $noteEditor.Visibility -eq [System.Windows.Visibility]::Visible -or
                  $subPicker.Visibility -eq [System.Windows.Visibility]::Visible -or $imageViewer.Visibility -eq [System.Windows.Visibility]::Visible)
  $vis = if ($script:isExpanded -and -not $overlayOpen) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
  foreach ($g in $script:resizeGrips) { if ($g) { $g.Visibility = $vis } }
}

function Hide-Picker {
  $picker.Visibility = [System.Windows.Visibility]::Collapsed
  $script:pickItem = $null
  Update-ResizeGrips
}

function Open-Picker {
  param([TodoItem]$Todo)
  $script:pickItem = $Todo
  $pickerItem.Text = ($Todo.Text -replace "`r?`n", ' ')
  $dueInput.Text = ''
  $pickerHint.Visibility = [System.Windows.Visibility]::Collapsed
  $picker.Visibility = [System.Windows.Visibility]::Visible
  Update-ResizeGrips
  $dueInput.Focus()
}

function Set-Due {
  param([string]$Date)
  if (-not $script:pickItem) { return }
  $script:pickItem.Due = $Date
  Save-Todos
  Update-Summary
  Hide-Picker
  $inputBox.Focus()
}

function Apply-DueInput {
  $text = $dueInput.Text.Trim()
  if (-not $text) { $pickerHint.Visibility = [System.Windows.Visibility]::Visible; return }
  [DateTime]$d = [DateTime]::MinValue
  if (-not [DateTime]::TryParse($text, [ref]$d)) { $pickerHint.Visibility = [System.Windows.Visibility]::Visible; return }
  Set-Due $d.ToString('yyyy-MM-dd')
}

function Hide-NoteEditor {
  $noteEditor.Visibility = [System.Windows.Visibility]::Collapsed
  $script:noteItem = $null
  Update-ResizeGrips
}

function Open-NoteEditor {
  param([TodoItem]$Todo)
  $script:noteItem = $Todo
  $label = ($Todo.Text -replace "`r?`n", ' ')
  foreach ($t in $todos) {
    if ($t.Children.Contains($Todo)) { $label = '小条目：' + $label; break }
  }
  $noteItemLabel.Text = $label
  $noteInput.Text = $Todo.Note
  $noteEditor.Visibility = [System.Windows.Visibility]::Visible
  Update-ResizeGrips
  [void]$noteInput.Focus()
  $noteInput.CaretIndex = $noteInput.Text.Length
}

function Save-NoteEditor {
  if (-not $script:noteItem) { Hide-NoteEditor; return }
  $text = ($noteInput.Text -replace "`r`n", "`n") -replace "`r", "`n"
  $script:noteItem.Note = $text.Trim()
  Save-Todos
  Hide-NoteEditor
  if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
}

function Show-Hint {
  param([string]$Text)
  $dropHintText.Text = $Text
  $dropHint.Visibility = [System.Windows.Visibility]::Visible
  if ($script:hintTimer) { $script:hintTimer.Stop(); $script:hintTimer.Start() }
}

function Get-ItemEditBox {
  param([TodoItem]$Todo)
  if (-not $Todo) { return $null }
  $idx = $todos.IndexOf($Todo)
  if ($idx -ge 0) {
    $cp = $items.ItemContainerGenerator.ContainerFromIndex($idx)
    if (-not $cp) { return $null }
    $cb = $cp.ContentTemplate.FindName('Check', $cp)
    if (-not $cb) { return $null }
    try { return $cb.Template.FindName('EditText', $cb) } catch { return $null }
  }
  foreach ($t in $todos) {
    if ($t.Children.Contains($Todo)) {
      $cc = Get-ChildContainer $t $Todo
      if (-not $cc) { return $null }
      try { return $cc.ContentTemplate.FindName('SubEditText', $cc) } catch { return $null }
    }
  }
  return $null
}

function Get-ItemViewBox {
  param([TodoItem]$Todo)
  if (-not $Todo) { return $null }
  if ($todos.Contains($Todo)) {
    $idx = $todos.IndexOf($Todo)
    if ($idx -lt 0) { return $null }
    $cp = $items.ItemContainerGenerator.ContainerFromIndex($idx)
    if (-not $cp) { return $null }
    $cb = $cp.ContentTemplate.FindName('Check', $cp)
    if (-not $cb) { return $null }
    try { return $cb.Template.FindName('Text', $cb) } catch { return $null }
  }
  foreach ($t in $todos) {
    if ($t.Children.Contains($Todo)) {
      $cc = Get-ChildContainer $t $Todo
      if (-not $cc) { return $null }
      try { return $cc.ContentTemplate.FindName('SubText', $cc) } catch { return $null }
    }
  }
  return $null
}

function Enter-ItemEdit {
  param([TodoItem]$Todo, [int]$Caret = -1)
  if (-not $Todo) { return }
  if ($script:editItem -eq $Todo) { return }
  if ($script:editItem) { Finish-ItemEdit -Commit $true }
  $script:editItem = $Todo
  $script:editOriginal = [string]$Todo.Text
  $script:editIsChild = (-not $todos.Contains($Todo))
  $Todo.IsEditing = $true
  $items.UpdateLayout()
  $box = Get-ItemEditBox $Todo
  if ($box) {
    $script:editBox = $box
    [void]$box.Focus()
    if ($Caret -lt 0 -or $Caret -gt $box.Text.Length) { $Caret = $box.Text.Length }
    $box.CaretIndex = $Caret
  }
}

function Finish-ItemEdit {
  param([bool]$Commit = $true)
  $todo = $script:editItem
  if (-not $todo) { return }
  $orig = $script:editOriginal
  $isChild = $script:editIsChild
  $script:editItem = $null
  $script:editBox = $null
  $script:editOriginal = $null
  $script:editIsChild = $false
  $todo.IsEditing = $false
  if ($Commit) {
    $txt = [string]$todo.Text
    $txt = ($txt -replace "`r`n", "`n") -replace "`r", "`n"
    if ($isChild) { $txt = ($txt -replace "\s*\n\s*", ' ').Trim() } else { $txt = $txt.Trim() }
    if ([string]::IsNullOrWhiteSpace($txt)) { $todo.Text = $orig } else { $todo.Text = $txt }
    Save-Todos
    Update-Summary
  } else {
    $todo.Text = $orig
  }
}

function Convert-MemoSelection {
  param([TodoItem]$Todo)
  if (-not $Todo -or -not $Todo.Memo) { return }
  $box = $null
  if ($script:editItem -eq $Todo -and $script:editBox) { $box = $script:editBox } else { $box = Get-ItemViewBox $Todo }
  if (-not $box) { Show-Hint '先在文字上拖动选中要改为待办的部分'; return }
  $sel = (([string]$box.SelectedText -replace "`r`n", "`n") -replace "`r", "`n").Trim()
  if (-not $sel) { Show-Hint '先在文字上拖动选中要改为待办的部分，再点这里或右键'; return }
  $todos.Add((New-TodoItem -Text $sel))
  try { $box.Select(0, 0) } catch { }
  Save-Todos
  Update-Summary
  $scroller.ScrollToEnd()
  Show-Hint '已改为待办'
}

function Convert-SelectedText {
  param([string]$Kind)
  $sel = (([string]$script:ctxSel -replace "`r`n", "`n") -replace "`r", "`n").Trim()
  if (-not $sel) { Show-Hint '先点进文字并选中要改的部分'; return }
  $isMemo = ($Kind -eq 'memo')
  $todos.Add((New-TodoItem -Text $sel -Memo $isMemo))
  if ($script:ctxBox) { try { $script:ctxBox.Select(0, 0) } catch { } }
  Save-Todos
  Update-Summary
  $scroller.ScrollToEnd()
  Show-Hint $(if ($isMemo) { '已改为备忘' } else { '已改为待办' })
}

function New-CtxItem {
  param([string]$Header, [scriptblock]$Handler = $null, [bool]$Checkable = $false, [bool]$Checked = $false, [string]$Color = '', $Items = $null)
  $mi = New-Object System.Windows.Controls.MenuItem
  $mi.Header = $Header
  $mi.FontSize = 12
  $mi.Foreground = ConvertTo-Brush $(if ($Color) { $Color } else { $script:palette.InkFg })
  if ($Checkable) {
    $mi.IsCheckable = $true
    $mi.IsChecked = $Checked
  }
  if ($Handler) { $mi.Add_Click($Handler) }
  if ($Items) { foreach ($x in @($Items)) { [void]$mi.Items.Add($x) } }
  return $mi
}

function Build-ItemMenu {
  $t = $script:ctxTarget
  $menu = $script:ctxMenu
  $menu.Items.Clear()
  if (-not $t) { return }
  $isTop = $todos.Contains($t)
  $hasSel = -not [string]::IsNullOrWhiteSpace([string]$script:ctxSel)
  if ($hasSel) {
    [void]$menu.Items.Add((New-CtxItem -Header '选中文字改为待办' -Handler { Convert-SelectedText 'todo' }))
    [void]$menu.Items.Add((New-CtxItem -Header '选中文字改为备忘' -Handler { Convert-SelectedText 'memo' }))
    [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))
  } elseif ($script:ctxBox) {
    $selHint = New-CtxItem -Header '先在文字上拖动选中，再改为待办 / 备忘'
    $selHint.IsEnabled = $false
    [void]$menu.Items.Add($selHint)
    [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))
  }
  $memoHeader = if ($t.Memo) { if ($hasSel) { '整条改为待办' } else { '改为待办' } } else { if ($hasSel) { '整条改为备忘' } else { '改为备忘' } }
  [void]$menu.Items.Add((New-CtxItem -Header $memoHeader -Handler {
    $tg = $script:ctxTarget
    if ($tg) { $tg.Memo = -not $tg.Memo; Save-Todos; Update-Summary }
  }))
  [void]$menu.Items.Add((New-CtxItem -Header '重要' -Checkable $true -Checked ($t.Priority -gt 0) -Handler {
    $tg = $script:ctxTarget
    if ($tg) { $tg.Priority = if ($tg.Priority -gt 0) { 0 } else { 3 }; Save-Todos; Update-Summary }
  }))
  $dueItems = New-Object System.Collections.ArrayList
  [void]$dueItems.Add((New-CtxItem -Header '今天' -Handler { $tg = $script:ctxTarget; if ($tg) { $tg.Due = [DateTime]::Today.ToString('yyyy-MM-dd'); Save-Todos; Update-Summary } }))
  [void]$dueItems.Add((New-CtxItem -Header '明天' -Handler { $tg = $script:ctxTarget; if ($tg) { $tg.Due = [DateTime]::Today.AddDays(1).ToString('yyyy-MM-dd'); Save-Todos; Update-Summary } }))
  [void]$dueItems.Add((New-CtxItem -Header '下周' -Handler { $tg = $script:ctxTarget; if ($tg) { $tg.Due = [DateTime]::Today.AddDays(7).ToString('yyyy-MM-dd'); Save-Todos; Update-Summary } }))
  [void]$dueItems.Add((New-CtxItem -Header '自定义…' -Handler { $script:ctxEndEdit = $true; Open-Picker $script:ctxTarget }))
  [void]$dueItems.Add((New-Object System.Windows.Controls.Separator))
  [void]$dueItems.Add((New-CtxItem -Header '不设置' -Handler { $tg = $script:ctxTarget; if ($tg) { $tg.Due = ''; Save-Todos; Update-Summary } }))
  [void]$menu.Items.Add((New-CtxItem -Header '截止日期' -Items $dueItems))
  [void]$menu.Items.Add((New-CtxItem -Header '标注…' -Handler { $script:ctxEndEdit = $true; Open-NoteEditor $script:ctxTarget }))
  if ($isTop) {
    [void]$menu.Items.Add((New-CtxItem -Header '置顶' -Checkable $true -Checked $t.Pinned -Handler { $tg = $script:ctxTarget; if ($tg) { Toggle-Pin $tg } }))
    [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))
    [void]$menu.Items.Add((New-CtxItem -Header '删除' -Color '#FFFF3B30' -Handler {
      $tg = $script:ctxTarget
      if ($tg) {
        if ($script:editItem -eq $tg) { Finish-ItemEdit -Commit $false }
        [void]$todos.Remove($tg)
        Save-Todos
        Update-Summary
      }
    }))
  } else {
    [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))
    [void]$menu.Items.Add((New-CtxItem -Header '删除小条目' -Color '#FFFF3B30' -Handler {
      $tg = $script:ctxTarget
      if ($tg) {
        if ($script:editItem -eq $tg) { Finish-ItemEdit -Commit $false }
        foreach ($x in $todos) { if ($x.Children.Remove($tg)) { break } }
        Save-Todos
        Update-Summary
      }
    }))
  }
  $menu.Background = ConvertTo-Brush $script:palette.PopupBg
  $menu.Foreground = ConvertTo-Brush $script:palette.InkFg
  $menu.BorderBrush = ConvertTo-Brush $script:palette.PopupBorder
  $menu.BorderThickness = New-Object System.Windows.Thickness(1)
}

$script:ctxMenu = New-Object System.Windows.Controls.ContextMenu
$script:ctxMenu.Placement = [System.Windows.Controls.Primitives.PlacementMode]::MousePoint
$script:ctxMenu.Add_Closed({
  $script:menuOpen = $false
  $end = $script:ctxEndEdit
  $script:ctxEndEdit = $false
  $script:ctxTarget = $null
  $script:ctxBox = $null
  $script:ctxSel = ''
  if (-not $script:isExpanded -or $script:view -ne 'todo') {
    if ($script:editItem) { Finish-ItemEdit -Commit $true }
    return
  }
  if ($end -and $script:editItem) { Finish-ItemEdit -Commit $true }
  if ($picker.Visibility -eq [System.Windows.Visibility]::Visible) { [void]$dueInput.Focus(); return }
  if ($noteEditor.Visibility -eq [System.Windows.Visibility]::Visible) { [void]$noteInput.Focus(); return }
  if ($subPicker.Visibility -eq [System.Windows.Visibility]::Visible) { [void]$subInput.Focus(); return }
  if ($script:editItem -and $script:editBox -and $script:editBox.IsVisible) { [void]$script:editBox.Focus() }
})

function Update-SubHint {
  if ($script:subCount -gt 0) {
    $subHint.Text = "已添加 $($script:subCount) 条，回车继续添加，Esc 完成"
  } else {
    $subHint.Text = '回车添加并继续输入，Esc 完成'
  }
}

function Hide-SubPicker {
  $subPicker.Visibility = [System.Windows.Visibility]::Collapsed
  $script:subItem = $null
  $script:subCount = 0
  Update-ResizeGrips
}

function Open-SubPicker {
  param([TodoItem]$Todo)
  $script:subItem = $Todo
  $script:subCount = 0
  $subParent.Text = ($Todo.Text -replace "`r?`n", ' ')
  $subInput.Text = ''
  Update-SubHint
  $subPicker.Visibility = [System.Windows.Visibility]::Visible
  Update-ResizeGrips
  [void]$subInput.Focus()
}

function Add-SubFromInput {
  if (-not $script:subItem) { return }
  $text = ($subInput.Text.Trim() -replace "\s+", ' ')
  if (-not $text) { return }
  $script:subItem.Children.Add((New-TodoItem -Text $text))
  $subInput.Text = ''
  $script:subCount++
  Update-SubHint
  Save-Todos
}

function Get-RowMetrics {
  param([int]$Index)
  $cp = $items.ItemContainerGenerator.ContainerFromIndex($Index)
  if (-not $cp) { return $null }
  $top = $cp.TranslatePoint((New-Object System.Windows.Point(0, 0)), $items).Y
  $bottom = $top + $cp.ActualHeight
  $mainEnd = $bottom
  $cb = $cp.ContentTemplate.FindName('Check', $cp)
  if ($cb) {
    $sub = $cb.Template.FindName('SubList', $cb)
    if ($sub -and $sub.Visibility -eq [System.Windows.Visibility]::Visible -and $sub.ActualHeight -gt 0) {
      $subTop = $sub.TranslatePoint((New-Object System.Windows.Point(0, 0)), $items).Y
      if ($subTop -gt $top -and $subTop -lt $bottom) { $mainEnd = $subTop }
    }
  }
  $hl = $null
  try { $hl = $cp.ContentTemplate.FindName('DropHighlight', $cp) } catch { }
  return @{ Top = $top; MainEnd = $mainEnd; Bottom = $bottom; Hl = $hl; Check = $cb }
}

function Get-ChildContainer {
  param([TodoItem]$Parent, [TodoItem]$Child)
  $pi = $todos.IndexOf($Parent)
  if ($pi -lt 0) { return $null }
  $cp = $items.ItemContainerGenerator.ContainerFromIndex($pi)
  if (-not $cp) { return $null }
  $cb = $cp.ContentTemplate.FindName('Check', $cp)
  if (-not $cb) { return $null }
  $sub = $cb.Template.FindName('SubList', $cb)
  if (-not $sub) { return $null }
  return $sub.ItemContainerGenerator.ContainerFromItem($Child)
}

function Update-DragVisual {
  if ($script:dragChildEl) {
    try { $script:dragChildEl.Opacity = 1 } catch { }
    $script:dragChildEl = $null
  }
  for ($i = 0; $i -lt $todos.Count; $i++) {
    $c = $items.ItemContainerGenerator.ContainerFromIndex($i)
    if (-not $c) { continue }
    $c.Opacity = if ($script:dragItem -and $script:dragKind -eq 'top' -and $i -eq $script:dragIndex) { 0.55 } else { 1 }
  }
  if ($script:dragItem -and $script:dragKind -eq 'child' -and $script:dragParent) {
    $cc = Get-ChildContainer $script:dragParent $script:dragItem
    if ($cc) { $cc.Opacity = 0.55; $script:dragChildEl = $cc }
  }
}

function Reset-RowDrag {
  $script:rowPress = $null
  $script:dragItem = $null
  $script:dragIndex = -1
  $script:dragKind = ''
  $script:dragParent = $null
  $script:dragMoved = $false
  $script:dragNestTarget = $null
  $script:dragDrop = $null
  if ($script:dragHl) {
    try { $script:dragHl.Visibility = [System.Windows.Visibility]::Collapsed } catch { }
    $script:dragHl = $null
  }
  $dropHint.Visibility = [System.Windows.Visibility]::Collapsed
  if ($items.IsMouseCaptured) { $items.ReleaseMouseCapture() }
  Update-DragVisual
}

function Start-RowDrag {
  $p = $script:rowPress
  if (-not $p) { return }
  $script:rowPress = $null
  if ($p.Kind -eq 'top' -or $p.Kind -eq 'topedit') {
    $idx = $todos.IndexOf($p.Item)
    if ($idx -lt 0) { return }
    $script:dragItem = $p.Item
    $script:dragKind = 'top'
    $script:dragParent = $null
    $script:dragIndex = $idx
  } else {
    if (-not $p.Parent) { return }
    $script:dragItem = $p.Item
    $script:dragKind = 'child'
    $script:dragParent = $p.Parent
    $script:dragIndex = $p.Parent.Children.IndexOf($p.Item)
  }
  $script:dragMoved = $true
  $script:dragDrop = $null
  $script:dragNestTarget = $null
  try { [void]$items.CaptureMouse() } catch { }
  Update-DragVisual
}

function Set-DragHighlight {
  param($Hl)
  if ($script:dragHl -and $script:dragHl -ne $Hl) {
    try { $script:dragHl.Visibility = [System.Windows.Visibility]::Collapsed } catch { }
  }
  $script:dragHl = $Hl
  if ($Hl) { $Hl.Visibility = [System.Windows.Visibility]::Visible }
}

function Get-ShortLabel {
  param([TodoItem]$Todo)
  $txt = ($Todo.Text -replace "`r?`n", ' ')
  if ($txt.Length -gt 14) { $txt = $txt.Substring(0, 14) + '…' }
  return $txt
}

function Update-DragTarget {
  param([double]$Y)
  if (-not $script:dragItem) { return }
  $nestTarget = $null
  $drop = @{ Mode = ''; Index = -1 }
  $pc = 0
  foreach ($t in $todos) { if ($t.Pinned) { $pc++ } }
  if ($script:dragKind -eq 'top') {
    for ($i = 0; $i -lt $todos.Count; $i++) {
      if ($i -eq $script:dragIndex) { continue }
      $m = Get-RowMetrics $i
      if (-not $m) { continue }
      if ($Y -lt $m.Top -or $Y -ge $m.Bottom) { continue }
      if ($Y -gt $m.MainEnd) { $nestTarget = $todos[$i]; break }
      $ratio = ($Y - $m.Top) / [Math]::Max(1.0, ($m.MainEnd - $m.Top))
      if ($ratio -lt 0.25 -or $ratio -gt 0.75) {
        $before = ($ratio -le 0.5)
        $base = if ($i -lt $script:dragIndex) { $i } else { $i - 1 }
        $newIdx = if ($before) { $base } else { $base + 1 }
        if ($script:dragItem.Pinned) {
          if ($newIdx -gt $pc - 1) { $newIdx = $pc - 1 }
        } else {
          if ($newIdx -lt $pc) { $newIdx = $pc }
        }
        if ($newIdx -lt 0) { $newIdx = 0 }
        if ($newIdx -gt $todos.Count - 1) { $newIdx = $todos.Count - 1 }
        if ($newIdx -ne $script:dragIndex) {
          $todos.Move($script:dragIndex, $newIdx)
          $script:dragIndex = $newIdx
        }
      } else {
        $nestTarget = $todos[$i]
      }
      break
    }
    $drop = if ($nestTarget) { @{ Mode = 'nest'; Index = -1 } } else { @{ Mode = 'reorder'; Index = $script:dragIndex } }
  } else {
    $matched = $false
    for ($i = 0; $i -lt $todos.Count; $i++) {
      $m = Get-RowMetrics $i
      if (-not $m) { continue }
      if ($Y -lt $m.Top -or $Y -ge $m.Bottom) { continue }
      $matched = $true
      if ($Y -gt $m.MainEnd) {
        $nestTarget = $todos[$i]
      } else {
        $ratio = ($Y - $m.Top) / [Math]::Max(1.0, ($m.MainEnd - $m.Top))
        if ($ratio -lt 0.25 -or $ratio -gt 0.75) {
          $idx = if ($ratio -le 0.5) { $i } else { $i + 1 }
          if ($idx -lt $pc) { $idx = $pc }
          if ($idx -gt $todos.Count) { $idx = $todos.Count }
          $drop = @{ Mode = 'promote'; Index = $idx }
        } else {
          $nestTarget = $todos[$i]
        }
      }
      break
    }
    if (-not $matched) {
      $idx = if ($Y -lt 0) { $pc } else { $todos.Count }
      if ($idx -lt $pc) { $idx = $pc }
      $drop = @{ Mode = 'promote'; Index = $idx }
    } elseif ($nestTarget) {
      $drop = @{ Mode = 'nest'; Index = -1 }
    }
  }
  $script:dragNestTarget = $nestTarget
  $script:dragDrop = $drop
  $hl = $null
  if ($nestTarget) {
    $ti = $todos.IndexOf($nestTarget)
    if ($ti -ge 0) {
      $m2 = Get-RowMetrics $ti
      if ($m2) { $hl = $m2.Hl }
    }
  }
  Set-DragHighlight $hl
  if ($script:dragKind -eq 'top') {
    if ($nestTarget) {
      $dropHintText.Text = "松手放入「$(Get-ShortLabel $nestTarget)」"
      $dropHint.Visibility = [System.Windows.Visibility]::Visible
    } else {
      $dropHint.Visibility = [System.Windows.Visibility]::Collapsed
    }
    Update-DragVisual
  } else {
    if ($nestTarget) {
      if ($nestTarget -eq $script:dragParent) { $dropHintText.Text = '松手保持在此条中' }
      else { $dropHintText.Text = "松手放入「$(Get-ShortLabel $nestTarget)」" }
    } else {
      $dropHintText.Text = '松手移到清单中成为独立待办'
    }
    $dropHint.Visibility = [System.Windows.Visibility]::Visible
  }
}

function Complete-RowDrag {
  param([bool]$Commit = $true)
  $kind = $script:dragKind
  $item = $script:dragItem
  $moved = $script:dragMoved
  $drop = $script:dragDrop
  $parent = $script:dragParent
  $nestTarget = $script:dragNestTarget
  Reset-RowDrag
  if (-not $Commit -or -not $moved -or -not $item) { return }
  $changed = $false
  if ($kind -eq 'top') {
    if ($drop -and $drop.Mode -eq 'nest' -and $nestTarget -and $nestTarget -ne $item) {
      $idx = $todos.IndexOf($item)
      if ($idx -ge 0) {
        $todos.RemoveAt($idx)
        $item.Pinned = $false
        $nestTarget.Children.Add($item)
        while ($item.Children.Count -gt 0) {
          $kid = $item.Children[0]
          $item.Children.RemoveAt(0)
          $nestTarget.Children.Add($kid)
        }
        $changed = $true
      }
    } else {
      $changed = $true
    }
  } elseif ($kind -eq 'child' -and $parent) {
    if ($drop -and $drop.Mode -eq 'nest' -and $nestTarget) {
      if ($nestTarget -ne $parent -and $parent.Children.Remove($item)) {
        $nestTarget.Children.Add($item)
        $changed = $true
      }
    } elseif ($drop -and $drop.Mode -eq 'promote') {
      if ($parent.Children.Remove($item)) {
        $at = [int]$drop.Index
        if ($at -lt 0) { $at = 0 }
        if ($at -gt $todos.Count) { $at = $todos.Count }
        $item.Pinned = $false
        $todos.Insert($at, $item)
        $changed = $true
      }
    }
  }
  if ($changed) { Save-Todos; Update-Summary; Update-DragVisual }
}

$ball.Add_MouseLeftButtonDown({
  if ($script:isExpanded -or $script:anim) { return }
  $l = $win.Left
  $t = $win.Top
  try { $win.DragMove() } catch { return }
  if ([Math]::Abs($win.Left - $l) -le [System.Windows.SystemParameters]::MinimumHorizontalDragDistance -and [Math]::Abs($win.Top - $t) -le [System.Windows.SystemParameters]::MinimumVerticalDragDistance) {
    Set-Expanded -Open $true
    return
  }
  $script:ballLeft = $win.Left + $PAD
  $script:ballTop = $win.Top + $PAD
  Clamp-Ball
  $win.Left = $script:ballLeft - $PAD
  $win.Top = $script:ballTop - $PAD
  Save-Settings
})

function Invoke-PanelDrag {
  if ($script:anim) { return }
  $l = $win.Left
  $t = $win.Top
  try { $win.DragMove() } catch { return }
  if ([Math]::Abs($win.Left - $l) -lt 0.5 -and [Math]::Abs($win.Top - $t) -lt 0.5) { return }
  $script:ballLeft += $win.Left - $l
  $script:ballTop += $win.Top - $t
  Clamp-Ball
  $pos = Clamp-Rect ($win.Left + $PAD) ($win.Top + $PAD) $PANEL_W $PANEL_H
  $win.Left = $pos[0] - $PAD
  $win.Top = $pos[1] - $PAD
  $script:ballLeft = [Math]::Max($pos[0],[Math]::Min($script:ballLeft,($pos[0]+$PANEL_W-$BALL_SIZE)))
  $script:ballTop = [Math]::Max($pos[1],[Math]::Min($script:ballTop,($pos[1]+$PANEL_H-$BALL_SIZE)))
  Save-Settings
}

$shell.AddHandler([System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent, [System.Windows.RoutedEventHandler]{
  param($sender, $e)
  if (-not $script:isExpanded) { return }
  if ($script:dragItem -or $script:rowPress) { return }
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.DependencyObject]) { return }
  $n = $src
  while ($n -and $n -ne $shell) {
    if ($n -is [System.Windows.Controls.Primitives.ButtonBase] -or $n -is [System.Windows.Controls.TextBox]) { return }
    if ($n -is [System.Windows.FrameworkElement]) {
      $nm = $n.Name
      if ($nm -eq 'PriorityChip' -or $nm -eq 'DateChip' -or $nm -eq 'NoteChip' -or $nm -eq 'SubChip' -or $nm -eq 'SubRow' -or $nm -eq 'SubDelete' -or $nm -eq 'SubNoteChip' -or $nm -eq 'MemoChip' -or $nm -eq 'ConvertChip' -or $nm -eq 'Picker' -or $nm -eq 'NoteEditor' -or $nm -eq 'SubPicker' -or $nm -eq 'CanvasHost' -or $nm -eq 'ImageViewer' -or $nm -eq 'ResizeGripTL' -or $nm -eq 'ResizeGripTR' -or $nm -eq 'ResizeGripBL' -or $nm -eq 'ResizeGripBR') { return }
    }
    if ($n -isnot [System.Windows.Media.Visual]) { return }
    $n = [System.Windows.Media.VisualTreeHelper]::GetParent($n)
  }
  $e.Handled = $true
  Invoke-PanelDrag
})

$collapseBtn.Add_Click({ Set-Expanded -Open $false })
$sizeBtn = $win.FindName('SizeBtn')
$stayBtn = $win.FindName('StayBtn')
$undoBtn = $win.FindName('UndoBtn')
$themeBtn = $win.FindName('ThemeBtn')
$sizeBtn.Add_Click({ Toggle-PanelSize })
$themeBtn.Add_Click({
  $script:theme = if ($script:theme -eq 'qoder') { 'glass' } else { 'qoder' }
  Apply-Theme
  $themeBtn.ToolTip = if ($script:theme -eq 'qoder') { '切换主题：当前 Qoder 浅色，点击换毛玻璃' } else { '切换主题：当前毛玻璃，点击换 Qoder 浅色' }
  Switch-View $script:view
  Sync-PanelButtons
  Save-Settings
})

function Get-CursorDip {
  $sp = [System.Windows.Forms.Cursor]::Position
  $m11 = 1.0
  $m22 = 1.0
  try {
    $ps = [System.Windows.PresentationSource]::FromVisual($win)
    if ($ps -and $ps.CompositionTarget) {
      $m = $ps.CompositionTarget.TransformFromDevice
      $m11 = $m.M11
      $m22 = $m.M22
    }
  } catch { }
  return [System.Windows.Point]::new($sp.X * $m11, $sp.Y * $m22)
}

function Set-PanelSizeLive {
  param([double]$W, [double]$H)
  $r = $script:panelResize
  if (-not $r) { return }
  $area = Get-WorkArea
  $edge = [string]$r.Edge
  $minL = $area.Left + 8.0
  $minT = $area.Top + 8.0
  $maxR = $area.Right - 8.0
  $maxB = $area.Bottom - 8.0
  $minWinW = $MIN_PANEL_W + 2 * $PAD
  $minWinH = $MIN_PANEL_H + 2 * $PAD
  $winW = $W + 2 * $PAD
  $winH = $H + 2 * $PAD
  if ($edge -eq 'BR' -or $edge -eq 'TR') {
    $maxWinW = [Math]::Min(1600.0 + 2 * $PAD, $maxR - [double]$r.L0)
  } else {
    $maxWinW = [Math]::Min(1600.0 + 2 * $PAD, ([double]$r.L0 + [double]$r.W0) - $minL)
  }
  if ($edge -eq 'BR' -or $edge -eq 'BL') {
    $maxWinH = [Math]::Min(1200.0 + 2 * $PAD, $maxB - [double]$r.T0)
  } else {
    $maxWinH = [Math]::Min(1200.0 + 2 * $PAD, ([double]$r.T0 + [double]$r.H0) - $minT)
  }
  if ($maxWinW -lt $minWinW) { $maxWinW = [double]$minWinW }
  if ($maxWinH -lt $minWinH) { $maxWinH = [double]$minWinH }
  $winW = [Math]::Max([double]$minWinW, [Math]::Min($winW, $maxWinW))
  $winH = [Math]::Max([double]$minWinH, [Math]::Min($winH, $maxWinH))
  $script:PANEL_W = [Math]::Round($winW - 2 * $PAD)
  $script:PANEL_H = [Math]::Round($winH - 2 * $PAD)
  $newWinW = $script:PANEL_W + 2 * $PAD
  $newWinH = $script:PANEL_H + 2 * $PAD
  $left = [double]$r.L0
  $top = [double]$r.T0
  if ($edge -eq 'BL' -or $edge -eq 'TL') { $left = ([double]$r.L0 + [double]$r.W0) - $newWinW }
  if ($edge -eq 'TR' -or $edge -eq 'TL') { $top = ([double]$r.T0 + [double]$r.H0) - $newWinH }
  Update-PanelScale
  $win.Width = $newWinW
  $win.Height = $newWinH
  $win.Left = $left
  $win.Top = $top
}

function Sync-BallAnchor {
  $area = Get-WorkArea
  $pl = $win.Left + $PAD
  $pt = $win.Top + $PAD
  $oldLeft = $script:ballLeft
  if ($null -eq $oldLeft) { $oldLeft = $pl }
  if (($oldLeft + $BALL_SIZE / 2) -gt ($area.Left + $area.Width / 2)) {
    $script:ballLeft = $pl + $script:PANEL_W - $BALL_SIZE
  } else {
    $script:ballLeft = $pl
  }
  $script:ballTop = $pt + ($script:PANEL_H - $BALL_SIZE) / 2
  Clamp-Ball
}

function Complete-PanelResize {
  $r = $script:panelResize
  if (-not $r) { return $false }
  $script:panelResize = $null
  if (-not $r.Moved) { return $false }
  $script:panelW = [double]$script:PANEL_W
  $script:panelH = [double]$script:PANEL_H
  $script:largePanel = ($script:panelW -gt $DEFAULT_PANEL_W + 10 -or $script:panelH -gt $DEFAULT_PANEL_H + 10)
  Sync-BallAnchor
  Sync-PanelButtons
  Save-Settings
  return $true
}

$finishResize = {
  param($s, $e)
  if (-not $script:panelResize) { return }
  if ($s.IsMouseCaptured) { $s.ReleaseMouseCapture() }
  [void](Complete-PanelResize)
  $e.Handled = $true
}
foreach ($g in $script:resizeGrips) {
  $g.Tag = ([string]$g.Name).Substring(10)
  $g.Add_MouseLeftButtonDown({
    param($s, $e)
    if ($script:anim -or $script:panelResize) { return }
    $p = Get-CursorDip
    $script:panelResize = @{ Edge = [string]$s.Tag; SX = $p.X; SY = $p.Y; W0 = [double]$win.Width; H0 = [double]$win.Height; L0 = [double]$win.Left; T0 = [double]$win.Top; Moved = $false }
    try { [void]$s.CaptureMouse() } catch { }
    $e.Handled = $true
  })
  $g.Add_MouseMove({
    param($s, $e)
    $r = $script:panelResize
    if (-not $r) { return }
    $p = Get-CursorDip
    $dx = $p.X - $r.SX
    $dy = $p.Y - $r.SY
    if (-not $r.Moved -and [Math]::Abs($dx) -lt 2 -and [Math]::Abs($dy) -lt 2) { return }
    $r.Moved = $true
    $sx = if ($r.Edge -eq 'BL' -or $r.Edge -eq 'TL') { -1.0 } else { 1.0 }
    $sy = if ($r.Edge -eq 'TR' -or $r.Edge -eq 'TL') { -1.0 } else { 1.0 }
    Set-PanelSizeLive (($r.W0 - 2 * $PAD) + $sx * $dx) (($r.H0 - 2 * $PAD) + $sy * $dy)
  })
  $g.Add_MouseLeftButtonUp($finishResize)
  $g.Add_LostMouseCapture($finishResize)
}
$stayBtn.Add_Click({
  $script:stayOpen = -not $script:stayOpen
  $script:foldTimer.Stop()
  Update-WindowTop
  Sync-PanelButtons
  Save-Settings
})
$undoBtn.Add_Click({ Undo-CardDeletion })
$script:hintTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:hintTimer.Interval = [TimeSpan]::FromMilliseconds(1600)
$script:hintTimer.Add_Tick({
  $script:hintTimer.Stop()
  if (-not $script:dragItem) { $dropHint.Visibility = [System.Windows.Visibility]::Collapsed }
})
$script:foldTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:foldTimer.Interval = [TimeSpan]::FromMilliseconds(420)
$script:foldTimer.Add_Tick({
  if ($win.IsActive -or $script:stayOpen -or -not $script:isExpanded) {
    $script:foldTimer.Stop()
    return
  }
  if ($script:menuOpen -or [System.Windows.Input.Mouse]::Captured -or
      [System.Windows.Input.Mouse]::LeftButton -eq 'Pressed' -or
      ([DateTime]::UtcNow - $script:lastDrop).TotalMilliseconds -lt 700) { return }
  $script:foldTimer.Stop()
  Set-Expanded -Open $false
})
$win.Add_Activated({ $script:foldTimer.Stop() })
$win.Add_Deactivated({
  if ($script:isExpanded -and -not $script:stayOpen) {
    $script:foldTimer.Stop()
    $script:foldTimer.Start()
  }
})
$win.Add_Closed({ $script:foldTimer.Stop(); $script:timer.Stop() })

$addBtn.Add_Click({ Add-FromInput })
$addKindBtn.Add_Click({
  $script:addMemo = -not $script:addMemo
  Update-AddKindBtn
  if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
})
$inputBox.Add_PreviewKeyDown({
  param($s, $e)
  if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
    $mods = [System.Windows.Input.Keyboard]::Modifiers
    if (($mods -band [System.Windows.Input.ModifierKeys]::Shift) -ne 0) { return }
    $e.Handled = $true
    if (-not $e.IsRepeat) { Add-FromInput }
  } elseif ($e.Key -eq [System.Windows.Input.Key]::Escape) {
    $e.Handled = $true
    Set-Expanded -Open $false
  }
})
$inputBox.Add_TextChanged({
  $placeholder.Visibility = if ($inputBox.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
})

$items.AddHandler([System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent, [System.Windows.RoutedEventHandler]{
  param($sender, $e)
  $script:rowPress = $null
  if ($e.ChangedButton -ne [System.Windows.Input.MouseButton]::Left) { return }
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.DependencyObject]) { return }
  $el = $src
  $hit = $null
  $rowEl = $null
  $isButton = $false
  while ($el -and $el -ne $items) {
    if ($el -is [System.Windows.Controls.TextBox]) {
      if ($el.Name -eq 'Text' -or $el.Name -eq 'SubText') { $hit = $el; break }
      return
    }
    if ($el -is [System.Windows.Controls.Primitives.ButtonBase] -and $el -isnot [System.Windows.Controls.CheckBox]) { $isButton = $true; break }
    if ($el -is [System.Windows.FrameworkElement]) {
      $nm = $el.Name
      if ($nm -eq 'Text' -or $nm -eq 'SubText' -or $nm -eq 'NoteChip' -or $nm -eq 'SubChip' -or $nm -eq 'SubRow' -or $nm -eq 'SubDelete' -or $nm -eq 'SubNoteChip' -or $nm -eq 'MemoChip' -or $nm -eq 'ConvertChip') { $hit = $el; break }
      if (-not $rowEl) {
        $dc = $el.DataContext
        if ($dc -is [TodoItem] -and $todos.Contains($dc)) { $rowEl = $el }
      }
    }
    if ($el -isnot [System.Windows.Media.Visual]) { return }
    $el = [System.Windows.Media.VisualTreeHelper]::GetParent($el)
  }
  if ($isButton) { return }
  $p = $e.GetPosition($items)
  if (-not $hit) {
    if ($rowEl -and $rowEl.DataContext -is [TodoItem]) {
      $script:rowPress = @{ Kind = 'top'; Item = $rowEl.DataContext; Parent = $null; X = $p.X; Y = $p.Y }
    }
    return
  }
  $name = $hit.Name
  $todo = $hit.DataContext
  if ($todo -isnot [TodoItem]) { return }
  if ($name -eq 'Text') {
    if ($todos.Contains($todo)) {
      $script:rowPress = @{ Kind = 'topview'; Item = $todo; Parent = $null; X = $p.X; Y = $p.Y; Box = $hit }
    }
    return
  }
  if ($name -eq 'SubText') {
    foreach ($t in $todos) {
      if ($t.Children.Contains($todo)) {
        $script:rowPress = @{ Kind = 'childview'; Item = $todo; Parent = $t; X = $p.X; Y = $p.Y; Box = $hit }
        return
      }
    }
    return
  }
  if ($name -eq 'SubRow') {
    foreach ($t in $todos) {
      if ($t.Children.Contains($todo)) {
        $script:rowPress = @{ Kind = 'child'; Item = $todo; Parent = $t; X = $p.X; Y = $p.Y }
        $e.Handled = $true
        return
      }
    }
    return
  }
  $e.Handled = $true

  if ($name -eq 'NoteChip' -or $name -eq 'SubNoteChip') {
    Open-NoteEditor $todo
  } elseif ($name -eq 'MemoChip') {
    $todo.Memo = -not $todo.Memo
    Save-Todos
    Update-Summary
  } elseif ($name -eq 'ConvertChip') {
    Convert-MemoSelection $todo
  } elseif ($name -eq 'SubChip') {
    Open-SubPicker $todo
  } elseif ($name -eq 'SubDelete') {
    foreach ($t in $todos) {
      if ($t.Children.Contains($todo)) { $t.Children.Remove($todo); Save-Todos; Update-Summary; break }
    }
  }
})

function Toggle-Pin {
  param([TodoItem]$Todo)
  if ($Todo.Pinned) {
    $Todo.Pinned = $false
    $target = 0
    foreach ($t in $todos) { if ($t.Pinned) { $target++ } }
  } else {
    $Todo.Pinned = $true
    $target = 0
  }
  $idx = $todos.IndexOf($Todo)
  if ($idx -ge 0 -and $idx -ne $target) { $todos.Move($idx, $target) }
  Save-Todos
  Update-Summary
}

$items.AddHandler([System.Windows.UIElement]::MouseMoveEvent, [System.Windows.Input.MouseEventHandler]{
  param($sender, $e)
  $p = $e.GetPosition($items)
  if ($script:rowPress) {
    if ([System.Windows.Input.Mouse]::LeftButton -ne [System.Windows.Input.MouseButtonState]::Pressed) { $script:rowPress = $null; return }
    if ($script:rowPress.Kind -ne 'topview' -and $script:rowPress.Kind -ne 'childview') {
      if ([Math]::Abs($p.Y - [double]$script:rowPress.Y) -gt 4) { Start-RowDrag }
    }
  }
  if ($script:dragItem) { Update-DragTarget $p.Y }
}, $true)

$items.AddHandler([System.Windows.UIElement]::MouseLeftButtonUpEvent, [System.Windows.Input.MouseButtonEventHandler]{
  param($sender, $e)
  if ($script:dragItem) {
    Complete-RowDrag -Commit $true
    $e.Handled = $true
    return
  }
  if ($script:rowPress) {
    $press = $script:rowPress
    $script:rowPress = $null
    if ($press.Kind -eq 'child') {
      Toggle-TodoState $press.Item
      $e.Handled = $true
    } elseif ($press.Kind -eq 'topview' -or $press.Kind -eq 'childview') {
      $box = $press.Box
      if ($box -and $box.SelectionLength -gt 0) { $e.Handled = $true; return }
      $idx = -1
      if ($box) {
        try { $idx = $box.GetCharacterIndexFromPoint($e.GetPosition($box), $true) } catch { $idx = -1 }
      }
      Enter-ItemEdit $press.Item $idx
      $e.Handled = $true
    }
  }
}, $true)

$items.AddHandler([System.Windows.UIElement]::LostKeyboardFocusEvent, [System.Windows.Input.KeyboardFocusChangedEventHandler]{
  param($sender, $e)
  if (-not $script:editItem -or -not $script:editBox) { return }
  if ($e.OriginalSource -ne $script:editBox) { return }
  if ($script:menuOpen) { return }
  Finish-ItemEdit -Commit $true
}, $true)

$items.AddHandler([System.Windows.UIElement]::PreviewMouseRightButtonDownEvent, [System.Windows.Input.MouseButtonEventHandler]{
  param($sender, $e)
  $script:rclickBox = $null
  $script:rclickStart = 0
  $script:rclickLen = 0
  $script:rclickSel = ''
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.DependencyObject]) { return }
  $el = $src
  while ($el -and $el -ne $items) {
    if ($el -is [System.Windows.Controls.TextBox]) {
      if (($el.Name -eq 'Text' -or $el.Name -eq 'SubText' -or $el.Name -eq 'EditText' -or $el.Name -eq 'SubEditText') -and $el.SelectionLength -gt 0) {
        $script:rclickBox = $el
        $script:rclickStart = $el.SelectionStart
        $script:rclickLen = $el.SelectionLength
        $script:rclickSel = (([string]$el.SelectedText -replace "`r`n", "`n") -replace "`r", "`n").Trim()
      }
      break
    }
    if ($el -isnot [System.Windows.Media.Visual]) { break }
    $el = [System.Windows.Media.VisualTreeHelper]::GetParent($el)
  }
}, $true)

$items.AddHandler([System.Windows.UIElement]::PreviewMouseRightButtonUpEvent, [System.Windows.Input.MouseButtonEventHandler]{
  param($sender, $e)
  if (-not $script:isExpanded -or $script:view -ne 'todo' -or $script:dragItem) { return }
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.DependencyObject]) { return }
  $el = $src
  $tb = $null
  $todo = $null
  while ($el -and $el -ne $items) {
    if ($el -is [System.Windows.Controls.TextBox]) {
      if ($el.Name -eq 'EditText' -or $el.Name -eq 'SubEditText' -or $el.Name -eq 'Text' -or $el.Name -eq 'SubText') { $tb = $el; $todo = $el.DataContext; break }
    }
    if (-not $todo -and $el -is [System.Windows.FrameworkElement]) {
      $dc = $el.DataContext
      if ($dc -is [TodoItem]) {
        if ($todos.Contains($dc)) { $todo = $dc; break }
        foreach ($x in $todos) { if ($x.Children.Contains($dc)) { $todo = $dc; break } }
        if ($todo) { break }
      }
    }
    if ($el -isnot [System.Windows.Media.Visual]) { break }
    $el = [System.Windows.Media.VisualTreeHelper]::GetParent($el)
  }
  if ($todo -isnot [TodoItem]) { return }
  if ($tb -and ($tb.Name -eq 'EditText' -or $tb.Name -eq 'SubEditText') -and $script:editItem -ne $todo) { $tb = $null }
  if ($script:editItem -and $script:editItem -ne $todo) { Finish-ItemEdit -Commit $true }
  $e.Handled = $true
  $script:ctxTarget = $todo
  $script:ctxBox = $tb
  $script:ctxSel = ''
  if ($tb) {
    $sel = [string]$tb.SelectedText
    if ([string]::IsNullOrWhiteSpace($sel) -and $script:rclickBox -eq $tb -and $script:rclickLen -gt 0) {
      $sel = $script:rclickSel
      try {
        if ($script:rclickStart + $script:rclickLen -le $tb.Text.Length) { $tb.Select($script:rclickStart, $script:rclickLen) }
      } catch { }
    }
    $script:ctxSel = (($sel -replace "`r`n", "`n") -replace "`r", "`n").Trim()
  }
  $script:rclickBox = $null
  $script:rclickStart = 0
  $script:rclickLen = 0
  $script:rclickSel = ''
  $script:ctxEndEdit = $false
  Build-ItemMenu
  $script:ctxMenu.PlacementTarget = $items
  $script:menuOpen = $true
  $script:ctxMenu.IsOpen = $true
}, $true)

$items.AddHandler([System.Windows.Input.Mouse]::LostMouseCaptureEvent, [System.Windows.Input.MouseEventHandler]{
  param($sender, $e)
  if ($script:dragItem -and $e.OriginalSource -eq $items) { Complete-RowDrag -Commit $true }
}, $true)

$items.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, [System.Windows.RoutedEventHandler]{
  param($sender, $e)
  $btn = $e.OriginalSource
  if ($btn -is [System.Windows.Controls.CheckBox]) {
    $todo = $btn.DataContext
    if ($todo -isnot [TodoItem]) { return }
    if ($todo.Memo) { return }
    Toggle-TodoState $todo
    return
  }
  if ($btn -isnot [System.Windows.Controls.Button]) { return }
  $todo = $btn.DataContext
  if ($todo -isnot [TodoItem]) { return }
  if ($btn.Name -eq 'Delete') {
    $todos.Remove($todo)
    Save-Todos
    Update-Summary
  } elseif ($btn.Name -eq 'Pin') {
    Toggle-Pin $todo
  }
})

$tabTodo.Add_Click({ Switch-View 'todo' })
$tabCanvas.Add_Click({ Switch-View 'canvas' })

$imageViewer.Add_MouseLeftButtonDown({
  param($s, $e)
  Close-ImageViewer
  $e.Handled = $true
})

$win.Add_PreviewKeyDown({
  param($s, $e)
  $key = $e.Key
  if ($script:editItem) {
    if ($key -eq [System.Windows.Input.Key]::Escape) {
      $e.Handled = $true
      Finish-ItemEdit -Commit $false
      if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
      return
    }
    if ($key -eq [System.Windows.Input.Key]::Enter) {
      $mods = [System.Windows.Input.Keyboard]::Modifiers
      $ctrl = (($mods -band [System.Windows.Input.ModifierKeys]::Control) -ne 0)
      if ($script:editIsChild -or $ctrl) {
        $e.Handled = $true
        if (-not $e.IsRepeat) {
          Finish-ItemEdit -Commit $true
          if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
        }
        return
      }
    }
  }
  if ($script:isExpanded -and $key -eq 'F11') {
    $e.Handled = $true
    if (-not $e.IsRepeat) { Toggle-PanelSize }
    return
  }
  if ($script:view -eq 'canvas' -and $key -eq 'Z' -and [System.Windows.Input.Keyboard]::Modifiers -eq 'Control' -and -not $imageViewer.IsVisible) {
    $e.Handled = $true
    if (-not $e.IsRepeat) { Undo-CardDeletion }
    return
  }
  if ($script:view -eq 'canvas' -and ($key -eq 'D0' -or $key -eq 'NumPad0') -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
    Close-ImageViewer
    Fit-Board
    $e.Handled = $true
    return
  }
  if ($key -eq [System.Windows.Input.Key]::V) {
    $mods = [System.Windows.Input.Keyboard]::Modifiers
    if (($mods -band [System.Windows.Input.ModifierKeys]::Control) -eq [System.Windows.Input.ModifierKeys]::Control) {
      if ($noteEditor.Visibility -ne [System.Windows.Visibility]::Visible -and $subPicker.Visibility -ne [System.Windows.Visibility]::Visible) {
        if (Add-ClipboardImages) { $e.Handled = $true }
      }
    }
    return
  }
  if ($key -eq [System.Windows.Input.Key]::Escape) {
    if ($imageViewer.Visibility -eq [System.Windows.Visibility]::Visible) {
      Close-ImageViewer
      $e.Handled = $true
    } elseif ($noteEditor.Visibility -eq [System.Windows.Visibility]::Visible) {
      Hide-NoteEditor
      if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
      $e.Handled = $true
    } elseif ($subPicker.Visibility -eq [System.Windows.Visibility]::Visible) {
      Hide-SubPicker
      if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
      $e.Handled = $true
    } elseif ($picker.Visibility -eq [System.Windows.Visibility]::Visible) {
      Hide-Picker
      $e.Handled = $true
    } elseif ($script:isExpanded) {
      Set-Expanded -Open $false
      $e.Handled = $true
    }
  }
})

$canvasViewport.Add_MouseWheel({
  param($s, $e)
  if ($script:view -ne 'canvas') { return }
  if ($imageViewer.Visibility -eq [System.Windows.Visibility]::Visible) { return }
  $p = $e.GetPosition($canvasViewport)
  $old = $script:zoom
  $f = [Math]::Pow(1.12,$e.Delta / 120.0)
  $new = [Math]::Max(0.01, [Math]::Min(3.0, $old * $f))
  if ([Math]::Abs($new - $old) -lt 0.0001) { $e.Handled = $true; return }
  $script:zoom = $new
  $canvasScale.ScaleX = $new
  $canvasScale.ScaleY = $new
  $canvasTranslate.X = $p.X - ($p.X - $canvasTranslate.X) * ($new / $old)
  $canvasTranslate.Y = $p.Y - ($p.Y - $canvasTranslate.Y) * ($new / $old)
  $e.Handled = $true
})

$canvasViewport.Add_MouseLeftButtonDown({
  param($s, $e)
  if ($script:view -ne 'canvas') { return }
  if ($imageViewer.Visibility -eq [System.Windows.Visibility]::Visible) { return }
  $p = $e.GetPosition($canvasViewport)
  $script:canvasPan = @{ StartX = $p.X; StartY = $p.Y; TX = $canvasTranslate.X; TY = $canvasTranslate.Y }
  [void]$canvasViewport.CaptureMouse()
  $e.Handled = $true
})

$canvasViewport.Add_MouseMove({
  param($s, $e)
  $p = $script:canvasPan
  if (-not $p) { return }
  $q = $e.GetPosition($canvasViewport)
  $canvasTranslate.X = $p.TX + ($q.X - $p.StartX)
  $canvasTranslate.Y = $p.TY + ($q.Y - $p.StartY)
})

$canvasViewport.Add_MouseLeftButtonUp({
  param($s, $e)
  if (-not $script:canvasPan) { return }
  $script:canvasPan = $null
  $canvasViewport.ReleaseMouseCapture()
  $e.Handled = $true
})

$canvasViewport.Add_LostMouseCapture({
  $script:canvasPan = $null
})

foreach ($el in @($win, $shell, $ball, $panel, $canvasHost, $canvasViewport, $canvasBoard, $imageViewer)) {
  $el.AllowDrop = $true
}
$previewImageDrag = {
  param($s,$e)
  if (-not (Test-DragImageData $e.Data)) { return }
  $script:lastDrop = [DateTime]::UtcNow
  $e.Effects = $e.AllowedEffects -band [System.Windows.DragDropEffects]::Copy
  $e.Handled = $true
}
$win.Add_PreviewDragEnter($previewImageDrag)
$win.Add_PreviewDragOver($previewImageDrag)
$win.Add_PreviewDrop({
  param($s,$e)
  if (-not (Test-DragImageData $e.Data)) { return }
  $e.Handled = $true
  $e.Effects = [System.Windows.DragDropEffects]::None
  if (-not ($e.AllowedEffects -band [System.Windows.DragDropEffects]::Copy)) { return }
  $point = $null
  if ($canvasViewport.IsVisible) {
    $p = $e.GetPosition($canvasViewport)
    if ($p.X -ge 0 -and $p.X -le $canvasViewport.ActualWidth -and $p.Y -ge 0 -and $p.Y -le $canvasViewport.ActualHeight) { $point = $p }
  }
  if (Import-Pictures $e.Data $point) { $e.Effects = [System.Windows.DragDropEffects]::Copy }
})

$dueToday.Add_Click({ Set-Due ([DateTime]::Today.ToString('yyyy-MM-dd')) })
$dueTomorrow.Add_Click({ Set-Due ([DateTime]::Today.AddDays(1).ToString('yyyy-MM-dd')) })
$dueNextWeek.Add_Click({ Set-Due ([DateTime]::Today.AddDays(7).ToString('yyyy-MM-dd')) })
$dueNone.Add_Click({ Set-Due '' })
$dueApply.Add_Click({ Apply-DueInput })
$dueCancel.Add_Click({ Hide-Picker; $inputBox.Focus() })
$dueInput.Add_KeyDown({
  if ($_.Key -eq [System.Windows.Input.Key]::Enter) { Apply-DueInput }
  elseif ($_.Key -eq [System.Windows.Input.Key]::Escape) { Hide-Picker; $inputBox.Focus() }
})
$dueInput.Add_TextChanged({
  $duePlaceholder.Visibility = if ($dueInput.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
  $pickerHint.Visibility = [System.Windows.Visibility]::Collapsed
})
$picker.Add_MouseLeftButtonDown({
  if ($_.OriginalSource -eq $picker) { Hide-Picker; $inputBox.Focus() }
})

$noteSave.Add_Click({ Save-NoteEditor })
$noteCancel.Add_Click({
  Hide-NoteEditor
  if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
})
$noteInput.Add_TextChanged({
  $notePlaceholder.Visibility = if ($noteInput.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
})
$noteEditor.Add_MouseLeftButtonDown({
  if ($_.OriginalSource -eq $noteEditor) {
    Hide-NoteEditor
    if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
  }
})

$subAdd.Add_Click({ Add-SubFromInput })
$subCancel.Add_Click({
  Hide-SubPicker
  if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
})
$subInput.Add_KeyDown({
  if ($_.Key -eq [System.Windows.Input.Key]::Enter) { $_.Handled = $true; Add-SubFromInput }
})
$subInput.Add_TextChanged({
  $subPlaceholder.Visibility = if ($subInput.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
})
$subPicker.Add_MouseLeftButtonDown({
  if ($_.OriginalSource -eq $subPicker) {
    Hide-SubPicker
    if ($script:isExpanded -and $script:view -eq 'todo') { [void]$inputBox.Focus() }
  }
})

$clearBtn.Add_Click({
  foreach ($t in @($todos | Where-Object { $_.Done })) { $todos.Remove($t) }
  Save-Todos
  Update-Summary
})

$quitBtn.Add_Click({ $win.Close() })

Load-Todos
Load-Settings
Apply-Theme
Sync-PanelButtons
Update-WindowTop
Load-Canvas
$viewFile = Join-Path $dataDir 'canvas-view.json'
if ($script:cards.Count -and (Test-Path -LiteralPath $viewFile)) {
  try {
    $v = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($viewFile))
    $vz = [double]$v.Zoom
    $vx = [double]$v.X
    $vy = [double]$v.Y
    if ($vz -ge 0.01 -and $vz -le 3 -and [Math]::Abs($vx) -lt 1e7 -and [Math]::Abs($vy) -lt 1e7) {
      $script:zoom = $vz
      $canvasScale.ScaleX = $vz
      $canvasScale.ScaleY = $vz
      $canvasTranslate.X = $vx
      $canvasTranslate.Y = $vy
    }
  } catch { }
}
Update-Summary
Switch-View 'todo'

$wa = [System.Windows.SystemParameters]::WorkArea
if ($null -eq $script:ballLeft -or $null -eq $script:ballTop) {
  $script:ballLeft = $wa.Right - $BALL_SIZE - 12
  $script:ballTop = $wa.Top + ($wa.Height - $BALL_SIZE) / 2
}
Clamp-Ball
$win.Left = $script:ballLeft - $PAD
$win.Top = $script:ballTop - $PAD

try {
  $null = $win.ShowDialog()
} finally {
  if ($script:resizeTimer.IsEnabled) { $script:resizeTimer.Stop(); Save-Canvas }
  Save-Todos
  Save-Settings
  try {
    $viewData = @{Zoom=$script:zoom; X=$canvasTranslate.X; Y=$canvasTranslate.Y}
    [IO.File]::WriteAllText($viewFile,(ConvertTo-Json -InputObject $viewData))
  } catch { }
  foreach ($removed in $script:deletedCards) { Clear-DeletedCopy $removed }
  try { $mutex.ReleaseMutex() } catch { }
}
