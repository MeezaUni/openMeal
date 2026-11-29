"""Generate original openMeal icon geometry. Pillow is a development-only dependency."""
from pathlib import Path
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SCALE = 3
image = Image.new("RGB", (1024 * SCALE, 1024 * SCALE), "#32634F")
draw = ImageDraw.Draw(image)
def box(values): return tuple(int(v * SCALE) for v in values)
def line(points, width=24):
    draw.line([box(p) for p in points], fill="#F7F6F0", width=width*SCALE, joint="curve")
    radius=width*SCALE//2
    for x,y in [box(points[0]),box(points[-1])]: draw.ellipse((x-radius,y-radius,x+radius,y+radius), fill="#F7F6F0")

# A plate with familiar kitchen utensils. No borrowed icon artwork or licensed food photo.
draw.ellipse(box((312,266,744,698)), outline="#F7F6F0", width=25*SCALE)
draw.ellipse(box((358,312,698,652)), outline="#C6D5C8", width=7*SCALE)
line([(190,260),(190,438),(238,470),(286,438),(286,260)], 21)
line([(238,260),(238,464)], 21)
line([(238,466),(238,748)], 26)
line([(813,265),(813,748)], 27)
draw.polygon([box(p) for p in [(808,250),(764,302),(764,500),(813,500)]], fill="#F7F6F0")
# Small leaf inside the plate signals ingredients without ornamental gradients or text.
draw.ellipse(box((462,391,585,533)), fill="#DDE6D9")
draw.ellipse(box((536,442,627,551)), fill="#A8C3A7")
line([(469,559),(578,430)], 10)

catalog=ROOT/'openMeal/Resources/Assets.xcassets'
icon=catalog/'AppIcon.appiconset'
icon.mkdir(parents=True,exist_ok=True)
image.resize((1024,1024),Image.Resampling.LANCZOS).save(icon/'AppIcon.png',optimize=True)
(catalog/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}},indent=2)+'\n',encoding='utf-8',newline='\n')
(icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}},indent=2)+'\n',encoding='utf-8',newline='\n')
print('Generated original RGB 1024px app icon.')
