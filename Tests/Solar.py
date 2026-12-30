"""Draw the app's original all-caps Solar display face. Optional rebuild with fontTools."""
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString

paths = {
'A':(102,'M0 100 L22 0 H81 L102 100 H62 L59 76 L37 70 L33 100Z M42 52 L55 56 L48 14Z'),
'B':(97,'M2 0 H59 C83 0 96 9 96 24 Q96 41 73 46 C91 49 97 58 97 72 Q97 100 59 100 H2Z M42 17 V40 Q57 40 57 28 Q57 17 42 17Z M42 56 V84 Q59 84 59 70 Q59 56 42 56Z'),
'C':(91,'M89 7 L83 31 C63 21 43 23 43 50 C43 75 60 81 86 66 L91 93 Q76 102 53 102 Q0 102 0 51 Q0 -2 55 -2 Q75 -2 89 7Z'),
'D':(101,'M2 0 H49 Q101 0 101 50 Q101 100 52 100 H2Z M44 18 V82 C56 82 59 70 59 50 C59 30 56 18 44 18Z'),
'E':(87,'M2 0 H87 L83 23 L43 21 V38 L75 36 L72 59 H43 V77 L86 73 L82 100 H2Z'),
'F':(85,'M2 0 H85 L81 24 L44 20 V41 L77 39 L74 61 H44 V100 H2Z'),
'G':(102,'M98 6 L91 30 C59 17 43 28 43 52 C43 74 49 83 61 82 V62 L51 64 L53 44 H100 V95 Q82 102 51 102 Q0 102 0 52 Q0 -2 58 -2 Q84 -2 98 6Z'),
'H':(105,'M2 0 H44 V37 L61 35 V0 H103 V100 H61 V57 L44 60 V100 H2Z'),
'I':(46,'M2 0 H44 V100 H2Z'),
'J':(76,'M30 0 H74 V64 Q74 102 33 102 Q12 102 0 95 L3 71 Q30 84 30 61Z'),
'K':(107,'M2 0 H44 V41 L65 0 H104 L77 44 L107 100 H61 L44 58 V100 H2Z'),
'L':(83,'M2 0 H44 V77 L83 73 L79 100 H2Z'),
'M':(127,'M1 100 L4 0 H53 L66 48 L76 0 H124 L126 100 H88 L87 46 L75 100 H47 L32 46 L33 100Z'),
'N':(103,'M2 100 V0 H44 L70 50 L68 0 H101 V100 H61 L33 46 L35 100Z'),
'O':(107,'M53 -2 C89 -2 107 16 107 50 Q107 102 53 102 Q0 102 0 50 Q0 -2 53 -2Z M53 17 C40 17 39 83 53 83 C68 83 67 17 53 17Z'),
'P':(98,'M2 0 H59 Q98 0 98 31 Q98 62 45 61 V100 H2Z M44 16 V46 Q58 46 58 31 Q58 16 44 16Z'),
'Q':(108,'M53 -2 Q107 -2 107 49 Q107 79 89 90 L108 98 L91 114 L61 101 Q0 106 0 50 Q0 -2 53 -2Z M53 17 C40 17 39 83 53 83 C68 83 67 17 53 17Z'),
'R':(101,'M2 0 H61 C84 0 99 10 99 30 Q99 51 80 57 L101 100 H57 L44 62 V100 H2Z M44 16 V46 Q60 46 60 31 Q60 16 44 16Z'),
'S':(88,'M86 5 L79 28 C67 19 42 17 42 26 C42 35 88 31 88 66 C88 92 66 102 36 102 Q11 102 0 94 L7 69 C22 79 48 81 48 72 C48 62 2 68 2 32 C2 7 24 -2 51 -2 Q72 -2 86 5Z'),
'T':(91,'M5 0 H91 L87 23 L67 20 V100 H24 V20 L0 24Z'),
'U':(105,'M2 0 H45 V66 Q45 79 53 79 Q61 79 61 66 V0 H103 V61 Q103 102 52 102 Q2 102 2 61Z'),
'V':(104,'M0 0 H45 L54 68 L65 0 H104 L80 100 H23Z'),
'W':(143,'M0 0 H40 L47 60 L54 0 H91 L99 60 L106 0 H143 L125 100 H82 L71 48 L63 100 H19Z'),
'X':(105,'M0 0 H46 L55 27 L68 0 H103 L77 46 L105 100 H58 L47 71 L35 100 H0 L27 52Z'),
'Y':(103,'M0 0 H48 L59 37 L73 0 H103 L74 58 V100 H31 V57Z'),
'Z':(92,'M5 0 H91 V21 L47 79 L92 74 L88 100 H0 V78 L42 20 L1 25Z'),
'zero':(93,'M46 -2 Q93 -2 93 50 Q93 102 46 102 Q0 102 0 50 Q0 -2 46 -2Z M47 17 C34 17 34 83 47 83 C60 83 60 17 47 17Z'),
'one':(64,'M0 16 L28 0 H62 V100 H20 V33 L4 41Z'),
'two':(86,'M0 7 Q18 -2 44 -2 Q85 -2 85 29 Q85 53 43 77 L86 73 L82 100 H2 V77 Q45 45 45 31 Q45 15 6 33Z'),
'three':(87,'M1 5 Q19 -2 41 -2 Q84 -2 84 24 Q84 42 63 47 Q87 51 87 72 Q87 102 39 102 Q15 102 0 96 L5 73 C25 83 46 82 46 70 Q46 58 17 61 L20 39 Q45 40 45 30 Q45 17 7 29Z'),
'four':(94,'M0 56 L30 0 H83 V57 H94 L91 79 H83 V100 H44 V79 H0Z M26 57 H44 V20Z'),
'five':(85,'M6 0 H84 L80 24 H32 L31 36 C62 29 85 40 85 67 Q85 102 38 102 Q9 102 0 95 L5 73 Q44 86 44 69 Q44 55 2 61Z'),
'six':(91,'M83 4 L78 25 Q42 15 41 39 Q91 27 91 66 Q91 102 46 102 Q0 102 0 56 Q0 -18 83 4Z M45 53 C34 53 36 85 46 85 C56 85 57 53 45 53Z'),
'seven':(89,'M5 0 H89 V21 L53 100 H7 L49 23 L0 27Z'),
'eight':(91,'M45 -2 C96 -2 99 33 74 47 C103 60 98 102 45 102 C-8 102 -11 60 17 48 C-9 35 -4 -2 45 -2Z M45 14 C36 14 36 39 45 39 C55 39 55 14 45 14Z M45 57 C35 57 35 86 45 86 C56 86 56 57 45 57Z'),
'nine':(91,'M7 96 L13 75 Q49 85 50 61 Q0 73 0 34 Q0 -2 45 -2 Q91 -2 91 44 Q91 118 7 96Z M46 47 C57 47 55 15 45 15 C35 15 34 47 46 47Z'),
'period':(35,'M2 70 H33 V100 H2Z'),
'comma':(36,'M2 70 H34 L19 118 H1 L8 100 H2Z'),
'quotesingle':(27,'M2 0 H26 L16 35 H2Z'),
'exclam':(44,'M1 0 H43 L36 65 H8Z M6 72 H38 V100 H6Z'),
'question':(80,'M2 5 Q77 -18 78 25 Q79 47 51 56 V65 H21 V42 Q41 39 41 29 Q41 16 6 29Z M18 72 H52 V100 H18Z'),
'hyphen':(46,'M3 43 H44 L41 66 H0Z'),
'space':(32,''), '.notdef':(60,'M2 0 H58 V100 H2Z M10 8 V92 H50 V8Z')
}
font=FontBuilder(1200,isTTF=True)
glyphs={}
metrics={}
for name,(w,d) in paths.items():
 pen=TTGlyphPen(None)
 if d: parse_path(d,TransformPen(Cu2QuPen(pen,1.1),(10,0,0,-10,18,1000)))
 glyphs[name]=pen.glyph()
 glyphs[name].recalcBounds(None)
 metrics[name]=(w*10+36, glyphs[name].xMin)
