# ============================================================================
#  data.s - constants, tables, zero-initialised storage, icon resource
# ============================================================================
text_end:
.section .rdata,"dr"
 .p2align 4
absmask: .quad 0x7FFFFFFFFFFFFFFF,0x7FFFFFFFFFFFFFFF
identity: .double 1,0,0,1,0,0
defbox: .double 0,0,612,792
c1: .double 1
c4: .double 4
c6: .double 6
c96: .double 96
c100: .double 100
c255: .double 255
c600: .double 600
c900: .double 900
c1000: .double 1000
c10000: .double 10000
c3m: .double 3000000
c4e4: .double 40000
cbig: .double 1e300
ceps: .double 0.0001
c0001: .double 0.001
c006: .double 0.06
c018: .double 0.18
c025: .double 0.25
c035: .double 0.35
chalf: .double 0.5
c06: .double 0.6
c075: .double 0.75
c099: .double 0.99
c12: .double 0.75
c125: .double 1.25
c16: .double 1.6
casc: .double 0.88
cdesc: .double -0.24
cm180: .double -180
clead: .double 1.35
zmin: .double 0.1
zmax: .double 16
zopen: .double 1
c_ovcell: .double 150
c_slant: .double 0.2126   # tan 12 degrees
c012: .double 0.12
c_ul: .double 0.065
pow10:
 .double 1e0,1e1,1e2,1e3,1e4,1e5,1e6,1e7,1e8,1e9,1e10,1e11,1e12,1e13,1e14,1e15,1e16,1e17,1e18
hexdig: .ascii "0123456789ABCDEF"

# inflate tables
lenbase: .short 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258
lenext: .byte 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0
dstbase: .short 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577
dstext: .byte 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13
clorder: .byte 16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15

# PDF names
 .irp k,Length,Filter,DecodeParms,Predictor,FlateDecode,Fl,LZWDecode,LZW,RunLengthDecode,RL,ASCII85Decode,A85,ASCIIHexDecode,AHx,EarlyChange,Colors,BitsPerComponent,Columns,Root,Encrypt,Type,ObjStm,XRef,N,First,Pages,Kids,Count,Contents,Font,XObject,Subtype,Form,Image,Resources,Matrix,BaseFont,Type0,Type3,Encoding,BaseEncoding,MacRomanEncoding,Differences,Widths,FirstChar,FontMatrix,DescendantFonts,DW,W,ToUnicode,Size,stream,beginbfchar,beginbfrange
 DK \k
 .endr
 .p2align 4
attrkeys:                  # 16 bytes each, same order as pg_attr
 .asciz "Resources"
 .p2align 4
 .asciz "MediaBox"
 .p2align 4
 .asciz "CropBox"
 .p2align 4
 .asciz "Rotate"
 .p2align 4
# key lists for dict_copy
sk_none: .byte 0
sk_font: .asciz "Font"
 .byte 0
sk_extg: .asciz "ExtGState"
 .byte 0
sk_inkgs: .asciz "InkGS"
sk_inkmask: .asciz "InkMask"
 .byte 0
sk_contents: .asciz "Contents"
 .byte 0
sk_contres: .ascii "Contents\0Resources\0\0"
sk_page: .ascii "Parent\0Resources\0MediaBox\0CropBox\0Rotate\0\0"
sk_import: .ascii "Parent\0Resources\0MediaBox\0CropBox\0Rotate\0StructParents\0\0"
sk_pages: .ascii "Count\0Kids\0Parent\0\0"
sk_length: .ascii "Length\0\0"
s_null: .asciz "null"
sk_stream: .ascii "Length\0Filter\0DecodeParms\0\0"
sk_streamres: .ascii "Length\0Filter\0DecodeParms\0Resources\0\0"
sk_trailer: .ascii "Type\0Size\0W\0Index\0Filter\0DecodeParms\0Length\0Prev\0XRefStm\0\0"

