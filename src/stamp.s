# ============================================================================
#  stamp.s - stamps: an image (PNG, JPEG, BMP, GIF, TIFF, read through WIC), its
#  background optionally made transparent and its colours optionally made grey,
#  placed on the page as an image XObject.
#
#  The image data in the PDF is a PNG's IDAT: zlib with PNG row filters, which PDF
#  reads as /FlateDecode with /Predictor 15. WIC's PNG encoder does the deflating.
#  The picked image is kept as %APPDATA%\INK PDF\stamp.png, the options in HKCU.
# ============================================================================
.set ST_MAX,1200           # longest side kept from the file
.set ST_VMAX,4096          # longest side drawn on screen

.section .rdata,"dr"
 .p2align 4
 GUID CLSID_WICFactory,0xCACAF262,0x9370,0x4615,0xA1,0x3B,0x9F,0x55,0x39,0xDA,0x4C,0x0A
 GUID IID_IWICFactory,0xEC5EC8A9,0xC395,0x4314,0x9C,0x77,0x54,0xD7,0xA9,0x35,0xFF,0x70
 GUID PF_BGRA,0x6FDDC324,0x4E03,0x4BFE,0xB1,0x85,0x3D,0x77,0x76,0x8D,0xC9,0x0F
 GUID PF_BGR,0x6FDDC324,0x4E03,0x4BFE,0xB1,0x85,0x3D,0x77,0x76,0x8D,0xC9,0x0C
 GUID PF_GRAY,0x6FDDC324,0x4E03,0x4BFE,0xB1,0x85,0x3D,0x77,0x76,0x8D,0xC9,0x08
 GUID FMT_PNG,0x1B7CFAF4,0x713F,0x473C,0xBB,0xCD,0x61,0x37,0x42,0x5F,0xAE,0xAF
 .p2align 1
imgfilter:                 # "이미지 (*.png;...)"
 .short 0xC774,0xBBF8,0xC9C0,' ','(','*','.','p','n','g',';','*','.','j','p','g',';','*','.','b','m','p',';',' ','.','.','.',')',0
imgexts:
 .short '*','.','p','n','g',';','*','.','j','p','g',';','*','.','j','p','e','g',';','*','.','b','m','p',';'
 .short '*','.','g','i','f',';','*','.','t','i','f',';','*','.','t','i','f','f',';','*','.','j','f','i','f',0,0
pngfilter:                 # "PNG 이미지 (*.png)"
 .short 'P','N','G',' ',0xC774,0xBBF8,0xC9C0,' ','(','*','.','p','n','g',')',0,'*','.','p','n','g',0,0
pngext: .short 'p','n','g',0
stampname: .short 0x5C,'s','t','a','m','p','.','p','n','g',0
appdir: .short 0x5C,'I','N','K',' ','P','D','F',0
extlist:
 .irp e,png,jpg,jpeg,jpe,jfif,bmp,dib,gif,tif,tiff
 .short 0x2E
 .irpc c,\e
 .short '\c'
 .endr
 .short 0
 .endr
 .short 0
sk_xobj: .asciz "XObject"
 .byte 0
# the stamp dialog; texts are set by stamp_proc
.macro ITEMC id,style,x,y,cx,cy  # a trackbar
 .p2align 2
 .long 0x50000000+\style,0
 .short \x,\y,\cx,\cy,\id
 .short 'm','s','c','t','l','s','_','t','r','a','c','k','b','a','r','3','2',0
 .short 0,0
.endm
 .p2align 2
dlg_stamp:
 .long 0x80C808C0,0
 .short 11,0,0,300,192
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 ITEM 300,0x82,0x0D,10,10,168,150       # preview, drawn by us
 ITEM 301,0x80,0x10000,188,10,102,15    # open
 ITEM 302,0x80,0x10000,188,29,102,15    # save as PNG
 ITEM 303,0x80,0x10003,188,54,102,12    # remove background
 ITEM 306,0x82,0,198,69,92,10           # "tolerance"
 ITEMC 304,0x10010,192,79,98,15
 ITEM 305,0x80,0x10003,188,100,102,12   # greyscale
 ITEM 307,0x82,0,188,118,102,42         # size and a hint
 ITEM 308,0x82,0,10,163,168,27          # what the preview shows
 ITEM 1,0x80,0x10001,184,168,52,15
 ITEM 2,0x80,0x10000,240,168,52,15

.data
 .globl st_size,st_tol,st_bg,st_ok,st_w,st_h,st_gray,st_opaque,st_in,st_dirty
 .p2align 3
st_size: .double 90        # longest side of a clicked stamp, in DIP
st_tol: .long 40
st_bg: .long 1

.bss
 .p2align 4
st_wic: .skip 8
st_src: .skip 8            # BGRA as read from the file (at most ST_MAX)
st_out: .skip 8            # BGRA after the options, straight alpha
st_zc: .skip 8             # PDF image data: colour (or grey) and alpha, zlib + PNG filters
st_zcn: .skip 8
st_za: .skip 8
st_zan: .skip 8
st_vdc: .skip 8            # screen copy: premultiplied, at one size
st_vbmp: .skip 8
st_vold: .skip 8
st_vbits: .skip 8
st_o: .skip 16
st_w: .skip 4
st_h: .skip 4
st_vw: .skip 4
st_vh: .skip 4
st_ok: .skip 4
st_gray: .skip 4
st_opaque: .skip 4
st_zok: .skip 4
st_vok: .skip 4
st_dirty: .skip 4          # the picked image is not yet kept in %APPDATA%
st_tried: .skip 4
st_in: .skip 4             # the pointer is in the window (for the preview)
st_hist: .skip 3*256*4
st_entry: .skip 64
st_drop: .skip 32
st_rn: .skip 4              # image objects last written: numbers, place, checksum
st_rm: .skip 4
st_roff: .skip 8
st_rmoff: .skip 8
st_rlen: .skip 8
st_rhash: .skip 8
st_path: .skip 2080
.text

# ---- WIC ---------------------------------------------------------------------------
PROC wic                   # -> rax = IWICImagingFactory, or 0
 mov rax,[rip+st_wic]
 test rax,rax
 jnz 9f
 inv CoCreateInstance,+CLSID_WICFactory,0,1,+IID_IWICFactory,+st_wic
 mov rax,[rip+st_wic]
9: LEAVE_
rel:                       # rcx = COM object or 0: Release
 test rcx,rcx
 jz 2f
 sub rsp,40
 mov rax,[rcx]
 call qword ptr [rax+16]
 add rsp,40
2: ret
vfree:                     # rcx = VirtualAlloc block or 0
 test rcx,rcx
 jz 2f
 sub rsp,40
 xor edx,edx
 mov r8d,0x8000
 call VirtualFree
 add rsp,40
2: ret

