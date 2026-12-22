"""Single-line inputs with clean background and a blank gap between digits."""
from PIL import Image,ImageOps
def split(path):
 src=Image.open(path).convert('RGBA')
 bg=Image.new('RGBA',src.size,'white')
 bg.alpha_composite(src)
 gray=bg.convert('L')
 if gray.getpixel((0,0))>127: gray=ImageOps.invert(gray)
 mask=gray.point(lambda v:255 if v>50 else 0)
 columns=mask.getprojection()[0]
 start=None
 result=[]
 for x,ink in enumerate(list(columns)+[0]):
  if ink and start is None: start=x
  if not ink and start is not None:
   part=gray.crop((start,0,x,gray.height))
   part=part.crop(mask.crop((start,0,x,gray.height)).getbbox())
   part=part.resize(tuple(max(1,round(20*s/max(part.size))) for s in part.size),Image.Resampling.LANCZOS)
   frame=Image.new('L',(32,32))
   frame.paste(part,((32-part.width)//2,(32-part.height)//2))
   result.append(frame.tobytes())
   start=None
 if not result: raise ValueError('No foreground digits')
 return result