# glyph names; 0x01 + word sets the running code
gnames:
 .ascii "space exclam quotedbl numbersign dollar percent ampersand quotesingle parenleft parenright asterisk plus comma hyphen period slash zero one two three four five six seven eight nine colon semicolon less equal greater question at "
 .byte 1
 .short 0x5B
 .ascii "bracketleft backslash bracketright asciicircum underscore grave "
 .byte 1
 .short 0x7B
 .ascii "braceleft bar braceright asciitilde "
 .byte 1
 .short 0xA1
 .ascii "exclamdown cent sterling currency yen brokenbar section dieresis copyright ordfeminine guillemotleft logicalnot softhyphen registered macron degree plusminus twosuperior threesuperior acute mu paragraph periodcentered cedilla onesuperior ordmasculine guillemotright onequarter onehalf threequarters questiondown "
 .ascii "Agrave Aacute Acircumflex Atilde Adieresis Aring AE Ccedilla Egrave Eacute Ecircumflex Edieresis Igrave Iacute Icircumflex Idieresis Eth Ntilde Ograve Oacute Ocircumflex Otilde Odieresis multiply Oslash Ugrave Uacute Ucircumflex Udieresis Yacute Thorn germandbls "
 .ascii "agrave aacute acircumflex atilde adieresis aring ae ccedilla egrave eacute ecircumflex edieresis igrave iacute icircumflex idieresis eth ntilde ograve oacute ocircumflex otilde odieresis divide oslash ugrave uacute ucircumflex udieresis yacute thorn ydieresis "
 .byte 1
 .short 0x2013
 .ascii "endash emdash "
 .byte 1
 .short 0x2018
 .ascii "quoteleft quoteright quotesinglbase "
 .byte 1
 .short 0x201C
 .ascii "quotedblleft quotedblright quotedblbase "
 .byte 1
 .short 0x2020
 .ascii "dagger daggerdbl bullet "
 .byte 1
 .short 0x2026
 .ascii "ellipsis "
 .byte 1
 .short 0x2212
 .ascii "minus "
 .byte 1
 .short 0x20AC
 .ascii "Euro "
 .byte 1
 .short 0x2122
 .ascii "trademark "
 .byte 1
 .short 0xFB00
 .ascii "ff fi fl ffi ffl "
 .byte 0
ligs: .ascii "ff\0\0fi\0\0fl\0\0ffi\0ffl\0"
 .p2align 3
ligcodes:
 .quad 0x00660066,0xFB00,0x00660069,0xFB01,0x0066006C,0xFB02,0x006600660069,0xFB03,0x00660066006C,0xFB04

# subset font tables in directory order: cvt fpgm glyf head hhea hmtx loca maxp prep
fb_tags: .ascii "cvt fpgmglyfheadhheahmtxlocamaxpprep"

# WinRT / COM ids
 .p2align 4
iids_handler:
 GUID IID_IUnknown,0,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_IAgileObject,0x94EA2B94,0xE9CC,0x49E0,0xC0,0xFF,0xEE,0x64,0xCA,0x8F,0x5B,0x90
 # AsyncOperationCompletedHandler<PdfDocument>, AsyncActionCompletedHandler
 GUID IID_HandlerDoc,0x8D4950B3,0x629D,0x5D7D,0x84,0xCC,0x04,0xC0,0xDC,0xF7,0x94,0x2B
 GUID IID_HandlerAct,0xA4ED5C81,0x76C9,0x40BD,0x8B,0xE6,0xB1,0xD9,0x0F,0xB2,0x0A,0xE7
