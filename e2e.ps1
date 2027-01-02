# End-to-end check of lancet.exe against a known test pattern. Exit 0 = all passed.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class N {
  static int[] Px(Bitmap b) { var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb); var a=new int[b.Width*b.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); b.UnlockBits(d); return a; }
  public static Bitmap Noise(int w,int h) { var r=new Random(7); var a=new int[w*h]; for(int i=0;i<a.Length;i++) a[i]= i%9==0 ? unchecked((int)0xFFFFFFFF) : unchecked((int)0xFF000000)|r.Next(0x1000000); var b=new Bitmap(w,h,PixelFormat.Format32bppRgb); var d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.WriteOnly,PixelFormat.Format32bppRgb); Marshal.Copy(a,0,d.Scan0,a.Length); b.UnlockBits(d); return b; }
  public static int Differ(Bitmap a, Bitmap b) { if(a.Size!=b.Size) return -1; var x=Px(a); var y=Px(b); int n=0; for(int i=0;i<x.Length;i++) if(x[i]!=y[i]) n++; return n; }
  public static int Far(Bitmap a, Bitmap b) { var x=Px(a); var y=Px(b); int n=0; for(int i=0;i<x.Length;i++) for(int k=0;k<24;k+=8) if(Math.Abs(((x[i]>>k)&255)-((y[i]>>k)&255))>60) { n++; break; } return n; }
  // pixels outside the selection frame whose channels are not half of the original, with the first few
  public static string NotHalf(Bitmap src, Bitmap dim, Rectangle skip) { var s=Px(src); var o=Px(dim); int n=0; string ex=""; for(int i=0;i<s.Length;i++){ int x=i%src.Width,y=i/src.Width; if(skip.Contains(x,y)) continue; bool bad=false; for(int k=0;k<24;k+=8) if(Math.Abs(((s[i]>>k)&255)/2.0-((o[i]>>k)&255))>2) bad=true; if(bad&&n++<5) ex+=" ("+x+","+y+") "+s[i].ToString("x")+"->"+o[i].ToString("x"); } return n+" of "+s.Length+ex; }
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowW(string c, string t);
  [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();
  [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Point p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool OpenClipboard(IntPtr h);
  [DllImport("user32.dll")] public static extern bool CloseClipboard();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int x, int y, int data, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,Rt,B; }
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out R r, int n);
  public static Rectangle Frame(IntPtr h) { R r; DwmGetWindowAttribute(h,9,out r,16); return Rectangle.FromLTRB(r.L,r.T,r.Rt,r.B); }
  [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint key);
  [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
  [DllImport("user32.dll")] public static extern bool SendNotifyMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint RegisterWindowMessageW(string name);
  public static void TaskbarCreated(IntPtr h) { SendNotifyMessageW(h, RegisterWindowMessageW("TaskbarCreated"), IntPtr.Zero, IntPtr.Zero); }
  [StructLayout(LayoutKind.Sequential)] struct IconId { public int size; public IntPtr hwnd; public uint id; public Guid guid; }
  [DllImport("shell32.dll")] static extern int Shell_NotifyIconGetRect(ref IconId i, out R r);
  [DllImport("shell32.dll")] static extern bool Shell_NotifyIconW(uint action, byte[] data);
  public static bool HasIcon(IntPtr h) { var i=new IconId{hwnd=h,id=1}; i.size=Marshal.SizeOf(i); R r; return Shell_NotifyIconGetRect(ref i, out r)==0; }
  public static void DropIcon(IntPtr h) { var d=new byte[168]; d[0]=168; BitConverter.GetBytes(h.ToInt64()).CopyTo(d,8); d[16]=1; Shell_NotifyIconW(2,d); }
  [DllImport("user32.dll")] public static extern uint GetGuiResources(IntPtr process, uint kind);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
}
"@
[void][N]::SetProcessDpiAwarenessContext([IntPtr](-4))
$exe = "$PSScriptRoot\lancet.exe"; $outDir = "$PSScriptRoot\e2e"; [void](New-Item -ItemType Directory -Force $outDir)
$script:failed = 0
function Check($name, $ok, $detail) { if (-not $ok) { $script:failed++ }; "{0} {1}  {2}" -f $(if ($ok) {"PASS"} else {"FAIL"}), $name, $detail }
function Pump($ms) { $t=[Diagnostics.Stopwatch]::StartNew(); while ($t.ElapsedMilliseconds -lt $ms) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 10 } }
$vs = [Windows.Forms.SystemInformation]::VirtualScreen
"virtual screen $vs"
function XY($x, $y) { [IntPtr]((($y - $vs.Y) -shl 16) -bor (($x - $vs.X) -band 0xffff)) }
function Shot($r) { $b = New-Object Drawing.Bitmap $r.Width, $r.Height; $g=[Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($r.Location, [Drawing.Point]::Empty, $r.Size); $g.Dispose(); $b }
# The overlay of process $p, or zero if it is not (or, with $gone, no longer) there in time.
function Overlay($p, [switch]$gone) {
  $t=[Diagnostics.Stopwatch]::StartNew()
  do { Pump 30; $h=[N]::FindWindowW("Static","Lancet"); $owner=0; [void][N]::GetWindowThreadProcessId($h,[ref]$owner); if ($owner -ne $p.Id -or -not [N]::IsWindowVisible($h)) { $h=[IntPtr]::Zero }
  } while (($h -eq [IntPtr]::Zero) -ne [bool]$gone -and $t.ElapsedMilliseconds -lt 5000 -and -not $p.HasExited)
  $h
}
function Press([byte[]]$keys) { foreach ($k in $keys) { [N]::keybd_event($k,0,0,[IntPtr]::Zero) }; [array]::Reverse($keys); foreach ($k in $keys) { [N]::keybd_event($k,0,2,[IntPtr]::Zero) } }
function Snip($png, [scriptblock]$act) {
  $p = if ($png) { Start-Process $exe -ArgumentList $png -PassThru } else { Start-Process $exe -PassThru }; [void]$p.Handle
  try {
    $h=[IntPtr]::Zero; $t=[Diagnostics.Stopwatch]::StartNew()
    while ($t.ElapsedMilliseconds -lt 5000 -and -not $p.HasExited) {
      Pump 30; $h=[N]::FindWindowW("Static","Lancet"); $owner=0; [void][N]::GetWindowThreadProcessId($h,[ref]$owner)
      if ($h -ne [IntPtr]::Zero -and $owner -eq $p.Id -and [N]::IsWindowVisible($h)) { break }
    }
    if ($h -eq [IntPtr]::Zero) { return "no overlay, exited=$($p.HasExited)" }
    Pump 250; & $act $h
    $t.Restart(); while (-not $p.HasExited -and $t.ElapsedMilliseconds -lt 8000) { Pump 30 }
    if ($p.HasExited) { $p.ExitCode } else { "hung" }
  } finally { if (-not $p.HasExited) { $p.Kill() } }
}
$hadText = [Windows.Forms.Clipboard]::ContainsText(); $text = if ($hadText) { [Windows.Forms.Clipboard]::GetText() }
$keep = New-Object Windows.Forms.DataObject; $had = [Windows.Forms.Clipboard]::GetDataObject()
if ($hadText) { $keep.SetText($text) }; if ($pic = [Windows.Forms.Clipboard]::GetImage()) { $keep.SetImage($pic) }; if ($raw = $had.GetData("PNG")) { $keep.SetData("PNG",$false,$raw) }
"clipboard before: " + (([Windows.Forms.Clipboard]::GetDataObject()).GetFormats() -join ",")
$form = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="None"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; AutoScaleMode="None" }
$form.Bounds = New-Object Drawing.Rectangle 200,200,700,450
$noise=[N]::Noise(700,450); $form.add_Paint({ param($s,$e) $e.Graphics.DrawImageUnscaled($noise,0,0) })
try {
  $form.Show(); [void][N]::ShowWindow($form.Handle,5); [void][N]::ShowWindow($form.Handle,5); $form.TopMost=$false; $form.TopMost=$true; Pump 500
  $want = New-Object Drawing.Bitmap 700,450; $form.DrawToBitmap($want,(New-Object Drawing.Rectangle 0,0,700,450)); $seen = Shot $form.Bounds; $miss=0
  for($y=0;$y -lt 450;$y+=10){ for($x=0;$x -lt 700;$x+=10){ $a=$want.GetPixel($x,$y);$b=$seen.GetPixel($x,$y); if([Math]::Abs($a.R-$b.R)+[Math]::Abs($a.G-$b.G)+[Math]::Abs($a.B-$b.B) -gt 12){$miss++} } }
  if ($miss -gt 30) { throw "test pattern is not on screen ($miss of 3150 samples differ); nothing captured" }
  $ref = Shot (New-Object Drawing.Rectangle 260,300,400,200)
  $png = "$outDir\region.png"; Remove-Item $png -ErrorAction SilentlyContinue
  $code = Snip $png { param($h)
    $script:hit = [N]::SendMessageW($h,0x84,[IntPtr]0,[IntPtr]((400 -shl 16) -bor 400)); $script:under = [N]::WindowFromPoint((New-Object Drawing.Point 400,400)) -eq $h; $script:fg = [N]::GetForegroundWindow() -eq $h
    [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 659 499)); Pump 80
    [void][N]::PostMessageW($h,0x200,[IntPtr]1,(XY 400 380)); Pump 80
    [void][N]::PostMessageW($h,0x200,[IntPtr]1,(XY 260 300)); Pump 150
    $script:ov = Shot $form.Bounds; $script:ov.Save("$outDir\overlay.png")
    [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 260 300)) }
  Check "real mouse input reaches the overlay" ($hit -eq [IntPtr]1 -and $under) "hit test $hit, window under point $under, has focus $fg"
  Check "reverse drag exits 0" ($code -eq 0) "exit $code"
  $img = New-Object Drawing.Bitmap $png
  Check "PNG size" ($img.Width -eq 400 -and $img.Height -eq 200) "$($img.Width)x$($img.Height)"
  $diff=0; $alpha=0
  for($y=0;$y -lt 200;$y++){ for($x=0;$x -lt 400;$x++){ $c=$img.GetPixel($x,$y); if($c.A -ne 255){$alpha++}; if($c.ToArgb() -ne $ref.GetPixel($x,$y).ToArgb()){$diff++} } }
  Check "pixels equal the screen" ($diff -eq 0) "$diff of 80000 differ"
  Check "opaque" ($alpha -eq 0) "$alpha transparent"
  $odd = [N]::NotHalf($seen, $script:ov, (New-Object Drawing.Rectangle 59,99,402,202))
  Check "outside the selection is half brightness" ($odd.StartsWith("0 of")) $odd
  $clip = [Windows.Forms.Clipboard]::GetImage()
  Check "clipboard bitmap" ($clip -and $clip.Width -eq 400 -and $clip.Height -eq 200) "$($clip.Width)x$($clip.Height)"
  if ($clip) { $bad=0; $cb=New-Object Drawing.Bitmap $clip; for($y=0;$y -lt 200;$y+=7){ for($x=0;$x -lt 400;$x+=7){ $a=$cb.GetPixel($x,$y);$b=$ref.GetPixel($x,$y); if($a.R -ne $b.R -or $a.G -ne $b.G -or $a.B -ne $b.B){$bad++} } }; Check "clipboard pixels" ($bad -eq 0) "$bad sampled pixels differ" }
  $s = [Windows.Forms.Clipboard]::GetDataObject().GetData("PNG")
  Check "clipboard PNG = file" ($s -and $s.Length -ge (Get-Item $png).Length) "$($s.Length) vs $((Get-Item $png).Length) bytes"
  $seq=[N]::GetClipboardSequenceNumber(); $none="$outDir\cancel.png"; Remove-Item $none -ErrorAction SilentlyContinue
  $cases = [ordered]@{
    "Esc" = { param($h) [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0) }
    "right-click" = { param($h) [void][N]::PostMessageW($h,0x204,[IntPtr]2,(XY 300 300)); Pump 60; [void][N]::PostMessageW($h,0x205,[IntPtr]0,(XY 300 300)) } }
  foreach($k in $cases.Keys){ $code = Snip $none $cases[$k]; Check "$k cancels" ($code -eq 1 -and -not (Test-Path $none)) "exit $code" }
  Check "cancel leaves the clipboard alone" ([N]::GetClipboardSequenceNumber() -eq $seq) ""
  $win="$outDir\window.png"; Remove-Item $win -ErrorAction SilentlyContinue
  $code = Snip $win { param($h) [void][N]::PostMessageW($h,0x200,[IntPtr]0,(XY 300 300)); Pump 150; $script:lit = Shot $form.Bounds
    [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 300 300)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 302 299)) }
  $d=[N]::Differ($script:lit,$seen); Check "hover lights the whole window" ($d -eq 0) "$d pixels differ"
  $w=New-Object Drawing.Bitmap $win; $d=[N]::Differ($w,$seen); Check "a wobbly click snips the window" ($code -eq 0 -and $d -eq 0) "exit $code, $($w.Width)x$($w.Height), $d pixels differ"
  $ghost = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="None"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; Opacity=0 }
  $ghost.Bounds = New-Object Drawing.Rectangle 250,250,300,200; $ghost.Show(); Pump 300
  $gp="$outDir\ghost.png"; Remove-Item $gp -ErrorAction SilentlyContinue; $code = Snip $gp { param($h) [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 300 300)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 300 300)) }
  $ghost.Close(); $w=New-Object Drawing.Bitmap $gp; $d=[N]::Differ($w,$seen); Check "an invisible window is ignored" ($code -eq 0 -and $d -eq 0) "exit $code, $($w.Width)x$($w.Height), $d pixels differ"
  $framed = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="Sizable"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; AutoScaleMode="None"; Text="framed" }
  $framed.Bounds = New-Object Drawing.Rectangle 300,260,500,320; $framed.add_Paint({ param($s,$e) $e.Graphics.DrawImageUnscaled($noise,0,0) }); $framed.Show(); Pump 600
  $fr=[N]::Frame($framed.Handle); $c=$framed.RectangleToScreen($framed.ClientRectangle); $c.Inflate(-12,-12); $client = Shot $c; $png2="$outDir\framed.png"; Remove-Item $png2 -ErrorAction SilentlyContinue
  $code = Snip $png2 { param($h) [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 500 450)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 500 450)) }
  $framed.Close(); $w=New-Object Drawing.Bitmap $png2; $d=-2; if ($w.Size -eq $fr.Size) { $c.Offset(-$fr.X,-$fr.Y); $d=[N]::Differ($w.Clone($c,$w.PixelFormat),$client) }
  Check "an ordinary framed window" ($code -eq 0 -and $d -eq 0) "exit $code, $($w.Width)x$($w.Height), frame $($fr.Width)x$($fr.Height), $d client pixels differ"
  # A window behind another one: the snip must show it whole. The second one is not DPI-aware, so Windows scales it.
  $old = '$f=New-Object Windows.Forms.Form -Property @{StartPosition=''Manual'';Left=260;Top=230;Width=320;Height=220;TopMost=$true;ShowInTaskbar=$false;BackColor=''Teal'';Text=''Snip DPI''}; $f.Controls.Add((New-Object Windows.Forms.Button -Property @{Text=''right'';Left=200;Top=100;BackColor=''Gold''})); $f.add_Shown({$f.Activate()}); [Windows.Forms.Application]::Run($f)'
  foreach ($name in "framed","DPI-unaware") {
    $kid=$null; $back=$null
    if ($name -eq "framed") {
      $back = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="Sizable"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; AutoScaleMode="None"; Text="behind" }
      $back.Bounds = New-Object Drawing.Rectangle 300,260,500,320; $back.add_Paint({ param($s,$e) $e.Graphics.DrawImageUnscaled($noise,0,0) }); $back.Show(); $bh=$back.Handle
    } else {
      $si = New-Object Diagnostics.ProcessStartInfo "powershell.exe", ("-NoProfile -STA -EncodedCommand " + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("Add-Type -AssemblyName System.Windows.Forms; $old")))
      $si.UseShellExecute=$false; $si.CreateNoWindow=$true; $kid=[Diagnostics.Process]::Start($si); $bh=[IntPtr]::Zero; $t=[Diagnostics.Stopwatch]::StartNew()
      while ($bh -eq [IntPtr]::Zero -and $t.ElapsedMilliseconds -lt 10000) { Pump 100; $bh=[N]::FindWindowW([NullString]::Value,"Snip DPI") }
    }
    $front=$null
    try {
      Pump 700; $fr=[N]::Frame($bh); $whole=Shot $fr
      $front = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="None"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; BackColor="Red" }
      $front.Bounds = New-Object Drawing.Rectangle ($fr.X+[int]($fr.Width/2)),($fr.Y+[int]($fr.Height/2)),$fr.Width,$fr.Height; $front.Show(); Pump 400
      $hid = (Shot $fr).GetPixel($fr.Width-40,$fr.Height-40).ToArgb() -eq [Drawing.Color]::Red.ToArgb()
      $cp="$outDir\covered-$name.png"; Remove-Item $cp -ErrorAction SilentlyContinue
      $code = Snip $cp { param($h) $at=XY ($fr.X+60) ($fr.Y+80); [void][N]::PostMessageW($h,0x201,[IntPtr]1,$at); [void][N]::PostMessageW($h,0x202,[IntPtr]0,$at) }
      $w=New-Object Drawing.Bitmap $cp; $d=-2; $in=New-Object Drawing.Rectangle 12,50,($fr.Width-24),($fr.Height-62)
      if ($w.Size -eq $fr.Size) { $a=$w.Clone($in,$w.PixelFormat); $b=$whole.Clone($in,$w.PixelFormat); $d=if ($kid) { [N]::Far($a,$b) } else { [N]::Differ($a,$b) } }
      $most = if ($kid) { $in.Width*$in.Height/100 } else { 0 } # scaled text is smoothed differently
      Check "a covered $name window is whole" ($hid -and $code -eq 0 -and $d -ge 0 -and $d -le $most) "exit $code, $($w.Width)x$($w.Height), frame $($fr.Width)x$($fr.Height), was covered $hid, $d of $($in.Width*$in.Height) pixels differ"
    } finally { if ($front) { $front.Close() }; if ($back) { $back.Close() }; if ($kid -and -not $kid.HasExited) { $kid.Kill() } }
  }
  $shots = Join-Path ([Environment]::GetFolderPath("Desktop")) "Snips"; $before = @(Get-ChildItem $shots -Filter snip-*.png -ErrorAction SilentlyContinue | % FullName)
  # Without a path, Lancet stays and the shortcut opens it again. Each picture is a covered window, so every kind of bitmap is made, and freed.
  $front = New-Object Windows.Forms.Form -Property @{ FormBorderStyle="None"; StartPosition="Manual"; TopMost=$true; ShowInTaskbar=$false; BackColor="Red" }
  $front.Bounds = New-Object Drawing.Rectangle 500,400,100,100; $front.Show(); Pump 300
  $p = Start-Process $exe -PassThru; [void]$p.Handle
  try {
    $used=@(); $focus=@(); $new=@()
    foreach ($i in 0..4) {
      if ($i) { Press 0x11,0x12,0x2C }
      $h = Overlay $p; if ($h -eq [IntPtr]::Zero) { break }
      Pump 250; $focus += [N]::GetForegroundWindow() -eq $h; $seq=[N]::GetClipboardSequenceNumber()
      [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 300 300)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 300 300)); [void](Overlay $p -gone); Pump 1000
      $new = @(Get-ChildItem $shots -Filter snip-*.png -ErrorAction SilentlyContinue | ? { $before -notcontains $_.FullName })
      if ($new.Count -ne $i+1 -or [N]::GetClipboardSequenceNumber() -eq $seq) { break }
      $used += "$([N]::GetGuiResources($p.Handle,0))/$([N]::GetGuiResources($p.Handle,1))"
    }
    Check "no argument saves to Desktop\Snips and stays" ($used.Count -ge 1 -and -not $p.HasExited) "$($new.Name), local time $(Get-Date -Format HHmmss)"
    Check "the shortcut takes more pictures" ($used.Count -eq 5) "$($used.Count) of 5"
    Check "the shortcut gives the overlay the focus" ($focus.Count -eq 5 -and $focus[1..4] -notcontains $false) "$focus"
    Check "pictures leave no handles behind" ($used.Count -eq 5 -and $used[1] -eq $used[4]) "GDI/USER after each: $used"
    Press 0x11,0x12,0x2C; $h = Overlay $p; [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0); $left = (Overlay $p -gone) -eq [IntPtr]::Zero
    Check "Esc closes the overlay and Lancet stays" ($h -ne [IntPtr]::Zero -and $left -and -not $p.HasExited) ""
    $code = Snip $null { param($h) [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0) }
    Check "a second Lancet does not stay" ($code -eq 1) "exit $code"
  } finally { if (-not $p.HasExited) { $p.Kill() }; $front.Close(); $new | Remove-Item }
  # The tray: clicks are sent as Windows sends them, and the menu is driven with keys.
  function Tray($p) { $t=[Diagnostics.Stopwatch]::StartNew(); do { Pump 30; $h=[N]::FindWindowW("Static","Lancet tray"); $owner=0; [void][N]::GetWindowThreadProcessId($h,[ref]$owner) } while ($owner -ne $p.Id -and $t.ElapsedMilliseconds -lt 5000); if ($owner -eq $p.Id) { $h } else { [IntPtr]::Zero } }
  function Choose($tray, $downs) {
    [void][N]::SendNotifyMessageW($tray,0x8000,[IntPtr]1,[IntPtr]0x205); $t=[Diagnostics.Stopwatch]::StartNew()
    do { Pump 30; $m=[N]::FindWindowW("#32768",[NullString]::Value) } while (-not [N]::IsWindowVisible($m) -and $t.ElapsedMilliseconds -lt 3000)
    foreach ($k in @(0x28) * $downs + 0x0D) { [void][N]::PostMessageW($tray,0x100,[IntPtr]$k,[IntPtr]0); Pump 80 }; Pump 300 }
  $run="HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"; $was=(Get-ItemProperty $run -ErrorAction SilentlyContinue).Lancet
  Remove-ItemProperty $run Lancet -ErrorAction SilentlyContinue
  $p = Start-Process $exe -ArgumentList "--background" -PassThru; [void]$p.Handle
  try {
    $tray = Tray $p; Pump 1000; $h=[N]::FindWindowW("Static","Lancet")
    Check "--background starts without a picture" ($tray -ne [IntPtr]::Zero -and $h -eq [IntPtr]::Zero -and -not $p.HasExited) ""
    if ([N]::FindWindowW("Shell_TrayWnd",[NullString]::Value) -eq [IntPtr]::Zero) { "SKIP tray icon  no taskbar here" } else {
      $there=[N]::HasIcon($tray); [N]::DropIcon($tray); Pump 300; $dropped=-not [N]::HasIcon($tray); [N]::TaskbarCreated($tray); Pump 500
      Check "the tray has the icon, also after the taskbar restarts" ($there -and $dropped -and [N]::HasIcon($tray)) "there $there, dropped $dropped, back $([N]::HasIcon($tray))" }
    Press 0x11,0x12,0x2C; $h = Overlay $p; [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0); [void](Overlay $p -gone)
    Check "the shortcut works after --background" ($h -ne [IntPtr]::Zero) ""
    Choose $tray 1; $on=(Get-ItemProperty $run -ErrorAction SilentlyContinue).Lancet; Choose $tray 1; $off=(Get-ItemProperty $run -ErrorAction SilentlyContinue).Lancet
    Check "the menu turns the start with Windows on and off" ($on -eq "`"$exe`" --background" -and $null -eq $off) "on: $on, off: $off"
    Choose $tray 2; [void]$p.WaitForExit(3000)
    Check "the menu quits" ($p.HasExited -and $p.ExitCode -eq 0) "exited $($p.HasExited)"
  } finally { if (-not $p.HasExited) { $p.Kill() }; if ($was) { Set-ItemProperty $run Lancet $was } else { Remove-ItemProperty $run Lancet -ErrorAction SilentlyContinue } }
  if (-not [N]::RegisterHotKey([IntPtr]::Zero,1,3,0x2C)) { Check "a taken shortcut shows a message" $false "could not take the shortcut" } else {
    $p = Start-Process $exe -PassThru; [void]$p.Handle
    try {
      $h = Overlay $p; [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0); $t=[Diagnostics.Stopwatch]::StartNew()
      do { Pump 30; $box=[N]::FindWindowW("#32770","Lancet") } while ($box -eq [IntPtr]::Zero -and $t.ElapsedMilliseconds -lt 5000)
      [void][N]::PostMessageW($box,0x10,[IntPtr]0,[IntPtr]0); [void]$p.WaitForExit(3000)
      Check "a taken shortcut shows a message" ($h -ne [IntPtr]::Zero -and $box -ne [IntPtr]::Zero -and $p.HasExited -and $p.ExitCode -eq 1) "exited $($p.HasExited)"
    } finally { if (-not $p.HasExited) { $p.Kill() }; [void][N]::UnregisterHotKey([IntPtr]::Zero,1) } }
  $busy="$outDir\busy.png"; Remove-Item $busy -ErrorAction SilentlyContinue
  if ([N]::OpenClipboard($form.Handle)) { try { $code = Snip $busy { param($h) [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 260 300)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 359 349)) } } finally { [void][N]::CloseClipboard() }
    Check "busy clipboard still saves the file" ($code -eq 2 -and (Test-Path $busy)) "exit $code" } else { Check "busy clipboard still saves the file" $false "could not hold the clipboard" }
  $bad="Z:\nope\x.png"; $seq=[N]::GetClipboardSequenceNumber()
  $code = Snip $bad { param($h) [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY 260 300)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY 359 349)) }
  Check "failed save still copies" ($code -eq 2 -and [N]::GetClipboardSequenceNumber() -ne $seq) "exit $code"
  $noise=[N]::Noise($vs.Width,$vs.Height); $form.Bounds=$vs; $form.Invalidate(); Pump 800; $seen = Shot $vs
  $off=0; for($y=0;$y -lt $vs.Height;$y+=47){ for($x=0;$x -lt $vs.Width;$x+=47){ if($seen.GetPixel($x,$y).ToArgb() -ne $noise.GetPixel($x,$y).ToArgb()){$off++} } }
  if ($off -gt 0) { Check "full-screen selection" $false "pattern does not cover the screen ($off samples), skipped" } else {
    $big="$outDir\full.png"; $t=[Diagnostics.Stopwatch]::StartNew()
    $code = Snip $big { param($h) $script:t0=[Diagnostics.Stopwatch]::StartNew(); [void][N]::PostMessageW($h,0x201,[IntPtr]1,(XY $vs.Left $vs.Top)); [void][N]::PostMessageW($h,0x202,[IntPtr]0,(XY ($vs.Right-1) ($vs.Bottom-1))) }
    $ms=$script:t0.ElapsedMilliseconds; $f=New-Object Drawing.Bitmap $big
    Check "full-screen selection" ($code -eq 0 -and $f.Width -eq $vs.Width -and $f.Height -eq $vs.Height) "exit $code, $($f.Width)x$($f.Height), $ms ms from mouse-up to exit"
    $key="$outDir\key.png"; $code = Snip $key { param($h) [void][N]::PostMessageW($h,0x100,[IntPtr]0x46,[IntPtr]0) }
    $k=New-Object Drawing.Bitmap $key; $d=[N]::Differ($k,$seen); Check "F snips the full screen" ($code -eq 0 -and $d -eq 0) "exit $code, $($k.Width)x$($k.Height), $d pixels differ"
    # Started from the window the user last clicked, as a double-click in Explorer is. Real keys are sent only if the overlay has the focus.
    $prev=[N]::GetForegroundWindow(); $pos=[Windows.Forms.Cursor]::Position; $mid=New-Object Drawing.Point 800,600
    foreach ($try in @(@("Esc",0x1B,1),@("F",0x46,0))) {
      $real="$outDir\real.png"; Remove-Item $real -ErrorAction SilentlyContinue; [Windows.Forms.Cursor]::Position=$mid
      if ([N]::WindowFromPoint($mid) -eq $form.Handle) { [N]::mouse_event(2,0,0,0,[IntPtr]::Zero); [N]::mouse_event(4,0,0,0,[IntPtr]::Zero); Pump 300 }
      Start-Process $exe -ArgumentList $real; $h=[IntPtr]::Zero; $t=[Diagnostics.Stopwatch]::StartNew()
      while ($t.ElapsedMilliseconds -lt 6000) { Pump 30; $h=[N]::FindWindowW("Static","Lancet"); if ($h -ne [IntPtr]::Zero -and [N]::IsWindowVisible($h)) { break } }
      Pump 300; $owner=0; [void][N]::GetWindowThreadProcessId($h,[ref]$owner); if (-not $owner) { Check "real $($try[0]) key" $false "no overlay"; continue }
      $p=[Diagnostics.Process]::GetProcessById($owner); [void]$p.Handle
      if ([N]::GetForegroundWindow() -eq $h) { Press $try[1]; $done=$p.WaitForExit(8000)
        $file=Test-Path $real; Check "real $($try[0]) key" ($done -and $p.ExitCode -eq $try[2] -and $file -eq ($try[2] -eq 0)) "exit $($p.ExitCode), file $file"
      } else { "SKIP real $($try[0]) key  overlay not in the foreground"; [void][N]::PostMessageW($h,0x100,[IntPtr]0x1B,[IntPtr]0); [void]$p.WaitForExit(3000) }
      if (-not $p.HasExited) { $p.Kill() } }
    [Windows.Forms.Cursor]::Position=$pos; [void][N]::SetForegroundWindow($prev) }
} finally { $form.Close(); if ($keep.GetFormats().Count) { [Windows.Forms.Clipboard]::SetDataObject($keep,$true) } else { [Windows.Forms.Clipboard]::Clear() } }
"clipboard after: " + (([Windows.Forms.Clipboard]::GetDataObject()).GetFormats() -join ",")
"failed: $script:failed"; exit $script:failed
