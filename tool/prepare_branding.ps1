param([Parameter(Mandatory=$true)][string]$Source)
# Deterministic crop/resize of supplied artwork; no redrawing or recoloring.
Add-Type -AssemblyName System.Drawing
$destination=Join-Path $PSScriptRoot '../assets/branding'
[IO.Directory]::CreateDirectory($destination) | Out-Null
Copy-Item -LiteralPath $Source -Destination (Join-Path $destination 'autisense_source.jpeg')
$sourceImage=[Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Source))
try {
  if($sourceImage.Width -ne 1024 -or $sourceImage.Height -ne 1024){throw 'Crop coordinates require the supplied 1024x1024 source.'}
  $full=$sourceImage.Clone([Drawing.Rectangle]::new(215,165,590,600),[Drawing.Imaging.PixelFormat]::Format24bppRgb)
  $mark=$sourceImage.Clone([Drawing.Rectangle]::new(225,175,575,415),[Drawing.Imaging.PixelFormat]::Format24bppRgb)
  try {
    $full.Save((Join-Path $destination 'autisense_logo_full.png'),[Drawing.Imaging.ImageFormat]::Png)
    $mark.Save((Join-Path $destination 'autisense_mark.png'),[Drawing.Imaging.ImageFormat]::Png)
    foreach($spec in @(@('autisense_icon.png',1024,780,$mark),@('autisense_adaptive.png',1024,600,$mark),@('autisense_splash.png',1152,600,$full))){
      $canvas=[Drawing.Bitmap]::new($spec[1],$spec[1],[Drawing.Imaging.PixelFormat]::Format24bppRgb)
      $graphics=[Drawing.Graphics]::FromImage($canvas)
      try {
        $graphics.Clear([Drawing.Color]::FromArgb(247,247,247))
        $graphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $art=$spec[3];$width=[int]$spec[2];$height=[int]($width*$art.Height/$art.Width)
        $graphics.DrawImage($art,[int](($spec[1]-$width)/2),[int](($spec[1]-$height)/2),$width,$height)
        $canvas.Save((Join-Path $destination $spec[0]),[Drawing.Imaging.ImageFormat]::Png)
      } finally {$graphics.Dispose();$canvas.Dispose()}
    }
  } finally {$full.Dispose();$mark.Dispose()}
} finally {$sourceImage.Dispose()}