iids_stream:
 GUID IID_IUnknown2,0,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_IStream,0x0000000C,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_ISequentialStream,0x0C733A30,0x2A1C,0x11CE,0xAD,0xE5,0x00,0xAA,0x00,0x44,0x77,0x3D
 GUID IID_IAsyncInfo,0x00000036,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_IRandomAccessStream,0x905A0FE1,0xBC53,0x11DF,0x8C,0x49,0x00,0x1E,0x4F,0xC6,0x86,0xDA
 GUID IID_IPdfDocumentStatics,0x433A0B5F,0xC007,0x4788,0x90,0xF2,0x08,0x14,0x3D,0x92,0x25,0x99
 GUID IID_IPdfPageRenderOptions,0x3C98056F,0xB7CF,0x4C29,0x9A,0x04,0x52,0xD9,0x02,0x67,0xF4,0x25
 GUID CLSID_Bmp,0x69BE8BB4,0xD66D,0x47C8,0x86,0x5A,0xED,0x15,0x89,0x43,0x37,0x82

# toolbar: id, width, icon (Segoe MDL2 Assets), 0, label - 32 bytes each
.macro BTN id,w,icon,label
 .p2align 5
 .short \id,\w,\icon,0
 .asciz "\label"
.endm
 .p2align 5
buttons:
 BTN 1,46,0xE8E5,"열기"
 BTN 2,46,0xE74E,"저장"
 BTN 3,62,0xE792,"다른 이름"
 BTN 61,46,0xE8C8,"병합"
 BTN 110,46,0xE749,"인쇄"
 BTN 111,46,0xEDE1,"변환"
 BTN 0,11,0,""
 BTN 60,46,0xE8A0,"페이지"
 BTN 35,54,0xF0E2,"전체보기"
 BTN 0,11,0,""
 BTN 11,46,0xE8D2,"텍스트"
 BTN 12,46,0xE76D,"펜"
 BTN 13,50,0xE7E6,"형광펜"
 BTN 14,46,0xEE56,"도장"
 BTN 15,54,0xED1A,"마스킹"
 BTN 16,46,0xE722,"캡처"
 BTN 0,11,0,""
 BTN 20,54,0xE7A7,"실행취소"
 BTN 21,54,0xE7A6,"다시실행"
 BTN 0,11,0,""
 BTN 30,42,0xE71F,"축소"
 BTN 31,42,0xE8A3,"확대"
 BTN 32,42,0xE9A6,"맞춤"
 BTN 33,62,0xE8AB,"너비 맞춤"
 BTN 120,54,0xE89A,"쪽 보기"
 BTN 126,42,0xE786,"발표"
 BTN 0,11,0,""
 BTN 70,54,0xE896,"업데이트"
 BTN 90,54,0xE774,"언어"
 BTN 0xFFFF,0,0,""
 .p2align 5
