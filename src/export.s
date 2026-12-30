# ============================================================================
#  export.s - the document as docx, pptx, xlsx, hwp or as pictures of its pages
#  Nothing else has to be installed: the files are written here (zip with stored parts and XML,
#  for hwp a compound file with records of its format, version 5.0).
#  1. every page is read (text.s) and drawn: ex_collect keeps its runs of text (XR), with the
#     colour found in the drawing, and where its pictures are. A page without text that can be
#     read becomes a picture of itself.
#  2. where pictures are needed the pages are drawn again with the text switched off: a revision
#     of the document that nobody sees (ex_hide) starts every page with "3 Tr"; it is taken back.
#  3. the parts are written: docx and hwp as paragraphs that flow, with the line distances and
#     tab stops of the page; pptx as text boxes over the drawing; xlsx as cells.
#  Lengths are twips (1/20 pt): *5 = HWPUNIT, *635 = EMU.
# ============================================================================
.set XR_L,0
.set XR_T,4
.set XR_R,8
.set XR_B,12
.set XR_SZ,16
.set XR_COL,20             # RRGGBB
.set XR_FL,24
.set XR_LEN,28
.set XR_TXT,32
.set XR_ROW,40
.set XR_CY,44
.set XR_KEY,48
.set XR_CELL,56            # its cell of a table: number + 1, or 0
.set XRSZ,64
.set XF_B,1
.set XF_I,2
.set XF_SERIF,4
.set XF_SP,8               # a blank before it
.set XF_GAP,16             # a wide gap before it: another cell
.set XF_UP,32              # reads upwards / downwards
.set XF_SKIP,64            # the same text printed twice for bold
.set XF_DOWN,128
.set XF_TAB,256            # not text: a table (its number in XR_COL)
.set XP_W,0
.set XP_H,4
.set XP_R0,8
.set XP_RN,12
.set XP_BX0,16             # its pictures: where they are
.set XP_BXN,20
.set XP_IM0,24             # the pictures made of it
.set XP_IMN,28
.set XP_TR,32              # sets the text mode itself: its text cannot be switched off
.set XP_TB0,36             # its tables (table.s)
.set XP_TBN,40
.set RW_I0,0
.set RW_I1,4
.set RW_L,8
.set RW_R,12
.set RW_CY,16
.set RW_SZ,20
.set RW_G,24               # part of the page: 0, or before / left / right / behind two columns
.set RW_FL,28              # XF_GAP, XF_UP, XF_B
.set EB_RES,0x40000000
.set TC_PAD,40             # from the edge of a cell to its text
.macro X s
 STR rcx,"\s"
 call xs
.endm
.macro XF s,a,b,c,d,e,f
 .section .rdata,"dr"
.Lxf\@: .asciz "\s"
 .text
 inv wsprintfA,+ex_fmt,+.Lxf\@,"\a","\b","\c","\d","\e","\f"
 lea rcx,[rip+ex_fmt]
 call xs
.endm
.macro EB n
 lea rax,[rip+\n]
 mov [rip+eb],rax
.endm
.macro PART name           # what the current buffer holds becomes a part of the zip
 STR rcx,"\name"
 call zp_part
.endm
.section .rdata,"dr"
 .p2align 3
c_ex15: .double 15
c_ex20: .double 20
 GUID FMT_JPG,0x19E4A5AA,0x5662,0x4FC5,0xA0,0xC0,0x17,0x58,0x02,0x8E,0x10,0x57
 GUID FMT_TIF,0x163BCC30,0xE2E9,0x4F0B,0x96,0x1D,0xA3,0xE9,0xFD,0xB7,0x88,0xA3
 GUID FMT_BMP,0x0AF1D87E,0xFCFE,0x4188,0xBD,0xEB,0xA7,0x90,0x64,0x71,0xCB,0xE3
ex_png: .asciz "png"
ex_jpg: .asciz "jpg"
ex_exts:                   # by kind, 6 characters each
 .short 'd','o','c','x',0,0
 .short 'p','p','t','x',0,0
 .short 'x','l','s','x',0,0
 .short 'h','w','p',0,0,0
 .short 'j','p','g',0,0,0
 .short 'p','n','g',0,0,0
 .short 't','i','f',0,0,0
 .short 'b','m','p',0,0,0
.data
 .p2align 3
 .globl ex_done,ex_err
eb: .quad 0
eb_all:                    # buffers that grow: base, next byte, end of what is committed
eb_xp: .quad 0,0,0         # XP of every page
eb_xr: .quad 0,0,0         # XR
eb_tx: .quad 0,0,0         # their text
eb_bx: .quad 0,0,0         # boxes of pictures
eb_im: .quad 0,0,0         # {l, t, r, b, number, 0, 0, 0}
eb_doc: .quad 0,0,0        # the part being written
eb_cd: .quad 0,0,0         # the zip's directory
eb_a: .quad 0,0,0          # odds and ends
eb_b: .quad 0,0,0
eb_kc: .quad 0,0,0         # hwp: kinds of character, of paragraph, of tab stops
eb_kp: .quad 0,0,0
eb_kt: .quad 0,0,0
eb_di: .quad 0,0,0
eb_x2: .quad 0,0,0         # the runs again, with their cells
eb_tb: .quad 0,0,0         # tables, their cells, the edges of columns and rows (table.s)
eb_tc: .quad 0,0,0
eb_tv: .quad 0,0,0
eb_sv: .quad 0,0,0         # layouts put aside (ex_push)
eb_kf: .quad 0,0,0         # hwp: kinds of border; xlsx: kinds of cell
eb_mg: .quad 0,0,0         # xlsx: cells that are one
eb_last:
enc_fmt: .quad 0           # format png_enc writes, 0 = PNG
ex_fh: .quad 0
ex_px: .quad 0             # a page drawn
ex_bst: .quad 0
ex_bhg: .quad 0
ex_stg: .quad 0            # hwp: the file, its folder of pictures, its folder of text
ex_sbin: .quad 0
ex_sbody: .quad 0
ex_kind: .long 0
ex_done: .long 0           # conversions so far (the tests look at it)
ex_err: .long 0
ex_off: .long 0
ex_parts: .long 0
ex_nmask: .long 0          # pages with a mask on them
ex_med: .long 0            # pictures in the file
ex_id: .long 0
ex_hid: .long 0
tr_seen: .long 0
ex_sec: .long 0
ex_textin: .long 0         # the text could not be hidden: the drawings show it
ex_only: .long 0           # 0: ex_layout takes what is in no table, else what is in this cell
 .p2align 3
ex_tbw: .quad 0            # what writes a table (ecx = its number)
fl_xp: .quad 0             # ex_flow: the page, its paragraphs' left end, the cell
fl_ml: .long 0
fl_cell: .long 0
fl_l: .long 0
fl_r: .long 0
fl_nb: .long 0             # no distance before the next paragraph
fl_n: .long 0              # paragraphs so far
pa_al: .long 0             # 1 in the middle, 2 at the right end
pa_sc: .long 100           # letters so much narrower that the line fits its cell, percent
.bss
 .p2align 4
ex_ord: .skip 65536*8
ex_on: .skip 8
ex_rows: .skip 65536*32
ex_rn: .skip 8
ex_mext: .skip 65536
 .p2align 2
ex_mpx: .skip 65536*4       # their pixels: width, height (16 bits each)
ex_fmt: .skip 1100
ex_zh: .skip 64
ex_path: .skip 2200
ex_pp2: .skip 2200
ex_tmp: .skip 2300         # it is written here and gets its name when it is complete
ex_ps2: .skip 64
ex_cell: .skip 8200
ex_num: .skip 64
ex_gl: .skip 16            # left and right end of the text, by part of the page
ex_gr: .skip 16
ex_ml: .skip 4             # margins of the section
ex_mt: .skip 4
ex_mr: .skip 4
ex_mb: .skip 4
ex_y: .skip 4              # where the paragraph before ended
ex_new: .skip 4
ex_style: .skip 4          # docx: a run of text is open, with this look
ex_stcol: .skip 4
ex_stsz: .skip 4
pa_a: .skip 4              # the paragraph being written
pa_z: .skip 4
pa_l: .skip 4
pa_first: .skip 4
pa_r: .skip 4
pa_before: .skip 4
pa_line: .skip 4
pa_both: .skip 4
pa_tn: .skip 4
pa_tab: .skip 20*4
ex_cl: .skip 256*4         # xlsx: columns
ex_cr: .skip 256*4
ex_ck: .skip 256*4
ex_cn: .skip 4
ex_bx1: .skip 4
ex_bxs: .skip 4
ex_bs: .skip 4
ex_be: .skip 4
 .p2align 3
ex_font: .skip 32
ex_mdc: .skip 8
ex_scale: .skip 8
ex_sw: .skip 4
ex_sh: .skip 4
ex_ox: .skip 4
ex_oy: .skip 4
ex_blob: .skip 8
ex_blen: .skip 8
ex_bext: .skip 8
ex_oldlen: .skip 8
ex_keep: .skip 8           # what lay behind the document: revisions to redo
ex_keepn: .skip 8
.text

# ---- buffers --------------------------------------------------------------------------------
PROC eb_open               # -> eax = 1
 lea rbx,[rip+eb_all]
 lea rsi,[rip+eb_last]
1: mov rcx,[rbx]
 test rcx,rcx
 jnz 2f
 inv VirtualAlloc,0,EB_RES,0x2000,4
 test rax,rax
 jz 9f
 mov [rbx],rax
2: mov rax,[rbx]
 mov [rbx+8],rax
 inv VirtualAlloc,rax,0x100000,0x1000,4
 test rax,rax
 jz 9f
 lea rcx,[rax+0x100000]
 cmp rcx,[rbx+16]
 jbe 3f
 mov [rbx+16],rcx
3: add rbx,24
 cmp rbx,rsi
 jb 1b
 mov eax,1
9: LEAVE_
PROC eb_close
 lea rbx,[rip+eb_all]
 lea rsi,[rip+eb_last]
1: mov rcx,[rbx]
 call vfree
 xor eax,eax
 mov [rbx],rax
 mov [rbx+8],rax
 mov [rbx+16],rax
 add rbx,24
 cmp rbx,rsi
 jb 1b
 LEAVE_
# eb_room: rcx = bytes wanted (up to 1 MB) -> rax = where they go; the buffer is that much longer
PROC eb_room
 BZ_BEAT
 mov rbx,[rip+eb]
 mov rsi,rcx
1: mov rax,[rbx+8]
 lea rdx,[rax+rsi]
 cmp rdx,[rbx+16]
 ja 2f
 mov [rbx+8],rdx
 LEAVE_
2: inv VirtualAlloc,[rbx+16],0x200000,0x1000,4
 test rax,rax
 jz 3f
 add qword ptr [rbx+16],0x200000
 jmp 1b
3: mov dword ptr [rip+ex_err],1 # full: from the start again, the file is given up anyway
 mov rax,[rbx]
 mov [rbx+8],rax
 jmp 1b
eb_reset:
 mov rax,[rip+eb]
 mov rcx,[rax]
 mov [rax+8],rcx
 ret
PROC xs                    # rcx = text (UTF-8) appended
 mov rsi,rcx
 call lstrlenA
 mov ebx,eax
 inv eb_room,rbx
 mov rdi,rax
 mov ecx,ebx
 rep movsb
 LEAVE_
PROC xw4                   # ecx = 4 bytes appended
 mov ebx,ecx
 mov ecx,4
 call eb_room
 mov [rax],ebx
 LEAVE_
PROC xw2
 mov ebx,ecx
 mov ecx,2
 call eb_room
 mov [rax],bx
 LEAVE_
PROC xw1
 mov ebx,ecx
 mov ecx,1
 call eb_room
 mov [rax],bl
 LEAVE_