# img_load: rcx = path -> eax = 1 when st_src holds the picture
PROC img_load,64
 LOC _dec,0
 LOC _frm,8
 LOC _cv,16
 LOC _sc,24
 LOC _w,32
 LOC _h,36
 LOC _buf,40
 mov r12,rcx
 xor eax,eax
 mov [rbp+_dec],rax
 mov [rbp+_frm],rax
 mov [rbp+_cv],rax
 mov [rbp+_sc],rax
 mov [rbp+_buf],rax
 xor r15d,r15d
 call wic
 test rax,rax
 jz 9f
 mov rbx,rax
 com rbx,3,r12,0,0x80000000,0,_dec     # CreateDecoderFromFilename
 test eax,eax
 js 8f
 com [rbp+_dec],13,0,_frm              # GetFrame(0)
 test eax,eax
 js 8f
 com rbx,10,_cv                        # CreateFormatConverter
 test eax,eax
 js 8f
 com [rbp+_cv],8,[rbp+_frm],+PF_BGRA,0,0,0,0
 test eax,eax
 js 8f
 com [rbp+_cv],3,_w,_h
 test eax,eax
 js 8f
 mov esi,[rbp+_w]
 mov edi,[rbp+_h]
 test esi,esi
 jz 8f
 test edi,edi
 jz 8f
 mov r13,[rbp+_cv]
 mov ecx,esi               # too big: Fant scaling down to ST_MAX
 cmp ecx,edi
 cmovb ecx,edi
 cmp ecx,ST_MAX
 jbe 4f
 mov eax,esi
 imul eax,eax,ST_MAX
 xor edx,edx
 div ecx
 mov esi,eax
 mov eax,edi
 imul eax,eax,ST_MAX
 xor edx,edx
 div ecx
 mov edi,eax
 mov eax,1
 cmp esi,eax
 cmovb esi,eax
 cmp edi,eax
 cmovb edi,eax
 com rbx,11,_sc                        # CreateBitmapScaler
 test eax,eax
 js 8f
 com [rbp+_sc],8,r13,rsi,rdi,3
 test eax,eax
 js 8f
 mov r13,[rbp+_sc]
4: mov r14d,esi
 imul r14d,edi
 shl r14,2
 inv VirtualAlloc,0,r14,0x3000,4
 test rax,rax
 jz 8f
 mov [rbp+_buf],rax
 lea r8d,[rsi*4]
 com r13,7,0,r8,r14,[rbp+_buf]         # CopyPixels(all)
 test eax,eax
 js 8f
 mov rcx,[rip+st_src]
 call vfree
 mov rax,[rbp+_buf]
 mov [rip+st_src],rax
 mov qword ptr [rbp+_buf],0
 mov [rip+st_w],esi
 mov [rip+st_h],edi
 mov dword ptr [rip+st_ok],1
 call st_process
 mov r15d,1
8: mov rcx,[rbp+_buf]
 call vfree
 mov rcx,[rbp+_sc]
 call rel
 mov rcx,[rbp+_cv]
 call rel
 mov rcx,[rbp+_frm]
 call rel
 mov rcx,[rbp+_dec]
 call rel
9: mov eax,r15d
 LEAVE_

# png_enc: rcx = IStream, rdx = pixels (st_w x st_h), r8 = pixel format, r9d = bytes
#          per pixel -> eax = 1 when the PNG was written
PROC png_enc,48
 LOC _enc,0
 LOC _frm,8
 LOC _bag,16
 LOC _fmt,32
 mov r12,rcx
 mov r13,rdx
 mov r14,r8
 mov r15d,r9d
 xor eax,eax
 mov [rbp+_enc],rax
 mov [rbp+_frm],rax
 mov [rbp+_bag],rax
 xor esi,esi
 call wic
 test rax,rax
 jz 9f
 mov rbx,rax
 com rbx,8,+FMT_PNG,0,_enc             # CreateEncoder
 test eax,eax
 js 8f
 com [rbp+_enc],3,r12,2                # Initialize(stream, no cache)
 test eax,eax
 js 8f
 com [rbp+_enc],10,_frm,_bag           # CreateNewFrame
 test eax,eax
 js 8f
 com [rbp+_frm],3,[rbp+_bag]
 test eax,eax
 js 8f
 com [rbp+_frm],4,"dword ptr [rip+st_w]","dword ptr [rip+st_h]"
 test eax,eax
 js 8f
 movups xmm0,[r14]
 movups [rbp+_fmt],xmm0
 com [rbp+_frm],6,_fmt                 # SetPixelFormat: must be taken as it is
 test eax,eax
 js 8f
 movups xmm0,[rbp+_fmt]
 movups xmm1,[r14]
 pcmpeqb xmm0,xmm1
 pmovmskb eax,xmm0
 cmp eax,0xFFFF
 jne 8f
 mov edi,[rip+st_w]
 imul edi,r15d
 mov eax,edi
 imul eax,[rip+st_h]
 com [rbp+_frm],10,"dword ptr [rip+st_h]",rdi,rax,r13 # WritePixels
 test eax,eax
 js 8f
 com [rbp+_frm],12                     # Commit
 test eax,eax
 js 8f
 com [rbp+_enc],11
 test eax,eax
 js 8f
 mov esi,1
8: mov rcx,[rbp+_bag]
 call rel
 mov rcx,[rbp+_frm]
 call rel
 mov rcx,[rbp+_enc]
 call rel
9: mov eax,esi
 LEAVE_

# png_save: rcx = path, rdx = BGRA pixels -> eax = 1
PROC png_save,16
 LOC _st,0
 mov r12,rcx
 mov r13,rdx
 mov qword ptr [rbp+_st],0
 xor esi,esi
 call wic
 test rax,rax
 jz 9f
 com rax,14,_st                        # CreateStream
 test eax,eax
 js 8f
 com [rbp+_st],15,r12,0x40000000       # InitializeFromFilename(GENERIC_WRITE)
 test eax,eax
 js 8f
 inv png_enc,[rbp+_st],r13,+PF_BGRA,4
 mov esi,eax
8: mov rcx,[rbp+_st]
 call rel
 test esi,esi
 jnz 9f
 inv DeleteFileW,r12
9: mov eax,esi
 LEAVE_

# png_idat: rcx = pixels, rdx = pixel format, r8d = bytes per pixel
#           -> rax = the IDAT data joined (VirtualAlloc, 0 on failure), rdx = length
PROC png_idat,32
 LOC _st,0
 LOC _hg,8
 mov r13,rcx
 mov r14,rdx
 mov r15d,r8d
 xor ebx,ebx
 xor edi,edi
 mov qword ptr [rbp+_st],0
 inv CreateStreamOnHGlobal,0,1,_st
 test eax,eax
 js 9f
 inv png_enc,[rbp+_st],r13,r14,r15
 test eax,eax
 jz 8f
 inv GetHGlobalFromStream,[rbp+_st],_hg
 test eax,eax
 js 8f
 inv GlobalSize,[rbp+_hg]
 mov r12,rax
 inv GlobalLock,[rbp+_hg]
 test rax,rax
 jz 8f
 mov rsi,rax
 inv VirtualAlloc,0,r12,0x3000,4
 mov rbx,rax
 test rax,rax
 jz 7f
 lea r9,[rsi+r12]          # end
 lea r8,[rsi+8]
 mov rax,0x0A1A0A0D474E5089
 cmp r12,8
 jb 6f
 cmp [rsi],rax
 jne 6f
