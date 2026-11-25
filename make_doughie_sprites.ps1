Add-Type -AssemblyName System.Drawing

$source = 'C:\Users\wlyen\AppData\Local\Temp\codex-clipboard-bfd9b8cb-0573-40f0-aa07-e63290c46b6f.png'
$output = Join-Path $PSScriptRoot 'assets\doughie-sprites.png'
New-Item -ItemType Directory -Force (Split-Path $output) | Out-Null

# Five action poses from the supplied concept sheet. They are flipped below so
# Doughie runs toward incoming hazards on the right side of the game.
$frames = @(
  @{ x = 535; y = 92;  w = 265; h = 300 }, # idle
  @{ x = 835; y = 68;  w = 385; h = 325 }, # standing stride
  @{ x = 830; y = 430; w = 390; h = 275 }, # full sprint
  @{ x = 1245; y = 58; w = 278; h = 334 }, # sitting (drawn smaller below)
  @{ x = 830; y = 430; w = 390; h = 275 }  # horizontal-leg jump (airborne tilt below)
)

$src = [System.Drawing.Bitmap]::new($source)
$sheet = [System.Drawing.Bitmap]::new(1280, 256, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($sheet)
$g.Clear([System.Drawing.Color]::Transparent)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half

foreach ($index in 0..($frames.Count - 1)) {
  $f = $frames[$index]
  $crop = [System.Drawing.Bitmap]::new($f.w, $f.h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $cg = [System.Drawing.Graphics]::FromImage($crop)
  $cg.DrawImage($src, [System.Drawing.Rectangle]::new(0, 0, $f.w, $f.h), $f.x, $f.y, $f.w, $f.h, [System.Drawing.GraphicsUnit]::Pixel)
  $cg.Dispose()

  # Remove only the pale paper backdrop connected to the crop border. The dark
  # pixel outline keeps Doughie's white markings intact.
  $seen = [System.Collections.Generic.HashSet[int]]::new()
  $queue = [System.Collections.Generic.Queue[int]]::new()
  function Add-BackgroundPixel([int]$px, [int]$py) {
    if ($px -lt 0 -or $py -lt 0 -or $px -ge $crop.Width -or $py -ge $crop.Height) { return }
    $key = $py * $crop.Width + $px
    if ($seen.Contains($key)) { return }
    $c = $crop.GetPixel($px, $py)
    # Include the pale paper background and its light cast shadow. Because this
    # is a border flood-fill, Doughie's light fur remains protected by the dark
    # outline and is not made transparent.
    # Keep this deliberately conservative: light paws and leg highlights must
    # remain opaque, even where they sit close to the pale source background.
    if ($c.R -ge 228 -and $c.G -ge 218 -and $c.B -ge 202) {
      $seen.Add($key) | Out-Null
      $queue.Enqueue($key)
    }
  }
  for ($x = 0; $x -lt $crop.Width; $x++) { Add-BackgroundPixel $x 0; Add-BackgroundPixel $x ($crop.Height - 1) }
  for ($y = 0; $y -lt $crop.Height; $y++) { Add-BackgroundPixel 0 $y; Add-BackgroundPixel ($crop.Width - 1) $y }
  while ($queue.Count -gt 0) {
    $key = $queue.Dequeue(); $px = $key % $crop.Width; $py = [math]::Floor($key / $crop.Width)
    $crop.SetPixel($px, $py, [System.Drawing.Color]::Transparent)
    Add-BackgroundPixel ($px - 1) $py; Add-BackgroundPixel ($px + 1) $py
    Add-BackgroundPixel $px ($py - 1); Add-BackgroundPixel $px ($py + 1)
  }

  # A relaxed sit should read as smaller than Doughie's active running poses.
  $maxSpriteSize = if ($index -eq 3) { 164 } else { 236 }
  $scale = [Math]::Min($maxSpriteSize / $crop.Width, $maxSpriteSize / $crop.Height)
  $drawW = [Math]::Round($crop.Width * $scale); $drawH = [Math]::Round($crop.Height * $scale)
  $destX = $index * 256 + [Math]::Round((256 - $drawW) / 2)
  $destY = 248 - $drawH
  $crop.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX)
  if ($index -eq 4) {
    # A unique airborne frame: the stretched-leg sprint pose is lifted and
    # pitched upward, instead of duplicating the ground-running frame.
    $state = $g.Save()
    $g.TranslateTransform($destX + $drawW / 2, $destY + $drawH / 2 - 7)
    $g.RotateTransform(-8)
    $g.DrawImage($crop, [System.Drawing.Rectangle]::new(-$drawW / 2, -$drawH / 2, $drawW, $drawH))
    $g.Restore($state)
  } else {
    $g.DrawImage($crop, [System.Drawing.Rectangle]::new($destX, $destY, $drawW, $drawH))
  }
  $crop.Dispose()
}

$g.Dispose(); $src.Dispose()
$sheet.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
$sheet.Dispose()
Write-Output $output
