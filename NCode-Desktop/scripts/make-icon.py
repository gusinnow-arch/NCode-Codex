"""Rebuild NCode.png and multi-resolution NCode.icns from the original SVG. Not required to build the app."""
from pathlib import Path
import io, struct, subprocess, shutil
from PIL import Image
root=Path(__file__).resolve().parents[1]/"Resources"
if shutil.which("rsvg-convert"):
    png=subprocess.check_output(["rsvg-convert","-w","1024","-h","1024",str(root/"NCode.svg")])
elif shutil.which("inkscape"):
    png=subprocess.check_output(["inkscape", str(root/"NCode.svg"), "--export-type=png", "--export-filename=-"])
else:
    import cairosvg
    png=cairosvg.svg2png(url=str(root/"NCode.svg"),output_width=1024,output_height=1024)
im=Image.open(io.BytesIO(png)).convert("RGBA")
im.save(root/"NCode.png",optimize=True)
parts=[]
for key,n in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),("ic09",512),("ic10",1024),("ic11",32),("ic12",64),("ic13",256),("ic14",512)]:
    f=io.BytesIO()
    im.resize((n,n),Image.Resampling.LANCZOS).save(f,"PNG",optimize=True)
    b=f.getvalue();parts.append(key.encode()+struct.pack(">I",len(b)+8)+b)
body=b"".join(parts)
(root/"NCode.icns").write_bytes(b"icns"+struct.pack(">I",len(body)+8)+body)
