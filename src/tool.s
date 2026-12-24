# ============================================================================
#  tool.s - the options of a tool, in a small window under its button: pressed again
#  (or with the right button) the text, pen or highlighter button opens it.
#  Text: the font, the size, bold / italic / underline, the colour. Pen: the colour, the
#  thickness. Highlighter: the colour, and whether it marks, underlines or strikes out.
#  The window never takes the focus, so an open text editor keeps typing; a click
#  anywhere else, Esc, or another tool puts it away. What is chosen is kept in HKCU.
# ============================================================================
.set TP_W,256              # width in DIP
.set TP_PAD,12
.set TP_MAXIT,96
.set NFONT,8               # the fonts offered first; NFONT itself: one installed, named in tx_fname
.set FL_MAX,512             # installed fonts listed
.set FL_VIS,7              # rows of the list shown

.section .rdata,"dr"
 .p2align 2
tp_tsizes: .long 8,10,12,14,18,24,36,48          # text, points
tp_psizes: .long 5,10,20,30,50,80,120            # pen, tenths of a point
hl_presets:                # highlighter colours (COLORREF)
 .long 0x00FFFF,0x66FF99,0xFFD966,0xCC99FF,0x66CCFF,0x9999FF,0xC0C0C0,0x00A5FF
font_face:                 # GDI face, its name here, its name in the PDF, a bold face of its own
 .quad fnt_ff0,fnt_fk0,fnt_fp0, fnt_ff1,fnt_fk1,fnt_fp1, fnt_ff2,fnt_fk2,fnt_fp2, fnt_ff3,fnt_fk3,fnt_fp3
 .quad fnt_ff4,fnt_fk4,fnt_fp4, fnt_ff5,fnt_fk5,fnt_fp5, fnt_ff6,fnt_fk6,fnt_fp6, fnt_ff7,fnt_fk7,fnt_fp7
font_bold: .byte 1,0,0,0,0,1,1,1
fnt_ff0: .asciz "Malgun Gothic"
fnt_fk0: .asciz "맑은 고딕"
fnt_fp0: .asciz "MalgunGothic"
fnt_ff1: .asciz "Gulim"
fnt_fk1: .asciz "굴림"
fnt_fp1: .asciz "Gulim"
fnt_ff2: .asciz "Dotum"
fnt_fk2: .asciz "돋움"
fnt_fp2: .asciz "Dotum"
fnt_ff3: .asciz "Batang"
fnt_fk3: .asciz "바탕"
fnt_fp3: .asciz "Batang"
fnt_ff4: .asciz "Gungsuh"
fnt_fk4: .asciz "궁서"
fnt_fp4: .asciz "Gungsuh"
fnt_ff5: .asciz "Arial"
fnt_fk5: .asciz "Arial"
fnt_fp5: .asciz "ArialMT"
fnt_ff6: .asciz "Times New Roman"
fnt_fk6: .asciz "Times New Roman"
fnt_fp6: .asciz "TimesNewRomanPSMT"
fnt_ff7: .asciz "Courier New"
fnt_fk7: .asciz "Courier New"
fnt_fp7: .asciz "CourierNewPSMT"
tp_hlnames: .quad fnt_hn0,fnt_hn1,fnt_hn2
fnt_hn0: .asciz "형광"
fnt_hn1: .asciz "밑줄"
fnt_hn2: .asciz "취소선"

.data
 .p2align 2
 .globl tx_font,pen_sz,hl_style,tp_hwnd,tp_tool,tx_fname,fl_ready
tx_font: .long 0           # index in font_face, or NFONT: an installed one, named in tx_fname
fl_ready: .long 0          # the installed fonts were read (again after a font change)
fl_cnt: .long 0
fl_tot: .long 0            # rows in the list: the ones of font_face there are, then the installed
tp_fs: .long 0             # the first row shown
pen_sz: .long 18           # tenths of a point
hl_style: .long 0          # 0 mark, 1 underline, 2 strike out
tp_tool: .long 0           # the tool whose options show, 0 none
tp_hot: .long 0
tp_n: .long 0
tp_avail: .long 0          # the fonts there are on this computer
tp_cls: .long 0
 .p2align 3
tp_hwnd: .quad 0
tp_t0: .long 0             # when it opened (ms)
tp_away: .long 0           # times in a row another program was seen in front
 .globl tp_fld,tp_flen,tp_slen,fl_srcn
tp_fld: .long 0            # a field of the options takes the keys: 0 none, 1 the search of the fonts, 2 the size
tp_sel: .long 0            # the size shown is taken whole: the first digit replaces it
tp_flen: .long 0           # letters in the search
tp_slen: .long 0           # digits in the size
tp_clen: .long 0           # letters of the input method still being composed
fl_srcn: .long 0           # rows of fl_src: all the fonts; fl_list holds those that fit the search
 .p2align 4
tp_find: .fill 40,2,0
tp_sbuf: .fill 8,2,0
tp_comp: .fill 20,2,0
 .p2align 4
tx_fname: .fill 32,2,0     # UTF-16 face of the installed font chosen
.bss
 .p2align 4
tp_it: .skip TP_MAXIT*32   # id, x0, y0, x1, y1, -, text
fl_names: .skip FL_MAX*64  # the installed fonts, UTF-16 faces, sorted
fl_tmp: .skip 64
fl_list: .skip (NFONT+FL_MAX)*4 # the rows: font_face index, or NFONT + installed
fl_src: .skip (NFONT+FL_MAX)*4  # all of them, before the search
fl_pdf: .skip 340
.text

# ---- keeping it -------------------------------------------------------------------------
PROC tp_load               # at start
 STR rdx,"TextFont"
 inv reg_getd,+k_app,rdx,0
 cmp eax,NFONT
 jb 2f
 jne .Ltl_zero
 STR rcx,"TextFace"         # an installed font: its name
 inv reg_getb,rcx,+tx_fname,64
 mov word ptr [rip+tx_fname+62],0
 test eax,eax
 jz .Ltl_zero
 cmp word ptr [rip+tx_fname],0
 je .Ltl_zero
 mov eax,NFONT
 jmp 2f
.Ltl_zero:
 xor eax,eax
2: mov [rip+tx_font],eax
 STR rdx,"PenSize"
 inv reg_getd,+k_app,rdx,18
 cmp eax,1
 jl 3f
 cmp eax,200
 jle 4f
3: mov eax,18
4: mov [rip+pen_sz],eax
 STR rdx,"HlStyle"
 inv reg_getd,+k_app,rdx,0
 cmp eax,2
 jbe 5f
 xor eax,eax
5: mov [rip+hl_style],eax
 STR rdx,"CapFile"
 inv reg_getd,+k_app,rdx,0
 and eax,1
 mov [rip+shot_file],eax
 call rt_kload
 STR rdx,"TextSize"
 inv reg_getd,+k_app,rdx,14
 cmp eax,4
 jl 6f
 cmp eax,200               # as far as it can be typed
 jle 7f
6: mov eax,14
7: mov [rip+textsize],eax
 LEAVE_
PROC tp_save
 STR rdx,"TextFont"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+tx_font]"
 cmp dword ptr [rip+tx_font],NFONT
 jne .Lts_nf
 STR rcx,"TextFace"
 inv reg_setb,rcx,+tx_fname,64
.Lts_nf:
 STR rdx,"PenSize"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+pen_sz]"
 STR rdx,"HlStyle"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+hl_style]"
 STR rdx,"TextSize"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+textsize]"
 call color_save
 LEAVE_

# tx_face: eax = font index -> rax = its GDI face (UTF-16, from the ring)
PROC tx_face
 cmp eax,NFONT
 jb 2f
 jne 1f
 cmp word ptr [rip+tx_fname],0
 je 1f
 lea rax,[rip+tx_fname]    # an installed one
 LEAVE_
1: xor eax,eax
2: imul eax,eax,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax]
 call u8w
 LEAVE_
# tx_pdfname: eax = font index -> rax = its name in the PDF (ASCII)
tx_pdfname:
 cmp eax,NFONT
 jb 2f
 jne 1f
 cmp word ptr [rip+tx_fname],0
 jne .Lpn_inst
1: xor eax,eax
2: imul eax,eax,24
 lea rcx,[rip+font_face]
 mov rax,[rcx+rax+16]
 ret
# tx_hasbold: eax = font index -> eax = 1 when it has a bold face of its own
tx_hasbold:
 cmp eax,NFONT
 jb 2f
 je fl_hasbold
 xor eax,eax
2: lea rcx,[rip+font_bold]
 movzx eax,byte ptr [rcx+rax]
 ret
.Lpn_inst:                 # an installed font: its letters and digits, others as #XX (else a name of ours)
 lea rcx,[rip+tx_fname]
 lea rdx,[rip+fl_pdf]
.Lpn_ch:
 movzx eax,word ptr [rcx]
 add rcx,2
 test eax,eax
 jz .Lpn_end
 cmp eax,0x80
 jb 3f
 lea r9,[rip+hexdig]       # as UTF-8, so a copy finds the font again
 cmp eax,0x800
 jb 2f
 mov r8d,eax
 shr r8d,12
 or r8d,0xE0
 call .Lpn_hex
 mov r8d,eax
 shr r8d,6
 and r8d,63
 or r8d,0x80
 jmp 21f
