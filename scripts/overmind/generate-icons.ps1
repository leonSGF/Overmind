# Overmind icon pipeline (Windows PowerShell + System.Drawing)
# Source: assets/overmind/source-icon.png (1408x768 screenshot of the app icon)
# Produces: square app icons, Android adaptive foreground, monochrome notifications, .ico
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$assetDir = Join-Path $root 'assets/overmind'
$srcPath = Join-Path $assetDir 'source-icon.png'
$bmp = [System.Drawing.Bitmap]::FromFile($srcPath)

# The rounded panel inside the screenshot: left/top/right/bottom measured by edge detection.
$cropX = 387; $cropY = 91; $cropW = 632; $cropH = 592

function New-SquareIcon([int]$size) {
  $dst = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($dst)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($bmp, [System.Drawing.Rectangle]::new(0, 0, $size, $size),
    [System.Drawing.Rectangle]::new($cropX, $cropY, $cropW, $cropH), [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  return $dst
}

function Save-Png($bitmap, [string]$path) {
  $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bitmap.Dispose()
}

# 1) Opaque square icons (slightly stretches the 632x592 panel to square; 6.7% is imperceptible).
foreach ($size in 1024, 512, 256, 192, 180, 128, 64, 48, 32, 16) {
  Save-Png (New-SquareIcon $size) (Join-Path $assetDir ("icon-{0}.png" -f $size))
}

# 2) Transparent neon mark, extracted by luminance alpha from the panel.
$crop = New-Object System.Drawing.Bitmap($cropW, $cropH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$cg = [System.Drawing.Graphics]::FromImage($crop)
$cg.DrawImage($bmp, [System.Drawing.Rectangle]::new(0, 0, $cropW, $cropH),
  [System.Drawing.Rectangle]::new($cropX, $cropY, $cropW, $cropH), [System.Drawing.GraphicsUnit]::Pixel)
$cg.Dispose()

$rect = [System.Drawing.Rectangle]::new(0, 0, $cropW, $cropH)
$data = $crop.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$bytes = New-Object byte[] ($data.Stride * $data.Height)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)

$minX = $cropW; $minY = $cropH; $maxX = 0; $maxY = 0
for ($y = 0; $y -lt $cropH; $y++) {
  $row = $y * $data.Stride
  for ($x = 0; $x -lt $cropW; $x++) {
    $i = $row + $x * 4
    $b = $bytes[$i]; $g = $bytes[$i + 1]; $r = $bytes[$i + 2]
    $lum = 0.2126 * $r + 0.7152 * $g + 0.0722 * $b
    $chroma = [math]::Max($r, [math]::Max($g, $b)) - [math]::Min($r, [math]::Min($g, $b))
    $lumA = [math]::Max(0, [math]::Min(1, ($lum - 75) / (165 - 75)))
    $chromaA = [math]::Max(0, [math]::Min(1, ($chroma - 18) / (45 - 18)))
    $a = $lumA * $chromaA * 255
    $bytes[$i + 3] = [byte]$a
    if ($a -gt 8) {
      if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
      if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
    }
  }
}
[System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $data.Scan0, $bytes.Length)
$crop.UnlockBits($data)

function New-Mark([int]$canvas, [double]$coverage, [bool]$white) {
  $dst = New-Object System.Drawing.Bitmap($canvas, $canvas, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($dst)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $bw = $maxX - $minX + 1; $bh = $maxY - $minY + 1
  $side = [math]::Min($canvas * $coverage, [math]::Min($canvas, [math]::Max($bw, $bh) * ($canvas * $coverage / [math]::Max($bw, $bh))))
  $scale = ($canvas * $coverage) / [math]::Max($bw, $bh)
  $dw = [int]($bw * $scale); $dh = [int]($bh * $scale)
  $dx = [int](($canvas - $dw) / 2); $dy = [int](($canvas - $dh) / 2)
  if ($white) {
    $attr = New-Object System.Drawing.Imaging.ImageAttributes
    $matrix = New-Object System.Drawing.Imaging.ColorMatrix
    $matrix.Matrix00 = 0; $matrix.Matrix11 = 0; $matrix.Matrix22 = 0
    $matrix.Matrix33 = 1; $matrix.Matrix40 = 1; $matrix.Matrix41 = 1; $matrix.Matrix42 = 1
    $attr.SetColorMatrix($matrix)
    $g.DrawImage($crop, [System.Drawing.Rectangle]::new($dx, $dy, $dw, $dh),
      $minX, $minY, $bw, $bh, [System.Drawing.GraphicsUnit]::Pixel, $attr)
    $attr.Dispose()
  } else {
    $g.DrawImage($crop, [System.Drawing.Rectangle]::new($dx, $dy, $dw, $dh),
      $minX, $minY, $bw, $bh, [System.Drawing.GraphicsUnit]::Pixel)
  }
  $g.Dispose()
  return $dst
}

Save-Png (New-Mark 1024 0.74 $false) (Join-Path $assetDir 'icon-foreground-1024.png')
Save-Png (New-Mark 512 0.74 $false) (Join-Path $assetDir 'icon-foreground-512.png')
Save-Png (New-Mark 1024 0.86 $true) (Join-Path $assetDir 'icon-monochrome-1024.png')
Save-Png (New-Mark 96 0.86 $true) (Join-Path $assetDir 'icon-notification-96.png')
$crop.Dispose()

# 3) ICO with PNG-compressed entries (Windows shell/Electron).
$sizes = 16, 24, 32, 48, 64, 128, 256
$entries = @()
foreach ($s in $sizes) {
  $ms = New-Object System.IO.MemoryStream
  $img = New-SquareIcon $s
  $img.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
  $img.Dispose()
  $entries += ,@{ Size = $s; Bytes = $ms.ToArray() }
  $ms.Dispose()
}
$out = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($out)
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$entries.Count)
$offset = 6 + 16 * $entries.Count
foreach ($e in $entries) {
  $dim = if ($e.Size -ge 256) { 0 } else { $e.Size }
  $bw.Write([byte]$dim); $bw.Write([byte]$dim)
  $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([uint16]1); $bw.Write([uint16]32)
  $bw.Write([uint32]$e.Bytes.Length); $bw.Write([uint32]$offset)
  $offset += $e.Bytes.Length
}
foreach ($e in $entries) { $bw.Write($e.Bytes) }
$bw.Flush()
[System.IO.File]::WriteAllBytes((Join-Path $assetDir 'icon.ico'), $out.ToArray())
$bw.Dispose(); $out.Dispose()
$bmp.Dispose()

Write-Output "Generated icons in $assetDir"
Get-ChildItem $assetDir | Select-Object Name, Length | Format-Table -AutoSize
