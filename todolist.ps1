#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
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
            _crossed = value;
            if (value && _done) { _done = false; Raise("Done"); }
            Raise("Crossed");
            Raise("DueLabel");
            Raise("DueColor");
            Raise("DueBg");
            Raise("IsOverdue");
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
            Raise("HasMeta");
        }
    }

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
            Raise("HasMeta");
            Raise("IsOverdue");
        }
    }

    public bool HasMeta { get { return _priority > 0 || !string.IsNullOrEmpty(_due); } }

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
            if (_done || _crossed || !TryGetDue(out d, out diff)) { return false; }
            return diff < 0;
        }
    }

    public string PriorityLabel
    {
        get
        {
            if (_priority == 3) { return "重要"; }
            if (_priority == 2) { return "普通"; }
            if (_priority == 1) { return "次要"; }
            return "＋重要级";
        }
    }

    public string PriorityColor
    {
        get
        {
            if (_priority == 3) { return "#FFFF3B30"; }
            if (_priority == 2) { return "#FFFF9500"; }
            if (_priority == 1) { return "#FF0A84FF"; }
            return "#FFAEAEB2";
        }
    }

    public string PriorityBg
    {
        get
        {
            if (_priority == 3) { return "#1FFF3B30"; }
            if (_priority == 2) { return "#1FFF9500"; }
            if (_priority == 1) { return "#1F0A84FF"; }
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
  param([string]$Text, [bool]$Done = $false, [bool]$Crossed = $false, [string]$Id, [int]$Priority = 0, [string]$Due, [bool]$Pinned = $false)
  if (-not $Id) { $Id = [Guid]::NewGuid().ToString('N') }
  $item = New-Object TodoItem
  $item.Id = $Id
  $item.Text = $Text
  if ($Done) { $item.Done = $true } elseif ($Crossed) { $item.Crossed = $true }
  $item.Priority = $Priority
  $item.Due = $Due
  $item.Pinned = $Pinned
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
      $due = $null
      if ($t.Due) { $due = [string]$t.Due }
      $isDone = [bool]$t.Done
      $isCrossed = $false
      if (-not $isDone) { $isCrossed = [bool]$t.Crossed }
      $item = New-TodoItem -Text $text -Done $isDone -Crossed $isCrossed -Id ([string]$t.Id) -Priority $prio -Due $due -Pinned ([bool]$t.Pinned)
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
      [pscustomobject]@{ Id = $_.Id; Text = $_.Text; Done = $_.Done; Crossed = $_.Crossed; Priority = $_.Priority; Due = $_.Due; Pinned = $_.Pinned }
    })
    $json = ConvertTo-Json -InputObject $data -Depth 3
    [System.IO.File]::WriteAllText($dataFile, $json, (New-Object System.Text.UTF8Encoding($false)))
  } catch { }
}