PROC xzero                 # ecx = that many zeros appended
 mov ebx,ecx
 call eb_room
 mov rdi,rax
 mov ecx,ebx
 xor eax,eax
 rep stosb
 LEAVE_
PROC xmem                  # rcx = bytes, rdx = how many
 mov rsi,rcx
 mov rbx,rdx
1: test rbx,rbx
 jz 9f
 mov edi,0x80000
 cmp rbx,rdi
 cmovb rdi,rbx
 inv eb_room,rdi
 mov rcx,rdi
 sub rbx,rdi
 mov rdi,rax
 rep movsb
 jmp 1b
9: LEAVE_
# xt: rcx = UTF-16, edx = length: appended as XML text
PROC xt
 mov rsi,rcx
 mov r12d,edx
 lea rcx,[r12+r12*2+8]
 lea rcx,[rcx+r12*2]       # at most 5 bytes a unit
 mov ebx,ecx
 call eb_room
 mov rdi,rax
1: dec r12d
 js 8f
 movzx eax,word ptr [rsi]
 add rsi,2
 cmp eax,'&'
 je 3f
 cmp eax,'<'
 je 4f
 cmp eax,'>'
 je 5f
 cmp eax,0x80
 jb 2f
 cmp eax,0x800
 jb 6f
 mov ecx,eax
 and ecx,0xF800
 cmp ecx,0xD800
 je 7f
 cmp eax,0xFFFE
 jae 1b
 mov ecx,eax
 shr ecx,12
 or ecx,0xE0
 mov [rdi],cl
 mov ecx,eax
 shr ecx,6
 and ecx,63
 or ecx,0x80
 mov [rdi+1],cl
 and eax,63
 or eax,0x80
 mov [rdi+2],al
 add rdi,3
 jmp 1b
2: cmp eax,32
 jae 21f
 cmp eax,10                # (lines in a cell of a sheet)
 je 21f
 mov eax,32
21: stosb
 jmp 1b
3: mov dword ptr [rdi],0x706D6126 # &amp;
 mov byte ptr [rdi+4],';'
 add rdi,5
 jmp 1b
4: mov dword ptr [rdi],0x3B746C26
 add rdi,4
 jmp 1b
5: mov dword ptr [rdi],0x3B746726
 add rdi,4
 jmp 1b
6: mov ecx,eax
 shr ecx,6
 or ecx,0xC0
 mov [rdi],cl
 and eax,63
 or eax,0x80
 mov [rdi+1],al
 add rdi,2
 jmp 1b
7: cmp eax,0xDC00             # a pair
 jae 1b
 test r12d,r12d
 jz 8f
 movzx ecx,word ptr [rsi]
 mov edx,ecx
 and edx,0xFC00
 cmp edx,0xDC00
 jne 1b
 add rsi,2
 dec r12d
 and eax,0x3FF
 shl eax,10
 and ecx,0x3FF
 lea eax,[rax+rcx+0x10000]
 mov ecx,eax
 shr ecx,18
 or ecx,0xF0
 mov [rdi],cl
 mov ecx,eax
 shr ecx,12
 and ecx,63
 or ecx,0x80
 mov [rdi+1],cl
 mov ecx,eax
 shr ecx,6
 and ecx,63
 or ecx,0x80
 mov [rdi+2],cl
 and eax,63
 or eax,0x80
 mov [rdi+3],al
 add rdi,4
 jmp 1b
8: mov rax,[rip+eb]
 mov [rax+8],rdi
 LEAVE_

# ---- the zip --------------------------------------------------------------------------------
PROC ex_write,16           # rcx = bytes, rdx = how many: to the file
 LOC _n,0
 BZ_BEAT
 mov rsi,rcx
 mov rbx,rdx
 test rbx,rbx
 jz 9f
 inv WriteFile,[rip+ex_fh],rsi,rbx,_n,0
 test eax,eax
 jz 8f
 cmp [rbp+_n],ebx
 jne 8f
 add [rip+ex_off],ebx
 jnc 9f
8: mov dword ptr [rip+ex_err],1
9: LEAVE_
# zp_add: rcx = name, rdx = data, r8 = length
PROC zp_add
 mov r12,rcx
 mov rsi,rdx
 mov ebx,r8d
 inv RtlComputeCrc32,0,rsi,rbx
 mov r13d,eax
 inv lstrlenA,r12
 mov r14d,eax
 mov r15d,[rip+ex_off]
 lea rdi,[rip+ex_zh]
 mov dword ptr [rdi],0x04034B50
 mov dword ptr [rdi+4],20  # version, no flags
 mov dword ptr [rdi+8],0   # stored; time
 mov word ptr [rdi+12],0x5CC1 # a day
 mov [rdi+14],r13d
 mov [rdi+18],ebx
 mov [rdi+22],ebx
 mov [rdi+26],r14d
 inv ex_write,rdi,30
 inv ex_write,r12,r14
 inv ex_write,rsi,rbx
 mov rsi,[rip+eb]
 EB eb_cd
 lea ecx,[r14+46]
 call eb_room
 mov rdi,rax
 mov dword ptr [rdi],0x02014B50
 mov dword ptr [rdi+4],0x140014
 mov dword ptr [rdi+8],0
 mov dword ptr [rdi+12],0x5CC10000
 mov [rdi+16],r13d
 mov [rdi+20],ebx
 mov [rdi+24],ebx
 mov [rdi+28],r14d
 xor eax,eax
 mov [rdi+32],rax
 mov [rdi+38],eax
 mov [rdi+42],r15d
 mov [rip+eb],rsi
 mov rsi,r12
 add rdi,46
 mov ecx,r14d
 rep movsb
 inc dword ptr [rip+ex_parts]
 LEAVE_
PROC zp_part               # rcx = name: the current buffer, which is empty then
 mov rax,[rip+eb]
 mov rdx,[rax]
 mov r8,[rax+8]
 sub r8,rdx
 call zp_add
 call eb_reset
 LEAVE_
PROC zp_end
 mov ebx,[rip+ex_off]
 lea rsi,[rip+eb_cd]
 mov rcx,[rsi]
 mov rdx,[rsi+8]
 sub rdx,rcx
 mov r12,rdx
 call ex_write
 lea rdi,[rip+ex_zh]
 mov dword ptr [rdi],0x06054B50
 mov dword ptr [rdi+4],0
 mov eax,[rip+ex_parts]
 mov [rdi+8],ax
 mov [rdi+10],ax
 mov [rdi+12],r12d
 mov [rdi+16],ebx
 mov word ptr [rdi+20],0
 inv ex_write,rdi,22
 LEAVE_

# ---- pictures -------------------------------------------------------------------------------
# ex_enc: rcx = pixels (3 bytes, tight), edx, r8d = size -> eax = 1: ex_blob, ex_blen, ex_bext.
#  PNG; a photograph, which would be large that way, as JPEG
PROC ex_enc,32
 LOC _st,0
 LOC _z,8
 mov r12,rcx
 mov r13d,[rip+st_w]
 mov r14d,[rip+st_h]
 mov [rip+st_w],edx
 mov [rip+st_h],r8d
 xor r15d,r15d
1: mov qword ptr [rbp+_st],0
 inv CreateStreamOnHGlobal,0,1,_st
 test eax,eax
 js 8f
 inv png_enc,[rbp+_st],r12,+PF_BGR,3
 test eax,eax
 jz 7f
 com [rbp+_st],5,0,2,_z    # Seek: how long
 test eax,eax
 js 7f
 mov rax,[rbp+_z]
 mov [rip+ex_blen],rax
 cmp rax,1500000
 jb 3f
 test r15d,r15d
 jnz 3f
 inc r15d
 mov rcx,[rbp+_st]
 call rel
 lea rax,[rip+FMT_JPG]
 mov [rip+enc_fmt],rax
 jmp 1b
3: inv GetHGlobalFromStream,[rbp+_st],+ex_bhg
 test eax,eax
 js 7f
 inv GlobalLock,[rip+ex_bhg]
 test rax,rax
 jz 7f
 mov [rip+ex_blob],rax
 mov rax,[rbp+_st]
 mov [rip+ex_bst],rax
 mov [rip+ex_bext],r15d
 mov ebx,1
 jmp 9f
7: mov rcx,[rbp+_st]
 call rel
8: xor ebx,ebx
9: mov qword ptr [rip+enc_fmt],0
 mov [rip+st_w],r13d
 mov [rip+st_h],r14d
 mov eax,ebx
 LEAVE_
# ex_media: rcx, edx, r8d as ex_enc -> eax = number of the picture, now in the file, or 0
PROC ex_media
 mov r13d,r8d
 shl r13d,16
 movzx eax,dx
 or r13d,eax
 call ex_enc
 test eax,eax
 jz 8f
 inc dword ptr [rip+ex_med]
 mov ebx,[rip+ex_med]
 cmp ebx,65535
 jae 8f
 lea rax,[rip+ex_mext]
 mov ecx,[rip+ex_bext]
 mov [rax+rbx],cl
 lea rax,[rip+ex_mpx]
 mov [rax+rbx*4],r13d
 lea r12,[rip+ex_png]
 lea rdx,[rip+ex_jpg]
 test ecx,ecx
 cmovnz r12,rdx
 cmp dword ptr [rip+ex_kind],3
 je 3f
 STR rsi,"word"
 cmp dword ptr [rip+ex_kind],0
 je 2f
 STR rsi,"ppt"
 cmp dword ptr [rip+ex_kind],1
 je 2f
 STR rsi,"xl"
2: STR rdx,"%s/media/image%u.%s"
 inv wsprintfA,+ex_fmt,rdx,rsi,rbx,r12
 inv zp_add,+ex_fmt,[rip+ex_blob],[rip+ex_blen]
 jmp 4f
3: STR rcx,"BIN%04X.%S"
 call u8w
 inv wsprintfW,+ex_ps2,rax,rbx,r12
 inv hw_stream,[rip+ex_sbin],+ex_ps2,[rip+ex_blob],[rip+ex_blen]
4: inv GlobalUnlock,[rip+ex_bhg]
 mov rcx,[rip+ex_bst]
 call rel
 mov eax,ebx
 LEAVE_
8: mov dword ptr [rip+ex_err],1
 xor eax,eax
 LEAVE_
# ex_draw: ecx = page, edx = dots an inch -> ex_px (mk_pw x mk_ph), eax = 1
PROC ex_draw
 mov ebx,ecx
 mov [rip+shot_dpi],edx
 call ex_pxfree
 inv pg_pixels,rbx
 mov [rip+ex_px],rax
 test rax,rax
 setnz al
 movzx eax,al
 LEAVE_
ex_pxfree:
 mov rcx,[rip+ex_px]
 mov qword ptr [rip+ex_px],0
 jmp vfree
# ex_addim: ecx = number, rdx = box: a picture of the page
PROC ex_addim
 mov ebx,ecx
 mov rsi,rdx
 test ebx,ebx
 jz 9f
 EB eb_im
 mov ecx,32
 call eb_room
 movups xmm0,[rsi]
 movups [rax],xmm0
 mov [rax+16],ebx