2: lea rax,[r8+12]
 cmp rax,r9
 ja 6f
 mov ecx,[r8]
 bswap ecx
 add rax,rcx
 cmp rax,r9
 ja 6f
 mov edx,[r8+4]
 cmp edx,0x52444849        # IHDR: 8 bits, not interlaced
 jne 3f
 cmp byte ptr [r8+16],8
 jne 6f
 cmp byte ptr [r8+20],0
 jne 6f
3: cmp edx,0x54414449      # IDAT
 jne 4f
 push rsi
 lea rsi,[r8+8]
 lea r10,[rbx+rdi]
 xchg r10,rdi
 rep movsb
 xchg r10,rdi
 sub r10,rbx
 mov rdi,r10
 pop rsi
4: cmp edx,0x444E4549      # IEND
 je 7f
 mov r8,rax
 jmp 2b
6: mov rcx,rbx             # not what was expected
 call vfree
 xor ebx,ebx
7: inv GlobalUnlock,[rbp+_hg]
8: mov rcx,[rbp+_st]       # frees the memory too
 call rel
9: mov rax,rbx
 mov rdx,rdi
 LEAVE_

# ---- the options applied -----------------------------------------------------------
.Lst_dc:                   # eax = channel, r14d = its background, r15d = coverage -> eax
 sub eax,r14d
 imul eax,eax,255
 cdq
 idiv r15d
 add eax,r14d
 jns 2f
 xor eax,eax
2: cmp eax,255
 jbe 3f
 mov eax,255
3: ret
# st_process: st_src -> st_out with the background removal and greyscale options
PROC st_process,48
 LOC _bg,0                 # background colour: b, g, r
 LOC _n,16
 cmp dword ptr [rip+st_ok],0
 je 9f
 mov eax,[rip+st_w]
 imul eax,[rip+st_h]
 mov [rbp+_n],eax
 mov rcx,[rip+st_out]
 call vfree
 mov eax,[rbp+_n]
 shl rax,2
 inv VirtualAlloc,0,rax,0x3000,4
 mov [rip+st_out],rax
 test rax,rax
 jnz 2f
 mov dword ptr [rip+st_ok],0
 jmp 9f
2: mov rdi,rax
 mov rsi,[rip+st_src]
 mov ecx,[rbp+_n]
 rep movsd
 cmp dword ptr [rip+st_bg],0
 je .Lsp_gray
 # the background: per channel, the median of the opaque pixels along the border
 lea rdi,[rip+st_hist]
 xor eax,eax
 mov ecx,3*256
 rep stosd
 xor r12d,r12d             # how many were counted
 mov rsi,[rip+st_src]
 mov r8d,[rip+st_w]
 mov r9d,[rip+st_h]
 xor r10d,r10d             # y
3: xor r11d,r11d           # x
4: test r10d,r10d          # on the border?
 jz 5f
 lea eax,[r9-1]
 cmp r10d,eax
 je 5f
 test r11d,r11d
 jz 5f
 lea eax,[r8-1]
 cmp r11d,eax
 jne 6f
5: mov eax,r10d
 imul eax,r8d
 add eax,r11d
 lea rdx,[rsi+rax*4]
 cmp byte ptr [rdx+3],128
 jb 6f
 lea rcx,[rip+st_hist]
 movzx eax,byte ptr [rdx]
 inc dword ptr [rcx+rax*4]
 movzx eax,byte ptr [rdx+1]
 inc dword ptr [rcx+rax*4+1024]
 movzx eax,byte ptr [rdx+2]
 inc dword ptr [rcx+rax*4+2048]
 inc r12d
6: inc r11d
 cmp r11d,r8d
 jb 4b
 inc r10d
 cmp r10d,r9d
 jb 3b
 test r12d,r12d
 jz .Lsp_gray              # the border is transparent already
 shr r12d,1
 lea rcx,[rip+st_hist]
 xor r8d,r8d               # channel
7: xor eax,eax             # value
 xor edx,edx               # running count
8: add edx,[rcx+rax*4]
 cmp edx,r12d
 ja 81f
 inc eax
 cmp eax,255
 jb 8b
81: mov [rbp+_bg+r8*4],eax
 add rcx,1024
 inc r8d
 cmp r8d,3
 jb 7b
 # coverage k = 0 up to the tolerance, 255 a ramp later; colours of the partly covered
 # pixels are taken back from the background (decontamination)
 mov r12d,[rip+st_tol]
 mov r13d,r12d
 shr r13d,1
 add r13d,12               # ramp
 mov rsi,[rip+st_out]
 mov ebx,[rbp+_n]
10: movzx eax,byte ptr [rsi]
 sub eax,[rbp+_bg]
 mov edx,eax
 neg edx
 cmovns eax,edx
 mov edi,eax
 movzx eax,byte ptr [rsi+1]
 sub eax,[rbp+_bg+4]
 mov edx,eax
 neg edx
 cmovns eax,edx
 cmp eax,edi
 cmova edi,eax
 movzx eax,byte ptr [rsi+2]
 sub eax,[rbp+_bg+8]
 mov edx,eax
 neg edx
 cmovns eax,edx
 cmp eax,edi
 cmova edi,eax
 sub edi,r12d              # distance past the tolerance
 jg 11f
 mov byte ptr [rsi+3],0
 jmp 13f
11: cmp edi,r13d
 jae 13f
 mov eax,edi
 imul eax,eax,255
 xor edx,edx
 div r13d
 mov r15d,eax              # coverage
 test r15d,r15d
 jnz 12f
 mov byte ptr [rsi+3],0
 jmp 13f
12: .irp c,0,1,2
 movzx eax,byte ptr [rsi+\c]
 mov r14d,[rbp+_bg+\c*4]
 call .Lst_dc
 mov [rsi+\c],al
 .endr
 movzx eax,byte ptr [rsi+3]
 imul eax,r15d
 xor edx,edx
 mov ecx,255
 div ecx
 mov [rsi+3],al
13: add rsi,4
 dec ebx
 jnz 10b
.Lsp_gray:
 cmp dword ptr [rip+st_gray],0
 je 20f
 mov rsi,[rip+st_out]
 mov ecx,[rbp+_n]
14: movzx eax,byte ptr [rsi]
 imul eax,eax,29
 movzx edx,byte ptr [rsi+1]
 imul edx,edx,150
 add eax,edx
 movzx edx,byte ptr [rsi+2]
 imul edx,edx,77
 add eax,edx
 add eax,128
 shr eax,8
 mov [rsi],al
 mov [rsi+1],al
 mov [rsi+2],al
 add rsi,4
 dec ecx
 jnz 14b
20: mov dword ptr [rip+st_opaque],1 # fully transparent pixels become white
 mov rsi,[rip+st_out]
 mov ecx,[rbp+_n]
21: movzx eax,byte ptr [rsi+3]
 cmp eax,255
 je 23f
 mov dword ptr [rip+st_opaque],0
 test eax,eax
 jnz 23f
 mov dword ptr [rsi],0xFFFFFF
23: add rsi,4
 dec ecx
 jnz 21b
 mov dword ptr [rip+st_zok],0
 mov dword ptr [rip+st_vok],0
9: LEAVE_