2: mov r8d,eax
 shr r8d,6
 or r8d,0xC0
21: call .Lpn_hex
 mov r8d,eax
 and r8d,63
 or r8d,0x80
 call .Lpn_hex
 jmp .Lpn_more
3: lea r8d,[rax-48]
 cmp r8d,9
 jbe .Lpn_put
 mov r8d,eax
 or r8d,32
 sub r8d,97
 cmp r8d,25
 ja .Lpn_ch
.Lpn_put:
 mov [rdx],al
 inc rdx
.Lpn_more:
 lea rax,[rip+fl_pdf+300]
 cmp rdx,rax
 jb .Lpn_ch
.Lpn_end:
 mov byte ptr [rdx],0
 lea rax,[rip+fl_pdf]
 cmp rdx,rax
 jne .Lpn_ret
 lea rax,[rip+fl_pdf_def]
.Lpn_ret:
 ret
.Lpn_hex:                  # r8b -> #XX at rdx
 mov byte ptr [rdx],'#'
 mov r10d,r8d
 shr r10d,4
 and r10d,15
 mov r10b,[r9+r10]
 mov [rdx+1],r10b
 and r8d,15
 mov r8b,[r9+r8]
 mov [rdx+2],r8b
 add rdx,3
 ret
.section .rdata,"dr"
fl_pdf_def: .asciz "InkFont"
.text
# fl_hasbold: -> eax = 1 when the installed font chosen has a bold face of its own
PROC fl_hasbold,16
 LOC _w,0
 inv CreateCompatibleDC,0
 mov r12,rax
 inv mkfont,+tx_fname,64,700
 mov r13,rax
 inv SelectObject,r12,r13
 mov r14,rax
 mov dword ptr [rbp+_w],0
 inv GetFontData,r12,0x322F534F,4,_w,2 # OS/2 usWeightClass of what GDI took
 movzx eax,word ptr [rbp+_w]
 xchg al,ah
 mov esi,eax
 inv SelectObject,r12,r14
 inv DeleteObject,r13
 inv DeleteDC,r12
 xor eax,eax
 cmp esi,600
 setae al
 LEAVE_
# fl_ok: rcx = UTF-16 face -> eax = 1 when it is there with TrueType outlines that may be
#  embedded (OpenType with PostScript outlines, bitmaps and fonts that forbid it are left out)
PROC fl_ok,96
 LOC _face,0
 LOC _fs,72
 mov rbx,rcx
 xor esi,esi
 inv CreateCompatibleDC,0
 mov r12,rax
 inv mkfont,rbx,16,400
 mov r13,rax
 inv SelectObject,r12,r13
 mov r14,rax
 inv GetTextFaceW,r12,32,_face
 inv lstrcmpiW,_face,rbx
 test eax,eax
 jnz .Lfo_end
 inv GetFontData,r12,0x66796C67,0,0,0 # glyf
 cmp eax,-1
 je .Lfo_end
 test eax,eax
 jz .Lfo_end
 mov dword ptr [rbp+_fs],0
 inv GetFontData,r12,0x322F534F,8,_fs,2 # OS/2 fsType
 cmp eax,2
 jne .Lfo_end
 movzx eax,word ptr [rbp+_fs]
 xchg al,ah
 mov ecx,eax
 and ecx,15
 cmp ecx,2                 # restricted: not to be embedded
 je .Lfo_end
 test eax,0x200            # bitmaps only
 jnz .Lfo_end
 mov esi,1
.Lfo_end:
 inv SelectObject,r12,r14
 inv DeleteObject,r13
 inv DeleteDC,r12
 mov eax,esi
 LEAVE_
# fl_cb: EnumFontFamiliesExW's callback: rcx = ENUMLOGFONTEXW*, rdx = NEWTEXTMETRICEXW*,
#  r8d = type: each TrueType family once
PROC fl_cb
 mov rbx,rcx
 test r8d,4                # TRUETYPE_FONTTYPE
 jz .Lfc_end
 test dword ptr [rdx+60],0x20000 # NTM_PS_OPENTYPE
 jnz .Lfc_end
 cmp byte ptr [rbx+23],2   # symbols
 je .Lfc_end
 movzx eax,word ptr [rbx+28]
 test eax,eax
 jz .Lfc_end
 cmp eax,0x40              # '@': the vertical twin
 je .Lfc_end
 lea r12,[rbx+28]
 xor esi,esi
.Lfc_dup:
 cmp esi,[rip+fl_cnt]
 jae .Lfc_add
 mov eax,esi
 shl eax,6
 lea rcx,[rip+fl_names]
 add rcx,rax
 inv lstrcmpiW,rcx,r12
 test eax,eax
 jz .Lfc_end
 inc esi
 jmp .Lfc_dup
.Lfc_add:
 mov eax,[rip+fl_cnt]
 cmp eax,FL_MAX
 jae .Lfc_end
 shl eax,6
 lea rdi,[rip+fl_names]
 add rdi,rax
 .irp o,0,16,32,48
 movups xmm0,[r12+\o]
 movups [rdi+\o],xmm0
 .endr
 mov word ptr [rdi+62],0
 inc dword ptr [rip+fl_cnt]
.Lfc_end:
 mov eax,1
 LEAVE_
# fl_init: the installed fonts -> fl_names, fl_cnt (once, or again after a font change)
PROC fl_init,112
 LOC _lf,0
 cmp dword ptr [rip+fl_ready],0
 jne .Lfi_end
 mov dword ptr [rip+fl_ready],1
 mov dword ptr [rip+fl_cnt],0
 lea rdi,[rbp+_lf]
 xor eax,eax
 mov ecx,96
 rep stosb
 mov byte ptr [rbp+_lf+23],1 # DEFAULT_CHARSET: every family
 inv CreateCompatibleDC,0
 mov r12,rax
 inv EnumFontFamiliesExW,r12,_lf,+fl_cb,0,0
 inv DeleteDC,r12
 xor ebx,ebx               # keep those that are not offered first already, and work
 xor edi,edi
.Lfi_f:
 cmp ebx,[rip+fl_cnt]
 jae .Lfi_sort
 mov eax,ebx
 shl eax,6
 lea r13,[rip+fl_names]
 add r13,rax
 xor r14d,r14d
.Lfi_b:
 imul eax,r14d,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax]
 call u8w
 inv lstrcmpiW,r13,rax
 test eax,eax
 jz .Lfi_skip
 imul eax,r14d,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax+8]
 call u8w
 inv lstrcmpiW,r13,rax
 test eax,eax
 jz .Lfi_skip
 inc r14d
 cmp r14d,NFONT
 jb .Lfi_b
 inv fl_ok,r13
 test eax,eax
 jz .Lfi_skip
 mov eax,edi
 shl eax,6
 lea rcx,[rip+fl_names]
 add rcx,rax
 .irp o,0,16,32,48
 movups xmm0,[r13+\o]
 movups [rcx+\o],xmm0
 .endr
 inc edi
.Lfi_skip:
 inc ebx
 jmp .Lfi_f
.Lfi_sort:                 # by name
 mov [rip+fl_cnt],edi
 mov ebx,1
.Lfs_i:
 cmp ebx,[rip+fl_cnt]
 jae .Lfi_end
 mov eax,ebx
 shl eax,6
 lea rsi,[rip+fl_names]
 add rsi,rax
 .irp o,0,16,32,48
 movups xmm0,[rsi+\o]
 movups [rip+fl_tmp+\o],xmm0
 .endr
 mov edi,ebx
.Lfs_j:
 test edi,edi
 jz .Lfs_put
 lea eax,[rdi-1]
 shl eax,6
 lea r13,[rip+fl_names]
 add r13,rax
 inv lstrcmpiW,r13,+fl_tmp
 test eax,eax
 jle .Lfs_put
 .irp o,0,16,32,48
 movups xmm0,[r13+\o]
 movups [r13+64+\o],xmm0
 .endr
 dec edi
 jmp .Lfs_j
.Lfs_put:
 mov eax,edi
 shl eax,6
 lea rcx,[rip+fl_names]
 add rcx,rax
 .irp o,0,16,32,48
 movups xmm0,[rip+fl_tmp+\o]
 movups [rcx+\o],xmm0
 .endr
 inc ebx
 jmp .Lfs_i
.Lfi_end:
 LEAVE_
# fl_issel: ecx = row's font (font_face index, or NFONT + installed) -> eax = 1 when chosen
PROC fl_issel
 cmp ecx,NFONT
 jae 2f
 xor eax,eax
 cmp ecx,[rip+tx_font]
 sete al
 LEAVE_
2: xor eax,eax
 cmp dword ptr [rip+tx_font],NFONT
 jne 9f
 sub ecx,NFONT
 shl ecx,6
 lea rdx,[rip+fl_names]
 add rcx,rdx
 inv lstrcmpiW,rcx,+tx_fname
 mov ecx,eax
 xor eax,eax
 test ecx,ecx
 sete al