9: LEAVE_
# ex_crop: rcx = XP, rdx = box: cut out of ex_px, into the file and the page's list
PROC ex_crop
 mov r12,rcx
 mov r13,rdx
 mov r8d,[r12+XP_W]
 mov r9d,[r12+XP_H]
 mov eax,[r13]
 imul rax,qword ptr [rip+ex_pw8]
 cqo
 idiv r8
 mov esi,eax               # x0
 mov eax,[r13+8]
 imul rax,qword ptr [rip+ex_pw8]
 cqo
 idiv r8
 mov r14d,eax              # x1
 mov eax,[r13+4]
 imul rax,qword ptr [rip+ex_ph8]
 cqo
 idiv r9
 mov edi,eax
 mov eax,[r13+12]
 imul rax,qword ptr [rip+ex_ph8]
 cqo
 idiv r9
 mov r15d,eax
 cmp r14d,[rip+mk_pw]
 cmovg r14d,[rip+mk_pw]
 cmp r15d,[rip+mk_ph]
 cmovg r15d,[rip+mk_ph]
 sub r14d,esi
 jle 9f
 sub r15d,edi
 jle 9f
 mov eax,r14d
 imul eax,r15d
 lea rax,[rax+rax*2]
 inv VirtualAlloc,0,rax,0x3000,4
 test rax,rax
 jz 8f
 mov rbx,rax
 mov r8d,[rip+mk_pw]
 lea r8,[r8+r8*2]          # a row of the page
 mov eax,edi
 imul rax,r8
 lea rcx,[rsi+rsi*2]
 add rax,rcx
 mov rdx,[rip+ex_px]
 add rdx,rax
 mov rdi,rbx
 mov r9d,r15d
2: mov rsi,rdx
 lea ecx,[r14+r14*2]
 rep movsb
 add rdx,r8
 dec r9d
 jnz 2b
 inv ex_media,rbx,r14,r15
 inv ex_addim,rax,r13
 mov rcx,rbx
 call vfree
 jmp 9f
8: mov dword ptr [rip+ex_err],1
9: LEAVE_
.data
 .p2align 3
ex_pw8: .quad 0
ex_ph8: .quad 0
.text

# ---- reading the pages ----------------------------------------------------------------------
# ex_box: rcx = 4 doubles in user space, rdx = out: 4 twips on the page, in order
PROC ex_box
 mov rbx,rcx
 mov rsi,rdx
 movsd xmm0,[rbx]
 movsd xmm1,[rbx+8]
 call u2p
 mulsd xmm0,[rip+c_ex15]
 mulsd xmm1,[rip+c_ex15]
 cvtsd2si edi,xmm0
 cvtsd2si r12d,xmm1
 movsd xmm0,[rbx+16]
 movsd xmm1,[rbx+24]
 call u2p
 mulsd xmm0,[rip+c_ex15]
 mulsd xmm1,[rip+c_ex15]
 cvtsd2si eax,xmm0
 cvtsd2si ecx,xmm1
 cmp edi,eax
 jle 1f
 xchg edi,eax
1: cmp r12d,ecx
 jle 2f
 xchg r12d,ecx
2: mov [rsi],edi
 mov [rsi+4],r12d
 mov [rsi+8],eax
 mov [rsi+12],ecx
 LEAVE_
# ex_face: rcx = FONT -> eax = XF_B, XF_I, XF_SERIF
PROC ex_face
 xor ebx,ebx
 test rcx,rcx
 jz 9f
 mov eax,[rcx+F_FLAGS]
 shr eax,2
 and eax,1
 mov ebx,eax
 mov rax,[rcx+F_DICT]
 DGETR BaseFont
 test rax,rax
 jz 9f
 mov rsi,rax
 call lex
 call mkkey
 .irp k,Ital,Obli
 STR rdx,"\k"
 call keyhas
 jne 1f
 or ebx,XF_I
1:
 .endr
 STR rdx,"Sans"
 call keyhas
 je 9f
 .irp k,Time,Seri,Bata,Gara,Geor,Camb,Minc,Song
 STR rdx,"\k"
 call keyhas
 je 7f
 .endr
 STR rdx,"Myeo"            # Myeongjo, Myungjo; Batang and Myeongjo in the Korean code page
 call keyhas
 je 7f
 STR rdx,"yung"
 call keyhas
 je 7f
 STR rdx,"#B9#D9"
 call keyhas
 jne 9f
7: or ebx,XF_SERIF
9: mov eax,ebx
 LEAVE_
# ex_colour: rcx = XR, rdx = XP: its colour, from the drawing: what differs most from the corner
PROC ex_colour
 mov r12,rcx
 mov r13,rdx
 mov dword ptr [r12+XR_COL],0
 cmp qword ptr [rip+ex_px],0
 je 9f
 mov r8d,[r13+XP_W]
 mov r9d,[r13+XP_H]
 .irp o,0,4,8,12
 movsxd rax,dword ptr [r12+\o]
 .if \o==0||\o==8
 imul rax,qword ptr [rip+ex_pw8]
 cqo
 idiv r8
 mov ecx,[rip+mk_pw]
 .else
 imul rax,qword ptr [rip+ex_ph8]
 cqo
 idiv r9
 mov ecx,[rip+mk_ph]
 .endif
 dec ecx
 cmp eax,ecx
 cmovg eax,ecx
 xor ecx,ecx
 test eax,eax
 cmovs eax,ecx
 .if \o==0
 mov esi,eax
 .elseif \o==4
 mov edi,eax
 .elseif \o==8
 mov r14d,eax
 .else
 mov r15d,eax
 .endif
 .endr
 mov ecx,[rip+mk_pw]
 lea r9,[rcx+rcx*2]
 mov eax,edi
 imul rax,r9
 lea rcx,[rsi+rsi*2]
 add rax,rcx
 mov r8,[rip+ex_px]
 add r8,rax                # the corner
 mov r10,r8
 xor r11d,r11d             # largest difference
 mov rbx,r8
1: cmp edi,r15d
 jg 4f
 mov rdx,r10
 mov r13d,esi
2: cmp r13d,r14d
 jg 3f
 xor eax,eax
 .irp o,0,1,2
 movzx ecx,byte ptr [rdx+\o]
 push rbx
 movzx ebx,byte ptr [r8+\o]
 sub ecx,ebx
 pop rbx
 mov dword ptr [rip+ex_num],ecx
 sar ecx,31
 xor [rip+ex_num],ecx
 sub [rip+ex_num],ecx
 add eax,[rip+ex_num]
 .endr
 cmp eax,r11d
 jle 21f
 mov r11d,eax
 mov rbx,rdx
21: add rdx,3
 inc r13d
 jmp 2b
3: add r10,r9
 inc edi
 jmp 1b
4: cmp r11d,60
 jl 9f
 movzx eax,byte ptr [rbx+2]
 shl eax,8
 mov al,[rbx+1]
 shl eax,8
 mov al,[rbx]
 mov ecx,eax               # nearly black is black
 and ecx,0xC0C0C0
 jz 9f
 mov [r12+XR_COL],eax
9: LEAVE_
# ex_boxes: rcx = XP: the pictures of the page just read -> eb_bx: parts that touch are one, tiny
#  ones and one behind the whole page are left out
PROC ex_boxes,16
 LOC _bx,0
 mov r12,rcx
 EB eb_bx
 lea r13,[rip+eb_bx]
 mov rax,[r13+8]
 sub rax,[r13]
 shr rax,4
 mov [r12+XP_BX0],eax
 xor ebx,ebx
1: cmp ebx,[rip+nimg]
 jae 9f
 mov eax,ebx
 shl eax,5
 lea rcx,[rip+imglist]
 add rcx,rax
 inc ebx
 inv ex_box,rcx,_bx
 xor eax,eax
 cmp [rbp+_bx],eax
 cmovl eax,[rbp+_bx]
 sub [rbp+_bx],eax
 xor eax,eax
 cmp [rbp+_bx+4],eax
 cmovl eax,[rbp+_bx+4]
 sub [rbp+_bx+4],eax
 mov eax,[r12+XP_W]
 cmp [rbp+_bx+8],eax
 cmovl eax,[rbp+_bx+8]
 mov [rbp+_bx+8],eax
 mov eax,[r12+XP_H]
 cmp [rbp+_bx+12],eax
 cmovl eax,[rbp+_bx+12]
 mov [rbp+_bx+12],eax
2: mov eax,[r12+XP_BX0]     # one it touches?
 shl rax,4
 add rax,[r13]
3: cmp rax,[r13+8]
 jae 5f
 mov ecx,[rbp+_bx]
 sub ecx,30
 cmp ecx,[rax+8]
 jg 4f
 mov ecx,[rax]
 sub ecx,30
 cmp ecx,[rbp+_bx+8]
 jg 4f
 mov ecx,[rbp+_bx+4]
 sub ecx,30
 cmp ecx,[rax+12]
 jg 4f
 mov ecx,[rax+4]
 sub ecx,30
 cmp ecx,[rbp+_bx+12]
 jg 4f
 movdqu xmm0,[rax]          # both together, instead of that one
 movdqu xmm1,[rbp+_bx]
 movdqa xmm2,xmm0
 pminsd xmm0,xmm1
 pmaxsd xmm2,xmm1
 movq [rbp+_bx],xmm0
 psrldq xmm2,8
 movq [rbp+_bx+8],xmm2
 mov rcx,[r13+8]
 movdqu xmm0,[rcx-16]
 movdqu [rax],xmm0
 sub rcx,16
 mov [r13+8],rcx
 jmp 2b
4: add rax,16
 jmp 3b
5: mov ecx,16
 call eb_room
 movdqu xmm0,[rbp+_bx]
 movdqu [rax],xmm0
 jmp 1b
9: mov eax,[r12+XP_BX0]    # which of them stay
 shl rax,4
 add rax,[r13]
 mov rdi,rax
91: cmp rax,[r13+8]
 jae 94f
 mov ecx,[rax+8]
 sub ecx,[rax]
 cmp ecx,120
 jl 93f
 mov edx,[rax+12]
 sub edx,[rax+4]
 cmp edx,120
 jl 93f
 cmp dword ptr [r12+XP_RN],0 # nearly the whole page, with text on it
 je 92f
 imul rcx,rdx
 mov r8d,[r12+XP_W]
 mov r9d,[r12+XP_H]
 imul r8,r9
 imul r8,r8,85
 imul rcx,rcx,100
 cmp rcx,r8
 jg 93f
92: movdqu xmm0,[rax]
 movdqu [rdi],xmm0
 add rdi,16
 inc dword ptr [r12+XP_BXN]
93: add rax,16
 jmp 91b
94: mov [r13+8],rdi
 LEAVE_
# ex_collect: ecx = page: XP, its runs, its boxes of pictures
PROC ex_masked             # ecx = page -> eax = 1 when a mask covers something there (2: cannot tell)
 inv ob_ensure,rcx
 test eax,eax
 jz 9f
 mov eax,[rip+ob_mask]
 LEAVE_
9: mov eax,2
 LEAVE_
PROC ex_collect,96
 LOC _bx,0
 LOC _f,16
 LOC _ff,24
 mov ebx,ecx
 EB eb_xp
 mov ecx,64
 call eb_room
 mov r12,rax
 mov rdi,rax
 xor eax,eax
 mov ecx,8
 rep stosq
 mov rax,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 mulsd xmm0,[rip+c_ex15]
 cvtsd2si eax,xmm0
 mov [r12+XP_W],eax
 mov rax,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 mulsd xmm0,[rip+c_ex15]
 cvtsd2si eax,xmm0
 mov [r12+XP_H],eax
 lea rcx,[rip+eb_xr]
 mov rax,[rcx+8]
 sub rax,[rcx]
 shr rax,6
 mov [r12+XP_R0],eax
 mov qword ptr [rbp+_f],0
 mov dword ptr [rip+tr_seen],0
 inv ex_masked,rbx         # what a mask covers must not come back as text: such a page is a picture
 cmp eax,1
 jne 1f
 inc dword ptr [rip+ex_nmask]
 jmp 70f
1: mov dword ptr [rip+tr_seen],0
 mov dword ptr [rip+an_page],-1
 inv analyze,rbx
 test eax,eax
 jz 70f
 mov eax,[rip+tr_seen]
 mov [r12+XP_TR],eax
 xor r13d,r13d
2: cmp r13d,[rip+nruns]
 jae 60f
 lea rax,[rip+runlist]
 mov rsi,[rax+r13*8]
 inc r13d
 mov ecx,[rsi+R_LEN]       # only blanks?
 mov rdx,[rsi+R_TEXT]