# st_zdata: make st_zc / st_za for the current st_out -> eax = 1
PROC st_zdata
 cmp dword ptr [rip+st_zok],0
 jne 8f
 cmp dword ptr [rip+st_ok],0
 je 7f
 mov rcx,[rip+st_zc]
 call vfree
 mov rcx,[rip+st_za]
 call vfree
 xor eax,eax
 mov [rip+st_zc],rax
 mov [rip+st_za],rax
 mov ebx,[rip+st_w]
 imul ebx,[rip+st_h]
 lea eax,[rbx+rbx*2]
 inv VirtualAlloc,0,rax,0x3000,4
 test rax,rax
 jz 7f
 mov r12,rax
 mov rsi,[rip+st_out]      # colour: B G R, or the grey value alone
 mov rdi,r12
 mov ecx,ebx
 cmp dword ptr [rip+st_gray],0
 jne 3f
2: mov eax,[rsi]
 mov [rdi],ax
 shr eax,16
 mov [rdi+2],al
 add rsi,4
 add rdi,3
 dec ecx
 jnz 2b
 inv png_idat,r12,+PF_BGR,3
 jmp 4f
3: mov al,[rsi]
 mov [rdi],al
 add rsi,4
 inc rdi
 dec ecx
 jnz 3b
 inv png_idat,r12,+PF_GRAY,1
4: mov [rip+st_zc],rax
 mov [rip+st_zcn],rdx
 test rax,rax
 jz 6f
 cmp dword ptr [rip+st_opaque],0
 jne 55f
 mov rsi,[rip+st_out]      # alpha
 mov rdi,r12
 mov ecx,ebx
5: mov al,[rsi+3]
 mov [rdi],al
 add rsi,4
 inc rdi
 dec ecx
 jnz 5b
 inv png_idat,r12,+PF_GRAY,1
 mov [rip+st_za],rax
 mov [rip+st_zan],rdx
 test rax,rax
 jz 6f
55: mov dword ptr [rip+st_zok],1
 mov dword ptr [rip+st_rn],0  # new data: nothing shared yet
6: mov rcx,r12
 call vfree
8: mov eax,[rip+st_zok]
 LEAVE_
7: xor eax,eax
 LEAVE_

# st_view: ecx = width, edx = height -> rax = memory DC holding the stamp at that size,
#          premultiplied for AlphaBlend (0 if there is none). Area averaging.
PROC st_view,0x80
 LOC _bmi,0
 LOC _x,48
 LOC _y,52
 LOC _sx0,56
 LOC _sx1,60
 LOC _sy0,64
 LOC _sy1,68
 mov r12d,ecx
 mov r13d,edx
 xor eax,eax
 cmp dword ptr [rip+st_ok],0
 je 9f
 cmp r12d,1
 jl 9f
 cmp r13d,1
 jl 9f
 cmp r12d,ST_VMAX
 jg 9f
 cmp r13d,ST_VMAX
 jg 9f
 cmp dword ptr [rip+st_vok],0
 je 2f
 cmp r12d,[rip+st_vw]
 jne 2f
 cmp r13d,[rip+st_vh]
 jne 2f
 mov rax,[rip+st_vdc]
 jmp 9f
2: mov dword ptr [rip+st_vok],0
 cmp qword ptr [rip+st_vdc],0
 jne 3f
 inv CreateCompatibleDC,0
 mov [rip+st_vdc],rax
 test rax,rax
 jz 9f
3: cmp qword ptr [rip+st_vbmp],0
 je 4f
 inv SelectObject,[rip+st_vdc],[rip+st_vold]
 inv DeleteObject,[rip+st_vbmp]
 mov qword ptr [rip+st_vbmp],0
4: lea rdi,[rbp+_bmi]
 xor eax,eax
 mov ecx,6
 rep stosq
 mov dword ptr [rbp+_bmi],40
 mov [rbp+_bmi+4],r12d
 mov eax,r13d
 neg eax                   # top-down
 mov [rbp+_bmi+8],eax
 mov dword ptr [rbp+_bmi+12],0x200001 # 1 plane, 32 bits
 inv CreateDIBSection,0,_bmi,0,+st_vbits,0,0
 test rax,rax
 jz 9f
 mov [rip+st_vbmp],rax
 inv SelectObject,[rip+st_vdc],rax
 mov [rip+st_vold],rax
 mov [rip+st_vw],r12d
 mov [rip+st_vh],r13d
 mov rdi,[rip+st_vbits]
 mov dword ptr [rbp+_y],0
5: mov eax,[rbp+_y]        # source rows sy0 .. sy1
 mul dword ptr [rip+st_h]
 div r13d
 mov [rbp+_sy0],eax
 mov eax,[rbp+_y]
 inc eax
 mul dword ptr [rip+st_h]
 div r13d
 mov ecx,[rbp+_sy0]
 inc ecx
 cmp eax,ecx
 cmovb eax,ecx
 mov [rbp+_sy1],eax
 mov dword ptr [rbp+_x],0
6: mov eax,[rbp+_x]
 mul dword ptr [rip+st_w]
 div r12d
 mov [rbp+_sx0],eax
 mov eax,[rbp+_x]
 inc eax
 mul dword ptr [rip+st_w]
 div r12d
 mov ecx,[rbp+_sx0]
 inc ecx
 cmp eax,ecx
 cmovb eax,ecx
 mov [rbp+_sx1],eax
 xor r8d,r8d               # sums: b*a, g*a, r*a, a, count
 xor r9d,r9d
 xor r10d,r10d
 xor r11d,r11d
 xor r14d,r14d
 mov ebx,[rbp+_sy0]
7: mov eax,ebx
 imul eax,[rip+st_w]
 add eax,[rbp+_sx0]
 mov rsi,[rip+st_out]
 lea rsi,[rsi+rax*4]
 mov r15d,[rbp+_sx1]
 sub r15d,[rbp+_sx0]
8: movzx ecx,byte ptr [rsi+3]
 add r11,rcx
 movzx eax,byte ptr [rsi]
 imul eax,ecx
 add r8,rax
 movzx eax,byte ptr [rsi+1]
 imul eax,ecx
 add r9,rax
 movzx eax,byte ptr [rsi+2]
 imul eax,ecx
 add r10,rax
 inc r14d
 add rsi,4
 dec r15d
 jnz 8b
 inc ebx
 cmp ebx,[rbp+_sy1]
 jb 7b
 imul rcx,r14,255
 mov rax,r8
 xor edx,edx
 div rcx
 mov [rdi],al
 mov rax,r9
 xor edx,edx
 div rcx
 mov [rdi+1],al
 mov rax,r10
 xor edx,edx
 div rcx
 mov [rdi+2],al
 mov rax,r11
 xor edx,edx
 div r14
 mov [rdi+3],al
 add rdi,4
 inc dword ptr [rbp+_x]
 cmp [rbp+_x],r12d
 jb 6b
 inc dword ptr [rbp+_y]
 cmp [rbp+_y],r13d
 jb 5b
 mov dword ptr [rip+st_vok],1
 mov rax,[rip+st_vdc]
9: LEAVE_