font.setupGlyphOrder(['.notdef']+[g for g in glyphs if g!='.notdef'])
mapping={ord(ch):ch.upper() for ch in 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'}
mapping.update({48+i:k for i,k in enumerate('zero one two three four five six seven eight nine'.split())})
mapping.update({ord(ch):g for ch,g in zip(" .,'!?-’‘","space period comma quotesingle exclam question hyphen quotesingle quotesingle".split())})
font.setupCharacterMap(mapping)
font.setupGlyf(glyphs)
font.setupHorizontalMetrics(metrics)
font.setupHorizontalHeader(ascent=1060,descent=-210)
font.setupNameTable(dict(familyName='Canvas Solar',styleName='Black',uniqueFontIdentifier='LyricCanvas-Solar-1.0',fullName='Canvas Solar Black',psName='CanvasSolar-Black',version='Version 1.0'))
font.setupOS2(sTypoAscender=1060,sTypoDescender=-210,usWinAscent=1060,usWinDescent=210,usWeightClass=900,sCapHeight=1000,sxHeight=1000)
font.setupPost()
addOpenTypeFeaturesFromString(font.font,"""feature kern {
 pos T A -180; pos A T -115; pos Y A -95; pos A Y -125; pos A V -90; pos V A -85;
 pos S T -48; pos O Y -75; pos T O -35; pos R O -34; pos L Y -110; pos L T -100;
 pos A W -64; pos W A -65; pos A R -10; pos T S -22; pos Y O -52;
} kern;""")
font.save('Resources/Fonts/CanvasSolar-Black.ttf')