3: dec ecx
 js 2b
 movzx eax,word ptr [rdx+rcx*2]
 cmp eax,32
 jbe 3b
 cmp eax,0xA0
 je 3b
 cmp eax,0x3000
 je 3b
 lea rcx,[rsi+R_BOX]
 inv ex_box,rcx,_bx
 mov eax,[rbp+_bx]         # outside the page
 cmp eax,[r12+XP_W]
 jge 2b
 cmp dword ptr [rbp+_bx+8],0
 jle 2b
 mov eax,[rbp+_bx+4]
 cmp eax,[r12+XP_H]
 jge 2b
 cmp dword ptr [rbp+_bx+12],0
 jle 2b
 EB eb_xr
 mov ecx,XRSZ
 call eb_room
 mov r14,rax
 inc dword ptr [r12+XP_RN]
 movups xmm0,[rbp+_bx]
 movups [r14],xmm0
 mov eax,[rbp+_bx+4]
 add eax,[rbp+_bx+12]
 sar eax,1
 mov [r14+XR_CY],eax
 movsd xmm0,[rsi+R_SIZE]
 mulsd xmm0,[rip+c_ex20]
 cvtsd2si eax,xmm0
 mov ecx,20
 cmp eax,ecx
 cmovl eax,ecx
 mov [r14+XR_SZ],eax
 mov dword ptr [r14+XR_ROW],0
 mov rcx,[rsi+R_FONT]
 cmp rcx,[rbp+_f]
 je 4f
 mov [rbp+_f],rcx
 call ex_face
 mov [rbp+_ff],eax
4: mov r15d,[rbp+_ff]
 movsd xmm0,[rsi+R_X0]     # which way it reads on the page
 movsd xmm1,[rsi+R_Y0]
 call u2p
 movapd xmm6,xmm0
 movapd xmm7,xmm1
 movsd xmm0,[rsi+R_X1]
 movsd xmm1,[rsi+R_Y1]
 call u2p
 subsd xmm0,xmm6
 subsd xmm1,xmm7
 movapd xmm2,xmm1
 andpd xmm0,[rip+absmask]
 andpd xmm1,[rip+absmask]
 ucomisd xmm1,xmm0
 jbe 5f
 xorpd xmm3,xmm3
 mov eax,XF_UP
 mov ecx,XF_DOWN
 ucomisd xmm2,xmm3
 cmova eax,ecx
 or r15d,eax
5: mov [r14+XR_FL],r15d
 mov edi,[rsi+R_LEN]
 mov [r14+XR_LEN],edi
 EB eb_tx
 lea ecx,[rdi+rdi]
 call eb_room
 mov [r14+XR_TXT],rax
 mov ecx,edi
 mov rsi,[rsi+R_TEXT]
 mov rdi,rax
 rep movsw
 jmp 2b
60: inv ex_boxes,r12
70: inv ex_draw,rbx,150
 test eax,eax
 jz 90f
 mov eax,[rip+mk_pw]
 mov [rip+ex_pw8],rax
 mov eax,[rip+mk_ph]
 mov [rip+ex_ph8],rax
 cmp dword ptr [r12+XP_RN],0
 je 80f
 mov ebx,[r12+XP_R0]
 mov r13d,[r12+XP_RN]
 shl rbx,6
 add rbx,[rip+eb_xr]
71: inv ex_colour,rbx,r12
 add rbx,XRSZ
 dec r13d
 jnz 71b
 jmp 90f
80: inv ex_wholepage,r12   # no text: a picture of all of it
90: call ex_pxfree
 LEAVE_
PROC ex_wholepage,16       # rcx = XP: ex_px is a picture of the page
 LOC _bx,0
 mov r12,rcx
 xor eax,eax
 mov [rbp+_bx],rax
 mov rax,[r12+XP_W]
 mov [rbp+_bx+8],rax
 lea rcx,[rip+eb_im]
 mov rax,[rcx+8]
 sub rax,[rcx]
 shr rax,5
 mov [r12+XP_IM0],eax
 inv ex_media,[rip+ex_px],"dword ptr [rip+mk_pw]","dword ptr [rip+mk_ph]"
 test eax,eax
 jz 9f
 inv ex_addim,rax,_bx
 mov dword ptr [r12+XP_IMN],1
9: LEAVE_

# ---- the pages without their text -----------------------------------------------------------
PROC ex_hide               # (guarded) every page starts with "3 Tr": text that does not show
 call tx_begin
 call newnum
 mov r12d,eax
 call tx_obj
 call st_begin
 call st_data
 WS "3 Tr\n"
 call st_end
 xor r13d,r13d
2: cmp r13d,[rip+npages]
 jae 9f
 BZ_BEAT
 inv page_find,r13
 inc r13d
 mov eax,[rip+pg_num]
 test eax,eax
 jz 2b
 call tx_obj
 WS "<< "
 inv dict_copy,[rip+pg_ptr],+sk_contents
 WS "/Contents ["
 mov eax,r12d
 call wref
 mov rax,[rip+pg_ptr]
 DGET Contents
 mov rbx,rax
 test rax,rax
 jz 6f
 call resolve
 test rax,rax
 jz 6f
 mov rsi,rax
 call skipws
 cmp al,'['
 je 3f
 mov rsi,rbx
 call skipval
 mov rcx,rsi
 jmp 4f
3: lea rbx,[rsi+1]
 call skipval
 lea rcx,[rsi-1]
4: mov rdx,rbx
 sub rcx,rbx
 call wmem
6: WS "]\n>>\nendobj\n"
 jmp 2b
9: call tx_end
 mov eax,1
 LEAVE_
PROC ex_hideon             # -> eax = 1: the document is that revision now
 mov rax,[rip+doclen]
 mov [rip+ex_oldlen],rax
 mov qword ptr [rip+ex_keep],0
 mov eax,[rip+hist_n]      # what can be redone lies behind the document
 lea rax,[rax+rax*2]
 lea rdx,[rip+hist]
 mov rbx,[rdx+rax*8]
 mov eax,[rip+hist_n]
 cmp eax,[rip+hist_i]
 je 2f
 sub rbx,[rip+doclen]
 jbe 2f
 add rbx,16
 mov [rip+ex_keepn],rbx
 inv VirtualAlloc,0,rbx,0x3000,4
 test rax,rax
 jz 9f
 mov [rip+ex_keep],rax
 mov rdi,rax
 mov rsi,[rip+docbuf]
 add rsi,[rip+doclen]
 mov rcx,rbx
 rep movsb
2: mov dword ptr [rip+ex_hid],1
 inv analyze,0             # (the index of the objects is there then)
 lea rax,[rip+ex_hide]
 call guard
 test eax,eax
 jz 8f
 mov dword ptr [rip+ed_struct],0
 call doc_changed
 test eax,eax
 js 8f
 mov eax,1
 LEAVE_
8: call src_free
 call ex_hideoff
9: xor eax,eax
 LEAVE_
PROC ex_hideoff
 cmp dword ptr [rip+ex_hid],0
 je 9f
 mov dword ptr [rip+ex_hid],0
 mov rax,[rip+ex_oldlen]
 mov [rip+doclen],rax
 mov rsi,[rip+ex_keep]
 test rsi,rsi
 jz 2f
 mov rdi,[rip+docbuf]
 add rdi,rax
 mov rcx,[rip+ex_keepn]
 rep movsb
 mov rcx,[rip+ex_keep]
 mov qword ptr [rip+ex_keep],0
 call vfree
2: mov dword ptr [rip+ed_struct],0
 call doc_changed
9: LEAVE_
# ex_second: ecx = page: its pictures, without the text
PROC ex_second
 mov ebx,ecx
 mov r12d,ecx
 shl r12,6
 add r12,[rip+eb_xp]
 cmp dword ptr [r12+XP_RN],0
 jne 2f
1: call ex_pxfree           # (nothing to look for: only the runs)
 inv tb_page,r12
 LEAVE_
2: inv ex_draw,rbx,150
 test eax,eax
 jz 1b
 inv tb_page,r12
 cmp dword ptr [rip+ex_kind],2
 je 8f
 cmp dword ptr [rip+ex_textin],0
 jne 8f
 mov eax,[rip+mk_pw]
 mov [rip+ex_pw8],rax
 mov eax,[rip+mk_ph]
 mov [rip+ex_ph8],rax
 cmp dword ptr [rip+ex_kind],1
 jne 4f
 cmp dword ptr [r12+XP_TR],0
 jne 4f
 mov rdi,[rip+ex_px]       # slides: all of it, unless it is white
 mov eax,[rip+mk_pw]
 imul eax,[rip+mk_ph]
 lea ecx,[rax+rax*2]
 mov al,0xFF
 repe scasb
 je 8f
 inv ex_wholepage,r12
 jmp 8f
4: lea rcx,[rip+eb_im]
 mov rax,[rcx+8]
 sub rax,[rcx]
 shr rax,5
 mov [r12+XP_IM0],eax
 xor r13d,r13d
5: cmp r13d,[r12+XP_BXN]
 jae 6f
 mov edx,[r12+XP_BX0]
 add edx,r13d
 shl rdx,4
 add rdx,[rip+eb_bx]
 inv ex_crop,r12,rdx
 inc r13d
 jmp 5b
6: lea rcx,[rip+eb_im]
 mov rax,[rcx+8]
 sub rax,[rcx]
 shr rax,5
 sub eax,[r12+XP_IM0]
 mov [r12+XP_IMN],eax
8: call ex_pxfree
LEAVE_

# ---- lines ----------------------------------------------------------------------------------
PROC ex_sort               # ex_ord by XR_KEY (Shell's way)
 mov ebx,[rip+ex_on]
 lea rsi,[rip+ex_ord]
1: shr ebx,1
 jz 9f
 mov ecx,ebx
2: cmp ecx,[rip+ex_on]
 jae 1b
 mov rdx,[rsi+rcx*8]
 mov r8,[rdx+XR_KEY]
 mov edi,ecx
3: mov eax,edi
 sub eax,ebx
 js 4f
 mov r9,[rsi+rax*8]
 cmp [r9+XR_KEY],r8
 jle 4f
 mov [rsi+rdi*8],r9
 mov edi,eax
 jmp 3b
4: mov [rsi+rdi*8],rdx
 inc ecx
 jmp 2b
9: LEAVE_
ex_rekey:                  # by row, then from left to right
 mov ecx,[rip+ex_on]
 lea rdx,[rip+ex_ord]
1: dec ecx
 js 9f
 mov r8,[rdx+rcx*8]
 movsxd rax,dword ptr [r8+XR_ROW]
 shl rax,32
 movsxd r9,dword ptr [r8+XR_L]
 lea rax,[rax+r9+0x1000000]
 mov [r8+XR_KEY],rax
 jmp 1b
9: ret
# ex_gutter: ecx = x, edx = width of the page: is x the gap between two columns of running text?
#  -> eax = how many lines it parts (0 no), r8d, r9d = first and last row
PROC ex_gutter,96
 LOC _best,0
 LOC _bs,4
 LOC _be,8
 LOC _s,12                 # of the stretch being looked at, sides one behind the other:
 LOC _e,16
 LOC _nn,20                # lines
 LOC _sum,28               # their widths together
 LOC _lo,36
 LOC _hi,44
 LOC _rl,52                # of the row
 LOC _rr,60
 LOC _wide,68
 mov r12d,ecx
 mov [rbp+_wide],edx
 mov dword ptr [rbp+_best],0
 call .Lgu_clear
 xor ebx,ebx
2: cmp ebx,[rip+ex_on]
 jae 7f
 lea rax,[rip+ex_ord]
 mov rdx,[rax+rbx*8]
 mov esi,[rdx+XR_ROW]
 mov dword ptr [rbp+_rl],0x7FFFFFFF
 mov dword ptr [rbp+_rl+4],0x7FFFFFFF
 mov dword ptr [rbp+_rr],0x80000000
 mov dword ptr [rbp+_rr+4],0x80000000
 xor edi,edi               # crossed