# toolbar tips: id, title with its shortcut, what it does
.p2align 1
tips:
 .short 1
 .asciz "열기   Ctrl+O"
 .asciz "PDF 파일을 엽니다. 문서가 열려 있으면 새 탭으로 열고, 여러 파일을 한꺼번에 고를 수 있습니다."
 .short 2
 .asciz "저장   Ctrl+S"
 .asciz "편집한 내용을 지금 파일에 저장합니다."
 .short 3
 .asciz "다른 이름으로 저장   Ctrl+Shift+S"
 .asciz "다른 파일 이름이나 위치에 저장합니다."
 .short 61
 .asciz "병합   Ctrl+M"
 .asciz "여러 PDF의 순서를 정해 하나로 합칩니다."
 .short 60
 .asciz "페이지 패널   F4"
 .asciz "왼쪽 썸네일 패널을 보이거나 숨깁니다. 썸네일을 끌면 쪽 순서가 바뀝니다."
 .short 35
 .asciz "전체보기   G"
 .asciz "모든 쪽을 한눈에 봅니다. 쪽을 누르면 그 쪽으로 갑니다."
 .short 11
 .asciz "텍스트   T"
 .asciz "글자를 누르면 그 줄을 고치고, 빈 곳을 누르면 새 글을 씁니다. 다시 누르거나 Esc를 누르면 도구가 풀립니다."
 .short 12
 .asciz "펜   P"
 .asciz "문서 위에 자유롭게 그립니다. 다시 누르거나 Esc를 누르면 도구가 풀립니다."
 .short 13
 .asciz "형광펜   H"
 .asciz "끌어서 영역을 형광색으로 칠합니다. 다시 누르거나 Esc를 누르면 도구가 풀립니다."
 .short 14
 .asciz "도장   S"
 .asciz "도장·서명 그림을 찍습니다. 누르면 찍히고 끌면 원하는 크기로 찍힙니다. 도장 모드에서 한 번 더 누르면 설정 창이 열립니다."
 .short 15
 .asciz "마스킹   M"
 .asciz "개인정보를 검은 상자로 가립니다. 끌거나, 글줄·그림을 누르세요. 한 번 더 누르면 찾아 가리기와 확정이 있는 창이 열립니다."
 .short 16
 .asciz "캡처   C"
 .asciz "끌어서 고른 곳이나 누른 그림을 이미지로 복사합니다. 한 번 더 누르면 쪽 전체, 화면 캡처, PNG 저장을 고를 수 있습니다."
 .short 40
 .asciz "색 1"
 .asciz "펜·텍스트 색입니다(형광펜은 따로). 고른 색을 한 번 더 누르면 팔레트가 열립니다."
 .short 41
 .asciz "색 2"
 .asciz "펜·텍스트 색입니다(형광펜은 따로). 고른 색을 한 번 더 누르면 팔레트가 열립니다."
 .short 42
 .asciz "색 3"
 .asciz "펜·텍스트 색입니다(형광펜은 따로). 고른 색을 한 번 더 누르면 팔레트가 열립니다."
 .short 43
 .asciz "색 4"
 .asciz "펜·텍스트 색입니다(형광펜은 따로). 고른 색을 한 번 더 누르면 팔레트가 열립니다."
 .short 44
 .asciz "가늘게 · 작게"
 .asciz "펜 굵기와 새 글의 글자 크기를 줄입니다."
 .short 46
 .asciz "굵게 · 크게"
 .asciz "펜 굵기와 새 글의 글자 크기를 키웁니다."
 .short 47
 .asciz "굵게   Ctrl+B"
 .asciz "새로 쓰는 글을 굵게 합니다."
 .short 48
 .asciz "기울임   Ctrl+I"
 .asciz "새로 쓰는 글을 기울입니다."
 .short 49
 .asciz "밑줄   Ctrl+U"
 .asciz "새로 쓰는 글에 밑줄을 긋습니다."
 .short 20
 .asciz "실행 취소   Ctrl+Z"
 .asciz "마지막 편집을 되돌립니다."
 .short 21
 .asciz "다시 실행   Ctrl+Y"
 .asciz "되돌린 편집을 다시 합니다."
 .short 30
 .asciz "축소   Ctrl+-"
 .asciz "작게 봅니다. Ctrl을 누른 채 휠을 돌려도 됩니다."
 .short 31
 .asciz "확대   Ctrl++"
 .asciz "크게 봅니다. Ctrl을 누른 채 휠을 돌려도 됩니다."
 .short 32
 .asciz "창에 맞춤   Ctrl+0"
 .asciz "쪽 전체가 창에 들어오게 봅니다."
 .short 110
 .asciz "인쇄   Ctrl+P"
 .asciz "종이에 어떻게 나올지 미리 보고, 프린터와 쪽, 부수를 골라 인쇄합니다."
 .short 111
 .asciz "변환   Ctrl+E"
 .asciz "이 문서를 Word, PowerPoint, Excel, 한글 파일이나 이미지로 바꿉니다. 지금 열린 파일은 그대로입니다."
 .short 33
 .asciz "너비 맞춤   2"
 .asciz "쪽의 너비가 창에 꽉 차게 봅니다."
 .short 120
 .asciz "쪽 보기"
 .asciz "한 쪽이나 두 쪽씩, 넘겨 보거나 이어서 봅니다."
 .short 126
 .asciz "프레젠테이션   F5"
 .asciz "지금 쪽부터 전체 화면으로 한 쪽씩 보여 줍니다. F5는 첫 쪽부터, Shift+F5는 지금 쪽부터 시작합니다. Esc로 끝냅니다."
 .short 70
 .asciz "업데이트"
 .asciz "새 버전이 있는지 확인하고 설치합니다."
 .short 90
 .asciz "언어 설정"
 .asciz "화면에 보이는 글을 한국어와 영어 중에서 고릅니다."
 .short 0xFFFF