# st_blend: rcx = dc, rdx = RECT*, r8d = opacity 0..255: the stamp scaled into the rect
PROC st_blend
 mov rbx,rcx
 mov rsi,rdx
 mov r12d,r8d
 mov r13d,[rsi+8]
 sub r13d,[rsi]
 mov r14d,[rsi+12]
 sub r14d,[rsi+4]
 inv st_view,r13,r14
 test rax,rax
 jz 9f
 shl r12d,16
 or r12d,0x01000000        # AC_SRC_OVER, per-pixel alpha
 inv AlphaBlend,rbx,"dword ptr [rsi]","dword ptr [rsi+4]",r13,r14,rax,0,0,r13,r14,r12
9: LEAVE_

# ---- keeping the stamp between sessions ---------------------------------------------
PROC st_file               # -> st_path = %APPDATA%\INK PDF\stamp.png (folder made)
 mov word ptr [rip+st_path],0
 inv SHGetFolderPathW,0,0x1A,0,0,+st_path
 inv lstrcatW,+st_path,+appdir
 inv SHCreateDirectoryExW,0,+st_path,0
 inv lstrcatW,+st_path,+stampname
 LEAVE_
PROC st_restore            # once: the options and the image of the last session
 cmp dword ptr [rip+st_tried],0
 jne 9f
 mov dword ptr [rip+st_tried],1
 STR rdx,"StampBg"
 inv reg_getd,+k_app,rdx,1
 mov [rip+st_bg],eax
 STR rdx,"StampGray"
 inv reg_getd,+k_app,rdx,0
 mov [rip+st_gray],eax
 STR rdx,"StampTol"
 inv reg_getd,+k_app,rdx,40
 cmp eax,120
 ja 2f
 mov [rip+st_tol],eax
2: STR rdx,"StampSize"
 inv reg_getd,+k_app,rdx,90
 lea ecx,[rax-8]
 cmp ecx,2000
 ja 3f
 cvtsi2sd xmm0,eax
 movsd [rip+st_size],xmm0
3: call st_file
 inv img_load,+st_path
9: LEAVE_
PROC st_keep               # store the options, and the image when it is new
 STR rdx,"StampBg"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+st_bg]"
 STR rdx,"StampGray"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+st_gray]"
 STR rdx,"StampTol"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+st_tol]"
 cvtsd2si eax,[rip+st_size]
 STR rdx,"StampSize"
 inv reg_setd,+k_app,rdx,rax
 cmp dword ptr [rip+st_dirty],0
 je 9f
 cmp dword ptr [rip+st_ok],0
 je 9f
 call st_file
 inv png_save,+st_path,[rip+st_src]
 test eax,eax
 jz 9f
 mov dword ptr [rip+st_dirty],0
9: LEAVE_

# ---- the stamp dialog ----------------------------------------------------------------
PROC img_dialog,160        # ecx = 0 open / 1 save as PNG, rdx = owner -> eax = 1, dlgpath
 LOC _ofn,0
 mov ebx,ecx
 mov r12,rdx
 lea rdi,[rbp+_ofn]
 xor eax,eax
 mov ecx,19
 rep stosq
 mov word ptr [rip+dlgpath],0
 mov dword ptr [rbp+_ofn],152
 mov [rbp+_ofn+8],r12
 lea rax,[rip+imgfilter]
 test ebx,ebx
 jz 2f
 lea rax,[rip+pngfilter]
2: mov [rbp+_ofn+24],rax
 mov dword ptr [rbp+_ofn+44],1
 lea rax,[rip+dlgpath]
 mov [rbp+_ofn+48],rax
 mov dword ptr [rbp+_ofn+56],1024
 lea rax,[rip+pngext]
 mov [rbp+_ofn+104],rax
 test ebx,ebx
 jnz 3f
 mov dword ptr [rbp+_ofn+96],0x00081804
 inv GetOpenFileNameW,_ofn
 LEAVE_
3: mov dword ptr [rbp+_ofn+96],0x00080806
 inv GetSaveFileNameW,_ofn
 LEAVE_

.macro ENABLE id,flag      # rbx = dialog
 inv GetDlgItem,rbx,\id
 inv EnableWindow,rax,\flag
.endm
PROC st_ui                 # rcx = dialog: controls follow the state
 mov rbx,rcx
 inv CheckDlgButton,rbx,303,"dword ptr [rip+st_bg]"
 inv CheckDlgButton,rbx,305,"dword ptr [rip+st_gray]"
 inv SendDlgItemMessageW,rbx,304,0x405,1,"dword ptr [rip+st_tol]" # TBM_SETPOS
 mov esi,[rip+st_ok]
 ENABLE 1,rsi
 ENABLE 302,rsi
 mov eax,[rip+st_bg]
 and esi,eax
 ENABLE 304,rsi
 ENABLE 306,rsi
 cmp dword ptr [rip+st_ok],0
 jne 2f
 STR rcx,"PNG, JPG, BMP, GIF, TIFF 이미지를 불러오세요.\n\n도장이나 서명을 흰 종이에 찍어 스캔하거나 촬영한 그림이면 됩니다."
 call u8w
 inv SetDlgItemTextW,rbx,307,rax
 STR rcx,""
 call u8w
 inv SetDlgItemTextW,rbx,308,rax
 jmp 3f
2: STR rcx,"%u × %u 픽셀\n\n문서를 누르면 찍히고, 끌면 원하는 크기로 찍힙니다."
 call u8w
 inv wsprintfW,+statbuf,rax,"dword ptr [rip+st_w]","dword ptr [rip+st_h]"
 inv SetDlgItemTextW,rbx,307,+statbuf
 STR rcx,"바둑판 무늬가 보이는 곳은 투명하게 찍힙니다. 도장 모드에서 도장 단추를 한 번 더 누르면 이 창이 다시 열립니다."
 call u8w
 inv SetDlgItemTextW,rbx,308,rax
3: inv GetDlgItem,rbx,300
 inv InvalidateRect,rax,0,0
 LEAVE_

PROC st_preview,48         # rcx = DRAWITEMSTRUCT*
 LOC _rc,0
 LOC _sq,16
 mov rsi,rcx
 mov rbx,[rsi+32]          # dc
 movups xmm0,[rsi+40]
 movups [rbp+_rc],xmm0
 # checkerboard
 mov r12d,[rbp+_rc+4]
2: cmp r12d,[rbp+_rc+12]
 jge 5f
 mov r13d,[rbp+_rc]
3: cmp r13d,[rbp+_rc+8]
 jge 4f
 mov [rbp+_sq],r13d
 mov [rbp+_sq+4],r12d
 lea eax,[r13+8]
 mov [rbp+_sq+8],eax
 lea eax,[r12+8]
 mov [rbp+_sq+12],eax
 mov eax,r13d
 xor eax,r12d
 mov r8d,0xFFFFFF
 test eax,8
 jz 35f
 mov r8d,0xE8E4E1
35: inv fill,rbx,_sq,r8
 add r13d,8
 jmp 3b
4: add r12d,8
 jmp 2b