3: mov eax,[rdx+XR_L]
 mov ecx,[rdx+XR_R]
 xor r8d,r8d
 lea r9d,[r12-110]
 cmp ecx,r9d
 jle 4f
 inc r8d
 lea r9d,[r12+110]
 cmp eax,r9d
 jge 4f
 mov edi,1
4: cmp eax,[rbp+_rl+r8*4]
 jge 41f
 mov [rbp+_rl+r8*4],eax
41: cmp ecx,[rbp+_rr+r8*4]
 jle 42f
 mov [rbp+_rr+r8*4],ecx
42: inc ebx
 cmp ebx,[rip+ex_on]
 jae 5f
 lea rax,[rip+ex_ord]
 mov rdx,[rax+rbx*8]
 cmp [rdx+XR_ROW],esi
 je 3b
5: test edi,edi
 jnz 6f
 cmp dword ptr [rbp+_s],0
 jge 51f
 mov [rbp+_s],esi
51: mov [rbp+_e],esi
 xor r8d,r8d
52: mov eax,[rbp+_rl+r8*4]
 mov ecx,[rbp+_rr+r8*4]
 cmp eax,ecx
 jge 53f
 inc dword ptr [rbp+_nn+r8*4]
 mov edx,ecx
 sub edx,eax
 add [rbp+_sum+r8*4],edx
 cmp eax,[rbp+_lo+r8*4]
 jge 521f
 mov [rbp+_lo+r8*4],eax
521: cmp ecx,[rbp+_hi+r8*4]
 jle 53f
 mov [rbp+_hi+r8*4],ecx
53: inc r8d
 cmp r8d,2
 jb 52b
 jmp 2b
6: call .Lgu_judge
 call .Lgu_clear
 jmp 2b
7: call .Lgu_judge
 mov eax,[rbp+_best]
 mov r8d,[rbp+_bs]
 mov r9d,[rbp+_be]
 LEAVE_
.Lgu_clear:
 xor eax,eax
 mov dword ptr [rbp+_s],-1
 mov [rbp+_nn],rax
 mov [rbp+_sum],rax
 mov dword ptr [rbp+_lo],0x7FFFFFFF
 mov dword ptr [rbp+_lo+4],0x7FFFFFFF
 mov dword ptr [rbp+_hi],0x80000000
 mov dword ptr [rbp+_hi+4],0x80000000
 ret
.Lgu_judge:                # both sides: 6 lines or more, wide enough, most of them full
 xor r8d,r8d
.Lgu_side:
 mov ecx,[rbp+_nn+r8*4]
 cmp ecx,6
 jl .Lgu_no
 mov eax,[rbp+_sum+r8*4]
 xor edx,edx
 div ecx
 mov ecx,[rbp+_hi+r8*4]
 sub ecx,[rbp+_lo+r8*4]
 lea eax,[rax+rax*4]
 lea edx,[rcx+rcx*2]
 cmp eax,edx               # 60 %
 jl .Lgu_no
 shl ecx,2
 cmp ecx,[rbp+_wide]
 jl .Lgu_no
 inc r8d
 cmp r8d,2
 jb .Lgu_side
 mov eax,[rbp+_nn]
 add eax,[rbp+_nn+4]
 cmp eax,[rbp+_best]
 jle .Lgu_no
 mov [rbp+_best],eax
 mov eax,[rbp+_s]
 mov [rbp+_bs],eax
 mov eax,[rbp+_e]
 mov [rbp+_be],eax
.Lgu_no:
 ret
# ex_layout: rcx = XP, edx = 1: two columns are read one after the other -> ex_ord, ex_rows
PROC ex_layout
 mov r12,rcx
 mov r13d,edx
 mov ecx,[r12+XP_RN]
 mov dword ptr [rip+ex_on],0
 mov dword ptr [rip+ex_rn],0
 test ecx,ecx
 jz 99f
 mov r10d,[rip+ex_only]
 mov eax,[r12+XP_R0]
 shl rax,6
 add rax,[rip+eb_xr]
 lea rdx,[rip+ex_ord]
1: cmp [rax+XR_CELL],r10d   # from the top down first
 jne 11f
 mov [rdx],rax
 inc dword ptr [rip+ex_on]
 add rdx,8
 movsxd r8,dword ptr [rax+XR_CY]
 shl r8,32
 movsxd r9,dword ptr [rax+XR_L]
 lea r8,[r8+r9+0x1000000]
 mov [rax+XR_KEY],r8
 and dword ptr [rax+XR_FL],~(XF_SP|XF_GAP|XF_SKIP)
11: add rax,XRSZ
 dec ecx
 jnz 1b
 cmp dword ptr [rip+ex_on],0
 je 99f
 call ex_sort
 xor ebx,ebx               # which stand in one row
 xor esi,esi               # row
 lea rdi,[rip+ex_ord]
 mov r14d,0x80000000       # its height on the page, its size
 mov r15d,1
2: mov rdx,[rdi+rbx*8]
 mov eax,[rdx+XR_CY]
 test dword ptr [rdx+XR_FL],XF_UP|XF_DOWN|XF_TAB
 jnz 3f
 cmp r14d,0x80000000
 je 3f
 mov ecx,eax
 sub ecx,r14d
 mov r8d,[rdx+XR_SZ]
 cmp r8d,r15d
 cmovg r8d,r15d
 imul r8d,r8d,45
 imul ecx,ecx,100
 cmp ecx,r8d
 jle 4f
3: inc esi
 mov r14d,eax
 mov r15d,[rdx+XR_SZ]
 test dword ptr [rdx+XR_FL],XF_UP|XF_DOWN|XF_TAB
 jz 4f
 mov r14d,0x80000000
4: mov [rdx+XR_ROW],esi
 inc ebx
 cmp ebx,[rip+ex_on]
 jb 2b
 call ex_rekey
 call ex_sort
 test r13d,r13d
 jz 6f
 mov dword ptr [rip+ex_bxs],0 # two columns?
 mov ebx,35
5: mov eax,[r12+XP_W]
 imul eax,ebx
 cdq
 mov ecx,100
 idiv ecx
 mov r14d,eax
 inv ex_gutter,rax,"dword ptr [r12+XP_W]"
 cmp eax,[rip+ex_bxs]
 jle 51f
 mov [rip+ex_bxs],eax
 mov [rip+ex_bx1],r14d
 mov [rip+ex_bs],r8d
 mov [rip+ex_be],r9d
51: inc ebx
 cmp ebx,65
 jbe 5b
 cmp dword ptr [rip+ex_bxs],0
 je 6f
 xor ecx,ecx
52: mov rdx,[rdi+rcx*8]
 mov eax,[rdx+XR_ROW]
 cmp eax,[rip+ex_bs]
 jl 54f
 cmp eax,[rip+ex_be]
 jg 53f
 add eax,100000
 mov r8d,[rdx+XR_L]
 cmp r8d,[rip+ex_bx1]
 jl 54f
 add eax,100000
 jmp 54f
53: add eax,300000
54: mov [rdx+XR_ROW],eax
 inc ecx
 cmp ecx,[rip+ex_on]
 jb 52b
 call ex_rekey
 call ex_sort
6: xor ebx,ebx             # the rows, and the gaps in them
 lea rsi,[rip+ex_rows]
 mov eax,0x7FFFFFFF
 .irp o,0,4,8,12
 mov [rip+ex_gl+\o],eax
 mov dword ptr [rip+ex_gr+\o],0
 .endr
7: cmp ebx,[rip+ex_on]
 jae 99f
 mov rdx,[rdi+rbx*8]
 mov r14d,[rdx+XR_ROW]
 mov [rsi+RW_I0],ebx
 mov eax,[rdx+XR_L]
 mov [rsi+RW_L],eax
 mov eax,[rdx+XR_R]
 mov [rsi+RW_R],eax
 mov eax,[rdx+XR_CY]
 mov [rsi+RW_CY],eax
 mov eax,[rdx+XR_SZ]
 mov [rsi+RW_SZ],eax
 mov eax,[rdx+XR_FL]
 and eax,XF_B|XF_UP|XF_DOWN|XF_TAB
 mov [rsi+RW_FL],eax
 mov r15,rdx               # the one before
8: inc ebx
 cmp ebx,[rip+ex_on]
 jae 9f
 mov rdx,[rdi+rbx*8]
 cmp [rdx+XR_ROW],r14d
 jne 9f
 mov eax,[rdx+XR_L]        # the same once more, a little aside: only for bold
 sub eax,[r15+XR_L]
 shl eax,3
 cmp eax,[r15+XR_SZ]
 jg 82f
 mov ecx,[rdx+XR_LEN]
 cmp ecx,[r15+XR_LEN]
 jne 82f
 push rsi
 push rdi
 mov rsi,[rdx+XR_TXT]
 mov rdi,[r15+XR_TXT]
 repe cmpsw
 pop rdi
 pop rsi
 jne 82f
 or dword ptr [rdx+XR_FL],XF_SKIP
 or dword ptr [r15+XR_FL],XF_B
 jmp 8b
82: mov eax,[rdx+XR_L]
 sub eax,[rsi+RW_R]
 mov ecx,[rdx+XR_SZ]
 cmp ecx,[r15+XR_SZ]
 cmovl ecx,[r15+XR_SZ]
 imul r8d,eax,10
 imul r9d,ecx,13
 cmp r8d,r9d
 jle 83f
 or dword ptr [rdx+XR_FL],XF_GAP
 or dword ptr [rsi+RW_FL],XF_GAP
 jmp 85f
83: imul r8d,eax,100
 imul r9d,ecx,18
 cmp r8d,r9d
 jle 85f
 mov r8,[rdx+XR_TXT]
 cmp word ptr [r8],32
 je 85f
 mov r8,[r15+XR_TXT]
 mov eax,[r15+XR_LEN]
 cmp word ptr [r8+rax*2-2],32
 je 85f
 or dword ptr [rdx+XR_FL],XF_SP
85: mov eax,[rdx+XR_R]
 cmp eax,[rsi+RW_R]
 jle 86f
 mov [rsi+RW_R],eax
86: mov eax,[rdx+XR_SZ]
 cmp eax,[rsi+RW_SZ]
 jle 87f
 mov [rsi+RW_SZ],eax
 mov eax,[rdx+XR_CY]
 mov [rsi+RW_CY],eax
87: mov r15,rdx
 jmp 8b
9: mov [rsi+RW_I1],ebx
 mov eax,r14d
 xor edx,edx
 mov ecx,100000
 div ecx
 mov [rsi+RW_G],eax
 test dword ptr [rsi+RW_FL],XF_TAB
 jnz 92f
 lea rcx,[rip+ex_gl]
 mov edx,[rsi+RW_L]
 cmp edx,[rcx+rax*4]
 jge 91f
 mov [rcx+rax*4],edx
91: lea rcx,[rip+ex_gr]
 mov edx,[rsi+RW_R]
 cmp edx,[rcx+rax*4]
 jle 92f
 mov [rcx+rax*4],edx
92: add rsi,32
 inc dword ptr [rip+ex_rn]
 jmp 7b
99: LEAVE_

# ---- paragraphs (docx, hwp) -----------------------------------------------------------------
# ex_bullet: rcx = XR -> eax = 1 when the line starts an item of a list
ex_bullet:
 mov r8,[rcx+XR_TXT]
 mov r9d,[rcx+XR_LEN]
1: movzx eax,word ptr [r8]
 cmp eax,32
 ja 2f
 add r8,2
 dec r9d
 jg 1b
 jmp 8f
2: lea r10,[rip+ex_buls]
3: movzx edx,word ptr [r10]
 test edx,edx
 jz 4f
 add r10,2
 cmp edx,eax
 jne 3b
 jmp 9f