keymap:                    # key | 0x100 ctrl | 0x200 shift | 0x400 alt with ctrl, command
 .short 0x14F,1, 0x153,2, 0x353,3, 0x15A,20, 0x159,21, 0x35A,21
 .short 0x6B,31, 0xBB,31, 0x16B,31, 0x1BB,31, 0x6D,30, 0xBD,30, 0x16D,30, 0x1BD,30
 .short 0x30,32, 0x130,32, 0x60,32, 0x31,34, 0x131,34, 0x32,33, 0x132,33
 .short 0x33,121, 0x34,122, 0x35,123, 0x36,124, 0x37,125, 0x74,127, 0x274,126
 .short 0x150,110, 0x145,111, 0x156,79, 0x141,80, 0x158,84, 0x144,85, 0x4D,15, 0x43,16, 0x343,81, 0x341,82, 0x152,87, 0x352,86, 0x12E,88, 0x147,89, 0x70,93, 0xDB,44, 0xDD,46, 0x124,52, 0x123,53, 0x56,10, 0x54,11, 0x50,12, 0x48,13, 0x53,14, 0x47,35, 0x157,36, 0x109,37, 0x309,38, 0x34E,39, 0x1DC,58, 0x3DC,66, 0x34D,68, 0x2E,59, 0x142,47, 0x149,48, 0x155,49, 0x1B,9, 0x0D,63, 0x14D,61, 0x73,60, 0x173,36, 0x146,73, 0x72,74, 0x272,75, 0x71,77, 0x143,78
 .short 0x543,130, 0x556,132, 0x356,133
 .short 0x21,50, 0x22,51, 0x24,52, 0x23,53, 0x26,54, 0x28,55, 0x25,56, 0x27,57, 0,0
 .p2align 1
dlgfilter:
 .short 'P','D','F',' ','(','*','.','p','d','f',')',0,'*','.','p','d','f',0,0
dlgext: .short 'p','d','f',0
emptystr: .short 0

.data
 .p2align 3
zoom: .double 1
 .globl colors
colors: .long 0x1A1A1A,0x2B2BD6,0xC8641E,0x3C8C1E      # black red blue green (BGR); the palette changes them
hcolors: .long 0x5CF0FF,0xC8BEFF,0xFFE6B4,0xB4F5C8     # yellow pink sky mint
scale: .double 1
dpi: .long 96
mode: .long M_HAND
textsize: .long 14
barh: .long 54
gap: .long 12
an_page: .long -1
pan_on: .long 1
pan_cur: .long -1           # the panel's width while it slides in or out, else -1
pan_from: .long 0
pan_t0: .long 0
pan_narrow: .long 0        # the window is too narrow: the panel stays out of the way
pan_force: .long 0         # ... unless it was asked for
ph_hot: .long 0            # the pointer is on the panel's handle
pancur: .long -1

# ---- zero-initialised storage ------------------------------------------------
.bss
 .p2align 4
.macro VAR name,size=8
 .globl \name