9: LEAVE_
# fl_face: eax = row's font -> rax = UTF-16 face; edx = 1 when installed
fl_face:
 cmp eax,NFONT
 jae 2f
 sub rsp,40
 call tx_face
 add rsp,40
 xor edx,edx
 ret
2: sub eax,NFONT
 shl eax,6
 lea rcx,[rip+fl_names]
 add rax,rcx
 mov edx,1
 ret
# tp_scroll: ecx = rows: the font list moves
PROC tp_scroll
 mov eax,[rip+tp_fs]
 add eax,ecx
 mov edx,[rip+fl_tot]
 sub edx,FL_VIS
 cmp eax,edx
 cmovg eax,edx
 xor ecx,ecx
 cmp eax,ecx
 cmovl eax,ecx
 cmp eax,[rip+tp_fs]
 je 9f
 mov [rip+tp_fs],eax
 mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 inv InvalidateRect,rcx,0,0
9: LEAVE_
# tp_wheel: rcx = wParam, rdx = lParam of a wheel turn in the main window -> eax = 1 when
#  it was over the options (they scroll)
PROC tp_wheel
 mov rbx,rcx
 mov r12,rdx
 movsx ecx,r12w
 mov eax,r12d
 sar eax,16
 shl rax,32
 or rcx,rax
 inv WindowFromPoint,rcx
 test rax,rax
 jz 8f
 cmp rax,[rip+tp_hwnd]
 jne 8f
 inv SendMessageW,rax,0x20A,rbx,r12
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_

# tp_fonts: which of the fonts this computer has -> tp_avail
PROC tp_fonts,64
 LOC _face,0
 inv CreateCompatibleDC,0
 mov r12,rax
 xor r13d,r13d
 xor ebx,ebx
2: mov eax,ebx
 call tx_face
 inv mkfont,rax,16,400
 mov r14,rax
 inv SelectObject,r12,r14
 mov r15,rax
 inv GetTextFaceW,r12,32,_face
 imul eax,ebx,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax]
 call u8w
 inv lstrcmpiW,_face,rax
 test eax,eax
 jz 3f
 imul eax,ebx,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax+8]
 call u8w
 inv lstrcmpiW,_face,rax
 test eax,eax
 jnz 4f
3: bts r13d,ebx
4: inv SelectObject,r12,r15
 inv DeleteObject,r14
 inc ebx
 cmp ebx,NFONT
 jb 2b
 bts r13d,0                # the default is always offered
 mov [rip+tp_avail],r13d
 inv DeleteDC,r12
 call fl_init              # the rows: those offered first that are here, then the installed
 lea rdx,[rip+fl_src]
 xor eax,eax
 xor ecx,ecx
.Ltf_b:
 bt r13d,ecx
 jnc .Ltf_bn
 mov [rdx+rax*4],ecx
 inc eax
.Ltf_bn:
 inc ecx
 cmp ecx,NFONT
 jb .Ltf_b
 xor ecx,ecx
.Ltf_i:
 cmp ecx,[rip+fl_cnt]
 jae .Ltf_id
 lea r8d,[rcx+NFONT]
 mov [rdx+rax*4],r8d
 inc eax
 inc ecx
 jmp .Ltf_i
.Ltf_id:
 mov [rip+fl_srcn],eax
 call fl_filter
 LEAVE_
# fl_has: rcx = a face (UTF-16) -> eax = 1 when the search is in it (letters of any case)
fl_has:
 lea r8,[rip+tp_find]
 mov r9d,[rip+tp_flen]
.Lfh_pos:
 xor r10d,r10d
.Lfh_cmp:
 cmp r10d,r9d
 jae .Lfh_yes
 movzx eax,word ptr [rcx+r10*2]
 test eax,eax
 jz .Lfh_no
 movzx edx,word ptr [r8+r10*2]
 lea r11d,[rax-65]
 cmp r11d,25
 ja 1f
 add eax,32
1: lea r11d,[rdx-65]
 cmp r11d,25
 ja 2f
 add edx,32
2: cmp eax,edx
 jne .Lfh_next
 inc r10d
 jmp .Lfh_cmp
.Lfh_next:
 add rcx,2
 jmp .Lfh_pos
.Lfh_yes:
 mov eax,1
 ret
.Lfh_no:
 xor eax,eax
 ret
# fl_filter: the rows of the list: the fonts that have the search in them -> fl_list, fl_tot
PROC fl_filter
 xor ebx,ebx
 xor r12d,r12d
.Lff_n:
 cmp ebx,[rip+fl_srcn]
 jae .Lff_done
 lea rcx,[rip+fl_src]
 mov r13d,[rcx+rbx*4]
 cmp dword ptr [rip+tp_flen],0
 je .Lff_add
 mov eax,r13d
 call fl_face
 mov rcx,rax
 call fl_has
 test eax,eax
 jz .Lff_skip
.Lff_add:
 lea rcx,[rip+fl_list]
 mov [rcx+r12*4],r13d
 inc r12d
.Lff_skip:
 inc ebx
 jmp .Lff_n
.Lff_done:
 mov [rip+fl_tot],r12d
 mov dword ptr [rip+tp_fs],0
 cmp dword ptr [rip+tp_flen],0
 jne .Ltf_end              # a search: from the top
 xor ebx,ebx               # the chosen one in sight
.Ltf_s:
 cmp ebx,[rip+fl_tot]
 jae .Ltf_end
 lea rcx,[rip+fl_list]
 mov ecx,[rcx+rbx*4]
 call fl_issel
 test eax,eax
 jnz .Ltf_f
 inc ebx
 jmp .Ltf_s
.Ltf_f:
 cmp ebx,[rip+tp_fs]
 jge .Ltf_f2
 mov [rip+tp_fs],ebx
.Ltf_f2:
 lea eax,[rbx-FL_VIS+1]
 cmp eax,[rip+tp_fs]
 jle .Ltf_end
 mov [rip+tp_fs],eax
.Ltf_end:
 xor ecx,ecx
 call tp_scroll            # inside the list
 LEAVE_

# ---- the layout -------------------------------------------------------------------------
# tp_put: ecx = id, edx = x, r8d = width, r9 = text; r13d = top, [tp_rh] = height
tp_put:
 mov eax,[rip+tp_n]
 cmp eax,TP_MAXIT
 jae 9f
 inc dword ptr [rip+tp_n]
 shl eax,5
 lea r10,[rip+tp_it]
 add r10,rax
 mov [r10],ecx
 mov [r10+4],edx
 mov [r10+8],r13d
 add edx,r8d
 mov [r10+12],edx
 mov eax,r13d
 add eax,[rip+tp_rh]
 mov [r10+16],eax
 mov [r10+24],r9
9: ret
.data
tp_rh: .long 0
tp_pad: .long 0
tp_wpx: .long 0
.text
# tp_label: rcx = text: a heading over what follows; r13d moves down
.macro TPLABEL s
 SCALE eax,18
 mov [rip+tp_rh],eax
 mov ecx,1
 mov edx,[rip+tp_pad]
 mov r8d,[rip+tp_wpx]
 sub r8d,edx
 sub r8d,edx
 STR r9,"\s"
 call tp_put
 add r13d,[rip+tp_rh]
.endm
# a row of n items: ids id0.., each w DIP wide with gap DIP between, h DIP high
.macro TPWORD id,s         # a button with words, as wide as the window
 SCALE eax,28
 mov [rip+tp_rh],eax
 mov ecx,\id
 mov edx,[rip+tp_pad]
 mov r8d,[rip+tp_wpx]
 sub r8d,edx
 sub r8d,edx
 STR r9,"\s"
 call tp_put
 add r13d,[rip+tp_rh]
 SCALE eax,6
 add r13d,eax
.endm
.macro TPROW id0,n,w,gap,h,texts=0
 SCALE eax,\h
 mov [rip+tp_rh],eax
 xor ebx,ebx
1: mov eax,ebx
 imul eax,eax,\w+\gap
 call sc
 add eax,[rip+tp_pad]
 mov edx,eax
 SCALE eax,\w
 mov r8d,eax
 lea ecx,[rbx+\id0]
 xor r9d,r9d
 .ifnc \texts,0
 lea r9,[rip+\texts]
 mov r9,[r9+rbx*8]
 .endif
 call tp_put
 inc ebx
 cmp ebx,\n
 jb 1b
 add r13d,[rip+tp_rh]
 SCALE eax,8
 add r13d,eax
.endm
.section .rdata,"dr"
tp_caps: .byte 82,81,83     # the commands of its buttons
 .p2align 3
