"""Original dry marker lettering for Lyric Canvas. Run from project root."""
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from math import hypot
from random import Random
from unicodedata import normalize
rand=Random(701)
paths={
'A':'4,94 68,7 143,96/7,90 60,15 70,8 126,80',
'B':'10,7 9,96/3,12 30,5 60,9 69,20 64,31 20,49 58,46 76,58 76,73 57,87 7,95',
'C':'81,15 62,6 35,9 12,25 6,56 11,79 36,95 62,91 83,75',
'D':'9,8 8,98/4,9 32,7 64,20 81,41 78,61 56,81 8,96',
'E':'9,8 7,95/2,12 74,5/8,53 57,48/5,95 79,89',
'F':'9,8 6,97/2,11 79,6/9,51 58,46',
'G':'82,17 62,7 30,10 8,37 6,66 22,89 49,94 79,74 80,51 48,55/79,52 83,94',
'H':'9,6 7,98/80,8 82,93/6,54 83,47',
'I':'5,16 81,6/44,12 42,90/3,91 72,88/22,90 64,94',
'J':'9,14 82,6/65,11 64,74 49,93 26,94 6,75',
'K':'10,8 8,96/76,4 11,57/31,41 84,95',
'L':'11,5 7,95 75,90',
'M':'6,95 10,9 54,54 104,11 106,90/8,13 57,48 109,9/47,46 61,59',
'N':'7,95 10,8 87,94 85,5',
'O':'51,7 25,13 8,36 5,65 21,88 48,96 76,84 89,53 84,26 60,8 37,7',
'P':'19,6 15,101/5,19 34,8 55,8 81,19 84,26 18,60/13,4 38,3 61,10 65,19/19,17 17,85',
'Q':'48,6 17,18 6,48 12,75 34,94 68,88 88,60 83,29 62,7 41,7/48,62 94,100',
'R':'11,10 14,97/4,12 58,6 82,13 16,49 43,55 76,96/10,16 7,78/12,16 39,28 63,13/38,56 65,79',
'S':'75,15 57,6 28,9 7,26 12,39 68,57 79,70 65,88 31,95 6,84',
'T':'4,15 95,6/51,11 47,96',
'U':'9,8 6,66 16,89 44,94 74,81 83,56 83,6',
'V':'5,8 46,96 100,5',
'W':'5,7 28,96 70,28 103,93 132,5',
'X':'6,7 88,96/86,5 4,94',
'Y':'6,7 47,51 94,5/47,51 44,96',
'Z':'5,14 84,7 7,94 89,89',
'0':'39,6 13,21 5,65 17,91 44,96 69,73 75,34 64,10 38,6/13,84 66,18',
'1':'3,26 33,7 30,95','2':'5,28 21,10 55,6 70,21 62,44 7,94 77,91',
'3':'8,13 66,7 27,48 59,46 74,66 61,88 29,95 6,83','4':'52,8 5,68 80,64/58,7 56,95',
'5':'76,6 14,12 10,48 52,46 74,60 69,83 44,95 5,91','6':'61,6 23,28 7,61 15,87 41,95 70,77 65,53 36,47 13,60',
'7':'4,14 75,6 23,96','8':'49,6 12,14 8,34 65,68 66,85 36,96 6,87 10,66 65,28 62,12 46,6',
'9':'61,44 29,53 6,38 12,15 41,6 68,14 60,94',
'.':'9,85 10,94',',':'16,85 5,109',"'":'13,4 6,28','!':'12,6 8,64/8,87 8,95',
'?':'4,25 26,8 56,10 65,27 33,55 32,65/32,87 32,94','-':'3,53 47,48',' ':''
}
def stroke(pen,a,b,width):
 x,y=a;dx=b[0]-x;dy=b[1]-y;d=hypot(dx,dy)
 def point(t,u):return (round(10*(x+t*dx-u*dy/d)+40),round(960-10*(y+t*dy+u*dx/d)))
 n=max(4,int(d/3))
 outline=[point(-2/d,0)]
 for i in range(n+1):
  t=i/n;outline.append(point(t,width*(1.17-.42*t)+rand.uniform(-.9,.8)))
 outline.append(point(1+3/d,0))
 for i in range(n,-1,-1):
  t=i/n;outline.append(point(t,-width*(1.05-.5*t)+rand.uniform(-.9,.7)))
 # Consistent contour winding keeps the overlapping marker strokes solid.
 pen.moveTo(outline[0])
 for pt in outline[1:]: pen.lineTo(pt)
 pen.closePath()
font=FontBuilder(1200,isTTF=True);glyphs={};metrics={};mapping={}
for ch,path in paths.items():
 pen=TTGlyphPen(None)
 for j,line in enumerate(path.split('/')) if path else []:
  pts=[tuple(map(int,s.split(','))) for s in line.split()]
  for a,b in zip(pts,pts[1:]):
   stroke(pen,a,b,rand.uniform(4.7,6.6) if j<2 else 2.4)
 name='uni%04X'%ord(ch)
 mapping[ord(ch)]=name;g=pen.glyph();g.recalcBounds(None);glyphs[name]=g
 metrics[name]=(g.xMax+72 if path else 410,g.xMin)
for i in range(256):
 c=normalize('NFD',chr(i))[0].upper()
 if len(c)==1 and c in paths:mapping[i]=mapping[ord(c)]
for c in '‘’':mapping[ord(c)]=mapping[39]
glyphs['.notdef']=TTGlyphPen(None).glyph();metrics['.notdef']=(500,0)
font.setupGlyphOrder(['.notdef']+list(mapping[i] for i in map(ord,paths)))
font.setupCharacterMap(mapping);font.setupGlyf(glyphs);font.setupHorizontalMetrics(metrics)
font.setupHorizontalHeader(ascent=1060,descent=-210)
font.setupNameTable(dict(familyName='Canvas Flint',styleName='Regular',uniqueFontIdentifier='LyricCanvas-Flint-1',fullName='Canvas Flint',psName='CanvasFlint-Regular',version='Version 1.0'))
font.setupOS2(sTypoAscender=1060,sTypoDescender=-210,usWinAscent=1060,usWinDescent=210,sCapHeight=910,sxHeight=910)
font.setupPost();font.save('Resources/Fonts/CanvasFlint-Regular.ttf')