\name: .skip \size
.endm
 VAR errsp
 VAR errbp
 VAR docbuf
 VAR doclen
 VAR doccommit
 VAR wp
 VAR objtab
 VAR trailer
 VAR txlist
 VAR prevxref
 VAR a_doc,32
 VAR a_tmp,32
 VAR curarena
 VAR sw_docbuf
 VAR sw_doclen
 VAR sw_objtab
 VAR sw_trailer
 VAR sw_prevxref
 VAR sw_a_doc,32
 VAR sw_objmax,4
 VAR sw_encrypted,4
 VAR sw_xrefstm,4
 VAR swapped,4
 VAR src_buf
 VAR src_tab
 VAR im_map
 VAR im_name
 VAR leafs
 VAR root_ptr
 VAR im_qn,4
 VAR leafn,4
 VAR co_nodes,4
 VAR root_num,4
 VAR root_gen,4
 VAR ordn,4
 VAR segn,4
 VAR ed_nmain,4
 VAR ed_struct,4            # what do_edit / undo change: 1 page order, 2 also reset views
 VAR need_as,4              # merged: the next save asks for a name
 VAR hold,4
 VAR viewx,4                # the pages are shown in [viewx, clientw)
 VAR vieww,4
 VAR pan_w,4
 VAR pan_pad,4
 VAR pan_cell,4
 VAR th_w,4
 VAR th_h,4
 VAR pscroll,4
 VAR pvis0,4
 VAR pvis1,4
 VAR panchor,4
 VAR pgoto,4
 VAR pdrop,4
 VAR mg_on,4
 VAR mg_n,4
 VAR mg_scroll,4
 VAR mg_drag,4
 VAR mg_hot,4
 VAR mg_x,4
 VAR mg_w,4
 VAR mg_y,4
 VAR mg_b,4
 VAR mg_rh,4
 VAR pg_attr,32
 VAR pg_ptr
 VAR fontlist
 VAR cur_run
 VAR cur_adv
 VAR st_lenpos
 VAR st_start
 VAR p2k
 VAR p2u,48
 VAR mtmp,48
 VAR tm_,48
 VAR tlm,48
 VAR gs_cur,112
 VAR grpbox,32
 VAR ed_pt,16
 VAR ed_size
 VAR fb_dc
 VAR fb_ttf
 VAR fb_ttflen
 VAR fb_upem
 VAR pgw
 VAR pgh
 VAR pgy
 VAR pgx
 VAR ov_zoom               # overview: zoom of the reading view
 VAR ov_on,4
 VAR tbh,4                  # toolbar height; barh adds the tab strip
 VAR tx_bold,4              # style of new text
 VAR tx_italic,4
 VAR tx_under,4
 VAR ed_fh,4
 VAR tx_m,48
 VAR ov_page,4
 VAR ov_px,4
 VAR ov_py,4
 VAR pk_u
 VAR pk_v
 VAR uc_x
 VAR uc_y
 VAR qfreq
 VAR qnow
 VAR velx
 VAR vely
 VAR fltx
 VAR flty
 VAR dragt
 VAR hwnd
 VAR hinst
 VAR h_edit
 VAR h_editfont
 VAR oldeditproc
 VAR font_ui
 VAR font_ico
 VAR font_sm_ico
 VAR font_big
 VAR backdc
 VAR backbmp
 VAR ev_work
 VAR ev_done
 VAR ev_async
 VAR statics
 VAR options
 VAR pdfdoc
 VAR hsval
 VAR hshdr,32
 VAR handler,16
 VAR vt_handler,32
 VAR vt_stream,112
 VAR cachebytes
 VAR g_lock,40
 VAR errcode,4
 VAR inguard,4
 VAR uithread,4
 VAR objmax,4
 VAR encrypted,4
 VAR xrefstm,4
 VAR resnum,4
 VAR inf_over,4
 VAR pw_left,4
 VAR pw_depth,4
 VAR pg_num,4
 VAR pg_qdepth,4
 VAR nruns,4
 VAR gsd,4
 VAR gsbase,4
 VAR formdepth,4
 VAR formleft,4
 VAR tpos,4
 VAR umapmax,4
 VAR grpn,4
 VAR grplen,4
 VAR txn,4
 VAR fb_need,4
 VAR fb_num,4
 VAR ed_facep,8
 VAR fb_face,4             # the font used for the new glyphs (tool.s), 0 the default
 VAR fb_fake,4             # bold drawn with an outline: the font has no bold face
 VAR fb_bold,4             # written with a bold face
 VAR fb_n,4
 VAR ed_color,4
 VAR ed_new,4
 VAR cmd_load,4
 VAR load_hr,4
 VAR new_npages,4
 VAR npages,4
 VAR docgen,4
 VAR vis0,4
 VAR vis1,4
 VAR curpage,4
 VAR docw,4
 VAR doch,4
 VAR scrollx,4
 VAR scrolly,4
 VAR clientw,4
 VAR clienth,4
 VAR usetick,4
 VAR j_gen,4
 VAR j_page,4
 VAR j_kind,4
 VAR j_w,4
 VAR j_x,4                  # j_x .. j_fh are copied as a block into a slot
 VAR j_y,4
 VAR j_rw,4
 VAR j_rh,4
 VAR j_fw,4
 VAR j_fh,4
 VAR drag,4
 VAR dragx,4
 VAR dragy,4
 VAR curx,4
 VAR cury,4
 VAR hotbtn,4
 VAR hand_h,16             # the open and the closed hand
 VAR hand_dpi,4            #  made for this size
 VAR cur_now,4             # the pointer set last
 VAR tip_on,4
 VAR tip_t,240
 VAR tip_s,800
 .p2align 3
 VAR tb_v                  # toolbar swipe: speed, time, position while sliding
 VAR tb_t
 VAR tb_f
 VAR tb_compact,4          # icons only
 VAR tb_scroll,4
 VAR tb_total,4
 VAR tb_moved,4
 VAR tb_x0,4
 VAR tb_y0,4
 VAR coloridx,4
 VAR pen_page,4
 VAR pen_n,4
 VAR ringpos,4
 VAR hist_i,4
 VAR hist_n,4
 VAR saved_i,4
 VAR ix_ok,4
 VAR an_ok,4
 VAR an_err,4
 VAR hov_on,4
 .p2align 4
 VAR numbuf,64
 VAR xent,16
 VAR fb_name,32
 VAR fb_entry,64
 VAR fb_tab,144
 VAR fmtbuf,128
 VAR keybuf,144
 VAR ctab,256
 VAR statbuf,256
 VAR wbuf_mt,512
 VAR titlebuf,1024
 VAR filepath,2080
 VAR self_path,2080
 VAR inst_dir,2080
 VAR inst_exe,2080
 VAR old_exe,2080          # where it was installed before
 VAR old_dir,2080
 VAR upd_path,2080
 VAR regbuf,8192
 VAR upd_sha,32
 VAR upd_ver,16
 VAR upd_busy,4
 VAR upd_new,4
 VAR upd_got,4             # bytes of the program so far, and all of them (0: not known)
 VAR upd_total,4
 VAR upd_prog,4            # http_get tells how far it is
 VAR upd_cancel,4
 VAR upd_done,4            # the file is replaced: this is the old program running on
 VAR upd_day,4             # the daily check under way: the day
 VAR opt_assoc,4
 VAR opt_desk,4
 VAR opt_menu,4
 VAR opt_auto,4
 VAR su_quiet,4            # setup: ask and show nothing
 VAR tmppath,2080
 VAR dlgpath,2080
 VAR ringbuf,8192
 VAR slots,(NSLOT+NTHUMB)*CSIZE
 VAR gstack,64*GSIZE
 VAR hist,HISTMAX*24
 VAR histk,HISTMAX          # 1 = this revision changed the page order
 VAR psel,MAXPAGES
 VAR ordlist,MAXPAGES*4
 VAR segs,(MGMAX+4)*16
 VAR mg_rows,MGMAX*8
 VAR mselbuf,65536
 VAR tlit,65536
 VAR tdist,65536
 VAR strtmp,65600
 VAR conlist,4100*16
 VAR grp,4100*8
 VAR grptext,8200
 VAR edittext,8200
 VAR chfont,4100*8
 VAR chcode,4100*4
 VAR fb_old,8200
 VAR fb_uni,8200
 VAR fb_w,4100*8
 VAR penpts,8200*16
 VAR penpx,8200*8
 VAR runlist,65536*8
 VAR oslist,131072*8
 VAR runtext,2097152