4: sub eax,0x2460          # circled numbers
 cmp eax,0x9F
 jbe 9f
 mov edx,4                 # "1.", "12)", "a."
5: add r8,2
 dec r9d
 jle 8f
 movzx eax,word ptr [r8]
 cmp eax,'.'
 je 9f
 cmp eax,')'
 je 9f
 sub eax,'0'
 cmp eax,9
 ja 8f
 dec edx
 jnz 5b
8: xor eax,eax
 ret
9: mov eax,1
 ret
.section .rdata,"dr"
 .p2align 1
ex_buls: .short 0x2022,0xB7,'-',0x25CB,0x25CF,0x25A1,0x25A0,0x25E6,0x25AA,0x203B,0x25C7,0x25C6,0x25B6,0x261E,'*','(',0x2013,0x25AB,0x3147,0x2752,0x3010,'<','[',0
.text
# ex_join: rcx = row, rdx = the row under it, r8d = left end of the lines so far (or -1),
#  r9d = their distance (or 0) -> eax = 1 when both are lines of one paragraph
PROC ex_join
 mov rsi,rcx
 mov rdi,rdx
 mov r12d,r8d
 mov r13d,r9d
 mov eax,[rsi+RW_FL]
 mov ecx,[rdi+RW_FL]
 mov edx,eax
 or edx,ecx
 test edx,XF_GAP|XF_UP|XF_DOWN|XF_TAB
 jnz 8f
 xor eax,ecx
 test eax,XF_B
 jnz 8f
 mov eax,[rsi+RW_G]
 cmp eax,[rdi+RW_G]
 jne 8f
 mov ebx,[rsi+RW_SZ]
 mov eax,[rdi+RW_SZ]       # one size
 sub eax,ebx
 cdq
 xor eax,edx
 sub eax,edx
 imul eax,eax,10
 cmp eax,ebx
 jg 8f
 mov eax,[rdi+RW_CY]       # close enough, and as far as the lines before
 sub eax,[rsi+RW_CY]
 jle 8f
 imul ecx,eax,10
 imul edx,ebx,21
 cmp ecx,edx
 jg 8f
 test r13d,r13d
 jz 2f
 sub eax,r13d
 cdq
 xor eax,edx
 sub eax,edx
 shl eax,3
 cmp eax,r13d
 jg 8f
2: mov edx,[rsi+RW_G]       # the upper one goes to the end of the line
 lea rcx,[rip+ex_gr]
 mov eax,[rcx+rdx*4]
 mov r8d,eax
 sub eax,[rsi+RW_R]
 mov r14d,eax              # what was left: too little for the first word of the lower one?
 mov r15d,r8d
 mov ecx,[rdi+RW_I0]
 lea r8,[rip+ex_ord]
 mov r8,[r8+rcx*8]
 mov r9,[r8+XR_TXT]
 xor ecx,ecx
21: cmp ecx,[r8+XR_LEN]
 jae 22f                   # (the word may go on in the next run: three letters' height then)
 cmp word ptr [r9+rcx*2],32
 jbe 23f
 inc ecx
 jmp 21b
22: lea ecx,[rbx+rbx*2]
 jmp 24f
23: mov eax,[r8+XR_R]
 sub eax,[r8+XR_L]
 imul eax,ecx
 cdq
 idiv dword ptr [r8+XR_LEN]
 mov ecx,ebx
 shr ecx,1
 add ecx,eax
24: mov r8d,r15d
 mov edx,[rsi+RW_G]
 cmp r14d,ecx
 jg 8f
 lea rcx,[rip+ex_gl]
 sub r8d,[rcx+rdx*4]
 mov eax,[rsi+RW_R]
 sub eax,[rsi+RW_L]
 imul eax,eax,5
 add r8d,r8d
 cmp eax,r8d
 jl 8f
 mov eax,[rdi+RW_L]
 cmp r12d,0
 jl 3f
 sub eax,r12d              # the lower one starts where the lines do
 cdq
 xor eax,edx
 sub eax,edx
 cmp eax,ebx
 jg 8f
 jmp 4f
3: sub eax,[rsi+RW_L]
 lea ecx,[rbx+rbx*2]
 cmp eax,ecx
 jg 8f
 neg ecx
 cmp eax,ecx
 jl 8f
4: mov eax,[rdi+RW_I0]
 lea rcx,[rip+ex_ord]
 mov rcx,[rcx+rax*8]
 call ex_bullet
 xor eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# ex_dark: docx and hwp have no coloured grounds: text that would not show on white is black there
ex_dark:
 lea rdx,[rip+eb_xr]
 mov rcx,[rdx]
 mov rdx,[rdx+8]
1: cmp rcx,rdx
 jae 3f
 test dword ptr [rcx+XR_FL],XF_TAB
 jnz 2f
 mov eax,[rcx+XR_CELL]     # (cells of tables have their ground)
 test eax,eax
 jz 11f
 dec eax
 shl rax,6
 add rax,[rip+eb_tc]
 cmp dword ptr [rax+TC_FILL],-1
 jne 2f
11: mov eax,[rcx+XR_COL]
 movzx r8d,al              # brightness: 1 red, 2 green, 1 blue
 shr eax,8
 movzx r9d,al
 lea r8d,[r8+r9*2]
 shr eax,8
 add r8d,eax
 cmp r8d,205*4
 jb 2f
 mov dword ptr [rcx+XR_COL],0
2: add rcx,XRSZ
 jmp 1b
3: ret
# ex_flow: ecx = page, rdx = what writes a paragraph (pa_*)
PROC ex_flow
 mov r15,rdx
 mov r12d,ecx
 shl r12,6
 add r12,[rip+eb_xp]
 mov eax,[rip+ex_mt]
 mov [rip+ex_y],eax
 mov dword ptr [rip+ex_new],1
 mov [rip+fl_xp],r12
 mov dword ptr [rip+fl_cell],0
 mov eax,[rip+ex_ml]
 mov [rip+fl_ml],eax
 inv ex_layout,r12,1
 mov rcx,r15
 call ex_paras
 cmp dword ptr [rip+ex_new],0 # nothing to read on it: a paragraph for its pictures
 je 99f
 mov ecx,240
 call ex_empty
 call r15
 mov dword ptr [rip+ex_new],0
99: LEAVE_
ex_empty:                  # ecx = height: pa_* describe an empty paragraph
 xor eax,eax
 mov dword ptr [rip+pa_a],1
 mov [rip+pa_z],eax
 mov [rip+pa_l],eax
 mov [rip+pa_first],eax
 mov [rip+pa_r],eax
 mov [rip+pa_before],eax
 mov [rip+pa_both],eax
 mov [rip+pa_tn],eax
 mov [rip+pa_al],eax
 mov dword ptr [rip+pa_sc],100
 mov [rip+pa_line],ecx
 ret
# ex_cell_flow: ecx = cell, rdx = what writes a paragraph: the text in it
PROC ex_cell_flow
 mov ebx,ecx
 mov r15,rdx
 mov r12d,ecx
 shl r12,6
 add r12,[rip+eb_tc]
 call ex_push
 inc ebx
 mov [rip+ex_only],ebx
 inv ex_layout,[rip+fl_xp],0
 mov dword ptr [rip+ex_only],0
 mov eax,[r12+TC_L]
 add eax,TC_PAD
 mov [rip+fl_l],eax
 mov [rip+fl_ml],eax
 mov ecx,[r12+TC_R]
 sub ecx,TC_PAD
 mov [rip+fl_r],ecx
 mov [rip+ex_gr],ecx       # a line is full when it ends at the cell's edge
 mov dword ptr [rip+fl_cell],1
 mov eax,[r12+TC_T]
 mov [rip+ex_y],eax
 mov eax,[r12+TC_VA]
 mov [rip+fl_nb],eax
 mov dword ptr [rip+fl_n],0
 mov rcx,r15
 call ex_paras
 cmp dword ptr [rip+fl_n],0
 jne 8f
 mov ecx,[r12+TC_B]
 sub ecx,[r12+TC_T]
 mov eax,240
 cmp ecx,eax
 cmovg ecx,eax
 mov eax,20
 cmp ecx,eax
 cmovl ecx,eax
 call ex_empty
 inc dword ptr [rip+fl_n]
 call r15
8: mov ebx,[rip+fl_n]
 call ex_pop
 mov [rip+fl_n],ebx
 LEAVE_
# ex_push, ex_pop: the layout at work is put aside for another one
PROC ex_push
 EB eb_sv
 mov ebx,[rip+ex_on]
 shl ebx,3
 inv xmem,+ex_ord,rbx
 mov ebx,[rip+ex_rn]
 shl ebx,5
 inv xmem,+ex_rows,rbx
 .irp v,ex_on,ex_rn,ex_y,fl_ml,fl_cell,fl_l,fl_r,fl_nb,fl_n
 mov ecx,[rip+\v]
 call xw4
 .endr
 inv xmem,+ex_gl,32
 EB eb_doc
 LEAVE_
PROC ex_pop
 EB eb_sv
 mov rbx,[rip+eb_sv+8]
 sub rbx,32
 movups xmm0,[rbx]
 movups [rip+ex_gl],xmm0
 movups xmm0,[rbx+16]
 movups [rip+ex_gr],xmm0
 .irp v,fl_n,fl_nb,fl_r,fl_l,fl_cell,fl_ml,ex_y,ex_rn,ex_on
 sub rbx,4
 mov eax,[rbx]
 mov [rip+\v],eax
 .endr
 mov ecx,[rip+ex_rn]
 shl ecx,5
 sub rbx,rcx
 mov rsi,rbx
 lea rdi,[rip+ex_rows]
 rep movsb
 mov ecx,[rip+ex_on]
 shl ecx,3
 sub rbx,rcx
 mov rsi,rbx
 lea rdi,[rip+ex_ord]
 rep movsb
 mov [rip+eb_sv+8],rbx
 EB eb_doc
 LEAVE_
# ex_paras: rcx = what writes a paragraph: the rows of the layout
PROC ex_paras
 mov r15,rcx
 mov r12,[rip+fl_xp]
 xor ebx,ebx
1: cmp ebx,[rip+ex_rn]
 jae 99f
 mov [rip+pa_a],ebx
 mov eax,ebx
 shl eax,5
 lea rsi,[rip+ex_rows]
 add rsi,rax               # the first line
 mov rdi,rsi               # the last so far
 test dword ptr [rsi+RW_FL],XF_TAB
 jz 11f
 inc ebx
 mov eax,[rsi+RW_I0]
 lea rcx,[rip+ex_ord]
 mov rax,[rcx+rax*8]
 mov ecx,[rax+XR_COL]
 mov edi,ecx
 mov eax,[rsi+RW_CY]       # from the paragraph before to it
 sub eax,[rip+ex_y]
 mov edx,20
 cmp eax,edx
 cmovl eax,edx
 mov edx,eax
 call [rip+ex_tbw]
 mov dword ptr [rip+ex_new],0
 shl rdi,6
 add rdi,[rip+eb_tb]
 mov eax,[rdi+TB_B]
 mov [rip+ex_y],eax
 jmp 1b
11:
 mov r13d,-1
 xor r14d,r14d
2: lea eax,[rbx+1]
 cmp eax,[rip+ex_rn]
 jae 3f
 lea rdx,[rdi+32]
 inv ex_join,rdi,rdx,r13,r14
 test eax,eax
 jz 3f
 add rdi,32
 inc ebx
 cmp r13d,0
 jge 2b
 mov r13d,[rdi+RW_L]
 mov r14d,[rdi+RW_CY]
 sub r14d,[rsi+RW_CY]
 jmp 2b
