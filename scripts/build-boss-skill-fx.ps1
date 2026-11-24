$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$assetRoot=Join-Path $PSScriptRoot '../art/effects/boss-skills-v1'
$source=[Drawing.Image]::FromFile((Join-Path $assetRoot 'source.png'))
$atlas=[Drawing.Bitmap]::new(1024,768)
$graphics=[Drawing.Graphics]::FromImage($atlas)
try {
 $graphics.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
 for($row=0;$row -lt 3;$row++){for($col=0;$col -lt 8;$col++){
  $sw=$source.Width/8;$sh=$source.Height/3;$scale=[Math]::Min(116/$sw,116/$sh)
  $tw=[int]($sw*$scale);$th=[int]($sh*$scale)
  $rect=[Drawing.Rectangle]::new(($col*128+(128-$tw)/2),($row*128+(128-$th)/2),$tw,$th)
  $graphics.DrawImage($source,$rect,($col*$sw),($row*$sh),$sw,$sh,[Drawing.GraphicsUnit]::Pixel)
 }}
 $graphics.Dispose()
 for($y=0;$y -lt 384;$y++){for($x=0;$x -lt 1024;$x++){
  $dx=($x%128-63.5)/58;$dy=($y%128-63.5)/52;$radius=[Math]::Sqrt($dx*$dx+$dy*$dy)
  
  $pixel=$atlas.GetPixel($x,$y);$weight=[Math]::Clamp((1-$radius)/.24,0,1);$weight=$weight*$weight*(3-2*$weight);$light=[Math]::Max($pixel.R,[Math]::Max($pixel.G,$pixel.B))/255;$weight=$weight*$light*$light
  $atlas.SetPixel($x,$y,[Drawing.Color]::FromArgb([int][Math]::Round($pixel.A*$weight),$pixel.R,$pixel.G,$pixel.B))
 }}
 $atlas.Save((Join-Path $assetRoot 'atlas.png'),[Drawing.Imaging.ImageFormat]::Png)
} finally {$graphics.Dispose();$atlas.Dispose();$source.Dispose()}