5: cmp dword ptr [rip+st_ok],0
 je 9f
 # the picture, as large as fits with a margin
 mov r12d,[rbp+_rc+8]
 sub r12d,[rbp+_rc]
 sub r12d,16               # room w
 mov r13d,[rbp+_rc+12]
 sub r13d,[rbp+_rc+4]
 sub r13d,16               # room h
 mov eax,r12d              # w = room w, h = w * ih / iw ...
 imul eax,[rip+st_h]
 xor edx,edx
 div dword ptr [rip+st_w]
 cmp eax,r13d
 jbe 6f
 mov eax,r13d              # ... or h = room h, w = h * iw / ih
 imul eax,[rip+st_w]
 xor edx,edx
 div dword ptr [rip+st_h]
 mov r12d,eax
 mov eax,r13d
6: mov r13d,eax
 mov eax,1
 cmp r12d,eax
 cmovl r12d,eax
 cmp r13d,eax
 cmovl r13d,eax
 mov eax,[rbp+_rc+8]       # centred
 add eax,[rbp+_rc]
 sub eax,r12d
 sar eax,1
 mov [rbp+_sq],eax
 add eax,r12d
 mov [rbp+_sq+8],eax
 mov eax,[rbp+_rc+12]
 add eax,[rbp+_rc+4]
 sub eax,r13d
 sar eax,1
 mov [rbp+_sq+4],eax
 add eax,r13d
 mov [rbp+_sq+12],eax
 inv st_blend,rbx,_sq,255
9: LEAVE_

PROC stamp_proc            # dialog procedure
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 cmp esi,0x110             # WM_INITDIALOG
 je .Lsd_init
 cmp esi,0x111             # WM_COMMAND
 je .Lsd_cmd
 cmp esi,0x114             # WM_HSCROLL: the tolerance
 je .Lsd_tol
 cmp esi,0x2B              # WM_DRAWITEM
 je .Lsd_draw
 xor eax,eax
 LEAVE_
.Lsd_init:
 STR rcx,"도장"
 call u8w
 inv SetWindowTextW,rbx,rax
 DTEXT 301,"이미지 불러오기(&O)..."
 DTEXT 302,"PNG로 저장(&S)..."
 DTEXT 303,"배경 제거 - 누끼(&B)"
 DTEXT 306,"배경으로 볼 범위(&T)"
 DTEXT 305,"흑백으로(&G)"
 DTEXT 1,"도장 찍기"
 DTEXT 2,"닫기"
 inv SendDlgItemMessageW,rbx,304,0x406,1,0x780005 # TBM_SETRANGE 5..120
 inv st_ui,rbx
 cmp dword ptr [rip+st_ok],0
 jne 8f
 inv PostMessageW,rbx,0x111,301,0 # nothing yet: ask for a picture straight away
 jmp 8f
.Lsd_cmd:
 movzx eax,di
 cmp eax,301
 jne 3f
 inv img_dialog,0,rbx
 test eax,eax
 jz 8f
 inv img_load,+dlgpath
 test eax,eax
 jnz 2f
 STR rcx,"이 이미지를 열 수 없습니다."
 call u8w
 mov rsi,rax
 inv u8w,+appname
 inv MessageBoxW,rbx,rsi,rax,0x30
 jmp 8f
2: mov dword ptr [rip+st_dirty],1
 inv st_ui,rbx
 jmp 8f
3: cmp eax,302
 jne 4f
 inv img_dialog,1,rbx
 test eax,eax
 jz 8f
 inv png_save,+dlgpath,[rip+st_out]
 test eax,eax
 jnz 8f
 STR rcx,"PNG 파일을 저장하지 못했습니다."
 call u8w
 mov rsi,rax
 inv u8w,+appname
 inv MessageBoxW,rbx,rsi,rax,0x30
 jmp 8f
4: cmp eax,303
 jne 5f
 inv IsDlgButtonChecked,rbx,303
 mov [rip+st_bg],eax
 jmp 7f
5: cmp eax,305
 jne 6f
 inv IsDlgButtonChecked,rbx,305
 mov [rip+st_gray],eax
 jmp 7f
6: cmp eax,1
 jne 65f
 cmp dword ptr [rip+st_ok],0
 je 8f
 inv EndDialog,rbx,1
 jmp 8f
65: cmp eax,2
 jne 8f
 inv EndDialog,rbx,0
 jmp 8f
.Lsd_tol:
 inv SendDlgItemMessageW,rbx,304,0x400,0,0 # TBM_GETPOS
 cmp eax,[rip+st_tol]
 je 8f
 mov [rip+st_tol],eax
7: call st_process
 inv st_ui,rbx
 jmp 8f
.Lsd_draw:
 inv st_preview,r12
8: mov eax,1
 LEAVE_

# stamp_cmd: the toolbar's stamp button. With a stamp ready it switches to stamp mode;
#  pressed again in stamp mode (or with no stamp yet) it opens the dialog
PROC stamp_cmd
 call st_restore
 cmp dword ptr [rip+st_ok],0
 je 2f
 cmp dword ptr [rip+mode],M_STAMP
 je 2f
 mov dword ptr [rip+mode],M_STAMP
 mov dword ptr [rip+hov_on],0
 call redraw
 LEAVE_
2: call stamp_dialog
 LEAVE_
PROC stamp_dialog          # the dialog; "stamp" there switches to stamp mode
 call InitCommonControls
 inv DialogBoxIndirectParamW,[rip+hinst],+dlg_stamp,[rip+hwnd],+stamp_proc,0
 mov ebx,eax
 call st_keep
 cmp ebx,1
 jne 9f
 cmp dword ptr [rip+st_ok],0
 je 9f
 mov dword ptr [rip+mode],M_STAMP
 mov dword ptr [rip+hov_on],0
9: call redraw
 LEAVE_
# stamp_file: rcx = dropped file -> eax = 1 when it was a picture (then the dialog shows)
PROC stamp_file
 mov rbx,rcx
 inv lstrlenW,rbx
 lea rsi,[rbx+rax*2]
2: cmp rsi,rbx             # the extension
 jbe 8f
 sub rsi,2
 cmp word ptr [rsi],0x2E
 je 3f
 cmp word ptr [rsi],0x5C
 je 8f
 jmp 2b
3: lea rdi,[rip+extlist]
4: cmp word ptr [rdi],0
 je 8f
 inv lstrcmpiW,rsi,rdi
 test eax,eax
 jz 6f
5: add rdi,2
 cmp word ptr [rdi-2],0
 jne 5b
 jmp 4b
6: call st_restore
 inv img_load,rbx
 test eax,eax
 jnz 7f
 STR rcx,"이 이미지를 열 수 없습니다."
 call message
 jmp 9f
7: mov dword ptr [rip+st_dirty],1
 call stamp_dialog
9: mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_

# ---- writing the stamp ---------------------------------------------------------------
fnv:                       # rsi = bytes, rcx = count -> rax = FNV-1a hash
 mov rax,0xCBF29CE484222325
 mov r8,0x100000001B3
 test rcx,rcx
 jz 3f
2: movzx edx,byte ptr [rsi]
 xor rax,rdx
 imul rax,r8
 inc rsi
 dec rcx
 jnz 2b