function Load-Settings {
  $script:ballLeft = $null
  $script:ballTop = $null
  if (-not (Test-Path -LiteralPath $settingsFile)) { return }
  try {
    $s = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($settingsFile))
    $script:largePanel = ($s.LargePanel -eq $true)
    $script:stayOpen = ($s.StayOpen -eq $true)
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
      LargePanel = $script:largePanel
      StayOpen = $script:stayOpen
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
Add-Type -AssemblyName System.Windows.Forms

function Get-PanelPos {
  $area = [System.Windows.SystemParameters]::WorkArea
  try {
    $handle = [System.Windows.Interop.WindowInteropHelper]::new($win).Handle
    $screen = [System.Windows.Forms.Screen]::FromHandle($handle).WorkingArea
    $matrix = [System.Windows.PresentationSource]::FromVisual($win).CompositionTarget.TransformFromDevice
    $area = [System.Windows.Rect]::new(($screen.Left*$matrix.M11),($screen.Top*$matrix.M22),($screen.Width*$matrix.M11),($screen.Height*$matrix.M22))
  } catch { }
  $wide = 360.0
  $high = 500.0
  $scale = 1.0
  if ($script:largePanel) {
    $wide = 610.0
    $high = 750.0
    $scale = 1.22
  }
  $script:PANEL_W = [Math]::Min($wide, ($area.Width - 24.0))
  $script:PANEL_H = [Math]::Min($high, ($area.Height - 24.0))
  $scale = [Math]::Min($scale,[Math]::Min(($PANEL_W/360.0),($PANEL_H/500.0)))
  $panel.LayoutTransform = [System.Windows.Media.ScaleTransform]::new($scale,$scale)
  $left = $script:ballLeft
  if (($left + $BALL_SIZE/2) -gt ($area.Left + $area.Width/2)) { $left += $BALL_SIZE - $PANEL_W }
  $top = $script:ballTop + ($BALL_SIZE - $PANEL_H)/2
  $left = [Math]::Max(($area.Left+12.0),[Math]::Min($left,($area.Right-$PANEL_W-12.0)))
  $top = [Math]::Max(($area.Top+12.0),[Math]::Min($top,($area.Bottom-$PANEL_H-12.0)))
  return @($left,$top)
}

function Sync-PanelButtons {
  $sizeBtn.Content = if ($script:largePanel) { '↙' } else { '↗' }
  $sizeBtn.ToolTip = if ($script:largePanel) { '还原面板 (F11)' } else { '放大面板 (F11)' }
  $stayBtn.Foreground = if ($script:stayOpen) { [System.Windows.Media.Brushes]::DodgerBlue } else { [System.Windows.Media.Brushes]::Gray }
  $stayBtn.ToolTip = if ($script:stayOpen) { '取消固定，失焦后自动收起' } else { '固定面板，切换窗口时保持展开' }
}

function Toggle-PanelSize {
  if (-not $script:isExpanded) { return }
  $script:largePanel = -not $script:largePanel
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
      <Setter Property="Foreground" Value="#FF3A3A3C"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="14" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#14000000"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#24000000"/>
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
            <Border x:Name="Bg" CornerRadius="14" Background="#FF0A84FF">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#FF3A9BFF"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#FF0070D8"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SoftButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#FF1C1C1E"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bg" CornerRadius="10" Background="#FFF2F2F7" BorderBrush="#14000000" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Bg" Property="Background" Value="#FFE5E5EA"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="TabButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#FF8E8E93"/>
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
            <Border x:Name="Row" CornerRadius="14" Background="#F2FFFFFF" BorderBrush="#1A000000" BorderThickness="1" Padding="30,9,12,9">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="56"/>
                </Grid.ColumnDefinitions>
                <Grid Grid.Column="0" Width="22" Height="22" VerticalAlignment="Top">
                  <Border x:Name="Ring" CornerRadius="11" BorderThickness="2" BorderBrush="#FFC7C7CC" Background="#FFFFFFFF"/>
                  <Path x:Name="Tick" Data="M 5.5,11.5 L 9.5,15.5 L 16.5,7" Stroke="White" StrokeThickness="2.4"
                        StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"
                        StrokeDashArray="18" StrokeDashOffset="0" Opacity="0"/>
                  <Path x:Name="Cross" Data="M 7,7 L 15,15 M 15,7 L 7,15" Stroke="White" StrokeThickness="2.2"
                        StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0"/>
                </Grid>
                <StackPanel Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Top">
                  <TextBlock x:Name="Text" Text="{TemplateBinding Content}" TextWrapping="Wrap" FontSize="14" Foreground="#FF1C1C1E"/>
                  <StackPanel x:Name="Meta" Orientation="Horizontal" Margin="0,5,0,0" Visibility="Collapsed">
                    <Border x:Name="PriorityChip" CornerRadius="8" Padding="7,2" Margin="0,0,6,0" Cursor="Hand"
                            Background="{Binding PriorityBg}">
                      <TextBlock Text="{Binding PriorityLabel}" FontSize="11" Foreground="{Binding PriorityColor}" IsHitTestVisible="False"/>
                    </Border>
                    <Border x:Name="DateChip" CornerRadius="8" Padding="7,2" Cursor="Hand" Background="{Binding DueBg}">
                      <TextBlock Text="{Binding DueLabel}" FontSize="11" Foreground="{Binding DueColor}" IsHitTestVisible="False"/>
                    </Border>
                  </StackPanel>
                </StackPanel>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <DataTrigger Binding="{Binding HasMeta}" Value="True">
                <Setter TargetName="Meta" Property="Visibility" Value="Visible"/>
              </DataTrigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="Row" Property="Background" Value="#F5FFFFFF"/>
                <Setter TargetName="Meta" Property="Visibility" Value="Visible"/>
              </Trigger>
              <DataTrigger Binding="{Binding Done}" Value="True">
                <Setter TargetName="Ring" Property="Background" Value="#FF0A84FF"/>
                <Setter TargetName="Ring" Property="BorderBrush" Value="#FF0A84FF"/>
                <Setter TargetName="Tick" Property="Opacity" Value="1"/>
                <Setter TargetName="Text" Property="TextDecorations" Value="Strikethrough"/>
                <Setter TargetName="Text" Property="Foreground" Value="#FF8E8E93"/>
              </DataTrigger>
              <DataTrigger Binding="{Binding Crossed}" Value="True">
                <Setter TargetName="Ring" Property="Background" Value="#FFFF3B30"/>
                <Setter TargetName="Ring" Property="BorderBrush" Value="#FFFF3B30"/>
                <Setter TargetName="Cross" Property="Opacity" Value="1"/>
                <Setter TargetName="Text" Property="Foreground" Value="#FF8E8E93"/>
              </DataTrigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <DataTemplate x:Key="TodoTemplate">
      <Grid x:Name="RowGrid" Margin="0,0,0,8">
        <CheckBox x:Name="Check" Style="{StaticResource BubbleCheck}" Content="{Binding Text}" ToolTip="点击切换：未标记 → 已完成(勾) → 未完成(叉)"/>
        <Border x:Name="Grip" Width="16" Height="28" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="8,5,0,0"
                Background="Transparent" Cursor="SizeAll">
          <Grid Width="7" Height="13" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False">
            <Grid.ColumnDefinitions>
              <ColumnDefinition/>
              <ColumnDefinition/>
            </Grid.ColumnDefinitions>
            <Grid.RowDefinitions>
              <RowDefinition/>
              <RowDefinition/>
              <RowDefinition/>
            </Grid.RowDefinitions>
            <Ellipse Grid.Row="0" Grid.Column="0" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
            <Ellipse Grid.Row="0" Grid.Column="1" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
            <Ellipse Grid.Row="1" Grid.Column="0" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
            <Ellipse Grid.Row="1" Grid.Column="1" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
            <Ellipse Grid.Row="2" Grid.Column="0" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
            <Ellipse Grid.Row="2" Grid.Column="1" Width="2.4" Height="2.4" Fill="#FFB8B8BD"/>
          </Grid>
        </Border>
        <Button x:Name="Pin" Content="&#xE718;" FontFamily="Segoe MDL2 Assets" FontSize="11" Style="{StaticResource GhostButton}"
                Width="24" Height="24" Padding="0" Foreground="{Binding PinColor}" HorizontalAlignment="Right" VerticalAlignment="Top"
                Margin="0,5,36,0" Opacity="0" ToolTip="置顶此条"/>
        <Button x:Name="Delete" Content="×" Style="{StaticResource GhostButton}" Width="24" Height="24" Padding="0" FontSize="16"
                Foreground="#FFFF3B30" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,5,8,0" Opacity="0"/>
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
        <Ellipse x:Name="RingBg" Width="44" Height="44" Stroke="#1F000000" StrokeThickness="3"/>
        <Ellipse x:Name="RingFg" Width="44" Height="44" Stroke="#FF0A84FF" StrokeThickness="3"
                 StrokeDashArray="138.23" StrokeDashOffset="138.23" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                 RenderTransformOrigin="0.5,0.5" Opacity="0">
          <Ellipse.RenderTransform>
            <RotateTransform Angle="-90"/>
          </Ellipse.RenderTransform>
        </Ellipse>
        <TextBlock x:Name="Badge" Text="0" FontSize="17" FontWeight="SemiBold" Foreground="#FF8E8E93"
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
          <TextBlock Text="todolist" FontSize="17" FontWeight="SemiBold" Foreground="#FF1C1C1E" VerticalAlignment="Center" Margin="4,0,0,0"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <TextBlock x:Name="Summary" FontSize="12" Foreground="#FF8E8E93" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <Button x:Name="StayBtn" Content="固定" Style="{StaticResource GhostButton}" Width="38" Height="28" Padding="0" FontSize="12"/>
            <Button x:Name="SizeBtn" Content="↗" Style="{StaticResource GhostButton}" Width="30" Height="28" Padding="0" FontSize="17"/>
            <Button x:Name="CollapseBtn" Content="–" Style="{StaticResource GhostButton}" Width="28" Height="28" Padding="0" FontSize="16"/>
          </StackPanel>
        </Grid>

        <Border Grid.Row="1" Margin="0,8,0,0" Height="28" CornerRadius="10" Background="#14000000">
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
          </Grid.ColumnDefinitions>
          <Border Grid.Column="0" CornerRadius="14" Background="#FFFFFFFF" BorderBrush="#1F000000" BorderThickness="1" Height="38">
            <Grid>
              <TextBlock x:Name="Placeholder" Text="添加待办…" Foreground="#FFAEAEB2" FontSize="14" Margin="12,0,0,0"
                         VerticalAlignment="Center" IsHitTestVisible="False"/>
              <TextBox x:Name="Input" Background="Transparent" BorderThickness="0" Foreground="#FF1C1C1E" CaretBrush="#FF0A84FF"
                       FontSize="14" Margin="12,0,12,0" VerticalContentAlignment="Center" MaxLength="120"/>
            </Grid>
          </Border>
          <Button x:Name="AddBtn" Grid.Column="1" Content="添加" Style="{StaticResource AccentButton}" Width="64" Height="38" Margin="8,0,0,0" FontSize="14"/>
        </Grid>

        <Grid x:Name="ItemsRow" Grid.Row="3" Margin="0,10,0,0">
          <ScrollViewer x:Name="Scroller" VerticalScrollBarVisibility="Hidden" HorizontalScrollBarVisibility="Disabled">
            <ItemsControl x:Name="Items" ItemTemplate="{StaticResource TodoTemplate}"/>
          </ScrollViewer>
          <TextBlock x:Name="EmptyHint" Text="还没有待办" Foreground="#FF8E8E93" FontSize="14"
                     HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
        </Grid>

        <Grid x:Name="FooterRow" Grid.Row="4" Margin="0,8,0,0">
          <Button x:Name="QuitBtn" Content="退出" Style="{StaticResource GhostButton}" HorizontalAlignment="Left"
                  Height="28" Padding="10,0" FontSize="12" Foreground="#FF8E8E93"/>
          <Button x:Name="ClearBtn" Content="清除已完成" Style="{StaticResource GhostButton}" HorizontalAlignment="Right"
                  Height="28" Padding="10,0" FontSize="12" Foreground="#FF0A84FF" Visibility="Collapsed"/>
        </Grid>

        <Grid x:Name="CanvasHost" Grid.Row="2" Grid.RowSpan="3" Margin="0,8,0,0" Visibility="Collapsed" AllowDrop="True" Background="Transparent">
          <Border CornerRadius="14" Background="#E8FFFFFF" BorderBrush="#1A000000" BorderThickness="1" ClipToBounds="True">
            <Grid x:Name="CanvasViewport" Focusable="True" Background="Transparent" ClipToBounds="True">
              <Canvas x:Name="CanvasBoard" Background="Transparent">
                <Canvas.RenderTransform>
                  <TransformGroup>
                    <ScaleTransform x:Name="CanvasScale" ScaleX="1" ScaleY="1"/>
                    <TranslateTransform x:Name="CanvasTranslate" X="0" Y="0"/>
                  </TransformGroup>
                </Canvas.RenderTransform>
              </Canvas>
              <TextBlock x:Name="CanvasHint" Text="Ctrl+V 粘贴截图 / 拖入图片文件&#x0a;滚轮缩放单图 · 空白处拖动平移&#x0a;双击预览 · Ctrl+0 显示全部" TextAlignment="Center" FontSize="12" Foreground="#FFAEAEB2" LineHeight="20" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>
            </Grid>
          </Border>
          <Button x:Name="UndoBtn" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,8" Visibility="Collapsed" Content="↶  撤销删除   Ctrl+Z" Background="#FF1565C0" Foreground="White" BorderThickness="0" Padding="10,5" FontSize="12" Cursor="Hand"/>
        </Grid>

        <Grid x:Name="Picker" Grid.Row="0" Grid.RowSpan="5" Visibility="Collapsed" Background="#B3FFFFFF">
          <Border Width="268" VerticalAlignment="Center" HorizontalAlignment="Center" CornerRadius="18" Background="#FFFFFFFF"
                  BorderBrush="#1A000000" BorderThickness="1" Padding="16">
            <Border.Effect>
              <DropShadowEffect BlurRadius="18" ShadowDepth="3" Direction="270" Opacity="0.2" Color="#FF1C1C1E"/>
            </Border.Effect>
            <StackPanel>
              <TextBlock Text="截止日期" FontSize="15" FontWeight="SemiBold" Foreground="#FF1C1C1E"/>
              <TextBlock x:Name="PickerItem" FontSize="12" Foreground="#FF8E8E93" Margin="0,3,0,12" TextTrimming="CharacterEllipsis"/>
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
                <Border Grid.Column="0" CornerRadius="10" Background="#FFF2F2F7" BorderBrush="#1F000000" BorderThickness="1" Height="34">
                  <Grid>
                    <TextBlock x:Name="DuePlaceholder" Text="2026-12-25" Foreground="#FFAEAEB2" FontSize="13" Margin="10,0,0,0"
                               VerticalAlignment="Center" IsHitTestVisible="False"/>
                    <TextBox x:Name="DueInput" Background="Transparent" BorderThickness="0" Foreground="#FF1C1C1E" CaretBrush="#FF0A84FF"
                             FontSize="13" Margin="10,0,10,0" VerticalContentAlignment="Center"/>
                  </Grid>
                </Border>
                <Button x:Name="DueApply" Grid.Column="1" Content="确定" Style="{StaticResource AccentButton}" Width="56" Height="34" Margin="8,0,0,0" FontSize="13"/>
              </Grid>
              <TextBlock x:Name="PickerHint" Text="日期格式：2026-12-25" FontSize="11" Foreground="#FFFF3B30" Margin="0,6,0,0" Visibility="Collapsed"/>
              <Button x:Name="DueCancel" Content="取消" Style="{StaticResource GhostButton}" Height="28" Margin="0,8,0,0" FontSize="12" Foreground="#FF8E8E93"/>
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

$items.ItemsSource = $todos

$script:win = $win
$script:anim = $null
$script:isExpanded = $false
$script:radius = $BALL_R
$script:dragItem = $null
$script:dragIndex = -1
$script:pickItem = $null
$script:view = 'todo'
$script:cards = New-Object System.Collections.ArrayList
$script:zoom = 1.0
$script:canvasDrag = $null
$script:canvasPan = $null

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
  } else {
    Clamp-Ball
    Hide-Picker
    Close-ImageViewer
    if ($items.IsMouseCaptured) { $items.ReleaseMouseCapture() }
    $script:dragItem = $null
    $script:dragIndex = -1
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
  foreach ($t in $todos) {
    if ($t.Done) { $done++ } else { $left++ }
    if ($t.IsOverdue) { $overdue++ }
  }

  $summary.Text = if ($overdue -gt 0) { "未完成 $left · 逾期 $overdue" } else { "未完成 $left" }

  if ($todos.Count -eq 0) {
    $badge.Text = '0'
    $badge.Foreground = '#FF8E8E93'
  } elseif ($left -eq 0) {
    $badge.Text = [char]0x2713
    $badge.Foreground = '#FF0A84FF'
  } else {
    $badge.Text = [string]$left
    $badge.Foreground = '#FF1C1C1E'
  }

  $progress = if ($todos.Count -gt 0) { $done / $todos.Count } else { 0 }
  $ringFg.StrokeDashOffset = $RING_C * (1 - $progress)
  $ringFg.Opacity = if ($progress -gt 0) { 1 } else { 0 }

  $emptyHint.Visibility = if ($todos.Count -eq 0) { 'Visible' } else { 'Collapsed' }
  $clearBtn.Visibility = if ($done -gt 0) { 'Visible' } else { 'Collapsed' }
}

function Add-FromInput {
  $text = $inputBox.Text.Trim()
  if (-not $text) { return }
  $inputBox.Text = ''
  $todos.Add((New-TodoItem -Text $text))
  Save-Todos
  Update-Summary
  $scroller.ScrollToEnd()
}

function Toggle-TodoState {
  param([TodoItem]$Todo)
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
}

function Close-ImageViewer {
  $imageViewer.Visibility = [System.Windows.Visibility]::Collapsed
  $viewerImage.Source = $null
}

function Switch-View {
  param([string]$Name)
  if ($Name -ne 'canvas') { $Name = 'todo' }
  $script:view = $Name
  $isCanvas = ($Name -eq 'canvas')
  $vis = if ($isCanvas) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
  $inputRow.Visibility = $vis
  $itemsRow.Visibility = $vis
  $footerRow.Visibility = $vis
  $canvasHost.Visibility = if ($isCanvas) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
  if (-not $isCanvas) {
    Hide-Picker
    Close-ImageViewer
  }
  $activeBg = New-Object System.Windows.Media.SolidColorBrush -ArgumentList ([System.Windows.Media.Color]::FromRgb(0xFF, 0xFF, 0xFF))
  $activeFg = New-Object System.Windows.Media.SolidColorBrush -ArgumentList ([System.Windows.Media.Color]::FromRgb(0x0A, 0x84, 0xFF))
  $idleFg = New-Object System.Windows.Media.SolidColorBrush -ArgumentList ([System.Windows.Media.Color]::FromRgb(0x8E, 0x8E, 0x93))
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

function Hide-Picker {
  $picker.Visibility = [System.Windows.Visibility]::Collapsed
  $script:pickItem = $null
}

function Open-Picker {
  param([TodoItem]$Todo)
  $script:pickItem = $Todo
  $pickerItem.Text = $Todo.Text
  $dueInput.Text = ''
  $pickerHint.Visibility = [System.Windows.Visibility]::Collapsed
  $picker.Visibility = [System.Windows.Visibility]::Visible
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

function Update-DragVisual {
  for ($i = 0; $i -lt $todos.Count; $i++) {
    $c = $items.ItemContainerGenerator.ContainerFromIndex($i)
    if (-not $c) { continue }
    $c.Opacity = if ($script:dragItem -and $i -eq $script:dragIndex) { 0.55 } else { 1 }
  }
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
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.DependencyObject]) { return }
  $n = $src
  while ($n -and $n -ne $shell) {
    if ($n -is [System.Windows.Controls.Primitives.ButtonBase] -or $n -is [System.Windows.Controls.TextBox]) { return }
    if ($n -is [System.Windows.FrameworkElement] -and ($n.Name -eq 'Grip' -or $n.Name -eq 'PriorityChip' -or $n.Name -eq 'DateChip' -or $n.Name -eq 'Picker' -or $n.Name -eq 'CanvasHost' -or $n.Name -eq 'ImageViewer')) { return }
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
$sizeBtn.Add_Click({ Toggle-PanelSize })
$stayBtn.Add_Click({
  $script:stayOpen = -not $script:stayOpen
  $script:foldTimer.Stop()
  Sync-PanelButtons
  Save-Settings
})
$undoBtn.Add_Click({ Undo-CardDeletion })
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
$inputBox.Add_KeyDown({
  if ($_.Key -eq [System.Windows.Input.Key]::Enter) { Add-FromInput }
  elseif ($_.Key -eq [System.Windows.Input.Key]::Escape) { Set-Expanded -Open $false }
})
$inputBox.Add_TextChanged({
  $placeholder.Visibility = if ($inputBox.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
})

$items.AddHandler([System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent, [System.Windows.RoutedEventHandler]{
  param($sender, $e)
  $src = $e.OriginalSource
  if ($src -isnot [System.Windows.FrameworkElement]) { return }
  if ($src.Name -ne 'Grip' -and $src.Name -ne 'PriorityChip' -and $src.Name -ne 'DateChip') { return }
  $todo = $src.DataContext
  if ($todo -isnot [TodoItem]) { return }
  $e.Handled = $true

  if ($src.Name -eq 'Grip') {
    $script:dragItem = $todo
    $script:dragIndex = $todos.IndexOf($todo)
    $items.CaptureMouse()
    Update-DragVisual
  } elseif ($src.Name -eq 'PriorityChip') {
    $todo.Priority = if ($todo.Priority -eq 0) { 3 } elseif ($todo.Priority -eq 1) { 0 } else { $todo.Priority - 1 }
    Save-Todos
    Update-Summary
  } else {
    Open-Picker $todo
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

function Update-DragTarget {
  param([double]$Y)
  if (-not $script:dragItem) { return }
  $pc = 0
  foreach ($t in $todos) { if ($t.Pinned) { $pc++ } }
  $target = -1
  for ($i = 0; $i -lt $todos.Count; $i++) {
    $c = $items.ItemContainerGenerator.ContainerFromIndex($i)
    if (-not $c) { continue }
    $top = $c.TranslatePoint((New-Object System.Windows.Point(0, 0)), $items).Y
    if ($Y -ge $top -and $Y -lt ($top + $c.ActualHeight)) { $target = $i; break }
  }
  if ($target -lt 0) { return }
  if ($script:dragItem.Pinned) { if ($target -ge $pc) { $target = $pc - 1 } }
  else { if ($target -lt $pc) { $target = $pc } }
  if ($target -ne $script:dragIndex) {
    $todos.Move($script:dragIndex, $target)
    $script:dragIndex = $target
    Update-DragVisual
  }
}

$items.Add_MouseMove({
  param($sender, $e)
  if (-not $script:dragItem) { return }
  Update-DragTarget $e.GetPosition($items).Y
})

$items.Add_MouseLeftButtonUp({
  param($sender, $e)
  if (-not $script:dragItem) { return }
  $items.ReleaseMouseCapture()
  $script:dragItem = $null
  $script:dragIndex = -1
  Update-DragVisual
  Save-Todos
})

$items.Add_LostMouseCapture({
  if (-not $script:dragItem) { return }
  $script:dragItem = $null
  $script:dragIndex = -1
  Update-DragVisual
  Save-Todos
})

$items.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, [System.Windows.RoutedEventHandler]{
  param($sender, $e)
  $btn = $e.OriginalSource
  if ($btn -is [System.Windows.Controls.CheckBox]) {
    $todo = $btn.DataContext
    if ($todo -isnot [TodoItem]) { return }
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
      if (Add-ClipboardImages) { $e.Handled = $true }
    }
    return
  }
  if ($key -eq [System.Windows.Input.Key]::Escape) {
    if ($imageViewer.Visibility -eq [System.Windows.Visibility]::Visible) {
      Close-ImageViewer
      $e.Handled = $true
    } elseif ($picker.IsVisible) {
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

$clearBtn.Add_Click({
  foreach ($t in @($todos | Where-Object { $_.Done })) { $todos.Remove($t) }
  Save-Todos
  Update-Summary
})

$quitBtn.Add_Click({ $win.Close() })

Load-Todos
Load-Settings
Sync-PanelButtons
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