3: mov [rip+pa_z],ebx
 inc ebx
 mov eax,[rsi+RW_SZ]       # the distance of its lines
 imul eax,eax,5
 sar eax,2
 mov ecx,ebx
 sub ecx,[rip+pa_a]
 dec ecx
 jz 31f
 mov eax,[rdi+RW_CY]
 sub eax,[rsi+RW_CY]
 xor edx,edx
 div ecx
31: mov ecx,20
 cmp eax,ecx
 cmovl eax,ecx
 mov [rip+pa_line],eax
 mov ecx,eax
 sar ecx,1
 mov edx,[rsi+RW_CY]
 sub edx,ecx
 sub edx,[rip+ex_y]
 xor ecx,ecx
 test edx,edx
 cmovs edx,ecx
 cmp dword ptr [rsi+RW_G],2 # the second column goes on under the first
 jne 32f
 cmp edx,1440
 jle 32f
 xor edx,edx
32: mov [rip+pa_before],edx
 mov ecx,ebx
 sub ecx,[rip+pa_a]
 imul ecx,eax
 add ecx,edx
 add [rip+ex_y],ecx
 mov eax,[rsi+RW_L]
 cmp r13d,0
 cmovge eax,r13d
 mov ecx,[rsi+RW_L]
 sub ecx,eax
 mov [rip+pa_first],ecx
 mov edx,[rsi+RW_G]
 cmp edx,2                 # its column starts at the margin
 jne 33f
 lea rcx,[rip+ex_gl]
 sub eax,[rcx+rdx*4]
 jmp 34f
33: sub eax,[rip+fl_ml]
34: xor ecx,ecx
 test eax,eax
 cmovs eax,ecx
 mov [rip+pa_l],eax
 mov dword ptr [rip+pa_r],0
 mov dword ptr [rip+pa_both],0
 mov dword ptr [rip+pa_tn],0
 cmp rsi,rdi
 je 4f
 mov dword ptr [rip+pa_both],1
 jmp 6f
4: test dword ptr [rsi+RW_FL],XF_GAP # cells: where each of them starts
 jz 6f
 mov ecx,[rsi+RW_I0]
 lea r8,[rip+ex_ord]
 lea r9,[rip+pa_tab]
5: cmp ecx,[rsi+RW_I1]
 jae 6f
 mov rdx,[r8+rcx*8]
 inc ecx
 test dword ptr [rdx+XR_FL],XF_GAP
 jz 5b
 mov eax,[rip+pa_tn]
 cmp eax,19
 jae 6f
 mov edx,[rdx+XR_L]
 sub edx,[rip+fl_ml]
 cmp edx,0
 jle 5b
 mov [r9+rax*4],edx
 inc dword ptr [rip+pa_tn]
 jmp 5b
6: mov dword ptr [rip+pa_al],0
 mov dword ptr [rip+pa_sc],100
 inc dword ptr [rip+fl_n]
 cmp dword ptr [rip+fl_cell],0
 je 7f
 cmp dword ptr [rip+fl_nb],0
 je 61f
 mov dword ptr [rip+fl_nb],0
 mov dword ptr [rip+pa_before],0
61: call ex_align
7: call r15
 mov dword ptr [rip+ex_new],0
 jmp 1b
99: LEAVE_
# ex_align: how the lines pa_a to pa_z stand in their cell, and whether they are too long for it
PROC ex_align
 mov esi,0x7FFFFFFF        # their ends
 mov edi,0x80000000
 xor r12d,r12d
 lea r8,[rip+ex_rows]
 mov ecx,[rip+pa_a]
1: mov eax,ecx
 shl rax,5
 cmp esi,[r8+rax+RW_L]
 cmovg esi,[r8+rax+RW_L]
 cmp edi,[r8+rax+RW_R]
 cmovl edi,[r8+rax+RW_R]
 or r12d,[r8+rax+RW_FL]
 inc ecx
 cmp ecx,[rip+pa_z]
 jbe 1b
 sub esi,[rip+fl_l]        # what is free on both sides
 mov eax,[rip+fl_r]
 sub eax,edi
 mov edi,eax
 xor eax,eax
 test esi,esi
 cmovs esi,eax
 test edi,edi
 cmovs edi,eax
 test r12d,XF_GAP
 jnz 3f
 cmp esi,100               # it begins at the edge
 jle 3f
 mov eax,esi
 sub eax,edi
 cdq
 xor eax,edx
 sub eax,edx
 lea eax,[rax+rax*4]
 lea ecx,[rsi+rdi]
 cmp eax,ecx
 jg 2f
 mov dword ptr [rip+pa_al],1
 xor edi,edi
 jmp 25f
2: cmp edi,esi
 jge 3f
 mov dword ptr [rip+pa_al],2
 mov [rip+pa_r],edi
25: xor eax,eax
 mov [rip+pa_l],eax
 mov [rip+pa_first],eax
 mov [rip+pa_both],eax
3: mov eax,[rip+pa_a]       # one line that would not fit in the font it gets
 cmp eax,[rip+pa_z]
 jne 9f
 shl rax,5
 lea r12,[rip+ex_rows]
 add r12,rax
 xor r13d,r13d
 mov ebx,[r12+RW_I0]
4: cmp ebx,[r12+RW_I1]
 jae 5f
 lea rax,[rip+ex_ord]
 mov rcx,[rax+rbx*8]
 inc ebx
 mov edx,[rcx+XR_FL]
 test edx,XF_GAP
 jnz 9f
 test edx,XF_SKIP
 jnz 4b
 shr edx,3
 and edx,1
 call pp_width
 add r13d,eax
 jmp 4b
5: mov eax,[rip+fl_r]
 sub eax,[rip+fl_l]
 sub eax,[rip+pa_l]
 sub eax,[rip+pa_r]
 sub eax,20
 cmp eax,r13d
 jge 9f
 test r13d,r13d
 jz 9f
 imul eax,eax,100
 cdq
 idiv r13d
 mov ecx,50
 cmp eax,ecx
 cmovl eax,ecx
 mov [rip+pa_sc],eax
9: LEAVE_
# ex_text: the text of the paragraph: rcx = called for a tab, rdx = called with rcx = XR,
#  edx = 1 when a blank comes before it
PROC ex_text
 mov r14,rcx
 mov r15,rdx
 mov ebx,[rip+pa_a]
1: cmp ebx,[rip+pa_z]
 ja 9f
 mov esi,ebx
 shl esi,5
 lea rax,[rip+ex_rows]
 add rsi,rax
 mov edi,[rsi+RW_I0]
2: cmp edi,[rsi+RW_I1]
 jae 8f
 lea rax,[rip+ex_ord]
 mov r12,[rax+rdi*8]
 inc edi
 mov r13d,[r12+XR_FL]
 test r13d,XF_SKIP
 jnz 2b
 test r13d,XF_GAP
 jz 3f
 call r14
3: shr r13d,3
 and r13d,1
 mov eax,[rsi+RW_I0]       # the next line of the paragraph
 inc eax
 cmp eax,edi
 jne 5f
 cmp ebx,[rip+pa_a]
 je 5f
 lea rax,[rip+ex_ord]
 mov ecx,[rsi+RW_I0]
 mov rdx,[rax+rcx*8-8]
 mov rcx,[rdx+XR_TXT]
 mov eax,[rdx+XR_LEN]
 movzx eax,word ptr [rcx+rax*2-2]
 cmp eax,32
 je 5f
 mov rcx,[r12+XR_TXT]
 movzx ecx,word ptr [rcx]
 cmp ecx,32
 je 5f
 sub eax,0x2E80            # no blanks in Chinese and Japanese
 cmp eax,0x7000
 jbe 5f
 mov r13d,1
5: mov rcx,r12
 mov edx,r13d
 call r15
 jmp 2b
8: inc ebx
 jmp 1b
9: LEAVE_
# ex_margins: ecx = page: margins that hold the text of all pages of its size from there on
PROC ex_margins
 mov ebx,ecx
 mov esi,ecx
 shl rsi,6
 add rsi,[rip+eb_xp]
 mov r12d,1440             # left, top, right end, bottom end
 mov r13d,1440
 mov r14d,[rsi+XP_W]
 sub r14d,1440
 mov r15d,[rsi+XP_H]
 sub r15d,1440
 mov rdi,rsi
1: cmp ebx,[rip+npages]
 jae 5f
 mov eax,[rdi+XP_W]
 cmp eax,[rsi+XP_W]
 jne 5f
 mov eax,[rdi+XP_H]
 cmp eax,[rsi+XP_H]
 jne 5f
 mov eax,[rdi+XP_R0]
 shl rax,6
 add rax,[rip+eb_xr]
 mov ecx,[rdi+XP_RN]
2: dec ecx
 js 3f
 mov edx,[rax+XR_L]
 cmp edx,r12d
 cmovl r12d,edx
 mov edx,[rax+XR_T]
 cmp edx,r13d
 cmovl r13d,edx
 mov edx,[rax+XR_R]
 cmp edx,r14d
 cmovg r14d,edx
 mov edx,[rax+XR_B]
 cmp edx,r15d
 cmovg r15d,edx
 add rax,XRSZ
 jmp 2b
3: add rdi,64
 inc ebx
 jmp 1b
5: xor eax,eax
 test r12d,r12d
 cmovs r12d,eax
 test r13d,r13d
 cmovs r13d,eax
 sub r13d,60               # (a line stands a little higher than its letters)
 cmovs r13d,eax
 mov [rip+ex_ml],r12d
 mov [rip+ex_mt],r13d
 mov ecx,[rsi+XP_W]
 sub ecx,r14d
 cmovs ecx,eax
 mov [rip+ex_mr],ecx
 mov ecx,[rsi+XP_H]
 sub ecx,r15d
 sub ecx,300
 cmovs ecx,eax
 mov [rip+ex_mb],ecx
 LEAVE_

# ---- the pages as pictures --------------------------------------------------------------------
# ex_save: rcx = path: ex_px written in the format of ex_kind. eax = 1
PROC ex_save,16
 LOC _st,0
 mov r12,rcx
 mov qword ptr [rbp+_st],0
 xor esi,esi
 call wic
 test rax,rax
 jz 9f
 com rax,14,_st
 test eax,eax
 js 9f
 com [rbp+_st],15,r12,0x40000000
 test eax,eax
 js 8f
 mov eax,[rip+ex_kind]
 lea rcx,[rip+FMT_JPG]
 cmp eax,4
 je 1f
 lea rcx,[rip+FMT_PNG]
 cmp eax,5
 je 1f
 lea rcx,[rip+FMT_TIF]
 cmp eax,6
 je 1f
 lea rcx,[rip+FMT_BMP]
1: mov [rip+enc_fmt],rcx
 mov r13d,[rip+st_w]
 mov r14d,[rip+st_h]
 mov eax,[rip+mk_pw]
 mov [rip+st_w],eax
 mov eax,[rip+mk_ph]
 mov [rip+st_h],eax
 inv png_enc,[rbp+_st],[rip+ex_px],+PF_BGR,3
 mov esi,eax
 mov [rip+st_w],r13d
 mov [rip+st_h],r14d
 mov qword ptr [rip+enc_fmt],0
8: mov rcx,[rbp+_st]
 call rel
9: mov eax,esi
 LEAVE_
# ex_name: ecx = page (from 1) -> ex_pp2 = its file: name-003.jpg; the name as it is for one page
PROC ex_name
 mov ebx,ecx
 lea rsi,[rip+ex_path]
 cmp dword ptr [rip+npages],1
 jne 1f
 inv lstrcpynW,+ex_pp2,rsi,1090
 LEAVE_
1: inv lstrlenW,rsi
 mov edi,eax
2: dec edi                 # the point of its extension
 js 3f
 movzx eax,word ptr [rsi+rdi*2]
 cmp eax,'\\'
 je 3f
 cmp eax,'.'
 jne 2b
 jmp 4f
3: inv lstrlenW,rsi
 mov edi,eax