3: ret
# st_reuse: -> eax = number of the image written by an earlier stamp when the document
#  still holds it unchanged (not undone, not another file), else 0
st_reuse:
 push rsi
 mov eax,[rip+st_rn]
 test eax,eax
 jz 9f
 mov rcx,[rip+st_roff]
 add rcx,[rip+st_rlen]
 cmp rcx,[rip+doclen]
 ja 8f
 mov edx,eax
 shl rdx,4
 add rdx,[rip+objtab]
 mov rcx,[rdx+8]
 shl rcx,16
 shr rcx,16
 cmp rcx,[rip+st_roff]
 jne 8f
 mov edx,[rip+st_rm]
 test edx,edx
 jz 2f
 shl rdx,4
 add rdx,[rip+objtab]
 mov rcx,[rdx+8]
 shl rcx,16
 shr rcx,16
 cmp rcx,[rip+st_rmoff]
 jne 8f
2: mov rsi,[rip+docbuf]
 add rsi,[rip+st_roff]
 mov rcx,[rip+st_rlen]
 call fnv
 cmp rax,[rip+st_rhash]
 jne 8f
 mov eax,[rip+st_rn]
 jmp 9f
8: xor eax,eax
9: pop rsi
 ret
# ed_stamp: rcx = box: left, top, width, height in page DIP (the page is analysed)
PROC ed_stamp
 mov r12,rcx
 call tx_begin
 xor r14d,r14d
 call st_reuse             # the same picture again: point at it
 mov r13d,eax
 mov r15d,eax
 test eax,eax
 jnz 2f
 call newnum
 mov r13d,eax              # image
 cmp dword ptr [rip+st_opaque],0
 jne 2f
 call newnum
 mov r14d,eax              # its soft mask
2: STR rdx,"/InkSt%u %u 0 R"
 inv wsprintfA,+st_entry,rdx,r13,r13
 STR rdx,"InkSt%u"         # a page stamped twice keeps one entry
 inv wsprintfA,+st_drop,rdx,r13
 mov eax,eax
 lea rdx,[rip+st_drop]
 mov byte ptr [rdx+rax+1],0
 inv ap_begin,+sk_xobj,+st_entry,+st_drop
 # image space -> user space: upright in the view, whatever the page rotation is
 movsd xmm0,[r12]
 movsd xmm1,[r12+8]
 addsd xmm1,[r12+24]
 lea rdx,[rip+p2u]
 call xform
 movsd [rip+st_o],xmm0
 movsd [rip+st_o+8],xmm1
 movsd xmm0,[r12+16]
 mulsd xmm0,[rip+p2u]
 call wnum
 movsd xmm0,[r12+16]
 mulsd xmm0,[rip+p2u+8]
 call wnum
 xorpd xmm0,xmm0
 subsd xmm0,[r12+24]
 mulsd xmm0,[rip+p2u+16]
 call wnum
 xorpd xmm0,xmm0
 subsd xmm0,[r12+24]
 mulsd xmm0,[rip+p2u+24]
 call wnum
 movsd xmm0,[rip+st_o]
 call wnum
 movsd xmm0,[rip+st_o+8]
 call wnum
 WS "cm /InkSt"
 mov eax,r13d
 call wint
 WS " Do\nQ\n"
 call st_end
 test r15d,r15d
 jnz 6f
 mov rax,[rip+wp]
 sub rax,[rip+docbuf]
 mov [rip+st_roff],rax
 mov eax,r13d
 call tx_obj
 call st_begin
 WS "/Type /XObject /Subtype /Image /Width "
 mov eax,[rip+st_w]
 call wint
 WS " /Height "
 mov eax,[rip+st_h]
 call wint
 cmp dword ptr [rip+st_gray],0
 jne 3f
 WS " /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /DecodeParms << /Predictor 15 /Colors 3 /BitsPerComponent 8 /Columns "
 jmp 4f
3: WS " /ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /FlateDecode /DecodeParms << /Predictor 15 /Colors 1 /BitsPerComponent 8 /Columns "
4: mov eax,[rip+st_w]
 call wint
 WS " >> /Interpolate true"
 test r14d,r14d
 jz 5f
 WS " /SMask "
 mov eax,r14d
 call wref
5: call st_data
 mov rdx,[rip+st_zc]
 mov rcx,[rip+st_zcn]
 call wmem
 call st_end
 test r14d,r14d
 jz 7f
 mov rax,[rip+wp]
 sub rax,[rip+docbuf]
 mov [rip+st_rmoff],rax
 mov eax,r14d
 call tx_obj
 call st_begin
 WS "/Type /XObject /Subtype /Image /Width "
 mov eax,[rip+st_w]
 call wint
 WS " /Height "
 mov eax,[rip+st_h]
 call wint
 WS " /ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /FlateDecode /DecodeParms << /Predictor 15 /Colors 1 /BitsPerComponent 8 /Columns "
 mov eax,[rip+st_w]
 call wint
 WS " >> /Interpolate true"
 call st_data
 mov rdx,[rip+st_za]
 mov rcx,[rip+st_zan]
 call wmem
 call st_end
7: mov [rip+st_rn],r13d     # remember them for the next stamp
 mov [rip+st_rm],r14d
 mov rcx,[rip+wp]
 sub rcx,[rip+docbuf]
 sub rcx,[rip+st_roff]
 mov [rip+st_rlen],rcx
 mov rsi,[rip+docbuf]
 add rsi,[rip+st_roff]
 call fnv
 mov [rip+st_rhash],rax
6: call tx_end
 LEAVE_

# ---- placing it with the pointer -------------------------------------------------------
# st_rect: rcx = RECT* -> the stamp in client pixels; eax = 1 when a box was dragged
PROC st_rect
 mov rdi,rcx
 movsd xmm0,[rip+st_size]
 mulsd xmm0,[rip+scale]
 cvtsd2si r12d,xmm0        # longest side
 mov r8d,[rip+curx]
 mov r9d,[rip+cury]
 xor esi,esi
 cmp dword ptr [rip+drag],D_STAMP
 jne 3f
 mov r8d,[rip+dragx]
 mov r9d,[rip+dragy]
 mov eax,[rip+curx]
 sub eax,r8d
 mov r10d,eax
 neg eax
 cmovl eax,r10d
 mov r12d,eax              # |dx|
 mov eax,[rip+cury]
 sub eax,r9d
 mov r10d,eax
 neg eax
 cmovl eax,r10d
 mov r13d,eax              # |dy|
 SCALE ecx,6
 mov eax,r12d
 cmp eax,r13d
 cmovb eax,r13d
 cmp eax,ecx               # a click
 jge 5f
 movsd xmm0,[rip+st_size]
 mulsd xmm0,[rip+scale]
 cvtsd2si r12d,xmm0
3: # w x h with the longest side r12d, centred on r8d, r9d
 mov eax,r12d
 mov ecx,[rip+st_w]
 mov edx,[rip+st_h]
 cmp ecx,edx
 jb 4f
 imul eax,edx
 xor edx,edx
 div ecx
 mov r13d,eax              # h
 jmp 45f
4: imul eax,ecx
 xor edx,edx
 div dword ptr [rip+st_h]
 mov r13d,eax
 xchg r12d,r13d            # w, h
45: mov eax,r12d
 sar eax,1
 sub r8d,eax
 mov eax,r13d
 sar eax,1
 sub r9d,eax
 jmp 8f
