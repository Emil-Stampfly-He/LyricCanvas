"""Original fine display capitals, for the compact cinematic red title setting."""
from Solar import FontBuilder, TTGlyphPen, Cu2QuPen, TransformPen, parse_path, addOpenTypeFeaturesFromString
import string
def stem(x=0):
    return f'M{x} 0h22v1.8q-7 0 -7 4v88q0 4 7 4v2.2h-22v-2.2q7 0 7 -4v-88q0 -4 -7 -4Z '
def cross(x,y,w):
    return f'M{x} {y}h{w}v3h-{w}Z '
def arm(x,y,w):
    return f'M{x} {y}h{w-7}q5 0 7 -5v13q-2 -5 -7 -5h-{w-7}Z '
def top(w):
    return f'M10 0H{w-6}l5 -3l5 15q-7 -9 -19 -9H10Z '
def bottom(w):
    return f'M10 97H{w-15}q12 0 19 -9l-5 15l-5 -3H10Z '
def ring():
    return 'M48 -2C113 -2 111 102 47 102C-14 102 -16 -2 48 -2Z M45 1C-8 1 0 99 51 99C104 99 96 1 45 1Z '
bowl='M12 0H33C75 0 76 41 33 41H12V38H30C64 38 64 3 30 3H12Z '
shapes={
'A':(85,'M24 0H66V2Q51 2 54 9L82 90Q85 98 93 98V100H66V98Q76 98 73 90L57 45H24L6 92Q4 98 14 98V100H-9V98Q0 98 2 91L34 8Q36 2 24 2Z M41 3L25 42H56L43 3Z'),
'B':(70,stem()+bowl+'M12 38H32C82 38 81 100 31 100H12V97H29C67 97 68 41 29 41H12Z'),
'C':(88,'M84 0V23C78 8 66 1 47 1C-4 1 -1 99 51 99Q74 99 88 75L84 93Q66 102 48 102C-14 102 -17 -2 49 -2Q63 -2 76 4Q82 6 84 0Z'),
'D':(91,stem()+'M13 0H37C109 0 109 100 37 100H13V97H36C96 97 96 3 36 3H13Z'),
'E':(58,stem()+top(54)+arm(13,37,38)+bottom(56)),
'F':(57,stem()+top(54)+arm(13,37,38)),
'G':(92,'M84 0V23C78 8 66 1 47 1C-4 1 -2 99 51 99Q72 99 76 88V58Q76 53 66 53V51H92V53Q84 53 84 58V92Q66 102 48 102C-14 102 -17 -2 49 -2Q63 -2 76 4Q82 6 84 0Z'),
'H':(82,stem()+stem(60)+cross(12,37,59)),
'I':(22,stem()),
'J':(43,'M20 0H42V2Q35 2 35 6V70Q35 103 0 101V98Q27 98 27 72V6Q27 2 20 2Z'),
'K':(79,stem()+'M13 45L58 8Q65 2 55 2V0H79V2Q72 2 62 9L27 39L74 94Q78 98 83 98V100H60V98Q68 98 63 93L21 44L13 50Z'),
'L':(57,stem()+bottom(55)),
'M':(110,stem(88)+'M0 0H16L57 85L95 0H99L55 102L13 13V92Q13 98 22 98V100H0V98Q9 98 9 92V7Q9 2 0 2Z'),
'N':(88,'M0 0H15L74 84V9Q74 2 65 2V0H87V2Q78 2 78 9V102L12 10V91Q12 98 21 98V100H0V98Q8 98 8 91V7Q8 2 0 2Z'),
'O':(96,ring()),
'P':(66,stem()+bowl),
'Q':(96,ring()+'M51 88C79 82 74 120 110 111Q90 125 70 103Q59 90 51 91Z'),
'R':(79,stem()+bowl+'M12 39H25L73 92Q79 98 85 98V100H61V98Q68 98 63 93Z'),
'S':(62,'M56 0V23C47 -10 0 -3 9 23C15 39 62 50 62 74C62 101 30 109 7 95L1 101V75C10 105 56 108 55 80C54 57 1 48 1 23C1 0 26 -8 49 5Z'),
'T':(68,stem(23)+'M-4 -3L1 0H67L72 -3L77 13Q71 3 58 3H10Q-3 3 -9 13Z'),
'U':(84,'M0 0H22V2Q15 2 15 7V67C15 109 72 107 72 67V9Q72 2 63 2V0H84V2Q76 2 76 9V68C76 114 7 114 7 67V7Q7 2 0 2Z'),
'V':(85,'M-6 0H21V2Q10 2 13 10L45 88L76 10Q79 2 68 2V0H91V2Q83 2 80 10L43 103L4 10Q1 2 -6 2Z'),
'W':(125,'M-6 0H20V2Q11 2 14 10L42 88L62 38L51 8Q48 2 42 2V0H68V2Q57 2 60 9L88 88L116 10Q119 2 109 2V0H131V2Q123 2 120 10L86 104L64 44L40 104L5 10Q2 2 -6 2Z'),
'X':(80,'M0 0H24V2Q15 2 20 10L42 43L65 10Q70 2 60 2V0H80V2Q74 2 69 10L44 46L75 92Q80 98 85 98V100H60V98Q68 98 63 91L38 53L12 91Q7 98 16 98V100H-5V98Q1 98 8 91L36 50L9 9Q5 2 0 2Z'),
'Y':(76,'M-5 0H22V2Q12 2 16 9L41 49L66 10Q71 2 60 2V0H81V2Q75 2 70 10L43 53V92Q43 98 51 98V100H27V98Q35 98 35 92V54L6 9Q2 2 -5 2Z'),
'Z':(70,'M3 -2L8 0H71L10 97H51Q64 97 72 85L66 102L61 100H-1L60 3H17Q4 3 -2 14Z'),
'space':(29,''),'.notdef':(50,'M0 0H2V100H0Z')}
font=FontBuilder(1250,isTTF=True)
glyphs={}; metrics={}
for key,(advance,path) in shapes.items():
    pen=TTGlyphPen(None)
    if path:parse_path(path,TransformPen(Cu2QuPen(pen,1.1),(10,0,0,-10,12,1000)))
    glyphs[key]=pen.glyph()
    glyphs[key].recalcBounds(None)
    metrics[key]=(advance*10+18,glyphs[key].xMin)
font.setupGlyphOrder(['.notdef']+[x for x in glyphs if x!='.notdef'])
font.setupCharacterMap({ord(c):c.upper() for c in string.ascii_letters}|{32:'space'})
font.setupGlyf(glyphs)
font.setupHorizontalMetrics(metrics)
font.setupHorizontalHeader(ascent=1080,descent=-195)
font.setupNameTable(dict(familyName='Canvas Vesper',styleName='Regular',uniqueFontIdentifier='LyricCanvas-Vesper-1.0',fullName='Canvas Vesper',psName='CanvasVesper-Regular',version='Version 1.0'))
font.setupOS2(sTypoAscender=1080,sTypoDescender=-195,usWinAscent=1080,usWinDescent=195,usWeightClass=350,sCapHeight=1000,sxHeight=1000)
font.setupPost()
addOpenTypeFeaturesFromString(font.font,"""feature kern {
pos A F -65; pos F T -26; pos T E -30; pos R S -32; pos R O -38; pos A T -145; pos T A -145;
pos T O -42; pos A V -100; pos V A -100; pos L Y -100; pos L T -75; pos W A -100;
} kern;""")
font.save('Resources/Fonts/CanvasVesper-Regular.ttf')