.text
# tp_layout: the items for tp_tool -> eax = height in pixels
PROC tp_layout
 mov dword ptr [rip+tp_n],0
 SCALE eax,TP_PAD
 mov [rip+tp_pad],eax
 SCALE eax,TP_W
 mov [rip+tp_wpx],eax
 SCALE r13d,10
 cmp dword ptr [rip+tp_tool],M_MASK
 jne 02f
 TPLABEL "글줄이나 그림을 누르면 그 위에 상자가 생깁니다"
 TPLABEL "개인정보 찾아 가리기"
 TPWORD 410,"주민등록번호"
 TPWORD 411,"전화번호"
 TPWORD 412,"이메일 주소"
 TPWORD 413,"모두 찾아 가리기"
 TPLABEL "가린 곳을 확정"
 TPWORD 414,"확정하여 저장..."
 jmp 8f
02: cmp dword ptr [rip+tp_tool],M_CAP
 jne 03f
 TPLABEL "끌어서 고른 곳이나 누른 그림을 복사합니다"
 TPWORD 415,"이 쪽 전체 (Ctrl+Shift+A)"
 TPWORD 416,"화면에서 영역 고르기 (Ctrl+Shift+C)"
 TPWORD 417,"화면 전체"
 TPLABEL "클립보드에 복사하면서"
 cmp dword ptr [rip+shot_file],0
 jne 021f
 TPWORD 418,"PNG 파일로도 저장: 끔"
 jmp 8f
021: TPWORD 418,"PNG 파일로도 저장: 켬"
 jmp 8f
03:
 cmp dword ptr [rip+tp_tool],M_TEXT
 jne 3f
 TPLABEL "글꼴"
 SCALE eax,26              # the search
 mov [rip+tp_rh],eax
 mov ecx,6
 mov edx,[rip+tp_pad]
 mov r8d,[rip+tp_wpx]
 sub r8d,edx
 sub r8d,edx
 xor r9d,r9d
 call tp_put
 add r13d,[rip+tp_rh]
 SCALE eax,4
 add r13d,eax
 mov r14d,r13d             # the list: a frame, rows, and the arrows beside them
 SCALE eax,FL_VIS*24
 add eax,2
 mov [rip+tp_rh],eax
 mov ecx,4
 mov edx,[rip+tp_pad]
 mov r8d,[rip+tp_wpx]
 sub r8d,edx
 sub r8d,edx
 xor r9d,r9d
 call tp_put
 SCALE eax,24
 mov [rip+tp_rh],eax
 lea r13d,[r14+1]
 xor ebx,ebx
.Ltl_row:
 SCALE r10d,20
 lea ecx,[rbx+600]
 mov edx,[rip+tp_pad]
 inc edx
 mov r8d,[rip+tp_wpx]
 sub r8d,edx
 sub r8d,edx
 sub r8d,r10d
 xor r9d,r9d
 call tp_put
 add r13d,[rip+tp_rh]
 inc ebx
 cmp ebx,FL_VIS
 jb .Ltl_row
 SCALE esi,18
 mov r15d,[rip+tp_wpx]
 sub r15d,[rip+tp_pad]
 sub r15d,esi
 dec r15d
 lea r13d,[r14+1]
 mov ecx,590
 mov edx,r15d
 mov r8d,esi
 xor r9d,r9d
 call tp_put
 SCALE eax,(FL_VIS-1)*24
 lea r13d,[r14+rax+1]
 mov ecx,591
 mov edx,r15d
 mov r8d,esi
 xor r9d,r9d
 call tp_put
 SCALE eax,(FL_VIS-2)*24
 mov [rip+tp_rh],eax
 SCALE eax,24
 lea r13d,[r14+rax+1]
 mov ecx,5
 mov edx,r15d
 mov r8d,esi
 xor r9d,r9d
 call tp_put
 SCALE eax,FL_VIS*24+10
 lea r13d,[r14+rax+2]
 TPLABEL "글자 크기"
 SCALE eax,28
 mov [rip+tp_rh],eax
 mov ecx,510               # - size +
 mov edx,[rip+tp_pad]
 SCALE r8d,30
 xor r9d,r9d
 call tp_put
 SCALE edx,34
 add edx,[rip+tp_pad]
 SCALE r8d,64
 mov ecx,2
 xor r9d,r9d
 call tp_put
 SCALE edx,102
 add edx,[rip+tp_pad]
 SCALE r8d,30
 mov ecx,511
 xor r9d,r9d
 call tp_put
 SCALE eax,32
 add r13d,eax
 TPROW 500,8,26,3,24
 TPLABEL "글자 모양"
 TPROW 700,3,36,6,28
 call .Ltp_colours
 jmp 8f
3: call .Ltp_colours
 cmp dword ptr [rip+tp_tool],M_PEN
 jne 4f
 TPLABEL "굵기"
 SCALE eax,28
 mov [rip+tp_rh],eax
 mov ecx,512
 mov edx,[rip+tp_pad]
 SCALE r8d,30
 xor r9d,r9d
 call tp_put
 SCALE edx,34
 add edx,[rip+tp_pad]
 SCALE r8d,64
 mov ecx,3
 xor r9d,r9d
 call tp_put
 SCALE edx,102
 add edx,[rip+tp_pad]
 SCALE r8d,30
 mov ecx,513
 xor r9d,r9d
 call tp_put
 SCALE eax,32
 add r13d,eax
 TPROW 520,7,30,3,30
 jmp 8f
4: TPLABEL "모양"
 TPROW 800,3,74,5,28,tp_hlnames
8: SCALE eax,4
 lea eax,[r13+rax]
 LEAVE_
.Ltp_colours:              # the colours of the tool, ready-made ones, the ones used last
 push rbx
 sub rsp,32
 TPLABEL "도구의 색"
 TPROW 100,4,28,10,28
 TPLABEL "기본 색"
 cmp dword ptr [rip+tp_tool],M_HIGH
 je 2f
 TPROW 200,10,20,3,20
 SCALE eax,5
 sub r13d,eax
 TPROW 210,10,20,3,20
 jmp 3f
2: TPROW 200,8,26,3,22
3: cmp dword ptr [rip+cl_recent],-1
 je 4f
 TPLABEL "최근에 쓴 색"
 lea rsi,[rip+cl_recent]   # as many as there are
 xor edi,edi
31: cmp edi,CL_RECENT
 jae 32f
 cmp dword ptr [rsi+rdi*4],-1
 je 32f
 inc edi
 jmp 31b
32: SCALE eax,20
 mov [rip+tp_rh],eax
 xor ebx,ebx
33: cmp ebx,edi
 jae 34f
 imul eax,ebx,23
 call sc
 add eax,[rip+tp_pad]
 mov edx,eax
 SCALE r8d,20
 lea ecx,[rbx+300]
 xor r9d,r9d
 call tp_put
 inc ebx
 jmp 33b
34: SCALE eax,28
 add r13d,eax
4: SCALE eax,26
 mov [rip+tp_rh],eax
 mov ecx,400
 mov edx,[rip+tp_pad]
 SCALE r8d,104
 STR r9,"다른 색..."
 call tp_put
 SCALE eax,34
 add r13d,eax
 add rsp,32
 pop rbx
 ret