5: # the image fitted into the dragged box, from the pressed corner
 mov esi,1
 mov eax,r12d              # w = |dx|, h = w * ih / iw ...
 imul eax,[rip+st_h]
 xor edx,edx
 div dword ptr [rip+st_w]
 cmp eax,r13d
 jbe 6f
 mov eax,r13d              # ... or h = |dy|, w = h * iw / ih
 imul eax,[rip+st_w]
 xor edx,edx
 div dword ptr [rip+st_h]
 mov r12d,eax
 mov eax,r13d
6: mov r13d,eax
 mov eax,[rip+curx]
 cmp eax,r8d
 jge 7f
 sub r8d,r12d
7: mov eax,[rip+cury]
 cmp eax,r9d
 jge 8f
 sub r9d,r13d
8: mov eax,1
 cmp r12d,eax
 cmovl r12d,eax
 cmp r13d,eax
 cmovl r13d,eax
 mov [rdi],r8d
 mov [rdi+4],r9d
 add r8d,r12d
 add r9d,r13d
 mov [rdi+8],r8d
 mov [rdi+12],r9d
 mov eax,esi
 LEAVE_

PROC stamp_down            # ecx, edx = pointer pressed on the pages -> eax = 0 when not on paper
 mov r12d,ecx
 mov r13d,edx
 inv pick_page,r12,r13
 test eax,eax
 js 8f
 mov [rip+pen_page],eax
 mov ecx,eax
 call need_page
 test eax,eax
 jz 9f
 mov [rip+dragx],r12d
 mov [rip+dragy],r13d
 mov [rip+curx],r12d
 mov [rip+cury],r13d
 mov dword ptr [rip+drag],D_STAMP
 inv SetCapture,[rip+hwnd]
 call redraw
9: mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_

PROC stamp_up,48           # ecx, edx = where the pointer is let go: write the stamp
 LOC _rc,0
 LOC _box,16
 mov [rip+curx],ecx
 mov [rip+cury],edx
 mov dword ptr [rip+drag],D_STAMP # as it was while held
 inv st_rect,_rc
 mov dword ptr [rip+drag],D_NONE
 test eax,eax
 jz 2f
 mov eax,[rbp+_rc+8]       # a dragged size is the new default
 sub eax,[rbp+_rc]
 mov ecx,[rbp+_rc+12]
 sub ecx,[rbp+_rc+4]
 cmp eax,ecx
 cmovb eax,ecx
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 movsd [rip+st_size],xmm0
2: mov ebx,[rip+pen_page]
 mov ecx,[rbp+_rc]
 mov edx,[rbp+_rc+4]
 call page_uv
 movsd xmm0,[rip+pk_u]
 movsd [rbp+_box],xmm0
 movsd xmm0,[rip+pk_v]
 movsd [rbp+_box+8],xmm0
 mov eax,[rbp+_rc+8]
 sub eax,[rbp+_rc]
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 movsd [rbp+_box+16],xmm0
 mov eax,[rbp+_rc+12]
 sub eax,[rbp+_rc+4]
 cvtsi2sd xmm0,eax
 divsd xmm0,[rip+scale]
 movsd [rbp+_box+24],xmm0
 mov ecx,ebx
 call need_page
 test eax,eax
 jz 9f
 call st_zdata
 test eax,eax
 jnz 3f
 STR rcx,"도장 이미지를 PDF에 넣을 형식으로 바꾸지 못했습니다."
 call message
 jmp 9f
3: lea rax,[rip+ed_stamp]
 lea rcx,[rbp+_box]
 call do_edit
9: call redraw
 LEAVE_

# paint_stamp: rcx = dc. The stamp under the pointer, or the box being dragged
PROC paint_stamp,32
 LOC _rc,0
 mov rbx,rcx
 cmp dword ptr [rip+mode],M_STAMP
 jne 9f
 cmp dword ptr [rip+st_ok],0
 je 9f
 cmp dword ptr [rip+drag],D_STAMP
 je 2f
 cmp dword ptr [rip+drag],D_NONE
 jne 9f
 cmp dword ptr [rip+st_in],0
 je 9f
 inv GetKeyState,32        # Space: the hand
 test ax,ax
 js 9f
 inv pick_page,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 test eax,eax
 js 9f
 mov eax,[rip+cury]
 cmp eax,[rip+barh]
 jl 9f
2: inv st_rect,_rc
 mov r8d,150
 cmp dword ptr [rip+drag],D_STAMP
 jne 3f
 mov r8d,210
3: inv st_blend,rbx,_rc,r8
9: LEAVE_

# stamp_icon: rcx = dc, rdx = RECT* to centre in, r8d = colour. A seal stamp drawn on a
#  20-unit grid: round grip, neck, wide base and the ink line under it
.macro SPX reg,v
 SCALE \reg,\v
 add \reg,[rbp+_ox]
.endm
.macro SPY reg,v
 SCALE \reg,\v
 add \reg,[rbp+_oy]
.endm
PROC stamp_icon,48
 LOC _ox,0
 LOC _oy,4
 LOC _pw,8
 LOC _r,16
 LOC _x2,32
 LOC _y2,36
 mov rbx,rcx
 mov edi,r8d
 mov eax,[rdx]
 add eax,[rdx+8]
 sar eax,1
 mov [rbp+_ox],eax
 mov eax,[rdx+4]
 add eax,[rdx+12]
 sar eax,1
 mov [rbp+_oy],eax
 SCALE ecx,10
 sub [rbp+_ox],ecx
 sub [rbp+_oy],ecx
 SCALE eax,7               # line width: about 1.75 units
 shr eax,2
 mov [rbp+_pw],eax
 inv CreatePen,0,rax,rdi
 mov r14,rax
 inv SelectObject,rbx,r14
 mov r15,rax
 inv GetStockObject,5      # hollow brush
 inv SelectObject,rbx,rax
 mov r13,rax
 SPX esi,6                 # grip
 SPY r12d,0
 SPX eax,14
 mov [rbp+_x2],eax
 SPY eax,7
 mov [rbp+_y2],eax
 inv Ellipse,rbx,rsi,r12,"dword ptr [rbp+_x2]","dword ptr [rbp+_y2]"
 SPX esi,8                 # neck
 SPY r12d,6
 SPX eax,12
 mov [rbp+_x2],eax
 SPY eax,12
 mov [rbp+_y2],eax
 inv Rectangle,rbx,rsi,r12,"dword ptr [rbp+_x2]","dword ptr [rbp+_y2]"
 SPX esi,1                 # base
 SPY r12d,11
 SPX eax,19
 mov [rbp+_x2],eax
 SPY eax,16
 mov [rbp+_y2],eax
 inv Rectangle,rbx,rsi,r12,"dword ptr [rbp+_x2]","dword ptr [rbp+_y2]"
 SPX eax,1                 # the ink it leaves
 mov [rbp+_r],eax
 SPX eax,19
 mov [rbp+_r+8],eax
 SPY eax,18
 mov [rbp+_r+4],eax
 add eax,[rbp+_pw]
 add eax,[rbp+_pw]
 mov [rbp+_r+12],eax
 inv fill,rbx,_r,rdi
 inv SelectObject,rbx,r13
 inv SelectObject,rbx,r15
 inv DeleteObject,r14
 LEAVE_