4: lea r8d,[rdi+1]
 inv lstrcpynW,+ex_pp2,rsi,r8
 mov r12d,3                # as many digits as the last page has, three at least
 cmp dword ptr [rip+npages],1000
 jb 5f
 inc r12d
 cmp dword ptr [rip+npages],10000
 jb 5f
 inc r12d
5: STR rcx,"-%%0%uu"
 call u8w
 inv wsprintfW,+ex_ps2,rax,r12
 lea rcx,[rip+ex_pp2]
 lea rcx,[rcx+rdi*2]
 inv wsprintfW,rcx,+ex_ps2,rbx
 lea rdx,[rsi+rdi*2]
 inv lstrcatW,+ex_pp2,rdx
 LEAVE_
PROC ex_images             # -> eax = 1 done, 0 given up or failed (ex_err)
 cmp dword ptr [rip+npages],1
 je 3f
 xor ebx,ebx               # the dialog asked for the name without a number only
1: cmp ebx,[rip+npages]
 jae 3f
 inc ebx
 inv ex_name,rbx
 inv GetFileAttributesW,+ex_pp2
 cmp eax,-1
 je 1b
 STR rcx,"INK PDF"
 call u8w
 mov rsi,rax
 STR rcx,"같은 이름의 그림 파일이 이미 있습니다. 바꿀까요?"
 call u8w
 inv MessageBoxW,[rip+hwnd],rax,rsi,0x34
 cmp eax,6
 jne 9f
3: STR rcx,"변환"
 call jb_begin
 xor ebx,ebx
4: lea edx,[rbx+1]
 STR rcx,"%u / %u쪽을 변환하는 중"
 inv jb_step,rcx,rdx,"dword ptr [rip+npages]"
 test eax,eax
 jz 8f
 inv ex_draw,rbx,200
 test eax,eax
 jz 7f
 inc ebx
 inv ex_name,rbx
 inv ex_save,+ex_pp2
 test eax,eax
 jz 7f
 cmp ebx,[rip+npages]
 jb 4b
 call ex_pxfree
 call jb_end
 mov eax,1
 LEAVE_
7: mov dword ptr [rip+ex_err],1
8: call ex_pxfree
 call jb_end
9: xor eax,eax
 LEAVE_

# ---- the command ------------------------------------------------------------------------------
# ex_document: ex_path, ex_kind 0..3 -> eax = 1 done, 0 given up or failed (ex_err)
PROC ex_document
 xor r15d,r15d
 xor eax,eax
 mov [rip+ex_off],eax
 mov [rip+ex_parts],eax
 mov [rip+ex_med],eax
 mov [rip+ex_hid],eax
 mov qword ptr [rip+ex_fh],-1
 inv lstrcpynW,+ex_tmp,+ex_path,1090
 STR rcx,"~inkpdf.tmp"
 call u8w
 inv lstrcatW,+ex_tmp,rax
 call eb_open
 test eax,eax
 jz 70f
 cmp dword ptr [rip+ex_kind],3
 jne 1f
 call hw_open
 test eax,eax
 jz 70f
 jmp 2f
1: inv CreateFileW,+ex_tmp,0x40000000,0,0,2,0x80,0
 mov [rip+ex_fh],rax
 cmp rax,-1
 je 70f
2: STR rcx,"변환"
 call jb_begin
 mov r12d,[rip+npages]
 xor r14d,r14d             # anything in them that needs the pages without text?
 xor ebx,ebx
3: lea edx,[rbx+1]
 STR rcx,"%u / %u쪽을 읽는 중"
 inv jb_step,rcx,rdx,r12
 test eax,eax
 jz 60f
 inv ex_collect,rbx
 mov eax,ebx
 shl rax,6
 add rax,[rip+eb_xp]
 mov ecx,[rax+XP_BXN]
 or r14d,ecx
 or r14d,[rax+XP_RN]
4: inc ebx
 cmp dword ptr [rip+ex_err],0
 jne 60f
 cmp ebx,r12d
 jb 3b
 mov dword ptr [rip+ex_textin],0
 test r14d,r14d
 jz 6f
 call ex_hideon
 xor eax,1
 mov [rip+ex_textin],eax
 xor ebx,ebx
5: lea edx,[rbx+1]
 STR rcx,"%u / %u쪽의 표와 그림을 찾는 중"
 inv jb_step,rcx,rdx,r12
 test eax,eax
 jz 60f
 inv ex_second,rbx
 inc ebx
 cmp ebx,r12d
 jb 5b
 movups xmm0,[rip+eb_xr]    # the runs that know their cells take the place of the others
 movups xmm1,[rip+eb_x2]
 movups [rip+eb_xr],xmm1
 movups [rip+eb_x2],xmm0
 mov rax,[rip+eb_xr+16]
 xchg rax,[rip+eb_x2+16]
 mov [rip+eb_xr+16],rax
6: call ex_hideoff
 STR rcx,"파일을 쓰는 중"
 inv jb_step,rcx,0,0
 lea rax,[rip+dx_all]
 mov ecx,[rip+ex_kind]
 lea rdx,[rip+pp_all]
 cmp ecx,1
 cmove rax,rdx
 lea rdx,[rip+xl_all]
 cmp ecx,2
 cmove rax,rdx
 lea rdx,[rip+hw_all]
 cmp ecx,3
 cmove rax,rdx
 call rax
 cmp dword ptr [rip+ex_kind],3
 je 61f
 call zp_end
 jmp 61f
60: call ex_hideoff
 call jb_end
 jmp 7f
61: call jb_end
 mov r15d,1
 jmp 7f
70: mov dword ptr [rip+ex_err],1
7: call hw_close
 mov rcx,[rip+ex_fh]
 cmp rcx,-1
 je 71f
 call CloseHandle
71: call eb_close
 mov dword ptr [rip+an_page],-1
 lea rsi,[rip+ex_font]     # what measured the text
 mov ebx,4
72: mov rcx,[rsi]
 mov qword ptr [rsi],0
 test rcx,rcx
 jz 73f
 call DeleteObject
73: add rsi,8
 dec ebx
 jnz 72b
 mov rcx,[rip+ex_mdc]
 mov qword ptr [rip+ex_mdc],0
 test rcx,rcx
 jz 74f
 call DeleteDC
74: mov eax,r15d
 cmp dword ptr [rip+ex_err],0
 jne 75f
 test eax,eax
 jz 76f
 inv MoveFileExW,+ex_tmp,+ex_path,3
 test eax,eax
 jnz 9f
75: mov dword ptr [rip+ex_err],1
76: inv DeleteFileW,+ex_tmp
 xor eax,eax
 LEAVE_
9: mov eax,1
 LEAVE_
# ex_dialog: ex_kind -> ex_path, eax = 1
PROC ex_dialog,176
 LOC _ofn,0
 LOC _fl,152
 lea rdi,[rbp+_ofn]
 xor eax,eax
 mov ecx,19
 rep stosq
 mov ecx,[rip+ex_kind]
 lea rax,[rcx+rcx*2]
 lea rsi,[rip+ex_exts]
 lea rsi,[rsi+rax*4]       # the extension
 lea rcx,[rip+filepath]    # the document's name with it
 call pr_name
 inv lstrcpynW,+ex_path,rax,1000
 inv lstrlenW,+ex_path
 mov ebx,eax
 lea rdi,[rip+ex_path]
1: dec ebx
 js 2f
 cmp word ptr [rdi+rbx*2],'.'
 jne 1b
 mov word ptr [rdi+rbx*2],0
2: STR rcx,"."
 call u8w
 inv lstrcatW,rdi,rax
 inv lstrcatW,rdi,rsi
 lea rdi,[rip+ex_pp2]      # "*.docx", twice
 mov ebx,2
3: mov dword ptr [rdi],0x2E002A
 add rdi,4
 inv lstrcpynW,rdi,rsi,8
 inv lstrlenW,rdi
 lea rdi,[rdi+rax*2+2]
 dec ebx
 jnz 3b
 mov word ptr [rdi],0
 mov dword ptr [rbp+_ofn],152
 mov rax,[rip+hwnd]
 mov [rbp+_ofn+8],rax
 lea rax,[rip+ex_pp2]
 mov [rbp+_ofn+24],rax
 mov dword ptr [rbp+_ofn+44],1
 lea rax,[rip+ex_path]
 mov [rbp+_ofn+48],rax
 mov dword ptr [rbp+_ofn+56],1080
 mov [rbp+_ofn+104],rsi
 mov dword ptr [rbp+_ofn+96],0x00080806
 inv GetSaveFileNameW,_ofn
 LEAVE_
# ex_cmd: ecx = kind (0 docx, 1 pptx, 2 xlsx, 3 hwp, 4 jpg, 5 png, 6 tif, 7 bmp)
PROC ex_cmd
 mov [rip+ex_kind],ecx
 mov dword ptr [rip+ex_err],0
 mov dword ptr [rip+ex_nmask],0
 STR rcx,"INKPDF_EXPORTOUT" # the tests give the file's name here and are not asked
 call u8w
 inv GetEnvironmentVariableW,rax,+ex_path,1000
 mov ebx,eax
 test eax,eax
 jnz 1f
 call ex_dialog
 test eax,eax
 jz 9f
1: cmp dword ptr [rip+ex_kind],4
 jae 2f
 call ex_document
 mov esi,eax
 test eax,eax
 jnz 3f
 jmp 3f
2: call ex_images
 mov esi,eax
3: call redraw
 test esi,esi
 jz 5f
 inc dword ptr [rip+ex_done]
 test ebx,ebx
 jnz 4f
 cmp dword ptr [rip+ex_kind],4
 jae 4f
 STR rcx,"INK PDF"
 call u8w
 mov rsi,rax
 STR rcx,"변환했습니다. 지금 열어 볼까요?"
 cmp dword ptr [rip+ex_nmask],0
 je 31f
 STR rcx,"변환했습니다. 마스킹 상자가 있는 쪽은 가린 글자가 드러나지 않도록 글 없이 그림으로 담았습니다. 지금 열어 볼까요?"
31:
 call u8w
 inv MessageBoxW,[rip+hwnd],rax,rsi,0x24
 cmp eax,6
 jne 9f
 inv ShellExecuteW,[rip+hwnd],0,+ex_path,0,0,1
 jmp 9f
4: STR rcx,"%u쪽을 변환했습니다"
 inv toast,rcx,"dword ptr [rip+npages]",0
 jmp 9f
5: cmp dword ptr [rip+ex_err],0
 je 6f
 STR rcx,"변환한 파일을 쓰지 못했습니다. 같은 이름의 파일이 다른 프로그램에서 열려 있지 않은지, 저장할 공간이 있는지 확인하세요."
 call message
 jmp 9f
6: STR rcx,"변환을 취소했습니다"
 inv toast,rcx,0,0
9: LEAVE_
.macro EXI id,s
 STR rcx,"\s"
 call u8w
 inv AppendMenuW,rbx,0,\id,rax
.endm
PROC ex_menu,16            # Ctrl+E: into what
 LOC _pt,0
 inv CreatePopupMenu
 mov rbx,rax
 EXI 112,"Word 문서 (.docx)"
 EXI 113,"PowerPoint 프레젠테이션 (.pptx)"
 EXI 114,"Excel 통합 문서 (.xlsx)"
 EXI 115,"한글 문서 (.hwp)"
 inv AppendMenuW,rbx,0x800,0,0
 EXI 116,"JPG 이미지"
 EXI 117,"PNG 이미지"
 EXI 118,"TIFF 이미지"
 EXI 119,"BMP 이미지"
 inv GetCursorPos,_pt
 inv SetForegroundWindow,[rip+hwnd]
 inv TrackPopupMenu,rbx,0x102,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",0,[rip+hwnd],0
 mov r12d,eax
 inv DestroyMenu,rbx
 test r12d,r12d
 jz 9f
 inv command,r12
9: LEAVE_