# ---- open, close ------------------------------------------------------------------------
# tp_open: ecx = tool (M_TEXT, M_PEN, M_HIGH): its options under its button
PROC tp_open,144
 LOC _wc,0
 LOC _pt,80
 LOC _mi,88
 mov r12d,ecx
 call tp_close
 mov dword ptr [rip+tp_flen],0 # no search yet
 cmp dword ptr [rip+tp_cls],0
 jne 2f
 mov dword ptr [rip+tp_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 mov dword ptr [rbp+_wc+4],8 # CS_DBLCLKS: a quick second click counts too
 lea rax,[rip+tp_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 inv LoadCursorW,0,32512
 mov [rbp+_wc+40],rax
 STR rcx,"InkToolPop"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
2: mov [rip+tp_tool],r12d
 mov dword ptr [rip+tp_hot],0
 call tp_fonts
 call tp_layout
 mov r13d,eax              # height
 inv tp_btnx,r12           # under the button, inside the screen
 mov [rbp+_pt],eax
 mov eax,[rip+tbh]
 mov [rbp+_pt+4],eax
 inv ClientToScreen,[rip+hwnd],_pt
 SCALE r15d,TP_W
 mov dword ptr [rbp+_mi],40 # inside the work area of the screen the button is on
 inv MonitorFromPoint,[rbp+_pt],2
 inv GetMonitorInfoW,rax,_mi
 test eax,eax
 jz .Lto_put
 mov eax,[rbp+_mi+28]
 sub eax,r15d
 cmp [rbp+_pt],eax
 jle .Lto_l
 mov [rbp+_pt],eax
.Lto_l:
 mov eax,[rbp+_mi+20]
 cmp [rbp+_pt],eax
 jge .Lto_b
 mov [rbp+_pt],eax
.Lto_b:
 mov eax,[rbp+_mi+32]
 sub eax,r13d
 cmp [rbp+_pt+4],eax
 jle .Lto_t
 mov [rbp+_pt+4],eax
.Lto_t:
 mov eax,[rbp+_mi+24]
 cmp [rbp+_pt+4],eax
 jge .Lto_put
 mov [rbp+_pt+4],eax
.Lto_put:
 STR rcx,"InkToolPop"
 call u8w
 mov r14,rax
 inv CreateWindowExW,0x08000088,r14,0,0x80000000,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",r15,r13,[rip+hwnd],0,[rip+hinst],0
 mov [rip+tp_hwnd],rax     # WS_EX_NOACTIVATE | TOOLWINDOW | TOPMOST, WS_POPUP
 test rax,rax
 jz 9f
 inv ShowWindow,rax,4      # SW_SHOWNOACTIVATE
 call GetTickCount
 mov [rip+tp_t0],eax
9: call redraw
 LEAVE_
PROC tp_close
 call tp_fend
 mov rcx,[rip+pn_host]     # a pane: they are at the window's toolbar
 test rcx,rcx
 jz 2f
 inv PostMessageW,rcx,0x801F,0,0
2: mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 mov qword ptr [rip+tp_hwnd],0
 mov dword ptr [rip+tp_tool],0
 call DestroyWindow
 call redraw
9: LEAVE_
# tp_look: timer 6, after Windows said that another program comes forward. It also says so for a
#  window that only flashes up (an input method, a notice), and the options would seem never to
#  open: they go only when another program is in front twice in a row
PROC tp_look,16
 LOC _pid,0
 cmp qword ptr [rip+tp_hwnd],0
 je 8f
 call GetForegroundWindow
 test rax,rax
 jz 3f                     # nobody just now: look again
 mov dword ptr [rbp+_pid],0
 inv GetWindowThreadProcessId,rax,_pid
 call GetCurrentProcessId
 cmp eax,[rbp+_pid]
 je 8f                     # back here: they stay
 inc dword ptr [rip+tp_away]
 cmp dword ptr [rip+tp_away],2
 jb 9f
 call tp_close
8: inv KillTimer,[rip+hwnd],6
 jmp 9f
3: mov dword ptr [rip+tp_away],0
9: LEAVE_
# tp_toggle: ecx = tool: its options open, or put away when they show
PROC tp_toggle
 mov rax,[rip+pn_host]     # a pane: the window with the toolbar shows them
 test rax,rax
 jz 1f
 mov r8d,ecx
 inv PostMessageW,rax,0x111,r8,0
 LEAVE_
1: cmp ecx,[rip+tp_tool]
 jne 2f
 call GetTickCount         # just opened: this is the rest of a double click that was too slow or
 sub eax,[rip+tp_t0]       #  not quite in place for Windows to call it one. They stay
 cmp eax,TP_KEEP
 jb 9f
 call tp_close
9: LEAVE_
2: call tp_open
 LEAVE_
# tp_outside: ecx, edx = a press in the main window: the options go, unless it is on
#  the button of their tool (that press closes them itself)
PROC tp_outside
 cmp qword ptr [rip+pn_host],0
 jne 2f
 cmp qword ptr [rip+tp_hwnd],0
 je 9f
 call bar_hit
 cmp eax,[rip+tp_tool]
 je 9f
2: call tp_close
9: LEAVE_
# tp_btnx: ecx = button id -> eax = its left edge in client pixels
PROC tp_btnx
 mov r12d,ecx
 lea rbx,[rip+buttons]
 SCALE esi,6
 sub esi,[rip+tb_scroll]
2: movzx edi,word ptr [rbx]
 cmp edi,0xFFFF
 je 8f
 cmp edi,r12d
 je 8f
 call bw
 add esi,eax
 add rbx,32
 jmp 2b
8: mov eax,esi
 LEAVE_

# ---- the window -------------------------------------------------------------------------
PROC tp_proc,160           # rcx = hwnd, edx = msg, r8 = wParam, r9 = lParam
 LOC _ps,0                 # 72 bytes
 LOC _rcw,80
 mov rbx,rcx
 mov r12,r8
 mov r13,r9
 cmp edx,0x21              # WM_MOUSEACTIVATE: it never takes the focus
 jne 2f
 mov eax,3                 # MA_NOACTIVATE
 LEAVE_
2: cmp edx,0x14            # WM_ERASEBKGND: the paint covers all of it
 jne 21f
 mov eax,1
 LEAVE_
21: cmp edx,0xF
 jne 3f
 inv BeginPaint,rbx,_ps
 mov r12,rax
 inv GetClientRect,rbx,_rcw
 mov r13d,[rbp+_rcw+8]
 mov r14d,[rbp+_rcw+12]
 inv CreateCompatibleDC,r12 # drawn off screen, then put up in one go: no flicker
 mov rsi,rax
 inv CreateCompatibleBitmap,r12,r13,r14
 mov rdi,rax
 inv SelectObject,rsi,rdi
 mov r15,rax
 inv tp_paint,rsi
 inv BitBlt,r12,0,0,r13,r14,rsi,0,0,0xCC0020
 inv SelectObject,rsi,r15
 inv DeleteObject,rdi
 inv DeleteDC,rsi
 inv EndPaint,rbx,_ps
 xor eax,eax
 LEAVE_
3: cmp edx,0x201           # a press, or the second of a double one
 je 31f
 cmp edx,0x203
 jne 4f
31: movsx ecx,r13w
 mov edx,r13d
 sar edx,16
 call tp_at
 test eax,eax
 jz 39f
 inv tp_do,rax
39: xor eax,eax
 LEAVE_
4: cmp edx,0x200           # pointing: the item under it lights up
 jne 5f
 movsx ecx,r13w
 mov edx,r13d
 sar edx,16
 call tp_at
 cmp eax,[rip+tp_hot]
 je 41f
 mov [rip+tp_hot],eax
 inv InvalidateRect,rbx,0,0
41: inv LoadCursorW,0,32512
 cmp dword ptr [rip+tp_hot],10
 jb 42f
 inv LoadCursorW,0,32649
42: inv SetCursor,rax
 sub rsp,32                # and to hear when it leaves
 mov dword ptr [rsp],24
 mov dword ptr [rsp+4],2
 mov [rsp+8],rbx
 mov qword ptr [rsp+16],0
 mov rcx,rsp
 sub rsp,32
 call TrackMouseEvent
 add rsp,64
 xor eax,eax
 LEAVE_
5: cmp edx,0x2A3           # WM_MOUSELEAVE
 jne 6f
 mov dword ptr [rip+tp_hot],0
 inv InvalidateRect,rbx,0,0
 xor eax,eax
 LEAVE_
6: cmp edx,0x20            # WM_SETCURSOR: ours, set while pointing
 jne 7f
 mov eax,1
 LEAVE_
7: cmp edx,0x20A           # the wheel: the font list moves
 jne 71f
 cmp dword ptr [rip+tp_tool],M_TEXT
 jne 72f
 mov eax,r12d
 sar eax,16
 cdq
 mov ecx,-40
 idiv ecx
 mov ecx,eax
 call tp_scroll
72: xor eax,eax
 LEAVE_
71: inv DefWindowProcW,rbx,rdx,r12,r13
 LEAVE_
# tp_at: ecx, edx = point in the window -> eax = id there (ids 10 and up answer), 0 none
tp_at:
 lea r10,[rip+tp_it]
 mov r11d,[rip+tp_n]
2: dec r11d
 js 8f
 mov eax,[r10]
 cmp eax,10
 jae .Lta_hit
 cmp eax,6                 # the search and the size of the text take presses too
 je .Lta_hit
 cmp eax,2
 jne 3f
.Lta_hit:
 cmp ecx,[r10+4]
 jl 3f
 cmp ecx,[r10+12]
 jge 3f
 cmp edx,[r10+8]
 jl 3f
 cmp edx,[r10+16]
 jge 3f
 ret
3: add r10,32
 jmp 2b
8: xor eax,eax
 ret

# ---- the fields: the search of the fonts, the size of the text ----------------------------
# The window keeps the focus away from the options (an open editor goes on typing), so a field
#  is typed into through the main window, which then gets the keys and the input method.
# tp_fbegin: ecx = 1 search, 2 size
PROC tp_fbegin
 mov r12d,ecx
 call tp_fend              # the other one, if it was (it clobbers ecx)
 mov [rip+tp_fld],r12d
 mov dword ptr [rip+tp_clen],0
 cmp r12d,2
 jne 1f
 STR rcx,"%u"
 call u8w
 inv wsprintfW,+tp_sbuf,rax,"dword ptr [rip+textsize]"
 inv lstrlenW,+tp_sbuf
 mov [rip+tp_slen],eax
 mov dword ptr [rip+tp_sel],1
1: inv ImmAssociateContextEx,[rip+hwnd],0,0x10 # the input method (Korean letters) is wanted now
 inv SetFocus,[rip+hwnd]
 mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 inv InvalidateRect,rcx,0,0
9: LEAVE_
# tp_fend: the field is left: a size written is taken
PROC tp_fend
 mov ebx,[rip+tp_fld]
 test ebx,ebx
 jz 9f
 mov dword ptr [rip+tp_fld],0
 mov dword ptr [rip+tp_clen],0
 inv ImmAssociateContext,[rip+hwnd],0
 cmp ebx,2
 jne 3f
 mov ecx,[rip+tp_slen]
 test ecx,ecx
 jz 3f
 lea rsi,[rip+tp_sbuf]
 xor eax,eax
2: movzx edx,word ptr [rsi]
 sub edx,'0'
 lea eax,[rax+rax*4]
 lea eax,[rdx+rax*2]
 add rsi,2
 dec ecx
 jnz 2b
 mov ecx,TP_SIZEMIN        # in the range that makes sense
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,TP_SIZEMAX
 cmp eax,ecx
 cmovg eax,ecx
 mov [rip+textsize],eax
 call tp_save
 call redraw
3: mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 4f
 inv InvalidateRect,rcx,0,0
4: inv SetFocus,[rip+hwnd]  # the keys go where they were (an open editor, a pane)
9: LEAVE_
# tp_char: ecx = a letter typed in the field
PROC tp_char
 mov ebx,ecx
 cmp ebx,32
 jb 9f
 cmp ebx,127
 je 9f
 cmp dword ptr [rip+tp_fld],2
 je 5f
 mov eax,[rip+tp_flen]    # the search
 cmp eax,31
 jae 9f
 lea rcx,[rip+tp_find]
 mov [rcx+rax*2],bx
 inc dword ptr [rip+tp_flen]
 call fl_filter
 jmp 8f
5: lea eax,[rbx-'0']       # the size: digits only
 cmp eax,9
 ja 9f
 cmp dword ptr [rip+tp_sel],0
 je 51f
 mov dword ptr [rip+tp_sel],0
 mov dword ptr [rip+tp_slen],0
51: mov eax,[rip+tp_slen]
 cmp eax,3
 jae 9f
 lea rcx,[rip+tp_sbuf]
 mov [rcx+rax*2],bx
 inc dword ptr [rip+tp_slen]
8: mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 inv InvalidateRect,rcx,0,0
9: LEAVE_
# tp_key: ecx = a key pressed while a field has the keys (all of them are taken)
PROC tp_key
 mov ebx,ecx
 cmp ebx,0x1B              # Esc: left as it was
 jne 2f
 cmp dword ptr [rip+tp_fld],2
 jne 11f
 mov dword ptr [rip+tp_slen],0 # nothing written: nothing taken
 jmp 12f
11: mov dword ptr [rip+tp_flen],0
 call fl_filter
12: call tp_fend
 LEAVE_
2: cmp ebx,0x0D            # Enter: taken
 jne 3f
 call tp_fend
 LEAVE_
3: cmp ebx,8               # Backspace
 jne 4f
 cmp dword ptr [rip+tp_clen],0 # (letters still being composed: the input method takes it)
 jne 9f
 cmp dword ptr [rip+tp_fld],2
 jne 31f
 mov dword ptr [rip+tp_sel],0
 cmp dword ptr [rip+tp_slen],0
 je 9f
 dec dword ptr [rip+tp_slen]
 jmp 8f
31: cmp dword ptr [rip+tp_flen],0
 je 9f
 dec dword ptr [rip+tp_flen]
 call fl_filter
 jmp 8f
4: cmp ebx,0x2E            # Delete: all of it
 jne 9f
 cmp dword ptr [rip+tp_fld],2
 jne 41f
 mov dword ptr [rip+tp_slen],0
 mov dword ptr [rip+tp_sel],0
 jmp 8f
41: mov dword ptr [rip+tp_flen],0
 call fl_filter
8: mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 inv InvalidateRect,rcx,0,0
9: LEAVE_
# tp_ime: rcx = lParam of WM_IME_COMPOSITION: what is finished is typed, what is not is shown
PROC tp_ime,128
 LOC _b,0                  # 64 bytes
 mov r12,rcx
 inv ImmGetContext,[rip+hwnd]
 mov r13,rax
 test rax,rax
 jz 9f
 test r12d,0x800           # GCS_RESULTSTR
 jz 2f
 inv ImmGetCompositionStringW,r13,0x800,_b,60
 mov r14d,eax
 shr r14d,1
 xor ebx,ebx
1: cmp ebx,r14d
 jae 2f
 movzx ecx,word ptr [rbp+_b+rbx*2]
 call tp_char
 inc ebx
 jmp 1b
2: mov dword ptr [rip+tp_clen],0
 test r12d,8               # GCS_COMPSTR
 jz 3f
 inv ImmGetCompositionStringW,r13,8,+tp_comp,30
 shr eax,1
 cmp eax,0
 jl 3f
 mov [rip+tp_clen],eax
3: inv ImmReleaseContext,[rip+hwnd],r13
 mov rcx,[rip+tp_hwnd]
 test rcx,rcx
 jz 9f
 inv InvalidateRect,rcx,0,0
9: LEAVE_

# ---- choosing -----------------------------------------------------------------------------
# tp_cur: -> rdx = the four colours of the tool shown
tp_cur:
 lea rdx,[rip+colors]
 cmp dword ptr [rip+tp_tool],M_HIGH
 jne 2f
 lea rdx,[rip+hcolors]
2: ret
PROC tp_do                 # ecx = id pressed
 mov ebx,ecx
 cmp ebx,6                 # the search of the fonts: it takes the keys
 jne 01f
 mov ecx,1
 call tp_fbegin
 LEAVE_
01: cmp ebx,2              # the size of the text: so does it (the one of the pen is only shown)
 jne 02f
 cmp dword ptr [rip+tp_tool],M_TEXT
 jne 02f
 mov ecx,2
 call tp_fbegin
 LEAVE_
02: call tp_fend           # a press on anything else: what was written is taken
 lea eax,[rbx-100]         # the tool's colours: one is chosen
 cmp eax,3
 ja 2f
 mov [rip+coloridx],eax
 jmp 8f
2: lea eax,[rbx-200]       # a ready-made colour, or one used last: the chosen one takes it
 cmp eax,19
 ja 21f
 lea rcx,[rip+cl_presets]
 cmp dword ptr [rip+tp_tool],M_HIGH
 jne 22f
 lea rcx,[rip+hl_presets]
22: mov eax,[rcx+rax*4]
 jmp 23f
21: lea eax,[rbx-300]
 cmp eax,CL_RECENT-1
 ja 3f
 lea rcx,[rip+cl_recent]
 mov eax,[rcx+rax*4]
23: call tp_cur
 mov ecx,[rip+coloridx]
 mov [rdx+rcx*4],eax
 mov ecx,eax
 call color_used
 jmp 8f
3: cmp ebx,400             # another colour: the palette with the Windows picker
 jne 4f
 call tp_close
 call color_pick
 call tp_save
 LEAVE_
4: lea eax,[rbx-410]       # the mask tool: look for what is private, make the boxes final
 cmp eax,4
 ja 401f
 call tp_close
 lea ecx,[rbx-410+95]      # (with panes: on the document of the one in use)
 call bar_cmd
 LEAVE_
401: cmp ebx,418           # the capture tool: a file too, or not
 jne 402f
 xor dword ptr [rip+shot_file],1
 STR rdx,"CapFile"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+shot_file]"
 call redraw               # (the panes learn it while drawing)
 mov ecx,M_CAP
 call tp_open
 LEAVE_
402: lea eax,[rbx-415]
 cmp eax,2
 ja 40f
 lea rcx,[rip+tp_caps]
 movzx ebx,byte ptr [rcx+rax]
 call tp_close
 inv bar_cmd,rbx
 LEAVE_
40: lea eax,[rbx-500]      # text size
 cmp eax,7
 ja 41f
 lea rcx,[rip+tp_tsizes]
 mov eax,[rcx+rax*4]
 mov [rip+textsize],eax
 jmp 8f
41: cmp ebx,510
 jne 42f
 cmp dword ptr [rip+textsize],6
 jle 8f
 sub dword ptr [rip+textsize],2
 jmp 8f
42: cmp ebx,511
 jne 43f
 cmp dword ptr [rip+textsize],96
 jge 8f
 add dword ptr [rip+textsize],2
 jmp 8f
43: cmp ebx,512            # pen: thinner, thicker along the list
 jne 44f
 mov eax,[rip+pen_sz]
 lea rcx,[rip+tp_psizes]
 mov edx,6
431: cmp [rcx+rdx*4],eax
 jl 432f
 dec edx
 jns 431b
 jmp 8f
432: mov eax,[rcx+rdx*4]
 mov [rip+pen_sz],eax
 jmp 8f
44: cmp ebx,513
 jne 45f
 mov eax,[rip+pen_sz]
 lea rcx,[rip+tp_psizes]
 xor edx,edx
441: cmp [rcx+rdx*4],eax
 jg 432b
 inc edx
 cmp edx,7
 jb 441b
 jmp 8f
45: lea eax,[rbx-520]
 cmp eax,6
 ja 5f
 lea rcx,[rip+tp_psizes]
 mov eax,[rcx+rax*4]
 mov [rip+pen_sz],eax
 jmp 8f
5: cmp ebx,590             # the font list a page up, down
 jne 51f
 mov ecx,-(FL_VIS-1)
 call tp_scroll
 LEAVE_
51: cmp ebx,591
 jne 52f
 mov ecx,FL_VIS-1
 call tp_scroll
 LEAVE_
52: lea eax,[rbx-600]      # a font
 cmp eax,FL_VIS-1
 ja 6f
 add eax,[rip+tp_fs]
 cmp eax,[rip+fl_tot]
 jae 9f
 lea rcx,[rip+fl_list]
 mov eax,[rcx+rax*4]
 cmp eax,NFONT
 jae 53f
 mov [rip+tx_font],eax
 jmp 54f
53: sub eax,NFONT          # an installed one: by its name
 shl eax,6
 lea rcx,[rip+fl_names]
 add rcx,rax
 .irp o,0,16,32,48
 movups xmm0,[rcx+\o]
 movups [rip+tx_fname+\o],xmm0
 .endr
 mov dword ptr [rip+tx_font],NFONT
54: call edit_style
 jmp 8f
6: lea eax,[rbx-700]       # bold, italic, underline: as their buttons did
 cmp eax,2
 ja 7f
 lea rcx,[rip+tx_bold]
 xor dword ptr [rcx+rax*4],1
 call edit_style
 jmp 8f
7: lea eax,[rbx-800]       # highlighter: mark, underline, strike out
 cmp eax,2
 ja 9f
 mov [rip+hl_style],eax
8: call tp_save
 cmp qword ptr [rip+tp_hwnd],0 # (by a key: none to draw; no window would mean every window)
 je 81f
 inv InvalidateRect,[rip+tp_hwnd],0,0
81:
 call redraw
9: LEAVE_

# ---- drawing ------------------------------------------------------------------------------
PROC tp_paint,240          # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _ch,32
 LOC _f,40
 LOC _w,48
 LOC _t,112                # 48 letters
 mov r12,rcx
 inv GetClientRect,[rip+tp_hwnd],_rc
 inv fill,r12,_rc,0xC8C0B8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 inv SetBkMode,r12,1
 inv SelectObject,r12,[rip+font_ui]
 lea r15,[rip+tp_it]
 mov r14d,[rip+tp_n]
.Ltp_next:
 dec r14d
 js 9f
 mov ebx,[r15]
 movups xmm0,[r15+4]
 movups [rbp+_rc],xmm0
 cmp ebx,[rip+tp_hot]      # under the pointer
 jne 1f
 cmp ebx,100
 jb 1f
 cmp ebx,400
 jb 1f
 inv fill,r12,_rc,0xF4F1EF
1: call .Ltp_item
 add r15,32
 jmp .Ltp_next
9: LEAVE_
.Ltp_box:                # esi = the colour of the frame: a white box; the accent: the box typed into
 inv fill,r12,_rc,rsi
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 cmp esi,ACCENT
 jne 1f
 inv fill,r12,_rc,rsi      # a second line, and a tint inside
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFCF3E8
 ret
1: inv fill,r12,_rc,0xFFFFFF
 ret
.Ltp_item:                 # ebx = id, _rc = its box, r15 = item
 push rbx
 sub rsp,48
 cmp ebx,6
 je .Ltp_sbox
 cmp ebx,4
 je .Ltp_lbox
 cmp ebx,5
 je .Ltp_track
 cmp ebx,1
 jne 2f
 inv SetTextColor,r12,0x8A827C # a heading
 mov rcx,[r15+24]
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x24
 jmp .Ltp_done
2: cmp ebx,3               # the size shown
 ja 3f
 mov esi,[rip+textsize]
 STR rcx,"%upt"
 cmp ebx,2
 je .Ltp_size
 mov eax,[rip+pen_sz]      # pen: tenths
 xor edx,edx
 mov ecx,10
 div ecx
 mov esi,eax
 mov edi,edx
 STR rcx,"%u.%upt"
21: call u8w
 inv wsprintfW,+statbuf,rax,rsi,rdi
 inv SetTextColor,r12,0x3A3430
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
 jmp .Ltp_done
3: lea eax,[rbx-100]       # the tool's own colours: round, a ring round the chosen one
 cmp eax,3
 ja 4f
 mov esi,eax
 call tp_cur
 mov edi,[rdx+rsi*4]
 cmp esi,[rip+coloridx]
 jne 31f
 mov ecx,ACCENT
 xor edx,edx
 call .Ltp_disc
 SCALE edx,3
 mov ecx,0xFFFFFF
 call .Ltp_disc
 SCALE edx,5
 jmp 32f
31: mov ecx,0xC8C0B8
 SCALE edx,2
 call .Ltp_disc
 SCALE edx,3
32: mov ecx,edi
 call .Ltp_disc
 jmp .Ltp_done
4: lea eax,[rbx-200]       # ready-made and recent colours: squares
 cmp eax,CL_RECENT+99
 ja 5f
 cmp eax,19
 jbe 41f
 cmp eax,100
 jb 5f
 lea rcx,[rip+cl_recent]
 sub eax,100
 mov edi,[rcx+rax*4]
 jmp 42f
41: lea rcx,[rip+cl_presets]
 cmp dword ptr [rip+tp_tool],M_HIGH
 jne 411f
 lea rcx,[rip+hl_presets]
411: mov edi,[rcx+rax*4]
42: mov r8d,0xD0C8C0
 cmp ebx,[rip+tp_hot]
 jne 43f
 mov r8d,0x3A3430
43: inv fill,r12,_rc,r8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,rdi
 jmp .Ltp_done
5: lea eax,[rbx-400]       # a button with words
 cmp eax,19
 ja 6f
 call .Ltp_frame
 inv SetTextColor,r12,0x3A3430
 mov rcx,[r15+24]
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x25
 jmp .Ltp_done
6: lea eax,[rbx-500]       # text sizes
 cmp eax,7
 ja 7f
 lea rcx,[rip+tp_tsizes]
 mov edi,[rcx+rax*4]
 xor esi,esi
 cmp edi,[rip+textsize]
 sete sil
 call .Ltp_chip
 STR rcx,"%u"
 call u8w
 inv wsprintfW,+statbuf,rax,rdi
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
 jmp .Ltp_done
7: lea eax,[rbx-510]       # - and +
 cmp eax,3
 ja 8f
 xor esi,esi
 call .Ltp_chip
 mov eax,0xE738            # minus
 test ebx,1
 jz 71f
 mov eax,0xE710            # plus
71: mov [rbp+_ch],ax
 inv SelectObject,r12,[rip+font_sm_ico]
 inv DrawTextW,r12,_ch,1,_rc,0x25
 inv SelectObject,r12,[rip+font_ui]
 jmp .Ltp_done
8: lea eax,[rbx-520]       # pen thickness: a line that thick
 cmp eax,6
 ja 10f
 lea rcx,[rip+tp_psizes]
 mov edi,[rcx+rax*4]
 xor esi,esi
 cmp edi,[rip+pen_sz]
 sete sil
 call .Ltp_chip
 SCALE r13d,16
 mov eax,edi               # tenths of a point -> pixels: * dpi / 720
 imul eax,[rip+dpi]
 cdq
 mov ecx,720
 idiv ecx
 cmp eax,1
 adc eax,0
 cmp eax,r13d
 cmovg eax,r13d
 mov ecx,[rbp+_rc+4]
 add ecx,[rbp+_rc+12]
 sub ecx,eax
 sar ecx,1
 mov [rbp+_rc+4],ecx
 add ecx,eax
 mov [rbp+_rc+12],ecx
 SCALE eax,6
 add [rbp+_rc],eax
 sub [rbp+_rc+8],eax
 inv fill,r12,_rc,0x3A3430
 jmp .Ltp_done
10: lea eax,[rbx-590]      # the arrows beside the font list
 cmp eax,1
 ja 103f
 mov r8d,0xD8D2CD          # nothing more that way
 test eax,eax
 jnz 1001f
 cmp dword ptr [rip+tp_fs],0
 jle 1002f
 mov r8d,0x6A625C
 jmp 1002f
1001: mov ecx,[rip+fl_tot]
 sub ecx,FL_VIS
 cmp [rip+tp_fs],ecx
 jge 1002f
 mov r8d,0x6A625C
1002: inv SetTextColor,r12,r8
 mov eax,0xE70E            # up
 cmp ebx,590
 je 1003f
 mov eax,0xE70D            # down
1003: mov [rbp+_ch],ax
 inv SelectObject,r12,[rip+font_sm_ico]
 inv DrawTextW,r12,_ch,1,_rc,0x25
 inv SelectObject,r12,[rip+font_ui]
 jmp .Ltp_done
103: lea eax,[rbx-600]     # a row of the font list, in its own face
 cmp eax,FL_VIS-1
 ja 11f
 add eax,[rip+tp_fs]
 cmp eax,[rip+fl_tot]
 jae .Ltp_done
 lea rcx,[rip+fl_list]
 mov edi,[rcx+rax*4]
 inv fl_issel,rdi
 mov esi,eax
 test esi,esi
 jz 1031f
 inv fill,r12,_rc,0xFBEBDD
1031: cmp edi,NFONT         # a line over the first installed one
 jne 1032f
 cmp ebx,600
 je 1032f
 movups xmm0,[rbp+_rc]
 movups [rbp+_r2],xmm0
 mov eax,[rbp+_rc+4]
 inc eax
 mov [rbp+_r2+12],eax
 inv fill,r12,_r2,0xE0DCD8
1032: SCALE eax,10
 add [rbp+_rc],eax
 SCALE r13d,15
 mov eax,edi
 call fl_face
 inv mkfont,rax,r13,400
 mov [rbp+_f],rax
 inv SelectObject,r12,rax
 mov r8d,0x3A3430
 test esi,esi
 jz 1033f
 mov r8d,ACCENT
1033: inv SetTextColor,r12,r8
 cmp edi,NFONT             # the name: in Korean for those offered first
 jae 1034f
 imul eax,edi,24
 lea rcx,[rip+font_face]
 mov rcx,[rcx+rax+8]
 call u8w
 jmp 1035f
1034: mov eax,edi
 call fl_face
1035: inv DrawTextW,r12,rax,~0,_rc,0x8024
 inv SelectObject,r12,[rip+font_ui]
 inv DeleteObject,[rbp+_f]
 jmp .Ltp_done
11: lea eax,[rbx-700]      # bold, italic, underline
 cmp eax,2
 ja 12f
 lea rcx,[rip+tx_bold]
 mov esi,[rcx+rax*4]
 lea rcx,[rip+tp_biu]
 movzx eax,word ptr [rcx+rax*2]
 mov [rbp+_ch],ax
 call .Ltp_chip
 inv SelectObject,r12,[rip+font_ico]
 inv DrawTextW,r12,_ch,1,_rc,0x25
 inv SelectObject,r12,[rip+font_ui]
 jmp .Ltp_done
12: lea eax,[rbx-800]      # highlighter shapes
 cmp eax,2
 ja .Ltp_done
 xor esi,esi
 cmp eax,[rip+hl_style]
 sete sil
 call .Ltp_chip
 mov rcx,[r15+24]
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x25
 jmp .Ltp_done
.Ltp_sbox:                 # the search of the fonts
 sub rsp,48
 mov esi,0xC8C0B8
 cmp dword ptr [rip+tp_fld],1
 jne 1f
 mov esi,ACCENT
1: call .Ltp_box
 SCALE ecx,6
 add [rbp+_rc],ecx
 mov eax,[rip+tp_flen]
 lea rcx,[rip+tp_find]
 mov word ptr [rcx+rax*2],0
 inv lstrcpynW,_t,+tp_find,48
 mov eax,[rip+tp_clen]
 test eax,eax
 jz 2f
 lea rcx,[rip+tp_comp]
 mov word ptr [rcx+rax*2],0
 inv lstrcatW,_t,+tp_comp
2: cmp word ptr [rbp+_t],0
 jne 3f
 inv SetTextColor,r12,0xA8A29C # nothing yet: what it is for
 STR rcx,"글꼴 검색"
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x824
 jmp 4f
3: inv SetTextColor,r12,0x3A3430
 inv DrawTextW,r12,_t,~0,_rc,0x824
4: cmp dword ptr [rip+tp_fld],1 # a caret after the letters
 jne 9f
 inv lstrlenW,_t
 inv GetTextExtentPoint32W,r12,_t,rax,_r2
 mov eax,[rbp+_rc]
 add eax,[rbp+_r2]
 mov [rbp+_r2],eax
 inc eax
 mov [rbp+_r2+8],eax
 SCALE ecx,5
 mov eax,[rbp+_rc+4]
 add eax,ecx
 mov [rbp+_r2+4],eax
 mov eax,[rbp+_rc+12]
 sub eax,ecx
 mov [rbp+_r2+12],eax
 inv fill,r12,_r2,0x3A3430
9: add rsp,48
 jmp .Ltp_done
.Ltp_size:                 # the size of the text: a box in which a number can be written
 sub rsp,48
 mov esi,0xC8C0B8
 cmp dword ptr [rip+tp_fld],2
 jne 1f
 mov esi,ACCENT
 call .Ltp_box
 mov eax,[rip+tp_slen]
 lea rcx,[rip+tp_sbuf]
 mov word ptr [rcx+rax*2],0
 inv lstrcpynW,_t,+tp_sbuf,8
 inv lstrlenW,_t
 mov edi,eax
 inv GetTextExtentPoint32W,r12,_t,rdi,_r2
 mov eax,[rbp+_rc+8]       # the text is in the middle: from x to x + width
 sub eax,[rbp+_rc]
 sub eax,[rbp+_r2]
 sar eax,1
 add eax,[rbp+_rc]
 mov r8d,eax
 add eax,[rbp+_r2]
 mov r9d,eax
 SCALE ecx,5
 mov eax,[rbp+_rc+4]
 add eax,ecx
 mov [rbp+_r2+4],eax
 mov eax,[rbp+_rc+12]
 sub eax,ecx
 mov [rbp+_r2+12],eax
 mov [rbp+_r2],r8d
 mov [rbp+_r2+8],r9d
 cmp dword ptr [rip+tp_sel],0
 je 2f
 inv fill,r12,_r2,0xF5D9BF # taken whole: a number written replaces it
2: mov eax,[rbp+_r2+8]     # the caret, after the digits
 inc eax
 mov [rbp+_r2],eax
 inc eax
 mov [rbp+_r2+8],eax
 inv fill,r12,_r2,0x3A3430
3: inv SetTextColor,r12,0x3A3430
 inv DrawTextW,r12,_t,~0,_rc,0x825
 jmp 9f
1: call .Ltp_box
 mov esi,[rip+textsize]
 STR rcx,"%upt"
 call u8w
 inv wsprintfW,+statbuf,rax,rsi,0
 inv SetTextColor,r12,0x3A3430
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
9: add rsp,48
 jmp .Ltp_done
.Ltp_lbox:                 # the font list's frame
 inv fill,r12,_rc,0xDDD9D6
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 jmp .Ltp_done
.Ltp_track:                # where the rows shown are in the list
 cmp dword ptr [rip+fl_tot],FL_VIS
 jle .Ltp_done
 SCALE r9d,14
 mov ecx,[rbp+_rc+12]
 sub ecx,[rbp+_rc+4]
 mov eax,ecx
 imul eax,eax,FL_VIS
 cdq
 idiv dword ptr [rip+fl_tot]
 cmp eax,r9d
 cmovl eax,r9d
 mov r9d,eax
 sub ecx,eax
 mov eax,ecx
 imul eax,dword ptr [rip+tp_fs]
 mov ecx,[rip+fl_tot]
 sub ecx,FL_VIS
 cdq
 idiv ecx
 add eax,[rbp+_rc+4]
 mov [rbp+_rc+4],eax
 add eax,r9d
 mov [rbp+_rc+12],eax
 SCALE eax,6
 add [rbp+_rc],eax
 sub [rbp+_rc+8],eax
 inv fill,r12,_rc,0xC8C0B8
.Ltp_done:
 add rsp,48
 pop rbx
 ret
.Ltp_frame:                # _rc: a light frame
 sub rsp,40
 inv fill,r12,_rc,0xDDD9D6
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 mov r8d,0xFFFFFF
 cmp ebx,[rip+tp_hot]
 jne 2f
 mov r8d,0xF4F1EF
2: inv fill,r12,_rc,r8
 dec dword ptr [rbp+_rc]
 dec dword ptr [rbp+_rc+4]
 inc dword ptr [rbp+_rc+8]
 inc dword ptr [rbp+_rc+12]
 add rsp,40
 ret
.Ltp_chip:                 # _rc, esi = 1 when chosen: framed, or tinted when chosen
 sub rsp,40
 test esi,esi
 jnz 2f
 call .Ltp_frame
 inv SetTextColor,r12,0x3A3430
 add rsp,40
 ret
2: inv fill,r12,_rc,0xE8B48A
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFBEBDD
 dec dword ptr [rbp+_rc]
 dec dword ptr [rbp+_rc+4]
 inc dword ptr [rbp+_rc+8]
 inc dword ptr [rbp+_rc+12]
 inv SetTextColor,r12,ACCENT
 add rsp,40
 ret
.Ltp_disc:                 # ecx = colour, edx = inset: a disc in _rc
 push rbx
 push rsi
 sub rsp,56
 mov ebx,ecx
 mov esi,edx
 inv SetDCBrushColor,r12,rbx
 inv GetStockObject,18
 inv SelectObject,r12,rax
 inv GetStockObject,8      # NULL_PEN
 inv SelectObject,r12,rax
 mov edx,[rbp+_rc]
 add edx,esi
 mov r8d,[rbp+_rc+4]
 add r8d,esi
 mov r9d,[rbp+_rc+8]
 sub r9d,esi
 inc r9d
 mov eax,[rbp+_rc+12]
 sub eax,esi
 inc eax
 inv Ellipse,r12,rdx,r8,r9,rax
 add rsp,56
 pop rsi
 pop rbx
 ret
.section .rdata,"dr"
 .p2align 1
tp_biu: .short 0xE8DD,0xE8DB,0xE8DC
.text
