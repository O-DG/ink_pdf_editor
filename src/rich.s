# ============================================================================
#  rich.s - text with its looks: copied from a page and pasted on one
#  A text is rt_text (UTF-16, lines end with 10) and, for every character, the number of its look
#  (rt_lk): face, size, colour, bold / italic / underline / strike out / raised / lowered.
#  - copying: the chosen runs become such a text (the colour is looked up in the drawing); it goes to
#    the clipboard as text and, when the looks are kept, as RTF and HTML too
#  - pasting: RTF, else HTML, else the text alone in the style of the text tool. It is set in lines on
#    the page, at the pointer, in one revision; every font used gets embedded
#  rt_keep ("KeepLook" in HKCU) says what Ctrl+C and Ctrl+V do. Ctrl+Alt+C / V always keep the looks,
#  Ctrl+Shift+V never does.
# ============================================================================
.set RT_MAX,0xFF00         # characters
.set RT_LOOKS,1024
.set RT_FACES,64
.set RT_SLOTS,32           # fonts written by one paste
.set RT_UNIQ,3900          # different characters of a font
.set RL_FACE,0             # a look: number in rt_fcode, twips, RRGGBB, flags
.set RL_SZ,4
.set RL_COL,8
.set RL_FL,12
.set RL_B,1
.set RL_I,2
.set RL_U,4
.set RL_S,8
.set RL_SUP,16
.set RL_SUB,32
.set SL_NUM,0              # a font built (fb_build)
.set SL_FACE,4
.set SL_FAKE,8
.set SL_CNT,12
.set SL_TTF,16
.set SL_LEN,24
.set SL_W,32
.set SL_UNI,40
.set SL_MAP,48             # character -> glyph
.set SL_NAME,64
.set SL_FNAME,96
.set SL_BOLD,96+64
.set SL_SIZE,176
.set RF_MAX,512            # fonts in the table of an RTF
.set RC_MAX,512            # its colours
.set RG_MAX,250            # its groups, one in the other
.set HS_MAX,200            # elements of HTML, one in the other

.section .rdata,"dr"
 .p2align 3
c_rtl0: .double 0.04       # where a line under text is looked for, and one through it
c_rtl1: .double 0.2
c_rtl2: .double -0.36
c_rtl3: .double -0.18
c_rts8: .double 0.8        # raised and lowered text: how small, how far
c_rts1: .double 0.15
c_rts0: .double -0.04
c_rts3: .double -0.4
c_rt06: .double 0.65       # raised and lowered text, so large
c_rtup: .double 0.35
c_rtdn: .double -0.15
c_rtbold: .double 0.045
c_rttop: .double 0.65      # from the pointer up to the top of the first line, in its size
c_rtcol: .double 0.4
c_rtmar: .double 24        # DIP
c_rttab: .double 48
c_rthuge: .double 1000000000
c_rtstr: .double 0.27
c_rtin: .double 0.22
c_rtsh: .double 0.12
c_rttab0: .double 0.24     # as far as letters reach below the line
c_rteps: .double 0.01

.data
 .p2align 3
 .globl rt_keep,rt_want,rt_n,rt_ln,rt_done,rt_lines
rt_b: .quad 0,0,0          # the buffer RTF and HTML are written to
rt_keep: .long 1           # the setting
rt_want: .long 0           # what the command under way does
rt_ready: .long 0          # the names of the fonts are known
rt_one: .long 0            # the runs are one line, in any direction
rt_cfr: .long 0            # clipboard formats
rt_cfh: .long 0
rt_done: .long 0           # pastes so far (the tests look at it)
rt_lines: .long 0          # lines of the last one, and those that found no room
rt_cut: .long 0
rt_ox: .long -9999         # the last paste: where, what, which revision
rt_oy: .long 0
rt_okind: .long 0
rt_ogen: .long 0
rt_oseq: .long 0
rt_opg: .long 0
 .p2align 3
rt_obuf: .quad 0
rt_ov: .double 0           # its lower end on the page
rt_bg: .long 0xFFFFFF
.bss
 .p2align 4
rt_cur: .skip 16           # the look new characters get
rt_looks: .skip RT_LOOKS*16
rt_text: .skip RT_MAX*2+256
rt_lk: .skip RT_MAX*2+256
rt_sl: .skip RT_MAX+256    # the font (slot) of each
rt_n: .skip 4
rt_ln: .skip 4
rt_fn: .skip 4
rt_last: .skip 4
rt_fcode: .skip RT_FACES*4 # a face: number of the font (as in fl_list), and the one that helps out
rt_ffall: .skip RT_FACES*4
rt_nt: .skip 80            # a name without blanks, styles and capitals
rt_nb: .skip 1200
rt_ab: .skip 1100
rt_nf: .skip 8*3*64        # the fonts offered first: their three names, made so
rt_ni: .skip FL_MAX*128    # the installed ones: the face, the PostScript name when the face is not ASCII
rt_ntab: .skip 32768+16
rt_paperp: .skip 8         # and a dot of its paper
rt_pw: .skip 8             # the page drawn, for the colours
rt_in: .skip 8             # what came from the clipboard
rt_inn: .skip 8
 .p2align 4
rp_st: .skip 32            # RTF: where text goes (0 text, 1 nowhere, 2 fonts, 3 colours), \uc, code page, hidden, symbols
.set rp_dest,rp_st
.set rp_uc,rp_st+4
.set rp_cp,rp_st+8
.set rp_hid,rp_st+12
.set rp_sym,rp_st+16
rp_stk: .skip RG_MAX*48+48
rp_word: .skip 64
rp_depth: .skip 4
rp_skip: .skip 4
rp_lead: .skip 4
rp_acp: .skip 4
rp_deff: .skip 4
rp_rgb: .skip 4
rf_n: .skip 4
rcl_n: .skip 4
rf_num: .skip RF_MAX*4
rf_cp: .skip RF_MAX*4
rf_len: .skip RF_MAX*4
rf_face: .skip RF_MAX*4
rf_name: .skip RF_MAX*64
rcl_tab: .skip RC_MAX*4
hp_nl: .skip 4             # HTML: line ends due, a blank due, inside a row, depth, hidden, blanks stay
hp_sp: .skip 4
hp_cell: .skip 4
hp_depth: .skip 4
hp_hid: .skip 4
hp_pre: .skip 4
hp_li: .skip 4
 .p2align 4
hp_spl: .skip 16           # the look of the blank due
hp_stk: .skip HS_MAX*48+48 # name 16, look 16, hidden | blanks stay << 1, list, its count, line ends at its end
hp_val: .skip 4100
hp_fam: .skip 260
 .p2align 4
rt_sn: .skip 4             # slots
rt_sfall: .skip 4
rt_scode: .skip RT_SLOTS*4
rt_sbold: .skip RT_SLOTS*4
rt_scnt: .skip RT_SLOTS*4
rt_sdc: .skip RT_SLOTS*8
rt_shf: .skip RT_SLOTS*8
rt_sho: .skip RT_SLOTS*8
rt_srec: .skip RT_SLOTS*8
rt_suq: .skip RT_SLOTS*RT_UNIQ*2
rt_seen: .skip RT_SLOTS*8192
rt_miss: .skip RT_SLOTS*8192
rt_ents: .skip RT_SLOTS*48
rt_fnsave: .skip 64
 .p2align 3
rt_u: .skip 8              # where: DIP on the page
rt_v: .skip 8
rt_av: .skip 8             # room in a line
rt_lw: .skip 8             # the line just measured: its width, the largest size, where it ends, the next
rt_lh: .skip 8
rt_le: .skip 4
rt_lx: .skip 4
rt_pg: .skip 4
rt_stack: .skip 4          # under the paste before
.text

# ---- the text ------------------------------------------------------------------------------
rt_reset:
 xor eax,eax
 mov [rip+rt_n],eax
 mov [rip+rt_ln],eax
 mov [rip+rt_fn],eax
 mov [rip+rt_last],eax
 mov [rip+rt_cur+RL_FACE],eax
 mov [rip+rt_cur+RL_COL],eax
 mov [rip+rt_cur+RL_FL],eax
 mov dword ptr [rip+rt_cur+RL_SZ],240
 ret
# rt_look: -> eax = number of the look rt_cur
rt_look:
 lea rdx,[rip+rt_looks]
 movups xmm0,[rip+rt_cur]
 mov eax,[rip+rt_last]
 cmp eax,[rip+rt_ln]
 jae 1f
 mov ecx,eax
 shl ecx,4
 movups xmm1,[rdx+rcx]
 pcmpeqd xmm1,xmm0
 pmovmskb ecx,xmm1
 cmp ecx,0xFFFF
 je 9f
1: mov ecx,[rip+rt_ln]
2: dec ecx
 js 3f
 mov eax,ecx
 shl eax,4
 movups xmm1,[rdx+rax]
 pcmpeqd xmm1,xmm0
 pmovmskb eax,xmm1
 cmp eax,0xFFFF
 jne 2b
 mov eax,ecx
 jmp 8f
3: mov eax,[rip+rt_ln]
 cmp eax,RT_LOOKS          # (too many: the last one again)
 jb 4f
 dec eax
 jmp 8f
4: inc dword ptr [rip+rt_ln]
 mov ecx,eax
 shl ecx,4
 movups [rdx+rcx],xmm0
8: mov [rip+rt_last],eax
9: ret
# rt_put: eax = UTF-16 unit: it is added, in the look rt_cur
rt_put:
 mov r8d,eax
 call rt_look
 mov ecx,[rip+rt_n]
 cmp ecx,RT_MAX
 jae 9f
 lea rdx,[rip+rt_text]
 mov [rdx+rcx*2],r8w
 lea rdx,[rip+rt_lk]
 mov [rdx+rcx*2],ax
 inc dword ptr [rip+rt_n]
9: ret
# rt_prev: -> eax = the character added last, 0 when there is none
rt_prev:
 xor eax,eax
 mov ecx,[rip+rt_n]
 test ecx,ecx
 jz 9f
 lea rdx,[rip+rt_text]
 movzx eax,word ptr [rdx+rcx*2-2]
9: ret

# ---- names of fonts ------------------------------------------------------------------------
# rt_norm: rcx = UTF-16 name, rdx = 64 bytes for it without blanks, signs, capitals and styles
PROC rt_norm
 mov rsi,rcx
 mov rdi,rdx
 mov rbx,rdx
 mov r12d,31
1: movzx eax,word ptr [rsi]
 add rsi,2
 test eax,eax
 jz 3f
 cmp eax,0x80
 jae 2f
 lea ecx,[rax-48]
 cmp ecx,9
 jbe 2f
 or eax,32
 lea ecx,[rax-97]
 cmp ecx,25
 ja 1b
2: mov [rdi],ax
 add rdi,2
 dec r12d
 jnz 1b
3: mov word ptr [rdi],0
 .irp t,identityh,bold,italic,oblique,regular
 STR rdx,"\t"
 call .Lrn_cut
 .endr
 .irp t,0x0074006D,0x00730070 # a closing "mt", then "ps"
 mov rdi,rbx
4: cmp word ptr [rdi],0
 je 5f
 add rdi,2
 jmp 4b
5: mov rax,rdi
 sub rax,rbx
 cmp rax,8
 jbe 6f
 cmp dword ptr [rdi-4],\t
 jne 6f
 mov word ptr [rdi-4],0
6:
 .endr
 LEAVE_
.Lrn_cut:                  # rbx = text, rdx = letters: taken out
 mov r8,rbx
1: cmp word ptr [r8],0
 je 9f
 xor ecx,ecx
2: movzx eax,byte ptr [rdx+rcx]
 test eax,eax
 jz 4f
 cmp [r8+rcx*2],ax
 jne 3f
 inc ecx
 jmp 2b
3: add r8,2
 jmp 1b
4: lea r9,[r8+rcx*2]
5: mov ax,[r9]
 mov [r8],ax
 add r9,2
 add r8,2
 test ax,ax
 jnz 5b
9: ret
# rt_eq: rcx, rdx = UTF-16 -> ZF set when they are the same and not empty
rt_eq:
 cmp word ptr [rcx],0
 je 3f
1: movzx eax,word ptr [rcx]
 cmp ax,[rdx]
 jne 2f
 add rcx,2
 add rdx,2
 test eax,eax
 jnz 1b
 xor eax,eax
2: ret
3: or eax,1
 ret
# rt_fonts: the names of the fonts there are, made comparable (once, or again after a font change)
PROC rt_fonts
 cmp dword ptr [rip+rt_ready],0
 je 1f
 cmp dword ptr [rip+fl_ready],0
 jne 9f
1: mov dword ptr [rip+rt_ready],1
 call tp_fonts
 xor ebx,ebx
2: lea rcx,[rip+font_face]
 mov rcx,[rcx+rbx*8]
 call u8w
 mov ecx,ebx
 shl ecx,6
 lea rdx,[rip+rt_nf]
 add rdx,rcx
 inv rt_norm,rax,rdx
 inc ebx
 cmp ebx,NFONT*3
 jb 2b
 inv CreateCompatibleDC,0
 mov r12,rax
 xor ebx,ebx
3: cmp ebx,[rip+fl_cnt]
 jae 8f
 mov eax,ebx
 shl eax,6
 lea rsi,[rip+fl_names]
 add rsi,rax
 mov eax,ebx
 shl eax,7
 lea rdi,[rip+rt_ni]
 add rdi,rax
 inv rt_norm,rsi,rdi
 mov word ptr [rdi+64],0
 mov rax,rsi
4: movzx ecx,word ptr [rax]
 add rax,2
 test ecx,ecx
 jz 7f
 cmp ecx,0x80
 jb 4b
 inv mkfont,rsi,64,400     # not ASCII: the name other programs know it by
 mov r13,rax
 inv SelectObject,r12,r13
 mov r14,rax
 inv GetFontData,r12,0x656D616E,0,+rt_ntab,32768
 mov ecx,eax
 call .Lrf_ps
 test eax,eax
 jz 5f
 lea rdx,[rdi+64]
 inv rt_norm,+rt_nb,rdx
5: inv SelectObject,r12,r14
 inv DeleteObject,r13
7: inc ebx
 jmp 3b
8: inv DeleteDC,r12
9: LEAVE_
.Lrf_ps:                   # rt_ntab, ecx = its bytes -> rt_nb = name 6 (PostScript), eax = 1
 xor eax,eax
 cmp ecx,32768             # (-1: none)
 ja 9f
 cmp ecx,18
 jb 9f
 lea r8,[rip+rt_ntab]
 movzx r9d,word ptr [r8+2]
 rol r9w,8                 # records
 movzx r10d,word ptr [r8+4]
 rol r10w,8                # where the names are
 lea r11,[r8+6]
1: dec r9d
 js 9f
 lea rax,[r11+12]
 sub rax,r8
 cmp eax,ecx
 ja 8f
 cmp word ptr [r11],0x0300 # platform 3, name 6
 jne 2f
 cmp word ptr [r11+6],0x0600
 je 3f
2: add r11,12
 jmp 1b
3: movzx eax,word ptr [r11+8]
 rol ax,8
 movzx edx,word ptr [r11+10]
 rol dx,8
 add edx,r10d
 cmp eax,120
 ja 8f
 lea r9d,[rax+rdx]
 cmp r9d,ecx
 ja 8f
 add r8,rdx
 lea r11,[rip+rt_nb]
 shr eax,1
 mov ecx,eax
4: dec ecx
 js 5f
 movzx eax,word ptr [r8]
 rol ax,8
 mov [r11],ax
 add r8,2
 add r11,2
 jmp 4b
5: mov word ptr [r11],0
 mov eax,1
 ret
8: xor eax,eax
9: ret
# rt_find: rcx = UTF-16 name -> eax = the font of that name here (as in fl_list), or -1
PROC rt_find
 mov rbx,rcx
 call rt_fonts
 inv rt_norm,rbx,+rt_nt
 xor ebx,ebx
1: mov eax,ebx
 xor edx,edx
 mov ecx,3
 div ecx
 bt dword ptr [rip+tp_avail],eax
 jnc 2f
 mov esi,eax
 mov edx,ebx
 shl edx,6
 lea rax,[rip+rt_nf]
 add rdx,rax
 lea rcx,[rip+rt_nt]
 call rt_eq
 je 8f
2: inc ebx
 cmp ebx,NFONT*3
 jb 1b
 xor ebx,ebx
3: cmp ebx,[rip+fl_cnt]
 jae 7f
 lea esi,[rbx+NFONT]
 mov eax,ebx
 shl eax,7
 lea rdi,[rip+rt_ni]
 add rdi,rax
 lea rcx,[rip+rt_nt]
 mov rdx,rdi
 call rt_eq
 je 8f
 lea rcx,[rip+rt_nt]
 lea rdx,[rdi+64]
 call rt_eq
 je 8f
 inc ebx
 jmp 3b
7: mov esi,-1
8: mov eax,esi
 LEAVE_
# rt_class: rt_nt -> eax = 0 a face without serifs, 1 with them, 2 a typewriter's
PROC rt_class
 .irp t,mono,courier,consol,menlo,typewriter
 STR rdx,"\t"
 call .Lrc_in
 mov eax,2
 je 9f
 .endr
 STR rdx,"sans"
 call .Lrc_in
 je 8f
 .irp t,serif,times,batang,myeongjo,myungjo,mincho,song,georgia,cambria,garamond,gungsuh,roman,palatino,bookantiqua
 STR rdx,"\t"
 call .Lrc_in
 mov eax,1
 je 9f
 .endr
 lea rcx,[rip+rt_nt]       # Batang, Myeongjo, Gungsuh in Korean
1: cmp word ptr [rcx],0
 je 8f
 mov edx,[rcx]
 mov eax,1
 cmp edx,0xD0D5BC14
 je 9f
 cmp edx,0xC870BA85
 je 9f
 cmp edx,0xC11CAD81
 je 9f
 add rcx,2
 jmp 1b
8: xor eax,eax
9: LEAVE_
.Lrc_in:                   # rdx = letters -> ZF set when they are in rt_nt
 lea r8,[rip+rt_nt]
1: xor ecx,ecx
2: movzx eax,byte ptr [rdx+rcx]
 test eax,eax
 jz 9f
 cmp [r8+rcx*2],ax
 jne 3f
 inc ecx
 jmp 2b
3: cmp word ptr [r8],0
 je 4f
 add r8,2
 jmp 1b
4: or eax,1
9: ret
# rt_faceof: rcx = UTF-16 name of a font, edx = 1 for Korean text -> eax = its number in rt_fcode.
#  One that is not here gives way to one of its kind
PROC rt_faceof
 mov rbx,rcx
 mov r12d,edx
 inv rt_find,rbx
 mov esi,eax
 call rt_class
 xor edi,edi               # characters it lacks: Batang or Malgun Gothic
 cmp eax,1
 jne 1f
 mov edi,3
1: test esi,esi
 jns 4f
 mov rcx,rbx               # a Korean name: a Korean font
2: movzx edx,word ptr [rcx]
 add rcx,2
 test edx,edx
 jz 3f
 cmp edx,0x80
 jb 2b
 mov r12d,1
3: mov esi,7
 cmp eax,2
 je 4f
 mov esi,edi               # 0, 3
 test r12d,r12d
 jnz 4f
 mov esi,5
 test edi,edi
 jz 4f
 mov esi,6
4: xor eax,eax             # known already?
 lea rcx,[rip+rt_fcode]
5: cmp eax,[rip+rt_fn]
 jae 6f
 cmp [rcx+rax*4],esi
 je 9f
 inc eax
 jmp 5b
6: cmp eax,RT_FACES
 jae 8f
 mov [rcx+rax*4],esi
 lea rcx,[rip+rt_ffall]
 mov [rcx+rax*4],edi
 inc dword ptr [rip+rt_fn]
 LEAVE_
8: xor eax,eax
9: LEAVE_
# rt_fname: eax = number of a font -> rax = its name (UTF-16)
rt_fname:
 cmp eax,NFONT
 jae 1f
 sub rsp,40
 call tx_face
 add rsp,40
 ret
1: sub eax,NFONT
 shl eax,6
 lea rcx,[rip+fl_names]
 add rax,rcx
 ret

# ---- from the page -------------------------------------------------------------------------
# rt_pdfface: rcx = FONT, edx = 1 for Korean text -> eax = its number in rt_fcode
PROC rt_pdfface
 mov rbx,rcx
 mov r12d,edx
 mov word ptr [rip+rt_nb],0
 mov rax,[rbx+F_DICT]
 DGETR BaseFont
 test rax,rax
 jz 5f
 mov rsi,rax
 call lex
 cmp eax,T_NAME
 jne 5f
 call mkkey
 lea rsi,[rip+keybuf]
 cmp byte ptr [rsi+6],'+'  # a subset: its mark goes
 jne 1f
 add rsi,7
1: lea rdi,[rip+rt_ab]
2: movzx eax,byte ptr [rsi]
 inc rsi
 cmp eax,'#'
 jne 3f
 movzx eax,byte ptr [rsi]
 call .Lrt_hex
 js 21f
 mov r8d,eax
 movzx eax,byte ptr [rsi+1]
 call .Lrt_hex
 js 21f
 shl r8d,4
 or eax,r8d
 add rsi,2
 jmp 3f
21: mov eax,'#'
3: mov [rdi],al
 inc rdi
 test eax,eax
 jnz 2b
 inv MultiByteToWideChar,65001,8,+rt_ab,~0,+rt_nb,500
 test eax,eax
 jnz 5f
 inv MultiByteToWideChar,949,0,+rt_ab,~0,+rt_nb,500 # older Korean programs
5: inv rt_faceof,+rt_nb,r12
 LEAVE_
.Lrt_hex:                  # eax = letter -> its value, SF set when it is no hex digit
 sub eax,48
 cmp eax,9
 jbe 1f
 or eax,32
 sub eax,49
 cmp eax,5
 ja 2f
 add eax,10
1: test eax,eax
 ret
2: or eax,-1
 ret
# rt_runcol: rcx = RUN -> eax = its colour (RRGGBB) in the drawing rt_pw: what differs most from
#  the paper around it
PROC rt_runcol,48
 LOC _bx,0
 xor eax,eax
 cmp qword ptr [rip+rt_pw],0
 je 9f
 mov rbx,rcx
 movsd xmm0,[rbx+R_BOX]
 movsd xmm1,[rbx+R_BOX+8]
 call u2p
 movsd [rbp+_bx],xmm0
 movsd [rbp+_bx+8],xmm1
 movsd xmm0,[rbx+R_BOX+16]
 movsd xmm1,[rbx+R_BOX+24]
 call u2p
 movsd [rbp+_bx+16],xmm0
 movsd [rbp+_bx+24],xmm1
 lea rcx,[rbp+_bx]
 call normbox
 mov ebx,[rip+an_page]
 mov rax,[rip+pgw]
 cvtss2sd xmm4,dword ptr [rax+rbx*4]
 cvtsi2sd xmm2,dword ptr [rip+mk_pw]
 divsd xmm2,xmm4
 mov rax,[rip+pgh]
 cvtss2sd xmm5,dword ptr [rax+rbx*4]
 cvtsi2sd xmm3,dword ptr [rip+mk_ph]
 divsd xmm3,xmm5
 movsd xmm0,[rbp+_bx]      # the paper: the upper left corner
 mulsd xmm0,xmm2
 cvtsd2si eax,xmm0
 call .Lrr_x
 mov r12d,eax
 movsd xmm0,[rbp+_bx+8]
 mulsd xmm0,xmm3
 cvtsd2si eax,xmm0
 call .Lrr_y
 mov r14d,[rip+mk_pw]
 lea r14,[r14+r14*2]
 imul rax,r14
 lea rcx,[r12+r12*2]
 add rax,rcx
 add rax,[rip+rt_pw]
 mov r13,rax
 mov [rip+rt_paperp],rax
 movsd xmm0,[rbp+_bx+16]   # a line across: not up to the lines above and below
 subsd xmm0,[rbp+_bx]
 movsd xmm1,[rbp+_bx+24]
 subsd xmm1,[rbp+_bx+8]
 ucomisd xmm0,xmm1
 jb 1f
 mulsd xmm1,[rip+c_rtin]
 movsd xmm0,[rbp+_bx+8]
 addsd xmm0,xmm1
 movsd [rbp+_bx+8],xmm0
 movsd xmm0,[rbp+_bx+24]
 subsd xmm0,xmm1
 movsd [rbp+_bx+24],xmm0
1: movsd xmm0,[rbp+_bx+8]
 mulsd xmm0,xmm3
 cvtsd2si eax,xmm0
 call .Lrr_y
 mov edi,eax
 movsd xmm0,[rbp+_bx+24]
 mulsd xmm0,xmm3
 cvtsd2si eax,xmm0
 call .Lrr_y
 mov r15d,eax
 movsd xmm0,[rbp+_bx+16]
 mulsd xmm0,xmm2
 cvtsd2si eax,xmm0
 call .Lrr_x
 mov esi,eax
 xor r11d,r11d             # the largest difference, and where
 mov rbx,r13
2: cmp edi,r15d
 ja 6f
 mov eax,edi
 imul rax,r14
 lea rcx,[r12+r12*2]
 add rax,rcx
 add rax,[rip+rt_pw]
 mov r8,rax
 mov r9d,r12d
3: cmp r9d,esi
 ja 5f
 xor r10d,r10d
 .irp o,0,1,2
 movzx eax,byte ptr [r8+\o]
 movzx ecx,byte ptr [r13+\o]
 sub eax,ecx
 cdq
 xor eax,edx
 sub eax,edx
 add r10d,eax
 .endr
 cmp r10d,r11d
 jbe 4f
 mov r11d,r10d
 mov rbx,r8
4: add r8,3
 inc r9d
 jmp 3b
5: inc edi
 jmp 2b
6: xor eax,eax
 cmp r11d,60
 jb 9f
 movzx eax,byte ptr [rbx+2]
 shl eax,8
 mov al,[rbx+1]
 shl eax,8
 mov al,[rbx]
 test eax,0xC0C0C0         # nearly black is black
 jnz 9f
 xor eax,eax
9: LEAVE_
.Lrr_x:
 mov ecx,[rip+mk_pw]
 jmp 1f
.Lrr_y:
 mov ecx,[rip+mk_ph]
1: dec ecx
 cmp eax,ecx
 cmovg eax,ecx
 xor ecx,ecx
 test eax,eax
 cmovs eax,ecx
 ret
# rt_runsz: rax = RUN -> xmm0 = its size, not the length of a slanted stroke
rt_runsz:
 movsd xmm0,[rax+R_M]
 movsd xmm1,[rax+R_M+8]
 movsd xmm2,[rax+R_M+16]
 movsd xmm3,[rax+R_M+24]
 movapd xmm4,xmm0          # |x| |y|
 movapd xmm5,xmm1
 mulsd xmm4,xmm4
 mulsd xmm5,xmm5
 addsd xmm4,xmm5
 mulsd xmm0,xmm3
 mulsd xmm1,xmm2
 subsd xmm0,xmm1
 andpd xmm0,[rip+absmask]  # the area
 mulsd xmm2,xmm2
 mulsd xmm3,xmm3
 addsd xmm2,xmm3
 mulsd xmm4,xmm2
 sqrtsd xmm4,xmm4
 movsd xmm1,[rax+R_SIZE]
 xorpd xmm2,xmm2
 ucomisd xmm4,xmm2
 jbe 1f
 mulsd xmm1,xmm0
 divsd xmm1,xmm4
1: movapd xmm0,xmm1
 ret
# (rsi = RUN, rdx = the one beside it) is rsi a raised or lowered figure of rdx? ZF clear: r15d = RL_SUP
#  or RL_SUB, rdi = rdx
.Lrg_script:
 movsd xmm0,[rdx+R_SIZE]
 movsd xmm1,xmm0
 mulsd xmm1,[rip+c_rts8]
 ucomisd xmm1,[rsi+R_SIZE] # clearly smaller
 jbe 8f
 movsd xmm1,[rsi+R_Y0]
 subsd xmm1,[rdx+R_Y0]
 divsd xmm1,xmm0           # how far up
 ucomisd xmm1,[rip+chalf]
 ja 8f
 ucomisd xmm1,[rip+c_rts1]
 jb 1f
 mov r15d,RL_SUP
 jmp 2f
1: ucomisd xmm1,[rip+c_rts3]
 jb 8f
 ucomisd xmm1,[rip+c_rts0]
 ja 8f
 mov r15d,RL_SUB
2: movsd xmm0,[rsi+R_X0]   # and it stands beside it
 subsd xmm0,[rdx+R_X1]
 movsd xmm1,[rdx+R_X0]
 subsd xmm1,[rsi+R_X1]
 maxsd xmm0,xmm1
 movsd xmm1,[rdx+R_SIZE]
 mulsd xmm1,[rip+chalf]
 ucomisd xmm0,xmm1
 ja 7f
 mov rdi,rdx
 or eax,1
 ret
7: xor r15d,r15d
8: xor eax,eax
 ret
# rt_ruled: rcx = RUN, xmm0, xmm1 = from here to there below the line it stands on, in its size: eax = 1
#  when a line runs along all of it there, in the drawing rt_pw (rt_paperp = its paper)
PROC rt_ruled,64
 LOC _x0,0
 LOC _y0,8
 LOC _x1,16
 LOC _y1,24
 LOC _f,32
 LOC _t,40
 LOC _d,48
 mov rbx,rcx
 movsd [rbp+_f],xmm0
 movsd [rbp+_t],xmm1
 cmp qword ptr [rip+rt_pw],0
 je 9f
 movsd xmm0,[rbx+R_X0]
 movsd xmm1,[rbx+R_Y0]
 call u2p
 movsd [rbp+_x0],xmm0
 movsd [rbp+_y0],xmm1
 movsd xmm0,[rbx+R_X1]
 movsd xmm1,[rbx+R_Y1]
 call u2p
 movsd [rbp+_x1],xmm0
 subsd xmm1,[rbp+_y0]      # across the page only
 andpd xmm1,[rip+absmask]
 ucomisd xmm1,[rip+c1]
 ja 9f
 ucomisd xmm0,[rbp+_x0]
 jbe 9f
 mov ecx,[rip+an_page]
 mov rax,[rip+pgw]
 cvtss2sd xmm1,dword ptr [rax+rcx*4]
 cvtsi2sd xmm0,dword ptr [rip+mk_pw]
 divsd xmm0,xmm1
 movsd [rbp+_d],xmm0       # dots in a DIP
 movsd xmm1,[rbp+_x0]
 mulsd xmm1,xmm0
 cvtsd2si eax,xmm1
 inc eax
 call .Lrr_x
 mov r12d,eax
 movsd xmm1,[rbp+_x1]
 mulsd xmm1,[rbp+_d]
 cvtsd2si eax,xmm1
 dec eax
 call .Lrr_x
 mov r13d,eax
 sub eax,r12d
 cmp eax,8                 # too short to tell
 jb 9f
 movsd xmm4,[rbx+R_SIZE]
 divsd xmm4,[rip+p2k]
 movsd xmm0,[rbp+_f]
 mulsd xmm0,xmm4
 addsd xmm0,[rbp+_y0]
 mulsd xmm0,[rbp+_d]
 cvtsd2si eax,xmm0
 call .Lrr_y
 mov esi,eax
 movsd xmm0,[rbp+_t]
 mulsd xmm0,xmm4
 addsd xmm0,[rbp+_y0]
 mulsd xmm0,[rbp+_d]
 cvtsd2si eax,xmm0
 call .Lrr_y
 mov edi,eax
 mov r14,[rip+rt_paperp]
1: cmp esi,edi
 ja 9f
 mov eax,[rip+mk_pw]
 lea eax,[rax+rax*2]
 imul rax,rsi
 lea rcx,[r12+r12*2]
 add rax,rcx
 add rax,[rip+rt_pw]
 mov r8,rax
 mov r9d,r12d
2: xor r10d,r10d
 .irp o,0,1,2
 movzx eax,byte ptr [r8+\o]
 movzx ecx,byte ptr [r14+\o]
 sub eax,ecx
 cdq
 xor eax,edx
 sub eax,edx
 add r10d,eax
 .endr
 cmp r10d,60
 jb 3f                     # the paper: no line in this row
 add r8,3
 inc r9d
 cmp r9d,r13d
 jbe 2b
 mov eax,1
 LEAVE_
3: inc esi
 jmp 1b
9: xor eax,eax
 LEAVE_
# rt_from_g (guarded): rcx = RUN pointers in reading order, edx = how many: they are the text. Their
#  looks are found when rt_want is set. eax = 1
PROC rt_from_g
 mov r12,rcx
 mov r13d,edx
 xor ebx,ebx
1: cmp ebx,r13d
 jae 9f
 mov rsi,[r12+rbx*8]
 test ebx,ebx
 jz 4f
 mov rdi,[r12+rbx*8-8]
 cmp dword ptr [rip+rt_one],0
 je 2f
 movsd xmm0,[rsi+R_A0]
 subsd xmm0,[rdi+R_A1]
 jmp 3f
2: movsd xmm0,[rsi+R_Y0]
 subsd xmm0,[rdi+R_Y0]
 andpd xmm0,[rip+absmask]
 movsd xmm1,[rsi+R_SIZE]
 maxsd xmm1,[rdi+R_SIZE]
 mulsd xmm1,[rip+chalf]
 ucomisd xmm0,xmm1
 jbe 25f
 cmp dword ptr [rip+rt_n],0 # another line
 je 4f
 mov eax,10
 call rt_put
 jmp 4f
25: movsd xmm0,[rsi+R_X0]
 subsd xmm0,[rdi+R_X1]
3: movsd xmm1,[rsi+R_SIZE] # the same line: a blank for a gap
 mulsd xmm1,[rip+c018]
 ucomisd xmm0,xmm1
 jbe 4f
 call rt_prev
 test eax,eax
 jz 4f
 cmp eax,32
 je 4f
 mov rax,[rsi+R_TEXT]
 cmp word ptr [rax],32
 je 4f
 mov eax,32
 call rt_put
4: cmp dword ptr [rip+rt_want],0
 je 7f
 mov rdx,[rsi+R_TEXT]      # its look. Korean text?
 mov ecx,[rsi+R_LEN]
 xor edi,edi
5: dec ecx
 js 6f
 movzx eax,word ptr [rdx+rcx*2]
 cmp eax,0x1100
 jb 5b
 lea eax,[rax-0xE000]      # (codes without a meaning)
 cmp eax,0x18FF
 jbe 5b
 mov edi,1
6: inv rt_pdfface,[rsi+R_FONT],rdi
 mov [rip+rt_cur+RL_FACE],eax
 xor r15d,r15d             # raised or lowered: beside larger text of its line. That is its size then
 mov rdi,rsi
 cmp dword ptr [rip+rt_one],0
 jne 60f
 .irp o,-8,8
 lea eax,[rbx+(\o)/8]
 cmp eax,r13d
 jae 66f
 mov rdx,[r12+rbx*8+(\o)]
 call .Lrg_script
 jnz 60f
66:
 .endr
60: mov rax,rdi
 call rt_runsz             # half points
 mulsd xmm0,[rip+c075]
 divsd xmm0,[rip+p2k]
 addsd xmm0,xmm0
 cvtsd2si eax,xmm0
 mov ecx,2
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,400
 cmp eax,ecx
 cmovg eax,ecx
 imul eax,eax,10
 mov [rip+rt_cur+RL_SZ],eax
 mov rcx,[rsi+R_FONT]
 call ex_face
 and eax,RL_B|RL_I
 or eax,r15d
 mov r14d,eax
 cmp dword ptr [rsi+R_TR],2 # drawn with an outline: bold
 jne 61f
 or r14d,RL_B
61: movsd xmm0,[rsi+R_M]   # leaning to the right: italic
 mulsd xmm0,[rsi+R_M+16]
 movsd xmm1,[rsi+R_M+8]
 mulsd xmm1,[rsi+R_M+24]
 addsd xmm0,xmm1
 movsd xmm1,[rsi+R_M]
 mulsd xmm1,[rsi+R_M+24]
 movsd xmm2,[rsi+R_M+8]
 mulsd xmm2,[rsi+R_M+16]
 subsd xmm1,xmm2
 andpd xmm1,[rip+absmask]
 mulsd xmm1,[rip+c_rtsh]
 ucomisd xmm0,xmm1
 jbe 62f
 or r14d,RL_I
62: inv rt_runcol,rsi
 mov [rip+rt_cur+RL_COL],eax
 movsd xmm0,[rip+c_rtl0]   # a line under it, through it
 movsd xmm1,[rip+c_rtl1]
 inv rt_ruled,rsi
 test eax,eax
 jz 63f
 or r14d,RL_U
63: movsd xmm0,[rip+c_rtl2]
 movsd xmm1,[rip+c_rtl3]
 inv rt_ruled,rsi
 test eax,eax
 jz 64f
 or r14d,RL_S
64: mov [rip+rt_cur+RL_FL],r14d
7: mov r14d,[rsi+R_LEN]
 mov r15,[rsi+R_TEXT]
8: dec r14d
 js 85f
 movzx eax,word ptr [r15]
 add r15,2
 call rt_put
 jmp 8b
85: inc ebx
 jmp 1b
9: mov eax,1
 LEAVE_
# rt_take: rcx = RUN pointers in reading order, edx = how many, r8d = the page analysed: -> rt_text
PROC rt_take
 mov r12,rcx
 mov r13d,edx
 mov ebx,r8d
 call rt_reset
 test r13d,r13d
 jz 9f
 cmp dword ptr [rip+rt_want],0
 je 2f
 mov dword ptr [rip+shot_dpi],200 # the page is drawn, for the colours
 inv pg_pixels,rbx
 mov [rip+rt_pw],rax
 lea rax,[rip+rt_from_g]
 mov rcx,r12
 mov edx,r13d
 call guard
 mov esi,eax
 mov rcx,[rip+rt_pw]
 mov qword ptr [rip+rt_pw],0
 call vfree
 test esi,esi
 jnz 9f
 mov dword ptr [rip+rt_want],0 # a font that cannot be read: the text alone
 call rt_reset
2: lea rax,[rip+rt_from_g]
 mov rcx,r12
 mov edx,r13d
 call guard
9: LEAVE_

# ---- to the clipboard ----------------------------------------------------------------------
rt_formats:                # the numbers of the two formats
 sub rsp,40
 cmp dword ptr [rip+rt_cfr],0
 jne 1f
 STR rcx,"Rich Text Format"
 call u8w
 mov rcx,rax
 call RegisterClipboardFormatW
 mov [rip+rt_cfr],eax
 STR rcx,"HTML Format"
 call u8w
 mov rcx,rax
 call RegisterClipboardFormatW
 mov [rip+rt_cfh],eax
1: add rsp,40
 ret
# rt_global: rcx = bytes, rdx = how many -> rax = a copy in global memory, or 0
PROC rt_global
 mov rsi,rcx
 mov rbx,rdx
 inv GlobalAlloc,2,rbx
 test rax,rax
 jz 9f
 mov r12,rax
 inv GlobalLock,r12
 mov rdi,rax
 mov rcx,rbx
 rep movsb
 inv GlobalUnlock,r12
 mov rax,r12
9: LEAVE_
rt_bopen:                  # the buffer, empty. ZF set when there is no memory
 push rbx
 sub rsp,32
 lea rbx,[rip+rt_b]
 cmp qword ptr [rbx],0
 jne 1f
 inv VirtualAlloc,0,0x8000000,0x2000,4
 mov [rbx],rax
 mov [rbx+16],rax
1: mov rax,[rbx]
 mov [rbx+8],rax
 mov [rip+eb],rbx
 test rax,rax
 add rsp,32                # (keeps ZF? no: tested again)
 pop rbx
 test rax,rax
 ret
# rt_wtext: -> rax = the text (CF_UNICODETEXT), lines end with CR LF
PROC rt_wtext
 xor ebx,ebx
 xor ecx,ecx
 lea rsi,[rip+rt_text]
1: cmp ecx,[rip+rt_n]
 jae 2f
 cmp word ptr [rsi+rcx*2],10
 sete al
 movzx eax,al
 add ebx,eax
 inc ecx
 jmp 1b
2: add ebx,ecx
 lea edx,[rbx*2+2]
 inv GlobalAlloc,2,rdx
 test rax,rax
 jz 9f
 mov r12,rax
 inv GlobalLock,r12
 mov rdi,rax
 mov ecx,[rip+rt_n]
3: dec ecx
 js 5f
 movzx eax,word ptr [rsi]
 add rsi,2
 cmp eax,10
 jne 4f
 mov word ptr [rdi],13
 add rdi,2
4: mov [rdi],ax
 add rdi,2
 jmp 3b
5: mov word ptr [rdi],0
 inv GlobalUnlock,r12
 mov rax,r12
9: LEAVE_
# rt_wrtf: -> rax = the text as RTF
PROC rt_wrtf,16
 LOC _c,0
 LOC _eb,8
 mov rax,[rip+eb]
 mov [rbp+_eb],rax
 call rt_bopen
 jz 99f
 X "{\\rtf1\\ansi\\ansicpg949\\uc1\\deff0{\\fonttbl"
 xor ebx,ebx
1: cmp ebx,[rip+rt_fn]
 jae 3f
 lea rcx,[rip+rt_fcode]
 mov eax,[rcx+rbx*4]
 mov edi,129               # Hangul
 cmp eax,5
 jb 11f
 xor edi,edi
11: call rt_fname
 mov rsi,rax
12: movzx ecx,word ptr [rax]
 add rax,2
 test ecx,ecx
 jz 13f
 cmp ecx,0x80
 jb 12b
 mov edi,129
13: XF "{\\f%u\\fnil\\fcharset%u ",rbx,rdi
 inv WideCharToMultiByte,949,0,rsi,~0,+rt_ab,200,0,0
 lea rsi,[rip+rt_ab]
14: movzx ecx,byte ptr [rsi]
 inc rsi
 test ecx,ecx
 jz 2f
 cmp ecx,0x80
 jae 15f
 call xw1
 jmp 14b
15: mov r12d,ecx
 XF "\\'%02x",r12
 jmp 14b
2: X ";}"
 inc ebx
 jmp 1b
3: X "}{\\colortbl;"
 xor ebx,ebx
4: cmp ebx,[rip+rt_ln]
 jae 5f
 mov eax,ebx
 shl eax,4
 lea rcx,[rip+rt_looks]
 mov eax,[rcx+rax+RL_COL]
 movzx esi,al
 movzx edi,ah
 shr eax,16
 mov r12d,eax
 XF "\\red%u\\green%u\\blue%u;",r12,rdi,rsi
 inc ebx
 jmp 4b
5: X "}\\pard\n"
 xor ebx,ebx
 mov r13d,-1
6: cmp ebx,[rip+rt_n]
 jae 9f
 lea rcx,[rip+rt_lk]
 movzx eax,word ptr [rcx+rbx*2]
 cmp eax,r13d
 je 7f
 mov r13d,eax
 shl eax,4
 lea r14,[rip+rt_looks]
 add r14,rax
 mov eax,[r14+RL_SZ]
 xor edx,edx
 mov ecx,10
 div ecx
 mov esi,eax
 lea edi,[r13+1]
 xor eax,eax
 cmp dword ptr [r14+RL_COL],0
 cmove edi,eax
 XF "\\plain\\f%u\\fs%u\\cf%u","dword ptr [r14+RL_FACE]",rsi,rdi
 mov r14d,[r14+RL_FL]
 test r14d,RL_B
 jz 61f
 X "\\b"
61: test r14d,RL_I
 jz 62f
 X "\\i"
62: test r14d,RL_U
 jz 63f
 X "\\ul"
63: test r14d,RL_S
 jz 64f
 X "\\strike"
64: test r14d,RL_SUP
 jz 65f
 X "\\super"
65: test r14d,RL_SUB
 jz 66f
 X "\\sub"
66: X " "
7: lea rcx,[rip+rt_text]
 movzx esi,word ptr [rcx+rbx*2]
 inc ebx
 cmp esi,10
 jne 71f
 X "\\par\n"
 jmp 6b
71: cmp esi,9
 jne 72f
 X "\\tab "
 jmp 6b
72: cmp esi,32
 jb 6b
 cmp esi,0x80
 jae 74f
 cmp esi,0x5C
 je 73f
 cmp esi,'{'
 je 73f
 cmp esi,'}'
 jne 75f
73: inv xw1,0x5C
75: inv xw1,rsi
 jmp 6b
74: movsx rsi,si
 XF "\\u%d?",rsi
 jmp 6b
9: X "}"
 inv xw1,0
 call .Lrt_take_eb
 mov rcx,[rbp+_eb]
 mov [rip+eb],rcx
99: LEAVE_
.Lrt_take_eb:              # -> rax = what the buffer holds, in global memory
 mov rcx,[rip+rt_b]
 mov rdx,[rip+rt_b+8]
 sub rdx,rcx
 jmp rt_global
# rt_whtml: -> rax = the text as "HTML Format"
PROC rt_whtml,16
 LOC _eb,0
 mov rax,[rip+eb]
 mov [rbp+_eb],rax
 call rt_bopen
 jz 99f
 call .Lrh_head            # written again when the lengths are known
 X "<html><body>\r\n<!--StartFragment-->"
 xor ebx,ebx
1: X "<p style=\"margin:0;white-space:pre-wrap\">"
 mov r13d,-1
 lea rcx,[rip+rt_text]     # an empty line keeps its height
 cmp ebx,[rip+rt_n]
 jae 7f
 cmp word ptr [rcx+rbx*2],10
 jne 2f
 X "<br>"
2: cmp ebx,[rip+rt_n]
 jae 7f
 lea rcx,[rip+rt_text]
 cmp word ptr [rcx+rbx*2],10
 je 7f
 lea rcx,[rip+rt_lk]
 movzx eax,word ptr [rcx+rbx*2]
 mov r14d,ebx              # as far as the look stays
3: inc ebx
 cmp ebx,[rip+rt_n]
 jae 4f
 cmp [rcx+rbx*2],ax
 jne 4f
 lea rdx,[rip+rt_text]
 cmp word ptr [rdx+rbx*2],10
 jne 3b
4: shl eax,4
 lea r15,[rip+rt_looks]
 add r15,rax
 X "<span style=\"font-family:'"
 mov eax,[r15+RL_FACE]
 lea rcx,[rip+rt_fcode]
 mov eax,[rcx+rax*4]
 call rt_fname
 mov rsi,rax
 inv lstrlenW,rsi
 inv xt,rsi,rax
 mov eax,[r15+RL_SZ]       # twips -> points, one decimal
 shr eax,1
 xor edx,edx
 mov ecx,10
 div ecx
 mov esi,eax
 mov edi,edx
 XF "';font-size:%u.%upt;color:#%06X",rsi,rdi,"dword ptr [r15+RL_COL]"
 mov r15d,[r15+RL_FL]
 test r15d,RL_B
 jz 51f
 X ";font-weight:bold"
51: test r15d,RL_I
 jz 52f
 X ";font-style:italic"
52: mov eax,r15d
 and eax,RL_U|RL_S
 jz 55f
 X ";text-decoration:"
 test r15d,RL_U
 jz 53f
 X "underline "
53: test r15d,RL_S
 jz 55f
 X "line-through"
55: test r15d,RL_SUP
 jz 56f
 X ";vertical-align:super"
56: test r15d,RL_SUB
 jz 57f
 X ";vertical-align:sub"
57: X "\">"
 lea rcx,[rip+rt_text]
 lea rcx,[rcx+r14*2]
 mov edx,ebx
 sub edx,r14d
 call xt
 X "</span>"
 jmp 2b
7: X "</p>"
 cmp ebx,[rip+rt_n]
 jae 8f
 inc ebx
 jmp 1b
8: mov rax,[rip+rt_b+8]
 sub rax,[rip+rt_b]
 mov r13d,eax              # the end of the fragment
 X "<!--EndFragment-->\r\n</body></html>"
 mov r12,[rip+rt_b+8]
 mov rax,[rip+rt_b]
 mov r14,r12
 sub r14,rax               # the end of it all
 mov [rip+rt_b+8],rax
 call .Lrh_head2
 mov [rip+rt_b+8],r12
 inv xw1,0
 call .Lrt_take_eb
 mov rcx,[rbp+_eb]
 mov [rip+eb],rcx
99: LEAVE_
.set RH_HEAD,105
.set RH_FRAG,RH_HEAD+34
.Lrh_head:
 xor r13d,r13d
 xor r14d,r14d
.Lrh_head2:
 sub rsp,56
 XF "Version:0.9\r\nStartHTML:%010u\r\nEndHTML:%010u\r\nStartFragment:%010u\r\nEndFragment:%010u\r\n",RH_HEAD,r14,RH_FRAG,r13
 add rsp,56
 ret
# rt_clip: rcx = a picture (CF_DIB) that goes with it, or 0: rt_text to the clipboard, with its looks when
#  rt_want is set. eax = 1
PROC rt_clip,32
 LOC _h,0
 mov r12,rcx
 xor eax,eax
 mov [rbp+_h],rax
 mov [rbp+_h+8],rax
 mov [rbp+_h+16],rax
 call rt_formats
 cmp dword ptr [rip+rt_n],0
 je 1f
 call rt_wtext
 mov [rbp+_h],rax
 cmp dword ptr [rip+rt_want],0
 je 1f
 call rt_wrtf
 mov [rbp+_h+8],rax
 call rt_whtml
 mov [rbp+_h+16],rax
1: mov rax,r12
 or rax,[rbp+_h]
 jz 9f
 call clip_open
 test eax,eax
 jz 8f
 inv EmptyClipboard
 mov r13d,[rip+rt_cfh]     # the richest first
 mov rdi,[rbp+_h+16]
 call .Lrc_set
 mov r13d,[rip+rt_cfr]
 mov rdi,[rbp+_h+8]
 call .Lrc_set
 mov r13d,13
 mov rdi,[rbp+_h]
 call .Lrc_set
 mov r14d,eax
 mov r13d,8
 mov rdi,r12
 call .Lrc_set
 inv CloseClipboard
 test r14d,r14d
 jz 7f
 STR rcx,"텍스트만 복사했습니다"
 cmp dword ptr [rip+rt_want],0
 je 2f
 STR rcx,"서식을 유지하여 복사했습니다"
2: inv toast,rcx,0,0
7: mov eax,1
 LEAVE_
8: .irp o,0,8,16
 mov rcx,[rbp+_h+\o]
 test rcx,rcx
 jz 1f
 call GlobalFree
1:
 .endr
 test r12,r12
 jz 81f
 inv GlobalFree,r12
81: STR rcx,"다른 프로그램이 클립보드를 쓰고 있어 복사하지 못했습니다."
 inv toast,rcx,0,0
 xor eax,eax
9: LEAVE_
.Lrc_set:                  # r13d = format, rdi = memory or 0 -> eax = 1 when the clipboard has it
 sub rsp,40
 xor eax,eax
 test rdi,rdi
 jz 1f
 inv SetClipboardData,r13,rdi
 test rax,rax
 mov eax,1
 jnz 1f
 inv GlobalFree,rdi
 xor eax,eax
1: add rsp,40
 ret

# ---- RTF -----------------------------------------------------------------------------------
# rk_find: r8 = table {long, asciz} closed by a long 0 -> eax = the long of rp_word, or 0
rk_find:
1: mov eax,[r8]
 test eax,eax
 jz 9f
 add r8,4
 lea rdx,[rip+rp_word]
 xor r9d,r9d
2: movzx ecx,byte ptr [r8]
 inc r8
 cmp cl,[rdx]
 je 3f
 mov r9d,1
3: inc rdx
 test ecx,ecx
 jz 4f
 test r9d,r9d
 jz 2b
5: movzx ecx,byte ptr [r8] # the rest of a name that differs
 inc r8
 test ecx,ecx
 jnz 5b
4: test r9d,r9d
 jnz 1b
9: ret
.macro RK lbl,names:vararg
 .irp n,\names
 .long \lbl-rk_tab
 .asciz "\n"
 .endr
.endm
# rt_rtf_g (guarded): rcx = RTF, rdx = its length: -> rt_text. eax = 1
PROC rt_rtf_g
 mov rsi,rcx
 lea rdi,[rcx+rdx]
 xor eax,eax
 mov [rip+rp_depth],eax
 mov [rip+rp_skip],eax
 mov [rip+rp_lead],eax
 mov [rip+rp_deff],eax
 mov [rip+rp_rgb],eax
 mov [rip+rf_n],eax
 mov [rip+rcl_n],eax
 mov [rip+rp_dest],eax
 mov [rip+rp_hid],eax
 mov [rip+rp_sym],eax
 mov dword ptr [rip+rp_uc],1
 mov dword ptr [rip+rp_acp],1252
 mov dword ptr [rip+rp_cp],1252
 STR rcx,"Malgun Gothic"
 call u8w
 inv rt_faceof,rax,1       # (number 0)
.Lrr_next:
 cmp rsi,rdi
 jae .Lrr_end
 cmp dword ptr [rip+rt_n],RT_MAX-8
 jae .Lrr_end
 movzx eax,byte ptr [rsi]
 inc rsi
 cmp eax,'{'
 je .Lrr_push
 cmp eax,'}'
 je .Lrr_pop
 cmp eax,0x5C
 je .Lrr_ctl
 cmp eax,13
 jbe .Lrr_next
.Lrr_byte:                 # eax = a byte of text
 cmp dword ptr [rip+rp_skip],0
 je 1f
 dec dword ptr [rip+rp_skip]
 jmp .Lrr_next
1: mov ecx,[rip+rp_dest]
 cmp ecx,1
 je .Lrr_next
 cmp ecx,3
 jne 2f
 cmp eax,';'               # a colour ends
 jne .Lrr_next
 mov ecx,[rip+rcl_n]
 cmp ecx,RC_MAX
 jae .Lrr_next
 mov eax,[rip+rp_rgb]
 lea rdx,[rip+rcl_tab]
 mov [rdx+rcx*4],eax
 inc dword ptr [rip+rcl_n]
 mov dword ptr [rip+rp_rgb],0
 jmp .Lrr_next
2: call .Lrr_dec
 test eax,eax
 jz .Lrr_next
.Lrr_char:                 # eax = a character
 mov ecx,[rip+rp_dest]
 cmp ecx,2
 je 5f
 test ecx,ecx
 jnz .Lrr_next
 cmp dword ptr [rip+rp_hid],0
 jne .Lrr_next
 cmp dword ptr [rip+rp_sym],0 # signs of a symbol font: they stand for bullets
 je 3f
 cmp eax,32
 je 4f
 mov eax,0x2022
3: lea ecx,[rax-0xF000]
 cmp ecx,0xFF
 ja 4f
 mov eax,0x2022
4: call rt_put
 jmp .Lrr_next
5: mov ecx,[rip+rf_n]      # the name of a font
 dec ecx
 js .Lrr_next
 cmp eax,';'
 je .Lrr_next
 lea rdx,[rip+rf_len]
 mov r8d,[rdx+rcx*4]
 cmp r8d,30
 jae .Lrr_next
 inc dword ptr [rdx+rcx*4]
 shl ecx,6
 lea rdx,[rip+rf_name]
 add rdx,rcx
 mov [rdx+r8*2],ax
 mov word ptr [rdx+r8*2+2],0
 jmp .Lrr_next
.Lrr_dec:                  # eax = byte in the code page -> eax = character, or 0 (half of one)
 sub rsp,56
 mov ecx,[rip+rp_cp]
 cmp ecx,949
 je 1f
 cmp ecx,932
 je 1f
 cmp ecx,936
 je 1f
 cmp ecx,950
 jne 3f
1: mov edx,[rip+rp_lead]
 test edx,edx
 jz 2f
 mov dword ptr [rip+rp_lead],0
 cmp eax,0x40
 jb 3f
 shl eax,8
 or eax,edx
 mov r9d,2
 jmp 4f
2: cmp eax,0x81
 jb 3f
 cmp ecx,932
 jne 21f
 lea edx,[rax-0xA0]
 cmp edx,0x3F
 jbe 3f
21: mov [rip+rp_lead],eax
 xor eax,eax
 jmp 5f
3: cmp eax,0x80
 jb 5f
 mov r9d,1
4: mov [rip+rt_ab],eax
 mov dword ptr [rip+rt_nb],0
 mov r10d,ecx
 inv MultiByteToWideChar,r10,0,+rt_ab,r9,+rt_nb,2
 movzx eax,word ptr [rip+rt_nb]
5: add rsp,56
 ret
.Lrr_push:
 mov dword ptr [rip+rp_skip],0
 mov eax,[rip+rp_depth]
 cmp eax,RG_MAX
 jae .Lrr_end
 inc dword ptr [rip+rp_depth]
 imul eax,eax,48
 lea rdx,[rip+rp_stk]
 movups xmm0,[rip+rt_cur]
 movups [rdx+rax],xmm0
 movups xmm0,[rip+rp_st]
 movups [rdx+rax+16],xmm0
 movups xmm0,[rip+rp_st+16]
 movups [rdx+rax+32],xmm0
 jmp .Lrr_next
.Lrr_pop:
 mov dword ptr [rip+rp_skip],0
 mov dword ptr [rip+rp_lead],0
 mov eax,[rip+rp_depth]
 dec eax
 js .Lrr_end
 mov [rip+rp_depth],eax
 mov ebx,[rip+rp_dest]
 imul eax,eax,48
 lea rdx,[rip+rp_stk]
 movups xmm0,[rdx+rax]
 movups [rip+rt_cur],xmm0
 movups xmm0,[rdx+rax+16]
 movups [rip+rp_st],xmm0
 movups xmm0,[rdx+rax+32]
 movups [rip+rp_st+16],xmm0
 cmp ebx,2                 # the table of fonts ends: the default one
 jne 1f
 cmp dword ptr [rip+rp_dest],0
 jne 1f
 mov r12d,[rip+rp_deff]
 call .Lrr_font
1: cmp dword ptr [rip+rp_depth],0
 jne .Lrr_next
.Lrr_end:
 mov eax,1
 LEAVE_
.Lrr_font:                 # r12d = number of a font: the text goes on in it
 sub rsp,40
 lea rdx,[rip+rf_num]
 xor ebx,ebx
1: cmp ebx,[rip+rf_n]
 jae 9f
 cmp [rdx+rbx*4],r12d
 je 2f
 inc ebx
 jmp 1b
2: lea rdx,[rip+rf_cp]
 mov eax,[rdx+rbx*4]
 xor ecx,ecx
 cmp eax,42
 sete cl
 mov [rip+rp_sym],ecx
 jne 3f
 mov eax,1252
3: mov [rip+rp_cp],eax
 test ecx,ecx
 jnz 9f
 lea rdx,[rip+rf_face]
 mov eax,[rdx+rbx*4]
 test eax,eax
 jns 4f
 mov ecx,ebx
 shl ecx,6
 lea rax,[rip+rf_name]
 add rcx,rax
 xor edx,edx
 cmp dword ptr [rip+rp_cp],949
 sete dl
 call rt_faceof
 lea rdx,[rip+rf_face]
 mov [rdx+rbx*4],eax
4: mov [rip+rt_cur+RL_FACE],eax
9: add rsp,40
 ret
.Lrr_ctl:
 movzx eax,byte ptr [rsi]
 mov ecx,eax
 or ecx,32
 sub ecx,97
 cmp ecx,25
 jbe .Lrr_word
 inc rsi
 cmp eax,39                # \'hh
 jne 1f
 movzx eax,byte ptr [rsi]
 call .Lrt_hex
 js .Lrr_next
 mov ebx,eax
 movzx eax,byte ptr [rsi+1]
 call .Lrt_hex
 js .Lrr_next
 add rsi,2
 shl ebx,4
 or eax,ebx
 jz .Lrr_next
 jmp .Lrr_byte
1: cmp eax,'*'             # what a reader need not know
 jne 2f
 mov dword ptr [rip+rp_dest],1
 jmp .Lrr_next
2: cmp eax,'~'
 jne 3f
 mov eax,32
 jmp .Lrr_char
3: cmp eax,'_'
 jne 4f
 mov eax,'-'
 jmp .Lrr_char
4: cmp eax,0x5C
 je .Lrr_byte
 cmp eax,'{'
 je .Lrr_byte
 cmp eax,'}'
 je .Lrr_byte
 cmp eax,10
 je .Lrk_par
 cmp eax,13
 je .Lrk_par
 jmp .Lrr_next
.Lrr_word:
 lea rdx,[rip+rp_word]
 xor ecx,ecx
1: movzx eax,byte ptr [rsi]
 mov r8d,eax
 or r8d,32
 sub r8d,97
 cmp r8d,25
 ja 2f
 inc rsi
 cmp ecx,40
 jae 1b
 mov [rdx+rcx],al
 inc ecx
 jmp 1b
2: mov byte ptr [rdx+rcx],0
 xor r12d,r12d             # its number
 xor r13d,r13d
 xor r14d,r14d
 cmp eax,'-'
 jne 3f
 movzx ecx,byte ptr [rsi+1]
 sub ecx,48
 cmp ecx,9
 ja 5f
 inc rsi
 mov r14d,1
3: movzx eax,byte ptr [rsi]
 lea ecx,[rax-48]
 cmp ecx,9
 ja 4f
 inc rsi
 mov r13d,1
 cmp r12d,100000000
 jae 3b
 lea r12d,[r12+r12*4]
 lea r12d,[rcx+r12*2]
 jmp 3b
4: test r14d,r14d
 jz 5f
 neg r12d
5: cmp eax,32
 jne 6f
 inc rsi
6: lea r8,[rip+rk_tab]
 call rk_find
 test eax,eax
 jz .Lrr_next
 movsxd rax,eax
 lea rcx,[rip+rk_tab]
 add rax,rcx
 jmp rax
.Lrk_skip:
 mov dword ptr [rip+rp_dest],1
 jmp .Lrr_next
.Lrk_fonttbl:
 mov dword ptr [rip+rp_dest],2
 jmp .Lrr_next
.Lrk_colortbl:
 mov dword ptr [rip+rp_dest],3
 jmp .Lrr_next
.Lrk_f:
 cmp dword ptr [rip+rp_dest],2
 je 1f
 call .Lrr_font
 jmp .Lrr_next
1: mov ecx,[rip+rf_n]
 cmp ecx,RF_MAX
 jae .Lrr_next
 inc dword ptr [rip+rf_n]
 lea rdx,[rip+rf_num]
 mov [rdx+rcx*4],r12d
 lea rdx,[rip+rf_len]
 mov dword ptr [rdx+rcx*4],0
 lea rdx,[rip+rf_face]
 mov dword ptr [rdx+rcx*4],-1
 mov eax,[rip+rp_acp]
 mov [rip+rp_cp],eax
 lea rdx,[rip+rf_cp]
 mov [rdx+rcx*4],eax
 shl ecx,6
 lea rdx,[rip+rf_name]
 mov word ptr [rdx+rcx],0
 jmp .Lrr_next
.Lrk_fcharset:
 cmp dword ptr [rip+rp_dest],2
 jne .Lrr_next
 mov ecx,[rip+rf_n]
 dec ecx
 js .Lrr_next
 lea rdx,[rip+rk_cs]
1: movzx eax,word ptr [rdx+2]
 cmp word ptr [rdx],r12w
 je 2f
 add rdx,4
 cmp word ptr [rdx],999
 jne 1b
 mov eax,[rip+rp_acp]
2: lea rdx,[rip+rf_cp]
 mov [rdx+rcx*4],eax
 mov [rip+rp_cp],eax
 cmp eax,42
 jne .Lrr_next
 mov dword ptr [rip+rp_cp],1252
 jmp .Lrr_next
.Lrk_ansicpg:
 test r12d,r12d
 jz .Lrr_next
 mov [rip+rp_acp],r12d
 mov [rip+rp_cp],r12d
 jmp .Lrr_next
.Lrk_deff:
 mov [rip+rp_deff],r12d
 jmp .Lrr_next
.Lrk_red:
 mov eax,r12d
 shl eax,16
 and eax,0xFF0000
 or [rip+rp_rgb],eax
 jmp .Lrr_next
.Lrk_green:
 movzx eax,r12b
 shl eax,8
 or [rip+rp_rgb],eax
 jmp .Lrr_next
.Lrk_blue:
 movzx eax,r12b
 or [rip+rp_rgb],eax
 jmp .Lrr_next
.Lrk_fs:
 mov eax,r12d
 test r13d,r13d
 jnz 1f
 mov eax,24
1: call .Lrk_size
 jmp .Lrr_next
.Lrk_size:                 # eax = half points, brought into reason
 mov ecx,2
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,400
 cmp eax,ecx
 cmovg eax,ecx
 imul eax,eax,10
 mov [rip+rt_cur+RL_SZ],eax
 ret
.macro RKFLAG lbl,bit      # on, or off with a 0
\lbl:
 mov ebx,\bit
 jmp .Lrk_flag
.endm
 RKFLAG .Lrk_b,RL_B
 RKFLAG .Lrk_i,RL_I
 RKFLAG .Lrk_ul,RL_U
 RKFLAG .Lrk_strike,RL_S
.Lrk_flag:
 or [rip+rt_cur+RL_FL],ebx
 test r13d,r13d
 jz .Lrr_next
 test r12d,r12d
 jnz .Lrr_next
.Lrk_off:
 not ebx
 and [rip+rt_cur+RL_FL],ebx
 jmp .Lrr_next
.Lrk_ulnone:
 mov ebx,RL_U
 jmp .Lrk_off
.Lrk_nosup:
 mov ebx,RL_SUP|RL_SUB
 jmp .Lrk_off
.Lrk_super:
 and dword ptr [rip+rt_cur+RL_FL],~RL_SUB
 or dword ptr [rip+rt_cur+RL_FL],RL_SUP
 jmp .Lrr_next
.Lrk_sub:
 and dword ptr [rip+rt_cur+RL_FL],~RL_SUP
 or dword ptr [rip+rt_cur+RL_FL],RL_SUB
 jmp .Lrr_next
.Lrk_cf:
 xor eax,eax
 cmp r12d,[rip+rcl_n]
 jae 1f
 lea rdx,[rip+rcl_tab]
 mov eax,[rdx+r12*4]
1: mov [rip+rt_cur+RL_COL],eax
 jmp .Lrr_next
.Lrk_v:
 xor eax,eax
 test r13d,r13d
 jz 1f
 test r12d,r12d
 jz 2f
1: inc eax
2: mov [rip+rp_hid],eax
 jmp .Lrr_next
.Lrk_plain:
 xor eax,eax
 mov [rip+rt_cur+RL_FL],eax
 mov [rip+rt_cur+RL_COL],eax
 mov [rip+rp_hid],eax
 mov dword ptr [rip+rt_cur+RL_SZ],240
 mov r12d,[rip+rp_deff]
 call .Lrr_font
 jmp .Lrr_next
.Lrk_row:                  # behind the last cell: no tab
 cmp dword ptr [rip+rp_dest],0
 jne .Lrr_next
 call rt_prev
 cmp eax,9
 jne .Lrk_par
 dec dword ptr [rip+rt_n]
.Lrk_par:
 mov eax,10
 jmp .Lrk_sign
.Lrk_tab:
 mov eax,9
.Lrk_sign:                 # eax = a character that no font changes
 cmp dword ptr [rip+rp_dest],0
 jne .Lrr_next
 cmp dword ptr [rip+rp_hid],0
 jne .Lrr_next
 call rt_put
 jmp .Lrr_next
.macro RKSIGN lbl,code
\lbl:
 mov eax,\code
 jmp .Lrk_sign
.endm
 RKSIGN .Lrk_emdash,0x2014
 RKSIGN .Lrk_endash,0x2013
 RKSIGN .Lrk_lq,0x2018
 RKSIGN .Lrk_rq,0x2019
 RKSIGN .Lrk_ldq,0x201C
 RKSIGN .Lrk_rdq,0x201D
 RKSIGN .Lrk_bullet,0x2022
 RKSIGN .Lrk_space,32
.Lrk_uc:
 mov eax,r12d
 cmp eax,16
 ja .Lrr_next
 mov [rip+rp_uc],eax
 jmp .Lrr_next
.Lrk_u:
 cmp dword ptr [rip+rp_dest],1
 je .Lrr_next
 mov eax,[rip+rp_uc]
 mov [rip+rp_skip],eax
 movzx eax,r12w
 cmp eax,32
 jb .Lrr_next
 jmp .Lrr_char
.Lrk_bin:
 test r12d,r12d
 jle .Lrr_next
 mov eax,r12d
 add rsi,rax
 jmp .Lrr_next
rk_cs: .short 0,1252,2,42,128,932,129,949,134,936,136,950,161,1253,162,1254,163,1258,177,1255,178,1256,186,1257,204,1251,222,874,238,1250,999
 .p2align 2
rk_tab:
 .long .Lrk_f-rk_tab
 .asciz "f"
 RK .Lrk_skip,stylesheet,info,pict,object,header,headerl,headerr,headerf,footer,footerl,footerr,footerf,footnote,fldinst,nonshppict,filetbl,revtbl,listtable,listoverridetable,rsidtbl,themedata,datastore,template,annotation,atnid,atnauthor,xe,tc,bkmkstart,bkmkend,do,shpinst
 RK .Lrk_fonttbl,fonttbl
 RK .Lrk_colortbl,colortbl
 RK .Lrk_fcharset,fcharset
 RK .Lrk_ansicpg,ansicpg
 RK .Lrk_deff,deff
 RK .Lrk_red,red
 RK .Lrk_green,green
 RK .Lrk_blue,blue
 RK .Lrk_fs,fs
 RK .Lrk_b,b
 RK .Lrk_i,i
 RK .Lrk_ul,ul,uld,uldb,ulw,ulth,uldash,uldashd,uldashdd,ulwave,ulhwave,ulldash,ulthd,ulthdash,ululdbwave
 RK .Lrk_ulnone,ulnone
 RK .Lrk_strike,strike,striked
 RK .Lrk_super,super
 RK .Lrk_sub,sub
 RK .Lrk_nosup,nosupersub
 RK .Lrk_cf,cf
 RK .Lrk_v,v
 RK .Lrk_plain,plain
 RK .Lrk_par,par,line,sect,page,column
 RK .Lrk_tab,tab,cell,nestcell
 RK .Lrk_row,row,nestrow
 RK .Lrk_emdash,emdash
 RK .Lrk_endash,endash
 RK .Lrk_lq,lquote
 RK .Lrk_rq,rquote
 RK .Lrk_ldq,ldblquote
 RK .Lrk_rdq,rdblquote
 RK .Lrk_bullet,bullet
 RK .Lrk_space,emspace,enspace,qmspace
 RK .Lrk_uc,uc
 RK .Lrk_u,u
 RK .Lrk_bin,bin
 .long 0

# ---- HTML ----------------------------------------------------------------------------------
# rt_html_g (guarded): rcx = UTF-8, rdx = its length: -> rt_text. eax = 1
PROC rt_html_g
 mov rsi,rcx
 lea rdi,[rcx+rdx]
 xor eax,eax
 mov [rip+hp_nl],eax
 mov [rip+hp_sp],eax
 mov [rip+hp_cell],eax
 mov [rip+hp_depth],eax
 mov [rip+hp_hid],eax
 mov [rip+hp_pre],eax
 mov [rip+hp_li],eax
 STR rcx,"Malgun Gothic"
 call u8w
 inv rt_faceof,rax,1       # (number 0)
.Lht_next:
 cmp rsi,rdi
 jae .Lht_end
 cmp dword ptr [rip+rt_n],RT_MAX-8
 jae .Lht_end
 movzx eax,byte ptr [rsi]
 cmp eax,'<'
 je .Lht_tag
 cmp eax,'&'
 je .Lht_ent
 call .Lht_u8
.Lht_emit:                 # eax = a character (beyond 16 bits: a square)
 call .Lht_ch
 jmp .Lht_next
.Lht_end:
 mov eax,1
 LEAVE_
.Lht_u8:                   # [rsi] -> eax = character, rsi behind it
 movzx eax,byte ptr [rsi]
 inc rsi
 cmp eax,0xC0
 jb 9f
 mov ecx,1
 mov edx,0x1F
 cmp eax,0xE0
 jb 1f
 mov ecx,2
 mov edx,15
 cmp eax,0xF0
 jb 1f
 mov ecx,3
 mov edx,7
1: and eax,edx
2: movzx edx,byte ptr [rsi]
 mov r8d,edx
 and r8d,0xC0
 cmp r8d,0x80
 jne 8f
 inc rsi
 and edx,63
 shl eax,6
 or eax,edx
 dec ecx
 jnz 2b
8: cmp eax,0xFFFF
 jbe 9f
 mov eax,0x25A1
9: ret
.Lht_ch:                   # eax = character: blanks fall together, except where they stay
 cmp dword ptr [rip+hp_hid],0
 jne 9f
 cmp dword ptr [rip+hp_pre],0
 jne 2f
 cmp eax,32
 ja 3f
 cmp dword ptr [rip+hp_sp],0
 jne 9f
 mov dword ptr [rip+hp_sp],1
 movups xmm0,[rip+rt_cur]
 movups [rip+hp_spl],xmm0
9: ret
2: cmp eax,13
 je 9b
3: sub rsp,40
 mov [rsp+32],eax
 call .Lht_flush
 mov eax,[rsp+32]
 call rt_put
 add rsp,40
 ret
.Lht_flush:                # what is due before a character: a line end, or a blank
 sub rsp,40
 call rt_prev
 mov ecx,[rip+hp_nl]
 mov edx,[rip+hp_sp]
 xor r8d,r8d
 mov r9d,[rip+hp_li]
 mov [rip+hp_nl],r8d
 mov [rip+hp_sp],r8d
 mov [rip+hp_li],r8d
 test eax,eax
 jz 9f
 cmp eax,10
 je 9f
 test r9d,r9d              # behind the mark of a list
 jnz 9f
 test ecx,ecx
 jz 2f
 cmp eax,9
 jne 1f
 cmp dword ptr [rip+hp_cell],0
 jne 9f
1: mov eax,10
 jmp 8f
2: test edx,edx
 jz 9f
 cmp eax,32
 je 9f
 cmp eax,9
 je 9f
 movups xmm0,[rip+rt_cur]  # in the look it was read with
 movups [rip+rt_nt],xmm0
 movups xmm0,[rip+hp_spl]
 movups [rip+rt_cur],xmm0
 mov eax,32
 call rt_put
 movups xmm0,[rip+rt_nt]
 movups [rip+rt_cur],xmm0
 jmp 9f
8: call rt_put
9: add rsp,40
 ret
.Lht_ent:
 call .Lht_entity
 test eax,eax
 jnz .Lht_ent2
 mov eax,'&'
 inc rsi
 jmp .Lht_emit
.Lht_ent2:
 cmp eax,0xA0              # a blank that stays
 jne .Lht_emit
 cmp dword ptr [rip+hp_hid],0
 jne .Lht_next
 call .Lht_flush
 mov eax,32
 call rt_put
 jmp .Lht_next
.Lht_entity:               # [rsi] = & -> eax = character and rsi behind it, or 0 and rsi as before
 cmp byte ptr [rsi+1],'#'
 jne 4f
 lea rcx,[rsi+2]
 xor eax,eax
 mov r8d,10
 movzx edx,byte ptr [rcx]
 or edx,32
 cmp edx,'x'
 jne 1f
 mov r8d,16
 inc rcx
1: movzx edx,byte ptr [rcx]
 sub edx,48
 cmp edx,9
 jbe 2f
 cmp r8d,16
 jne 3f
 or edx,32                 # (the letters: 'a' - 48 = 49, 'A' - 48 = 17)
 sub edx,49
 cmp edx,5
 ja 3f
 add edx,10
2: imul eax,r8d
 add eax,edx
 cmp eax,0x110000
 jae 8f
 inc rcx
 jmp 1b
3: cmp byte ptr [rcx],';'
 jne 31f
 inc rcx
31: test eax,eax
 jz 8f
 mov rsi,rcx
 cmp eax,0xFFFF
 jbe 9f
 mov eax,0x25A1
9: ret
4: lea r8,[rip+he_ent]
5: movzx eax,word ptr [r8]
 test eax,eax
 jz 9b
 add r8,2
 lea rdx,[rsi+1]
 xor r9d,r9d
6: movzx ecx,byte ptr [r8]
 inc r8
 test ecx,ecx
 jz 7f
 cmp cl,[rdx]
 je 61f
 mov r9d,1
61: inc rdx
 jmp 6b
7: test r9d,r9d
 jnz 5b
 cmp byte ptr [rdx],';'
 jne 5b
 lea rsi,[rdx+1]
 ret
8: xor eax,eax
 ret
.Lht_tag:
 movzx eax,byte ptr [rsi+1]
 cmp eax,'!'
 je .Lht_decl
 cmp eax,'?'
 je .Lht_skip
 cmp eax,'/'
 je .Lht_close
 or eax,32
 sub eax,97
 cmp eax,25
 jbe .Lht_open
 mov eax,'<'
 inc rsi
 jmp .Lht_emit
.Lht_decl:
 cmp word ptr [rsi+2],0x2D2D # <!-- -->
 jne .Lht_skip
 add rsi,4
1: cmp rsi,rdi
 jae .Lht_end
 cmp word ptr [rsi],0x2D2D
 jne 2f
 cmp byte ptr [rsi+2],'>'
 je 3f
2: inc rsi
 jmp 1b
3: add rsi,3
 jmp .Lht_next
.Lht_skip:                 # up to >
 cmp rsi,rdi
 jae .Lht_end
 cmp byte ptr [rsi],'>'
 je 1f
 inc rsi
 jmp .Lht_skip
1: inc rsi
 jmp .Lht_next
.Lht_name:                 # [rsi] = a name -> rp_word in small letters, 15 of them at most
 xorps xmm0,xmm0
 movups [rip+rp_word],xmm0
 lea rdx,[rip+rp_word]
 xor ecx,ecx
1: movzx eax,byte ptr [rsi]
 cmp eax,'>'
 je 9f
 cmp eax,'/'
 je 9f
 cmp eax,32
 jbe 9f
 cmp rsi,rdi
 jae 9f
 inc rsi
 lea r8d,[rax-65]
 cmp r8d,25
 ja 2f
 add eax,32
2: cmp ecx,15
 jae 1b
 mov [rdx+rcx],al
 inc ecx
 jmp 1b
9: ret
.Lht_close:
 add rsi,2
 call .Lht_name
 movups xmm1,[rip+rp_word]
 mov ebx,[rip+hp_depth]    # the element it belongs to
1: dec ebx
 js .Lht_skip
 imul eax,ebx,48
 lea rdx,[rip+hp_stk]
 movups xmm0,[rdx+rax]
 pcmpeqb xmm0,xmm1
 pmovmskb eax,xmm0
 cmp eax,0xFFFF
 jne 1b
2: call .Lht_pop
 cmp [rip+hp_depth],ebx
 ja 2b
 jmp .Lht_skip
.Lht_pop:                  # the element opened last ends
 dec dword ptr [rip+hp_depth]
 mov eax,[rip+hp_depth]
 imul eax,eax,48
 lea rdx,[rip+hp_stk]
 add rdx,rax
 movups xmm0,[rdx+16]
 movups [rip+rt_cur],xmm0
 mov eax,[rdx+32]
 mov ecx,eax
 and ecx,1
 mov [rip+hp_hid],ecx
 shr eax,1
 mov [rip+hp_pre],eax
 mov eax,[rdx+44]
 or [rip+hp_nl],eax
 cmp dword ptr [rdx],0x7274 # tr
 jne 1f
 mov dword ptr [rip+hp_cell],0
1: ret
.Lht_open:
 inc rsi
 call .Lht_name
 mov ebx,[rip+hp_depth]
 test ebx,ebx              # <p> in <p>, and such: the one before had no end
 jz 2f
 lea ecx,[rbx-1]
 imul ecx,ecx,48
 lea rdx,[rip+hp_stk]
 mov eax,[rip+rp_word]
 cmp eax,[rdx+rcx]
 jne 2f
 .irp t,0x70,0x696C,0x6474,0x6874,0x7274
 cmp eax,\t
 je 1f
 .endr
 jmp 2f
1: call .Lht_pop
2: mov ebx,[rip+hp_depth]
 cmp ebx,HS_MAX            # (too deep)
 jae .Lht_skip
 inc dword ptr [rip+hp_depth]
 imul eax,ebx,48
 lea rbx,[rip+hp_stk]
 add rbx,rax               # rbx = its entry
 movups xmm0,[rip+rp_word]
 movups [rbx],xmm0
 movups xmm0,[rip+rt_cur]
 movups [rbx+16],xmm0
 mov eax,[rip+hp_pre]
 shl eax,1
 or eax,[rip+hp_hid]
 mov [rbx+32],eax
 xor eax,eax
 mov [rbx+36],eax
 mov [rbx+40],eax
 mov [rbx+44],eax
 xor r13d,r13d             # 1 it has no end, 2 a line of a list, 4 its text is no text
 lea r8,[rip+he_tab]
 call rk_find
 test eax,eax
 jz 3f
 movsxd rax,eax
 lea rcx,[rip+he_tab]
 add rax,rcx
 call rax
3: call .Lht_attr
 test r13d,2
 jz 4f
 call .Lht_mark
4: test r13d,1
 jz 5f
 call .Lht_pop
 jmp .Lht_next
5: test r13d,4
 jz .Lht_next
6: cmp rsi,rdi             # up to </
 jae .Lht_end
 cmp word ptr [rsi],0x2F3C
 je .Lht_next
 inc rsi
 jmp 6b

# what the elements do (rbx = the entry)
.Lhe_br:
 or r13d,1
 cmp dword ptr [rip+hp_hid],0
 jne 1f
 sub rsp,40
 cmp dword ptr [rip+hp_nl],0
 je 2f
 call .Lht_flush
2: mov dword ptr [rip+hp_sp],0
 mov eax,10
 call rt_put
 add rsp,40
1: ret
.Lhe_void:
 or r13d,1
 ret
.Lhe_raw:
 or r13d,4
.Lhe_hide:
 mov dword ptr [rip+hp_hid],1
 ret
.Lhe_hr:
 or r13d,1
.Lhe_block:
 mov dword ptr [rbx+44],1
 mov dword ptr [rip+hp_nl],1
 ret
.Lhe_tr:
 mov dword ptr [rip+hp_cell],0
 jmp .Lhe_block
.Lhe_th:
 or dword ptr [rip+rt_cur+RL_FL],RL_B
.Lhe_td:
 cmp dword ptr [rip+hp_cell],0
 mov dword ptr [rip+hp_cell],1
 je 1f
 cmp dword ptr [rip+hp_hid],0
 jne 1f
 xor eax,eax
 mov [rip+hp_nl],eax
 mov [rip+hp_sp],eax
 mov eax,9
 jmp rt_put
1: ret
.Lhe_ul:
 mov dword ptr [rbx+36],1
 jmp .Lhe_block
.Lhe_ol:
 mov dword ptr [rbx+36],2
 jmp .Lhe_block
.Lhe_li:
 or r13d,2
 jmp .Lhe_block
.Lhe_b:
 or dword ptr [rip+rt_cur+RL_FL],RL_B
 ret
.Lhe_i:
 or dword ptr [rip+rt_cur+RL_FL],RL_I
 ret
.Lhe_u:
 or dword ptr [rip+rt_cur+RL_FL],RL_U
 ret
.Lhe_s:
 or dword ptr [rip+rt_cur+RL_FL],RL_S
 ret
.Lhe_sup:
 and dword ptr [rip+rt_cur+RL_FL],~RL_SUB
 or dword ptr [rip+rt_cur+RL_FL],RL_SUP
 ret
.Lhe_sub:
 and dword ptr [rip+rt_cur+RL_FL],~RL_SUP
 or dword ptr [rip+rt_cur+RL_FL],RL_SUB
 ret
.Lhe_a:
 or dword ptr [rip+rt_cur+RL_FL],RL_U
 mov dword ptr [rip+rt_cur+RL_COL],0x0000EE
 ret
.Lhe_small:
 mov eax,[rip+rt_cur+RL_SZ]
 imul eax,eax,5
 xor edx,edx
 mov ecx,6
 div ecx
 mov [rip+rt_cur+RL_SZ],eax
 ret
.Lhe_big:
 mov eax,[rip+rt_cur+RL_SZ]
 imul eax,eax,6
 xor edx,edx
 mov ecx,5
 div ecx
 mov [rip+rt_cur+RL_SZ],eax
 ret
.Lhe_h:                    # h1 to h6
 movzx eax,byte ptr [rip+rp_word+1]
 sub eax,'1'
 and eax,7
 lea rcx,[rip+he_hsz]
 movzx eax,word ptr [rcx+rax*2]
 mov [rip+rt_cur+RL_SZ],eax
 or dword ptr [rip+rt_cur+RL_FL],RL_B
 jmp .Lhe_block
.Lhe_pre:
 mov dword ptr [rip+hp_pre],1
 mov dword ptr [rbx+44],1
 mov dword ptr [rip+hp_nl],1
.Lhe_code:
 sub rsp,40
 STR rcx,"Courier New"
 call u8w
 inv rt_faceof,rax,0
 mov [rip+rt_cur+RL_FACE],eax
 add rsp,40
 ret
.Lht_mark:                 # the mark of a line in a list
 sub rsp,40
 cmp dword ptr [rip+hp_hid],0
 jne 9f
 mov ecx,[rip+hp_depth]
 dec ecx
 lea rdx,[rip+hp_stk]
1: dec ecx
 js 2f
 imul eax,ecx,48
 lea r14,[rdx+rax]
 cmp dword ptr [r14+36],0
 je 1b
 inc dword ptr [r14+40]
 cmp dword ptr [r14+36],2
 je 3f
2: call .Lht_flush
 mov eax,0x2022
 call rt_put
 jmp 6f
3: call .Lht_flush
 mov r14d,[r14+40]
 STR rdx,"%u."
 inv wsprintfA,+rt_ab,rdx,r14
 lea r14,[rip+rt_ab]
4: movzx eax,byte ptr [r14]
 inc r14
 test eax,eax
 jz 6f
 call rt_put
 jmp 4b
6: mov eax,32
 call rt_put
 mov dword ptr [rip+hp_li],1
9: add rsp,40
 ret

# ---- attributes
.Lht_attr:                 # [rsi] behind the name of the element: up to its >
 sub rsp,40
1: cmp rsi,rdi
 jae 9f
 movzx eax,byte ptr [rsi]
 cmp eax,'>'
 je 8f
 cmp eax,'/'
 jne 2f
 cmp byte ptr [rsi+1],'>'
 jne 11f
 or r13d,1
11: inc rsi
 jmp 1b
2: cmp eax,32
 jbe 11b
 lea rdx,[rip+rp_word]     # its name
 xor ecx,ecx
3: movzx eax,byte ptr [rsi]
 cmp eax,'='
 je 4f
 cmp eax,'>'
 je 4f
 cmp eax,'/'
 je 4f
 cmp eax,32
 jbe 4f
 inc rsi
 or eax,32
 cmp ecx,40
 jae 3b
 mov [rdx+rcx],al
 inc ecx
 jmp 3b
4: mov byte ptr [rdx+rcx],0
 test ecx,ecx
 jnz 41f
 inc rsi                   # (a sign out of place)
 jmp 1b
41: cmp byte ptr [rsi],32
 ja 42f
 cmp rsi,rdi
 jae 9f
 inc rsi
 jmp 41b
42: cmp byte ptr [rsi],'='
 jne 1b
43: inc rsi
 cmp rsi,rdi
 jae 9f
 cmp byte ptr [rsi],32
 jbe 43b
 movzx r14d,byte ptr [rsi] # the quote, or 0
 cmp r14d,'"'
 je 5f
 cmp r14d,39
 je 5f
 xor r14d,r14d
 dec rsi
5: inc rsi
 lea r15,[rip+hp_val]
6: cmp rsi,rdi
 jae 7f
 movzx eax,byte ptr [rsi]
 test r14d,r14d
 jz 61f
 cmp eax,r14d
 jne 63f
 inc rsi
 jmp 7f
61: cmp eax,'>'
 je 7f
 cmp eax,32
 jbe 7f
63: cmp eax,'&'
 jne 65f
 call .Lht_entity
 test eax,eax
 jz 64f
 cmp eax,0x80
 jb 66f
 jmp 6b
64: mov eax,'&'
65: inc rsi
66: lea ecx,[rax-65]
 cmp ecx,25
 ja 67f
 add eax,32
67: lea rcx,[rip+hp_val+4095]
 cmp r15,rcx
 jae 6b
 mov [r15],al
 inc r15
 jmp 6b
7: mov byte ptr [r15],0
 lea r8,[rip+ha_tab]
 call rk_find
 test eax,eax
 jz 1b
 movsxd rax,eax
 lea rcx,[rip+ha_tab]
 add rax,rcx
 call rax
 jmp 1b
8: inc rsi
9: add rsp,40
 ret
.Lha_color:
 sub rsp,40
 lea rcx,[rip+hp_val]
 call hs_colour
 test eax,eax
 js 1f
 mov [rip+rt_cur+RL_COL],eax
1: add rsp,40
 ret
.Lha_face:
 lea rcx,[rip+hp_val]
 jmp hs_family
.Lha_size:                 # <font size>: 1 to 7, or + and - from 3
 cmp dword ptr [rbx],0x746E6F66 # font
 jne 9f
 lea rcx,[rip+hp_val]
 movzx edx,byte ptr [rcx]
 cmp edx,'+'
 je 1f
 cmp edx,'-'
 je 1f
 xor edx,edx
 dec rcx
1: movzx eax,byte ptr [rcx+1]
 sub eax,48
 cmp eax,9
 ja 9f
 cmp edx,'-'
 jne 2f
 neg eax
2: test edx,edx
 jz 3f
 add eax,3
3: mov ecx,1
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,7
 cmp eax,ecx
 cmovg eax,ecx
 lea rcx,[rip+he_fsz]
 movzx eax,word ptr [rcx+rax*2-2]
 mov [rip+rt_cur+RL_SZ],eax
9: ret
.Lha_style:
 push rsi
 push rdi
 sub rsp,40
 lea rsi,[rip+hp_val]
1: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 9f
 inc rsi
 cmp eax,32
 jbe 1b
 cmp eax,';'
 je 1b
 dec rsi
 lea rdx,[rip+rp_word]
 xor ecx,ecx
2: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 9f
 inc rsi
 cmp eax,':'
 je 3f
 cmp eax,';'
 je 1b
 cmp eax,32
 jbe 2b
 cmp ecx,40
 jae 2b
 mov [rdx+rcx],al
 inc ecx
 jmp 2b
3: mov byte ptr [rdx+rcx],0
 lea rdi,[rip+rt_ab]       # its value, up to a ; that is not in quotes
 xor r8d,r8d
 xor ecx,ecx
31: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 6f
 inc rsi
 test r8d,r8d
 jz 32f
 cmp eax,r8d
 jne 4f
 xor r8d,r8d
 jmp 4f
32: cmp eax,';'
 je 6f
 cmp eax,'"'
 je 33f
 cmp eax,39
 jne 34f
33: mov r8d,eax
34: test ecx,ecx
 jnz 4f
 cmp eax,32
 jbe 31b
4: cmp ecx,1000
 jae 31b
 mov [rdi+rcx],al
 inc ecx
 jmp 31b
6: mov byte ptr [rdi+rcx],0
 lea r8,[rip+hs_tab]
 call rk_find
 test eax,eax
 jz 1b
 movsxd rax,eax
 lea rcx,[rip+hs_tab]
 add rax,rcx
 call rax
 jmp 1b
9: add rsp,40
 pop rdi
 pop rsi
 ret

# ---- what the styles do (rt_ab = the value, rbx = the entry of the element)
.Lhs_in:                   # rdx = letters -> ZF set when they are in rt_ab
 lea r8,[rip+rt_ab]
1: xor ecx,ecx
2: movzx eax,byte ptr [rdx+rcx]
 test eax,eax
 jz 9f
 cmp [r8+rcx],al
 jne 3f
 inc ecx
 jmp 2b
3: cmp byte ptr [r8],0
 je 4f
 inc r8
 jmp 1b
4: or eax,1
9: ret
.Lhs_color:
 sub rsp,40
 lea rcx,[rip+rt_ab]
 call hs_colour
 test eax,eax
 js 1f
 mov [rip+rt_cur+RL_COL],eax
1: add rsp,40
 ret
.Lhs_family:
 lea rcx,[rip+rt_ab]
 jmp hs_family
.Lhs_weight:
 mov eax,[rip+rt_ab]
 cmp eax,0x646C6F62        # bold
 je 2f
 movzx eax,byte ptr [rip+rt_ab]
 lea ecx,[rax-48]
 cmp ecx,9
 ja 1f
 cmp byte ptr [rip+rt_ab+3],'0' # 1000
 je 2f
 cmp ecx,6
 jae 2f
1: and dword ptr [rip+rt_cur+RL_FL],~RL_B
 ret
2: or dword ptr [rip+rt_cur+RL_FL],RL_B
 ret
.Lhs_fstyle:
 mov al,[rip+rt_ab]
 and dword ptr [rip+rt_cur+RL_FL],~RL_I
 cmp al,'i'
 je 1f
 cmp al,'o'
 jne 2f
1: or dword ptr [rip+rt_cur+RL_FL],RL_I
2: ret
.Lhs_deco:
 STR rdx,"none"            # not what stood around it, only what the element itself brought
 call .Lhs_in
 jne 1f
 mov eax,[rbx+16+RL_FL]
 or eax,~(RL_U|RL_S)
 and [rip+rt_cur+RL_FL],eax
 ret
1: STR rdx,"underline"
 call .Lhs_in
 jne 2f
 or dword ptr [rip+rt_cur+RL_FL],RL_U
2: STR rdx,"line-through"
 call .Lhs_in
 jne 3f
 or dword ptr [rip+rt_cur+RL_FL],RL_S
3: ret
.Lhs_valign:
 STR rdx,"super"
 call .Lhs_in
 je .Lhe_sup
 STR rdx,"sub"
 call .Lhs_in
 je .Lhe_sub
 STR rdx,"baseline"
 call .Lhs_in
 jne 3b
 and dword ptr [rip+rt_cur+RL_FL],~(RL_SUP|RL_SUB)
 ret
.Lhs_display:
 STR rdx,"none"
 call .Lhs_in
 jne 3b
 mov dword ptr [rip+hp_hid],1
 ret
.Lhs_hide:                 # mso-hide: all
 STR rdx,"all"
 call .Lhs_in
 jne 3b
 mov dword ptr [rip+hp_hid],1
 ret
.Lhs_white:
 xor eax,eax
 mov [rip+hp_pre],eax
 STR rdx,"pre"
 call .Lhs_in
 je 1f
 STR rdx,"break-spaces"
 call .Lhs_in
 jne 2f
1: mov dword ptr [rip+hp_pre],1
2: ret
.Lhs_size:
 lea rcx,[rip+rt_ab]
 call hs_num
 jc 5f
 mov eax,[rcx]
 cvtsi2sd xmm1,dword ptr [rbx+16+RL_SZ] # of the element around it
 cmp al,'%'
 je 3f
 cmp ax,0x6D65             # em
 je 4f
 movsd xmm1,[rip+c_rt12]
 cmp ax,0x6572             # rem
 je 4f
 movsd xmm1,[rip+c_rt15t]
 cmp ax,0x7870             # px
 je 4f
 movsd xmm1,[rip+c_rt20t]
 cmp ax,0x7470             # pt
 je 4f
 movsd xmm1,[rip+c_rtcm]
 cmp ax,0x6D63             # cm
 je 4f
 cmp ax,0x6D6D             # mm
 jne 9f
 mulsd xmm1,[rip+c_rt01]
 jmp 4f
3: mulsd xmm1,[rip+c_rt001]
4: mulsd xmm0,xmm1
 cvtsd2si eax,xmm0
 mov ecx,20
 cmp eax,ecx
 cmovl eax,ecx
 mov ecx,4000
 cmp eax,ecx
 cmovg eax,ecx
 mov [rip+rt_cur+RL_SZ],eax
9: ret
5: lea r9,[rip+hs_szn]     # medium, large ...
6: movzx r10d,word ptr [r9]
 test r10d,r10d
 jz 9b
 add r9,2
 lea rdx,[rip+rt_ab]
 xor r11d,r11d
7: movzx eax,byte ptr [r9]
 movzx ecx,byte ptr [rdx]
 inc r9
 inc rdx
 test eax,eax
 jz 8f
 cmp eax,ecx
 je 7b
 mov r11d,1
 jmp 7b
8: test r11d,r11d
 jnz 6b
 mov [rip+rt_cur+RL_SZ],r10d
 ret
# hs_num: rcx = text -> xmm0 = the number it begins with, rcx behind it; CF set when there is none
hs_num:
 xorpd xmm0,xmm0
 xor r8d,r8d               # digits
 xor r9d,r9d               # behind the point
 movsd xmm2,[rip+c1]
1: movzx eax,byte ptr [rcx]
 cmp eax,'.'
 jne 2f
 test r9d,r9d
 jnz 5f
 inc r9d
 inc rcx
 jmp 1b
2: lea edx,[rax-48]
 cmp edx,9
 ja 5f
 inc rcx
 inc r8d
 cvtsi2sd xmm1,edx
 test r9d,r9d
 jnz 3f
 mulsd xmm0,[rip+c_rt10]
 addsd xmm0,xmm1
 jmp 1b
3: mulsd xmm2,[rip+c_rt01]
 mulsd xmm1,xmm2
 addsd xmm0,xmm1
 jmp 1b
5: test r8d,r8d
 jz 6f
 clc
 ret
6: stc
 ret
# hs_colour: rcx = a colour in CSS -> eax = RRGGBB, or -1 when it says none
PROC hs_colour
 mov rsi,rcx
 movzx eax,byte ptr [rsi]
 cmp eax,'#'
 jne 3f
 inc rsi
 xor ebx,ebx
 xor edi,edi
1: movzx eax,byte ptr [rsi+rdi]
 call .Lrt_hex
 js 2f
 shl ebx,4
 or ebx,eax
 inc edi
 cmp edi,8
 jb 1b
2: cmp edi,6
 je 25f
 cmp edi,8                 # with how much it covers
 jne 21f
 shr ebx,8
 jmp 25f
21: cmp edi,4
 jne 22f
 shr ebx,4
 jmp 23f
22: cmp edi,3
 jne 8f
23: mov eax,ebx            # rgb -> rrggbb
 and eax,0xF00
 imul edx,eax,0x1100
 mov eax,ebx
 and eax,0xF0
 imul eax,eax,0x110
 or edx,eax
 and ebx,15
 imul ebx,ebx,0x11
 or ebx,edx
25: mov eax,ebx
 LEAVE_
3: cmp word ptr [rsi],0x6772 # rgb( , rgba(
 jne 6f
 cmp byte ptr [rsi+2],'b'
 jne 6f
 xor ebx,ebx
 xor edi,edi
4: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 5f
 lea ecx,[rax-48]
 cmp ecx,9
 jbe 41f
 cmp eax,'.'
 je 41f
 inc rsi
 jmp 4b
41: mov rcx,rsi
 call hs_num
 mov rsi,rcx
 jc 8f
 cmp edi,3
 je 45f
 cmp byte ptr [rsi],'%'
 jne 42f
 mulsd xmm0,[rip+c_rt255]
42: cvtsd2si eax,xmm0
 mov ecx,255
 cmp eax,ecx
 cmova eax,ecx
 shl ebx,8
 or ebx,eax
 inc edi
 jmp 4b
45: xorpd xmm1,xmm1        # nothing to be seen of it
 ucomisd xmm0,xmm1
 je 8f
5: cmp edi,3
 jb 8f
 jmp 25b
6: lea rdi,[rip+hs_names]
7: mov ebx,[rdi]
 cmp ebx,-1
 je 8f
 add rdi,4
 xor edx,edx
 xor ecx,ecx
71: movzx eax,byte ptr [rdi]
 inc rdi
 test eax,eax
 jz 72f
 cmp al,[rsi+rcx]
 je 73f
 mov edx,1
73: inc ecx
 jmp 71b
72: movzx eax,byte ptr [rsi+rcx]
 cmp eax,32                # the end of the name
 ja 7b
 test edx,edx
 jnz 7b
 jmp 25b
8: mov eax,-1
 LEAVE_
# hs_family: rcx = names of fonts, UTF-8, with commas: the first that is here
PROC hs_family
 mov rsi,rcx
1: lea rdi,[rip+hp_fam]
 xor ebx,ebx
2: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 3f
 inc rsi
 cmp eax,','
 je 3f
 cmp eax,'"'
 je 2b
 cmp eax,39
 je 2b
 test ebx,ebx
 jnz 21f
 cmp eax,32
 jbe 2b
21: cmp ebx,200
 jae 2b
 mov [rdi+rbx],al
 inc ebx
 jmp 2b
3: mov byte ptr [rdi+rbx],0
 mov r12d,eax              # 0: it was the last
 test ebx,ebx
 jz 5f
 inv MultiByteToWideChar,65001,0,+hp_fam,~0,+rt_nb,500
 test r12d,r12d
 jz 4f
 inv rt_find,+rt_nb
 test eax,eax
 js 5f
4: inv rt_faceof,+rt_nb,1
 mov [rip+rt_cur+RL_FACE],eax
 LEAVE_
5: test r12d,r12d
 jnz 1b
 LEAVE_
.section .rdata,"dr"
 .p2align 3
c_rt12: .double 240
c_rt15t: .double 15
c_rt20t: .double 20
c_rtcm: .double 566.93
c_rt01: .double 0.1
c_rt001: .double 0.01
c_rt10: .double 10
c_rt255: .double 2.55
he_hsz: .short 480,360,281,240,199,161,240,240
he_fsz: .short 150,200,240,270,360,480,720
.macro SZ v,n
 .short \v
 .asciz "\n"
.endm
hs_szn:
 SZ 135,xx-small
 SZ 150,x-small
 SZ 195,small
 SZ 240,medium
 SZ 270,large
 SZ 360,x-large
 SZ 480,xx-large
 .short 0
.macro CN v,n
 .long \v
 .asciz "\n"
.endm
hs_names:
 CN 0,black
 CN 0,windowtext
 CN 0xFFFFFF,white
 CN 0xFF0000,red
 CN 0x008000,green
 CN 0x0000FF,blue
 CN 0xFFFF00,yellow
 CN 0x808080,gray
 CN 0x808080,grey
 CN 0xC0C0C0,silver
 CN 0x800000,maroon
 CN 0x800080,purple
 CN 0xFF00FF,fuchsia
 CN 0xFF00FF,magenta
 CN 0x00FF00,lime
 CN 0x808000,olive
 CN 0x000080,navy
 CN 0x008080,teal
 CN 0x00FFFF,aqua
 CN 0x00FFFF,cyan
 CN 0xFFA500,orange
 CN 0xA52A2A,brown
 CN 0xFFC0CB,pink
 CN 0xFFD700,gold
 CN 0x8B0000,darkred
 CN 0x00008B,darkblue
 CN 0x006400,darkgreen
 CN 0xA9A9A9,darkgray
 CN 0xD3D3D3,lightgray
 .long -1
he_ent:
 SZ 38,amp
 SZ 60,lt
 SZ 62,gt
 SZ 34,quot
 SZ 39,apos
 SZ 0xA0,nbsp
 SZ 0xA9,copy
 SZ 0xAE,reg
 SZ 0x2122,trade
 SZ 0x2026,hellip
 SZ 0x2014,mdash
 SZ 0x2013,ndash
 SZ 0x2018,lsquo
 SZ 0x2019,rsquo
 SZ 0x201C,ldquo
 SZ 0x201D,rdquo
 SZ 0x2022,bull
 SZ 0xB7,middot
 SZ 0xD7,times
 SZ 0xF7,divide
 SZ 0x20AC,euro
 SZ 0xAB,laquo
 SZ 0xBB,raquo
 SZ 0xB0,deg
 SZ 0xB1,plusmn
 SZ 0xA7,sect
 SZ 0x2192,rarr
 SZ 0x2190,larr
 SZ 0xA0,ensp
 SZ 0xA0,emsp
 SZ 0xA0,thinsp
 SZ 0xAD,shy
 SZ 0x200D,zwj
 SZ 0x200C,zwnj
 .short 0
.text
.macro HK tab,lbl,names:vararg
 .irp n,\names
 .long \lbl-\tab
 .asciz "\n"
 .endr
.endm
he_tab:
 HK he_tab,.Lhe_br,br
 HK he_tab,.Lhe_hr,hr
 HK he_tab,.Lhe_void,img,input,meta,link,wbr,col,area,base,embed,source,track,param
 HK he_tab,.Lhe_raw,style,script
 HK he_tab,.Lhe_hide,head,title,template,select,textarea,svg,noscript,datalist
 HK he_tab,.Lhe_block,p,div,section,article,header,footer,main,nav,aside,blockquote,address,dl,dt,dd,figure,figcaption,form,fieldset,legend,table,caption,thead,tbody,tfoot,center,details,summary,menu
 HK he_tab,.Lhe_h,h1,h2,h3,h4,h5,h6
 HK he_tab,.Lhe_pre,pre
 HK he_tab,.Lhe_code,code,kbd,samp,tt
 HK he_tab,.Lhe_ul,ul,dir
 HK he_tab,.Lhe_ol,ol
 HK he_tab,.Lhe_li,li
 HK he_tab,.Lhe_tr,tr
 HK he_tab,.Lhe_td,td
 HK he_tab,.Lhe_th,th
 HK he_tab,.Lhe_b,b,strong
 HK he_tab,.Lhe_i,i,em,cite,var,dfn
 HK he_tab,.Lhe_u,u,ins
 HK he_tab,.Lhe_s,s,strike,del
 HK he_tab,.Lhe_sup,sup
 HK he_tab,.Lhe_sub,sub
 HK he_tab,.Lhe_a,a
 HK he_tab,.Lhe_small,small
 HK he_tab,.Lhe_big,big
 .long 0
ha_tab:
 HK ha_tab,.Lha_style,style
 HK ha_tab,.Lha_color,color
 HK ha_tab,.Lha_face,face
 HK ha_tab,.Lha_size,size
 .long 0
hs_tab:
 HK hs_tab,.Lhs_color,color
 HK hs_tab,.Lhs_family,font-family
 HK hs_tab,.Lhs_size,font-size
 HK hs_tab,.Lhs_weight,font-weight
 HK hs_tab,.Lhs_fstyle,font-style
 HK hs_tab,.Lhs_deco,text-decoration,text-decoration-line
 HK hs_tab,.Lhs_valign,vertical-align
 HK hs_tab,.Lhs_display,display
 HK hs_tab,.Lhs_white,white-space,white-space-collapse
 HK hs_tab,.Lhs_hide,mso-hide
 .long 0

# ---- from the clipboard --------------------------------------------------------------------
# rt_fetch: ecx = format -> eax = 1: what the clipboard has of it is in rt_in, rt_inn bytes
PROC rt_fetch
 mov ebx,ecx
 xor esi,esi
 call rt_unfetch
 inv IsClipboardFormatAvailable,rbx
 test eax,eax
 jz 9f
 call clip_open
 test eax,eax
 jz 9f
 inv GetClipboardData,rbx
 test rax,rax
 jz 8f
 mov r12,rax
 inv GlobalSize,r12
 mov r13,rax
 test rax,rax
 jz 8f
 mov ecx,0x4000000
 cmp r13,rcx
 cmova r13,rcx
 inv GlobalLock,r12
 test rax,rax
 jz 8f
 mov r14,rax
 lea rdx,[r13+64]
 inv VirtualAlloc,0,rdx,0x3000,4
 test rax,rax
 jz 7f
 mov [rip+rt_in],rax
 mov [rip+rt_inn],r13
 mov rdi,rax
 mov rsi,r14
 mov rcx,r13
 rep movsb
 mov esi,1
 jmp 71f
7: xor esi,esi
71: inv GlobalUnlock,r12
8: inv CloseClipboard
9: mov eax,esi
 and eax,1
 LEAVE_
rt_unfetch:
 mov rcx,[rip+rt_in]
 mov qword ptr [rip+rt_in],0
 test rcx,rcx
 jnz vfree
 ret
# rt_load: ecx = 1 the looks are kept -> eax = 2 text with looks, 1 text alone, 0 no text
PROC rt_load
 mov r12d,ecx
 call rt_formats
 test r12d,r12d
 jz 5f
 inv rt_fetch,"dword ptr [rip+rt_cfr]"
 test eax,eax
 jz 2f
 mov rax,[rip+rt_in]
 cmp dword ptr [rax],0x74725C7B # {\rt
 jne 2f
 call rt_reset
 lea rax,[rip+rt_rtf_g]
 mov rcx,[rip+rt_in]
 mov rdx,[rip+rt_inn]
 call guard
 test eax,eax
 jz 2f
 call rt_clean
 cmp dword ptr [rip+rt_n],0
 jne 4f
2: inv rt_fetch,"dword ptr [rip+rt_cfh]"
 test eax,eax
 jz 5f
 call rt_reset
 STR rcx,"StartFragment:"
 call .Lrl_off
 mov rsi,rax
 STR rcx,"EndFragment:"
 call .Lrl_off
 mov rdx,rax
 sub rdx,rsi
 jle 5f
 mov rcx,rsi
 add rcx,[rip+rt_in]
 lea rax,[rip+rt_html_g]
 call guard
 test eax,eax
 jz 5f
 call rt_clean
 cmp dword ptr [rip+rt_n],0
 je 5f
4: call rt_unfetch
 mov eax,2
 LEAVE_
5: mov dword ptr [rip+rt_n],0
 inv rt_fetch,13
 test eax,eax
 jz 9f
 call rt_plain
 call rt_clean
9: call rt_unfetch
 xor eax,eax
 cmp dword ptr [rip+rt_n],0
 setne al
 LEAVE_
.Lrl_off:                  # rcx = name in the head of "HTML Format" -> rax = its number, no more than there is
 mov r8,[rip+rt_in]
 mov r11,[rip+rt_inn]
 xor r9d,r9d
1: xor edx,edx
2: movzx eax,byte ptr [rcx+rdx]
 test eax,eax
 jz 4f
 lea r10,[r8+r9]
 cmp [r10+rdx],al
 jne 3f
 inc edx
 jmp 2b
3: inc r9d
 cmp r9,r11
 jae 8f
 cmp r9d,1000
 jb 1b
8: xor eax,eax
 ret
4: lea r10,[r8+r9]
 add r10,rdx
 xor eax,eax
5: movzx edx,byte ptr [r10]
 inc r10
 sub edx,48
 cmp edx,9
 ja 6f
 lea rax,[rax+rax*4]
 lea rax,[rdx+rax*2]
 cmp rax,r11
 jbe 5b
 mov rax,r11
6: ret
# rt_plain: the text (UTF-16) in rt_in, in the style of the text tool
PROC rt_plain
 call rt_reset
 call rt_fonts
 mov ebx,[rip+tx_font]
 cmp ebx,NFONT
 jb 2f
 xor ebx,ebx
 cmp word ptr [rip+tx_fname],0
 je 2f
 inv rt_find,+tx_fname
 test eax,eax
 cmovns ebx,eax
2: mov [rip+rt_fcode],ebx
 mov dword ptr [rip+rt_ffall],0
 mov dword ptr [rip+rt_fn],1
 imul eax,[rip+textsize],20
 mov [rip+rt_cur+RL_SZ],eax
 call ui_color
 mov eax,[rip+ed_color]
 bswap eax
 shr eax,8
 mov [rip+rt_cur+RL_COL],eax
 mov eax,[rip+tx_bold]
 mov ecx,[rip+tx_italic]
 lea eax,[rax+rcx*2]
 mov ecx,[rip+tx_under]
 lea eax,[rax+rcx*4]
 mov [rip+rt_cur+RL_FL],eax
 mov rsi,[rip+rt_in]
 mov rbx,[rip+rt_inn]
 shr rbx,1
3: dec rbx
 js 9f
 movzx eax,word ptr [rsi]
 add rsi,2
 test eax,eax
 jz 9f
 call rt_put
 jmp 3b
9: LEAVE_
# rt_clean: what cannot be drawn goes, line ends become 10, nothing hangs on at the end
PROC rt_clean
 lea rsi,[rip+rt_text]
 lea rdi,[rip+rt_lk]
 mov r12d,[rip+rt_n]
 xor ebx,ebx
 xor r8d,r8d
1: cmp ebx,r12d
 jae 6f
 movzx eax,word ptr [rsi+rbx*2]
 mov edx,ebx
 inc ebx
 cmp eax,13                # CR LF, or CR alone
 jne 2f
 cmp ebx,r12d
 jae 21f
 cmp word ptr [rsi+rbx*2],10
 je 1b
21: mov eax,10
 jmp 5f
2: cmp eax,32
 jae 3f
 cmp eax,9
 je 5f
 cmp eax,10
 je 5f
 cmp eax,11
 je 21b
 cmp eax,12
 je 21b
 jmp 1b
3: cmp eax,0x7F
 jb 5f
 cmp eax,0xA0
 jb 1b
 je 4f
 cmp eax,0xAD
 je 1b
 cmp eax,0xFEFF
 je 1b
 cmp eax,0xFFFC
 je 1b
 cmp eax,0x2028
 je 21b
 cmp eax,0x2029
 je 21b
 lea ecx,[rax-0x200B]
 cmp ecx,4
 jbe 1b
 lea ecx,[rax-0x202A]
 cmp ecx,4
 jbe 1b
 lea ecx,[rax-0xDC00]      # the second half of a character beyond 16 bits
 cmp ecx,0x3FF
 jbe 1b
 lea ecx,[rax-0xD800]
 cmp ecx,0x3FF
 ja 5f
 mov eax,0x25A1
 jmp 5f
4: mov eax,32
5: mov [rsi+r8*2],ax
 mov ax,[rdi+rdx*2]
 mov [rdi+r8*2],ax
 inc r8d
 jmp 1b
6: test r8d,r8d
 jz 7f
 movzx eax,word ptr [rsi+r8*2-2]
 cmp eax,32
 ja 7f
 dec r8d
 jmp 6b
7: mov [rip+rt_n],r8d
 LEAVE_

# ---- the fonts ------------------------------------------------------------------------------
# rt_slotof: ecx = number of a font, edx = 1 bold, r8d = character -> eax = the slot it can be written
#  with, or -1 when the font has not got it
PROC rt_slotof,16
 LOC _g,0
 LOC _c,8
 mov r12d,ecx
 mov r13d,edx
 mov [rbp+_c],r8d
 xor ebx,ebx
1: cmp ebx,[rip+rt_sn]
 jae 4f
 lea rcx,[rip+rt_scode]
 cmp [rcx+rbx*4],r12d
 jne 3f
 lea rcx,[rip+rt_sbold]
 cmp [rcx+rbx*4],r13d
 jne 3f
 mov eax,ebx
 shl eax,13
 lea rsi,[rip+rt_seen]
 add rsi,rax
 lea rdi,[rip+rt_miss]
 add rdi,rax
 mov eax,[rbp+_c]
 bt [rsi],eax
 jc 8f
 bt [rdi],eax
 jc 7f
 lea rcx,[rip+rt_scnt]
 cmp dword ptr [rcx+rbx*4],RT_UNIQ
 jb 5f
3: inc ebx
 jmp 1b
4: cmp ebx,RT_SLOTS        # a new one
 jae 7f
 mov eax,r12d
 call rt_fname
 inv mkfont,rax,64,400
 mov r14,rax
 inv CreateCompatibleDC,0
 mov r15,rax
 inv SelectObject,r15,r14
 lea rcx,[rip+rt_sho]
 mov [rcx+rbx*8],rax
 lea rcx,[rip+rt_shf]
 mov [rcx+rbx*8],r14
 lea rcx,[rip+rt_sdc]
 mov [rcx+rbx*8],r15
 lea rcx,[rip+rt_scode]
 mov [rcx+rbx*4],r12d
 lea rcx,[rip+rt_sbold]
 mov [rcx+rbx*4],r13d
 lea rcx,[rip+rt_scnt]
 mov dword ptr [rcx+rbx*4],0
 mov eax,ebx
 shl eax,13
 lea rsi,[rip+rt_seen]
 add rsi,rax
 lea rdi,[rip+rt_miss]
 add rdi,rax
 mov r8,rdi
 xor eax,eax
 mov ecx,1024
 rep stosq
 mov rdi,rsi
 mov ecx,1024
 rep stosq
 mov rdi,r8
 inc dword ptr [rip+rt_sn]
5: lea rcx,[rip+rt_sdc]
 mov rcx,[rcx+rbx*8]
 mov dword ptr [rbp+_g],0
 inv GetGlyphIndicesW,rcx,_c,1,_g,1
 cmp word ptr [rbp+_g],0xFFFF
 je 6f
 mov eax,[rbp+_c]
 bts [rsi],eax
 lea rcx,[rip+rt_scnt]
 mov edx,[rcx+rbx*4]
 inc dword ptr [rcx+rbx*4]
 imul ecx,ebx,RT_UNIQ*2
 lea r8,[rip+rt_suq]
 add r8,rcx
 mov [r8+rdx*2],ax
 jmp 8f
6: mov eax,[rbp+_c]
 bts [rdi],eax
7: mov eax,-1
 LEAVE_
8: mov eax,ebx
 LEAVE_
# rt_assign: every character gets the font it is written with (rt_sl)
PROC rt_assign
 mov dword ptr [rip+rt_sn],0
 xor ebx,ebx               # a font that may not be embedded: its help
1: cmp ebx,[rip+rt_fn]
 jae 3f
 lea rcx,[rip+rt_fcode]
 mov eax,[rcx+rbx*4]
 cmp eax,NFONT
 jb 2f
 call rt_fname
 inv fl_ok,rax
 test eax,eax
 jnz 2f
 lea rcx,[rip+rt_ffall]
 mov eax,[rcx+rbx*4]
 lea rcx,[rip+rt_fcode]
 mov [rcx+rbx*4],eax
2: inc ebx
 jmp 1b
3: STR rcx,"Segoe UI Symbol"
 call u8w
 inv rt_find,rax
 mov [rip+rt_sfall],eax
 xor ebx,ebx
4: cmp ebx,[rip+rt_n]
 jae 8f
 lea rcx,[rip+rt_text]
 movzx esi,word ptr [rcx+rbx*2]
 xor eax,eax
 cmp esi,32
 jb 7f
 lea rcx,[rip+rt_lk]
 movzx eax,word ptr [rcx+rbx*2]
 shl eax,4
 lea rcx,[rip+rt_looks]
 mov edi,[rcx+rax+RL_FL]
 and edi,RL_B
 mov r12d,[rcx+rax+RL_FACE]
 lea rcx,[rip+rt_fcode]
 mov ecx,[rcx+r12*4]
 inv rt_slotof,rcx,rdi,rsi
 test eax,eax
 jns 7f
 lea rcx,[rip+rt_ffall]
 mov ecx,[rcx+r12*4]
 inv rt_slotof,rcx,rdi,rsi
 test eax,eax
 jns 7f
 inv rt_slotof,0,rdi,rsi
 test eax,eax
 jns 7f
 mov ecx,[rip+rt_sfall]
 test ecx,ecx
 js 5f
 inv rt_slotof,rcx,rdi,rsi
 test eax,eax
 jns 7f
5: lea rcx,[rip+rt_text]   # nobody has it: a square, else a question mark
 mov eax,0x25A1
 cmp esi,eax
 mov edx,'?'
 cmove eax,edx
 cmp esi,'?'
 je 6f
 mov [rcx+rbx*2],ax
 jmp 4b
6: xor eax,eax
7: lea rcx,[rip+rt_sl]
 mov [rcx+rbx],al
 inc ebx
 jmp 4b
8: xor ebx,ebx
9: cmp ebx,[rip+rt_sn]
 jae 10f
 lea rcx,[rip+rt_sdc]
 mov r12,[rcx+rbx*8]
 lea rdx,[rip+rt_sho]
 inv SelectObject,r12,[rdx+rbx*8]
 inv DeleteDC,r12
 lea rcx,[rip+rt_shf]
 inv DeleteObject,[rcx+rbx*8]
 inc ebx
 jmp 9b
10: LEAVE_

# ---- lines ---------------------------------------------------------------------------------
# rt_szof: ecx = character -> xmm0 = its size in DIP, before it is raised or lowered; eax = its flags,
#  rdx = its look
rt_szof:
 lea rdx,[rip+rt_lk]
 movzx eax,word ptr [rdx+rcx*2]
 shl eax,4
 lea rdx,[rip+rt_looks]
 add rdx,rax
 cvtsi2sd xmm0,dword ptr [rdx+RL_SZ]
 divsd xmm0,[rip+c_rt15t]
 mov eax,[rdx+RL_FL]
 ret
# rt_cw: ecx = character -> xmm0 = its width in DIP. Keeps ecx
rt_cw:
 call rt_szof
 test eax,RL_SUP|RL_SUB
 jz 1f
 mulsd xmm0,[rip+c_rt06]
1: lea rdx,[rip+rt_sl]
 movzx eax,byte ptr [rdx+rcx]
 lea rdx,[rip+rt_srec]
 mov r8,[rdx+rax*8]
 lea rdx,[rip+rt_text]
 movzx eax,word ptr [rdx+rcx*2]
 mov rdx,[r8+SL_MAP]
 movzx eax,word ptr [rdx+rax*2]
 mov rdx,[r8+SL_W]
 mulsd xmm0,[rdx+rax*8]
 divsd xmm0,[rip+c1000]
 ret
# rt_wide: eax = character -> ZF clear when lines may break beside it (Chinese, Japanese)
rt_wide:
 lea edx,[rax-0x2E80]
 cmp edx,0x7180            # to 0x9FFF
 jb 1f
 lea edx,[rax-0xFF00]
 cmp edx,0x60
 jb 1f
 xor edx,edx
 ret
1: or edx,1
 ret
# rt_line: ecx = the first character of a line: how far it goes in rt_av -> rt_le, rt_lx, rt_lw, rt_lh
PROC rt_line
 mov r12d,ecx
 mov ebx,ecx
 xorpd xmm6,xmm6           # width so far, and up to the last that is no blank
 xorpd xmm7,xmm7
 mov r13d,-1               # where it may break
 mov r14d,ebx              # behind the last that is no blank
 mov r15d,ebx              # the same, at the break
 movapd xmm8,xmm6
 lea rsi,[rip+rt_text]
1: mov r8d,ebx
 cmp ebx,[rip+rt_n]
 jae 7f
 movzx edi,word ptr [rsi+rbx*2]
 cmp edi,10
 je 6f
 cmp edi,9
 jne 2f
 movapd xmm0,xmm6          # the next stop
 divsd xmm0,[rip+c_rttab]
 cvttsd2si eax,xmm0
 inc eax
 cvtsi2sd xmm0,eax
 mulsd xmm0,[rip+c_rttab]
 subsd xmm0,xmm6
 jmp 3f
2: mov ecx,ebx
 call rt_cw
3: addsd xmm6,xmm0
 inc ebx
 cmp edi,32
 jbe 4f
 ucomisd xmm6,[rip+rt_av]
 ja 5f
 mov r14d,ebx
 movapd xmm7,xmm6
 cmp edi,'-'
 je 4f
 cmp ebx,[rip+rt_n]
 jae 1b
 movzx eax,word ptr [rsi+rbx*2] # the next one
 lea rcx,[rip+rt_nob]      # signs that do not begin a line
31: movzx edx,word ptr [rcx]
 add rcx,2
 test edx,edx
 jz 32f
 cmp edx,eax
 je 1b
 jmp 31b
32: call rt_wide
 jnz 4f
 mov eax,edi
 cmp edi,0x300C            # nor those that do not end one
 je 1b
 cmp edi,0x300E
 je 1b
 cmp edi,0xFF08
 je 1b
 call rt_wide
 jz 1b
4: mov r13d,ebx
 mov r15d,r14d
 movapd xmm8,xmm7
 jmp 1b
5: lea eax,[r12+1]         # too long
 test r13d,r13d
 js 52f
 cmp r15d,r12d             # (only blanks before the break)
 je 52f
 mov r8d,r13d
 mov r14d,r15d
 movapd xmm7,xmm8
 jmp 7f
52: cmp ebx,eax            # one at least
 jbe 53f
 dec ebx
 mov r8d,ebx
 jmp 7f
53: mov r14d,ebx
 movapd xmm7,xmm6
 mov r8d,ebx
 jmp 7f
6: lea r8d,[rbx+1]
7: mov [rip+rt_le],r14d
 mov [rip+rt_lx],r8d
 movsd [rip+rt_lw],xmm7
 xorpd xmm6,xmm6           # the largest of its characters
 mov ebx,r12d
8: mov ecx,ebx
 cmp ecx,[rip+rt_n]
 jb 81f
 mov ecx,[rip+rt_n]
 dec ecx
81: call rt_szof
 maxsd xmm6,xmm0
 inc ebx
 cmp ebx,r14d
 jb 8b
 movsd [rip+rt_lh],xmm6
 LEAVE_
 .p2align 1
rt_nob: .short 0x2C,0x2E,0x21,0x3F,0x29,0x5D,0x7D,0x3A,0x3B,0x25,0x3001,0x3002,0xFF0C,0xFF0E,0xFF01,0xFF1F,0xFF09,0xFF1A,0xFF1B,0x300D,0x300F,0x3011,0x3009,0x300B,0x201D,0x2019,0x30FC,0

# ---- to the page ---------------------------------------------------------------------------
# rt_write_g (from do_edit): rt_text on the page analysed, at rt_u, rt_v
PROC rt_write_g,96
 LOC _ln,0
 LOC _top,8
 LOC _ph,16
 LOC _pw,24
 LOC _sum,32
 LOC _base,40
 LOC _x,48
 LOC _col,56
 LOC _fake,64
 LOC _rul,72
 LOC _nr,80
 LOC _u0,88
 call tx_begin
 lea rdi,[rip+chfont]
 xor eax,eax
 mov ecx,4096
 rep stosq
 lea rcx,[rip+rt_ents]
 mov [rcx],eax
 xor ebx,ebx
.Lrw_font:
 cmp ebx,[rip+rt_sn]
 jae .Lrw_fonts
 lea rcx,[rip+rt_scnt]
 mov r12d,[rcx+rbx*4]
 mov ecx,SL_SIZE
 call aalloc
 mov rsi,rax
 lea rcx,[rip+rt_srec]
 mov [rcx+rbx*8],rsi
 test r12d,r12d            # (asked, but it had nothing)
 jz .Lrw_fnext
 lea rcx,[rip+rt_scode]
 mov eax,[rcx+rbx*4]
 mov r13d,eax
 cmp eax,NFONT
 jb 1f
 call rt_fname
 inv lstrcpynW,+tx_fname,rax,32
 mov r13d,NFONT
1: imul edx,ebx,RT_UNIQ*2
 lea rcx,[rip+rt_suq]
 add rcx,rdx
 lea rax,[rip+rt_sbold]
 mov r8d,[rax+rbx*4]
 inv fb_build,rcx,r12,r8,r13
 mov eax,[rip+fb_num]
 mov [rsi+SL_NUM],eax
 mov eax,[rip+fb_face]
 mov [rsi+SL_FACE],eax
 mov eax,[rip+fb_fake]
 mov [rsi+SL_FAKE],eax
 mov eax,[rip+fb_bold]
 mov [rsi+SL_BOLD],eax
 mov eax,[rip+fb_n]
 mov [rsi+SL_CNT],eax
 mov r12d,eax
 mov rax,[rip+fb_ttf]
 mov [rsi+SL_TTF],rax
 mov rax,[rip+fb_ttflen]
 mov [rsi+SL_LEN],rax
 movups xmm0,[rip+fb_name]
 movups [rsi+SL_NAME],xmm0
 movups xmm0,[rip+fb_name+16]
 movups [rsi+SL_NAME+16],xmm0
 .irp o,0,16,32,48
 movups xmm0,[rip+tx_fname+\o]
 movups [rsi+SL_FNAME+\o],xmm0
 .endr
 lea ecx,[r12*8]
 call aalloc
 mov [rsi+SL_W],rax
 mov r8,rsi
 mov rdi,rax
 lea rsi,[rip+fb_w]
 mov ecx,r12d
 rep movsq
 mov rsi,r8
 lea ecx,[r12*2]
 call aalloc
 mov [rsi+SL_UNI],rax
 mov r8,rsi
 mov rdi,rax
 lea rsi,[rip+fb_uni]
 mov ecx,r12d
 rep movsw
 mov rsi,r8
 mov ecx,0x20000
 call aalloc
 mov [rsi+SL_MAP],rax
 lea rcx,[rip+fb_uni]
2: dec r12d
 jle 3f
 movzx edx,word ptr [rcx+r12*2]
 test edx,edx
 jz 2b
 mov [rax+rdx*2],r12w
 jmp 2b
3: lea rdi,[rip+rt_ents]   # its entry in /Resources
4: cmp byte ptr [rdi],0
 je 5f
 inc rdi
 jmp 4b
5: mov byte ptr [rdi],32
 inc rdi
 lea rcx,[rip+fb_entry]
6: mov al,[rcx]
 mov [rdi],al
 inc rcx
 inc rdi
 test al,al
 jnz 6b
.Lrw_fnext:
 inc ebx
 jmp .Lrw_font
.Lrw_fonts:
 # how wide it is by itself
 mov eax,[rip+rt_pg]
 mov rcx,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rcx+rax*4]
 movsd [rbp+_pw],xmm0
 mov rcx,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rcx+rax*4]
 movsd [rbp+_ph],xmm0
 movsd xmm0,[rip+c_rthuge]
 movsd [rip+rt_av],xmm0
 xorpd xmm0,xmm0
 movsd [rbp+_sum],xmm0
 xor ebx,ebx
1: inv rt_line,rbx
 movsd xmm0,[rbp+_sum]
 maxsd xmm0,[rip+rt_lw]
 movsd [rbp+_sum],xmm0
 mov ebx,[rip+rt_lx]
 cmp ebx,[rip+rt_n]
 jb 1b
 movsd xmm1,[rbp+_pw]      # the room to the right; too little: further to the left
 subsd xmm1,[rip+c_rtmar]
 movapd xmm2,xmm1
 subsd xmm2,[rip+rt_u]
 movsd xmm3,[rbp+_pw]
 mulsd xmm3,[rip+c_rtcol]
 minsd xmm3,xmm0
 ucomisd xmm2,xmm3
 jae 2f
 movapd xmm2,xmm3
 subsd xmm1,xmm3
 movsd [rip+rt_u],xmm1
2: addsd xmm2,[rip+c_rteps]
 movsd [rip+rt_av],xmm2
 xorpd xmm0,xmm0           # how high
 movsd [rbp+_sum],xmm0
 mov dword ptr [rip+rt_lines],0
 xor ebx,ebx
3: inv rt_line,rbx
 movsd xmm0,[rip+rt_lh]
 cmp dword ptr [rip+rt_lines],0
 jne 4f
 movapd xmm1,xmm0          # the pointer is in the middle of the first line
 mulsd xmm1,[rip+c_rttop]
 movsd xmm2,[rip+rt_v]
 cmp dword ptr [rip+rt_stack],0
 jne 31f
 subsd xmm2,xmm1
31: movsd [rbp+_top],xmm2
4: mulsd xmm0,[rip+clead]
 addsd xmm0,[rbp+_sum]
 movsd [rbp+_sum],xmm0
 inc dword ptr [rip+rt_lines]
 mov ebx,[rip+rt_lx]
 cmp ebx,[rip+rt_n]
 jb 3b
 movsd xmm1,[rbp+_ph]      # past the lower edge: further up
 subsd xmm1,[rip+c_rtmar]
 subsd xmm1,xmm0
 movsd xmm2,[rbp+_top]
 minsd xmm2,xmm1
 xorpd xmm1,xmm1
 ucomisd xmm2,xmm1
 jae 5f
 movsd xmm2,[rip+c_rtmar]
 minsd xmm2,[rbp+_top]
 maxsd xmm2,xmm1
5: movsd [rbp+_top],xmm2
 inv ap_begin,+sk_font,+rt_ents,+sk_none
 WS "BT\n"
 mov dword ptr [rbp+_col],-1
 mov dword ptr [rbp+_fake],0
 mov dword ptr [rbp+_nr],0
 imul ecx,[rip+rt_n],96    # lines under and through the text: at most two for each part
 add ecx,64
 call aalloc
 mov [rbp+_rul],rax
 mov eax,[rip+rt_lines]
 mov [rip+rt_cut],eax
 xor ebx,ebx
.Lrw_line:
 mov [rbp+_ln],ebx
 inv rt_line,rbx
 movsd xmm0,[rbp+_top]     # its room on the page
 addsd xmm0,[rip+rt_lh]
 movsd [rbp+_base],xmm0
 movsd xmm1,[rip+rt_lh]
 mulsd xmm1,[rip+c_rttab0]
 addsd xmm1,xmm0
 ucomisd xmm1,[rbp+_ph]
 jbe 1f
 mov eax,[rip+rt_cut]
 cmp eax,[rip+rt_lines]    # (the first one in any case)
 jne .Lrw_done
1: dec dword ptr [rip+rt_cut]
 xorpd xmm0,xmm0
 movsd [rbp+_x],xmm0
.Lrw_part:                 # a part in one look and font
 cmp ebx,[rip+rt_le]
 jae .Lrw_lend
 lea rcx,[rip+rt_text]
 cmp word ptr [rcx+rbx*2],9
 jne 2f
 movsd xmm0,[rbp+_x]
 divsd xmm0,[rip+c_rttab]
 cvttsd2si eax,xmm0
 inc eax
 cvtsi2sd xmm0,eax
 mulsd xmm0,[rip+c_rttab]
 movsd [rbp+_x],xmm0
 inc ebx
 jmp .Lrw_part
2: mov r12d,ebx            # from r12d up to ebx
 lea r8,[rip+rt_lk]
 lea r9,[rip+rt_sl]
 movzx r14d,word ptr [r8+rbx*2]
 movzx r15d,byte ptr [r9+rbx]
3: inc ebx
 cmp ebx,[rip+rt_le]
 jae 4f
 cmp word ptr [rcx+rbx*2],9
 je 4f
 cmp [r8+rbx*2],r14w
 jne 4f
 cmp [r9+rbx],r15b
 je 3b
4: shl r14d,4
 lea rax,[rip+rt_looks]
 add r14,rax
 lea rax,[rip+rt_srec]
 mov r15,[rax+r15*8]
 mov ecx,[r14+RL_COL]
 cmp ecx,[rbp+_col]
 je 5f
 mov [rbp+_col],ecx
 call .Lrw_cref
 call wcolor
 WS "rg "
 mov ecx,[r14+RL_COL]
 call .Lrw_cref
 call wcolor
 WS "RG\n"
5: mov ecx,r12d
 call rt_szof
 movsd xmm6,xmm0           # xmm6 = size, xmm7 = above the line
 xorpd xmm7,xmm7
 test eax,RL_SUP|RL_SUB
 jz 6f
 movsd xmm7,[rip+c_rtup]
 test eax,RL_SUP
 jnz 51f
 movsd xmm7,[rip+c_rtdn]
51: mulsd xmm7,xmm6
 mulsd xmm6,[rip+c_rt06]
6: movsd [rip+rt_lw],xmm6
 movsd xmm0,[rbp+_base]
 subsd xmm0,xmm7
 movsd [rip+rt_lh],xmm0    # (both are free here) the line it stands on
 cmp dword ptr [r15+SL_FAKE],0
 je 7f
 movsd xmm0,xmm6
 mulsd xmm0,[rip+c_rtbold]
 mulsd xmm0,[rip+p2k]
 call wnum
 WS "w 2 Tr "
 mov dword ptr [rbp+_fake],1
 jmp 8f
7: cmp dword ptr [rbp+_fake],0
 je 8f
 WS "0 Tr "
 mov dword ptr [rbp+_fake],0
8: WS "/"
 lea rdx,[r15+SL_NAME]
 call wstr
 WS " "
 movsd xmm0,[rip+rt_lw]
 mulsd xmm0,[rip+p2k]
 call wnum
 WS "Tf\n"
 movsd xmm0,[rip+rt_u]
 addsd xmm0,[rbp+_x]
 movsd xmm1,[rip+rt_lh]
 lea rdx,[rip+p2u]
 call xform
 movsd [rip+ed_pt],xmm0
 movsd [rip+ed_pt+8],xmm1
 mov eax,[rip+tx_italic]
 mov [rbp+_u0],eax
 mov eax,[r14+RL_FL]
 and eax,RL_I
 mov [rip+tx_italic],eax
 call tx_matrix
 mov eax,[rbp+_u0]
 mov [rip+tx_italic],eax
 call wmatrix
 WS "Tm\n<"
 movsd xmm0,[rbp+_x]
 movsd [rip+rt_lh],xmm0    # (now: where the part begins)
 mov edi,r12d
9: mov ecx,edi
 call rt_cw
 addsd xmm0,[rbp+_x]
 movsd [rbp+_x],xmm0
 lea rcx,[rip+rt_text]
 movzx eax,word ptr [rcx+rdi*2]
 mov rcx,[r15+SL_MAP]
 movzx eax,word ptr [rcx+rax*2]
 call whex4
 inc edi
 cmp edi,ebx
 jb 9b
 WS "> Tj\n"
 mov ecx,r12d              # a line under it, or through it: drawn later
 call rt_szof
 movapd xmm4,xmm0
 test eax,RL_U
 jz 10f
 movapd xmm3,xmm4
 mulsd xmm3,[rip+c012]
 addsd xmm3,[rbp+_base]
 call .Lrw_rule
10: test dword ptr [r14+RL_FL],RL_S
 jz .Lrw_part
 movapd xmm3,xmm4
 mulsd xmm3,[rip+c_rtstr]
 movsd xmm0,[rbp+_base]
 subsd xmm0,xmm3
 movapd xmm3,xmm0
 call .Lrw_rule
 jmp .Lrw_part
.Lrw_lend:
 mov ecx,[rbp+_ln]          # (rt_lh was used otherwise)
 inv rt_line,rcx
 movsd xmm0,[rip+rt_lh]
 mulsd xmm0,[rip+clead]
 addsd xmm0,[rbp+_top]
 movsd [rbp+_top],xmm0
 mov ebx,[rip+rt_lx]
 cmp ebx,[rip+rt_n]
 jb .Lrw_line
.Lrw_done:
 movsd xmm0,[rbp+_top]
 movsd [rip+rt_ov],xmm0
 WS "ET\n"
 xor ebx,ebx
 mov rsi,[rbp+_rul]
1: cmp ebx,[rbp+_nr]
 jae 2f
 mov ecx,[rsi+32]
 call .Lrw_cref
 call wcolor
 WS "RG "
 movsd xmm0,[rsi+24]
 mulsd xmm0,[rip+p2k]
 call wnum
 WS "w "
 movsd xmm0,[rsi]
 call .Lrw_pt
 WS "m "
 movsd xmm0,[rsi+8]
 call .Lrw_pt
 WS "l S\n"
 add rsi,48
 inc ebx
 jmp 1b
2: WS "Q\n"
 call st_end
 xor ebx,ebx               # the fonts
3: cmp ebx,[rip+rt_sn]
 jae 5f
 lea rcx,[rip+rt_srec]
 mov rsi,[rcx+rbx*8]
 cmp dword ptr [rsi+SL_NUM],0
 je 4f
 mov eax,[rsi+SL_NUM]
 mov [rip+fb_num],eax
 mov eax,[rsi+SL_FACE]
 mov [rip+fb_face],eax
 mov eax,[rsi+SL_BOLD]
 mov [rip+fb_bold],eax
 mov eax,[rsi+SL_CNT]
 mov [rip+fb_n],eax
 mov rax,[rsi+SL_TTF]
 mov [rip+fb_ttf],rax
 mov rax,[rsi+SL_LEN]
 mov [rip+fb_ttflen],rax
 .irp o,0,16,32,48
 movups xmm0,[rsi+SL_FNAME+\o]
 movups [rip+tx_fname+\o],xmm0
 .endr
 mov r8,rsi
 mov ecx,[r8+SL_CNT]
 mov rsi,[r8+SL_W]
 lea rdi,[rip+fb_w]
 rep movsq
 mov ecx,[r8+SL_CNT]
 mov rsi,[r8+SL_UNI]
 lea rdi,[rip+fb_uni]
 rep movsw
 call fb_write
4: inc ebx
 jmp 3b
5: call tx_end
 mov eax,1
 LEAVE_
.Lrw_cref:                 # ecx = RRGGBB -> COLORREF
 bswap ecx
 shr ecx,8
 ret
.Lrw_rule:                 # xmm3 = its height, xmm4 = size of the text; from rt_lh to _x
 mov eax,[rbp+_nr]
 inc dword ptr [rbp+_nr]
 imul eax,eax,48
 mov rdx,[rbp+_rul]
 add rdx,rax
 movsd xmm0,[rip+rt_lh]
 movsd [rdx],xmm0
 movsd xmm0,[rbp+_x]
 movsd [rdx+8],xmm0
 movsd [rdx+16],xmm3
 movapd xmm0,xmm4
 mulsd xmm0,[rip+c_ul]
 movsd [rdx+24],xmm0
 mov eax,[r14+RL_COL]
 mov [rdx+32],eax
 ret
.Lrw_pt:                   # xmm0 = along, [rsi+16] = its height: the point in user space, written
 sub rsp,40
 addsd xmm0,[rip+rt_u]
 movsd xmm1,[rsi+16]
 lea rdx,[rip+p2u]
 call xform
 movsd [rsp+32],xmm1
 call wnum
 movsd xmm0,[rsp+32]
 call wnum
 add rsp,40
 ret

# ---- the commands --------------------------------------------------------------------------
# rt_paper: rt_bg = the colour of the page at rt_u, rt_v; looks that would not be seen on it change
PROC rt_paper
 mov dword ptr [rip+shot_dpi],72
 inv pg_pixels,"dword ptr [rip+rt_pg]"
 test rax,rax
 jz 9f
 mov r12,rax
 mov ebx,[rip+rt_pg]
 mov rax,[rip+pgw]
 cvtss2sd xmm1,dword ptr [rax+rbx*4]
 movsd xmm0,[rip+rt_u]
 divsd xmm0,xmm1
 cvtsi2sd xmm1,dword ptr [rip+mk_pw]
 mulsd xmm0,xmm1
 cvtsd2si eax,xmm0
 call .Lrr_x
 mov esi,eax
 mov rax,[rip+pgh]
 cvtss2sd xmm1,dword ptr [rax+rbx*4]
 movsd xmm0,[rip+rt_v]
 divsd xmm0,xmm1
 cvtsi2sd xmm1,dword ptr [rip+mk_ph]
 mulsd xmm0,xmm1
 cvtsd2si eax,xmm0
 call .Lrr_y
 imul eax,[rip+mk_pw]
 add eax,esi
 lea eax,[rax+rax*2]
 movzx ecx,byte ptr [r12+rax]
 movzx edx,byte ptr [r12+rax+1]
 movzx r8d,byte ptr [r12+rax+2]
 shl edx,8
 shl r8d,16
 or ecx,edx
 or ecx,r8d
 mov [rip+rt_bg],ecx
 inv vfree,r12
 mov ecx,[rip+rt_bg]
 call .Lrp_lum
 mov edi,eax
 xor ebx,ebx
1: cmp ebx,[rip+rt_ln]
 jae 9f
 mov eax,ebx
 shl eax,4
 lea rsi,[rip+rt_looks]
 add rsi,rax
 mov ecx,[rsi+RL_COL]
 call .Lrp_lum
 sub eax,edi
 cdq
 xor eax,edx
 sub eax,edx
 cmp eax,40000             # of 255000
 jae 2f
 mov ecx,[rsi+RL_COL]      # another hue is seen all the same
 xor ecx,[rip+rt_bg]
 and ecx,0xC0C0C0
 jnz 2f
 xor eax,eax
 mov ecx,0xFFFFFF
 cmp edi,128000
 cmovb eax,ecx
 mov [rsi+RL_COL],eax
2: inc ebx
 jmp 1b
9: LEAVE_
.Lrp_lum:                  # ecx = RRGGBB -> eax = how bright, 0 to 255000
 movzx eax,cl
 imul eax,eax,114
 movzx edx,ch
 imul edx,edx,587
 add eax,edx
 shr ecx,16
 movzx ecx,cl
 imul ecx,ecx,299
 add eax,ecx
 ret
# rt_has: -> eax = 1 when the clipboard has text
rt_has:
 sub rsp,40
 inv IsClipboardFormatAvailable,13
 test eax,eax
 setnz al
 movzx eax,al
 add rsp,40
 ret
# rt_paste: ecx = 1 the looks are kept: the text of the clipboard at the pointer. eax = 1 when there was some
PROC rt_paste
 mov r12d,ecx
 call rt_has
 test eax,eax
 jz 9f
 cmp dword ptr [rip+npages],0
 je 8f
 mov eax,[rip+mg_on]       # the list to merge, the overview: no page to write on is seen
 or eax,[rip+ov_on]
 jnz 8f
 mov dword ptr [rip+rt_stack],0
 mov r13d,-1
 call GetClipboardSequenceNumber
 cmp eax,[rip+rt_oseq]
 jne 3f
 mov rax,[rip+docbuf]
 cmp rax,[rip+rt_obuf]
 jne 3f
 mov eax,dword ptr [rip+doclen]
 cmp eax,[rip+rt_ogen]
 jne 3f
 mov eax,[rip+curx]
 cmp eax,[rip+rt_ox]
 jne 3f
 mov eax,[rip+cury]
 cmp eax,[rip+rt_oy]
 jne 3f
 cmp r12d,[rip+rt_okind]   # the same text again: below. The other way: instead of it
 je 1f
 call undo
 jmp 3f
1: mov dword ptr [rip+rt_stack],1
 mov eax,[rip+rt_opg]
 mov [rip+rt_pg],eax
 mov rax,[rip+rt_ov]
 mov [rip+rt_v],rax
 jmp 7f                    # (rt_u is still what it was)
3: inv pick_page,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 test eax,eax
 js 4f
 mov [rip+rt_pg],eax
 mov rax,[rip+pk_u]
 mov [rip+rt_u],rax
 mov rax,[rip+pk_v]
 mov [rip+rt_v],rax
 jmp 7f
4: mov ebx,[rip+curpage]   # not on a page: in the upper part of what is seen of this one
 mov [rip+rt_pg],ebx
 mov ecx,[rip+viewx]
 mov eax,[rip+clienth]
 sub eax,[rip+barh]
 shr eax,2
 mov edx,eax
 add edx,[rip+barh]
 call page_uv
 mov rax,[rip+pgw]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 mulsd xmm0,[rip+c_rt01]
 movsd [rip+rt_u],xmm0
 mov rax,[rip+pgh]
 cvtss2sd xmm0,dword ptr [rax+rbx*4]
 movapd xmm1,xmm0
 mulsd xmm0,[rip+c_rt01]
 mulsd xmm1,[rip+c099]
 movsd xmm2,[rip+pk_v]
 maxsd xmm2,xmm0
 minsd xmm2,xmm1
 movsd [rip+rt_v],xmm2
7: inv rt_go,r12
 LEAVE_
8: mov eax,1
9: LEAVE_
# rt_go: ecx = 1 the looks are kept: the text at rt_u, rt_v on page rt_pg. eax = 0 when there is no text
PROC rt_go
 mov r12d,ecx
 inv rt_load,r12
 mov r13d,eax
 test eax,eax
 jz 9f
 inv need_page,"dword ptr [rip+rt_pg]"
 test eax,eax
 jz 8f
 cmp r13d,2
 jne 1f
 call rt_paper
1: call rt_assign
 .irp o,0,16,32,48         # (the fonts are asked for by the name the text tool has)
 movups xmm0,[rip+tx_fname+\o]
 movups [rip+rt_fnsave+\o],xmm0
 .endr
 mov esi,[rip+tx_italic]
 lea rax,[rip+rt_write_g]
 call do_edit
 mov ebx,eax
 mov [rip+tx_italic],esi
 .irp o,0,16,32,48
 movups xmm0,[rip+rt_fnsave+\o]
 movups [rip+tx_fname+\o],xmm0
 .endr
 test ebx,ebx
 jz 8f
 mov eax,[rip+curx]
 mov [rip+rt_ox],eax
 mov eax,[rip+cury]
 mov [rip+rt_oy],eax
 mov [rip+rt_okind],r12d
 mov rax,[rip+docbuf]
 mov [rip+rt_obuf],rax
 mov eax,dword ptr [rip+doclen]
 mov [rip+rt_ogen],eax
 mov eax,[rip+rt_pg]
 mov [rip+rt_opg],eax
 call GetClipboardSequenceNumber
 mov [rip+rt_oseq],eax
 inc dword ptr [rip+rt_done]
 mov edx,[rip+rt_cut]
 test edx,edx
 jz 2f
 STR rcx,"붙여넣었습니다. 쪽에 들어가지 않는 %u줄은 빠졌습니다."
 jmp 7f
2: STR rcx,"서식을 유지하여 붙여넣었습니다  ·  텍스트만: Ctrl+Shift+V"
 cmp r13d,2
 je 7f
 STR rcx,"클립보드에 서식이 없어 텍스트만 붙여넣었습니다"
 test r12d,r12d
 jnz 7f
 STR rcx,"텍스트만 붙여넣었습니다  ·  서식 유지: Ctrl+Alt+V"
7: inv toast,rcx,rdx,0
8: mov eax,1
9: LEAVE_
# rt_boxkey: ecx = 1 the looks are kept (Ctrl+V in the text box): eax = 1 when they are and the box is new
#  and empty: the text is on the page then, in the place of the box
PROC rt_boxkey
 test ecx,ecx
 jz 9f
 cmp dword ptr [rip+ed_new],0
 je 9f
 inv GetWindowTextLengthW,[rip+h_edit]
 test eax,eax
 jnz 9f
 call rt_formats
 inv IsClipboardFormatAvailable,13
 test eax,eax
 jz 9f
 inv IsClipboardFormatAvailable,"dword ptr [rip+rt_cfr]"
 mov ebx,eax
 inv IsClipboardFormatAvailable,"dword ptr [rip+rt_cfh]"
 or ebx,eax
 jz 9f
 mov eax,[rip+an_page]
 test eax,eax
 js 9f
 mov [rip+rt_pg],eax
 movsd xmm0,[rip+ed_pt]
 movsd xmm1,[rip+ed_pt+8]
 call u2p
 movsd [rip+rt_u],xmm0
 movsd [rip+rt_v],xmm1
 inv edit_end,0
 mov dword ptr [rip+rt_stack],0
 inv rt_go,1
 mov eax,1
 LEAVE_
9: xor eax,eax
 LEAVE_
# rt_cmd: ecx = 130 copy with the looks, 131 the text alone, 132 and 133 the same for a paste,
#  134 what Ctrl+C and Ctrl+V do, 135 the picture of the clipboard
PROC rt_cmd
 mov ebx,ecx
 lea eax,[rbx-130]
 cmp eax,1
 ja 2f
 xor eax,1
 mov [rip+rt_want],eax
 call pk_copyw
 LEAVE_
2: lea ecx,[rbx-132]
 cmp ecx,1
 ja 3f
 xor ecx,1
 call rt_paste
 test eax,eax
 jnz 9f
 call pk_paste             # no text: what there is
 LEAVE_
3: cmp ebx,135
 jne 4f
 cmp dword ptr [rip+npages],0
 je 9f
 call shot_paste
 LEAVE_
4: call rt_ktoggle
9: LEAVE_
# rt_menu: rcx = menu, edx = 1 when text is chosen: what can be done with the looks, as a menu in it
PROC rt_menu
 mov r12,rcx
 mov r13d,edx
 xor r13d,1                # MF_GRAYED
 inv CreatePopupMenu
 mov rbx,rax
 MITEM 130,"서식 유지하여 복사(&C)\tCtrl+Alt+C",r13
 MITEM 131,"텍스트만 복사(&T)",r13
 MSEP
 call rt_has
 mov r13d,eax
 xor r13d,1
 MITEM 132,"서식 유지하여 붙여넣기(&V)\tCtrl+Alt+V",r13
 MITEM 133,"텍스트만 붙여넣기(&X)\tCtrl+Shift+V",r13
 inv IsClipboardFormatAvailable,2
 test eax,eax
 setz al
 movzx r13d,al
 MITEM 135,"그림으로 붙여넣기(&P)",r13
 MSEP
 mov r13d,[rip+rt_keep]
 shl r13d,3                # MF_CHECKED
 MITEM 134,"Ctrl+C / V로 서식도 함께(&K)",r13
 STR rcx,"복사·붙여넣기 서식(&K)"
 call u8w
 inv AppendMenuW,r12,0x10,rbx,rax
 LEAVE_
# rt_kload: the setting; rt_ktoggle: the other way
PROC rt_kload
 STR rdx,"KeepLook"
 inv reg_getd,+k_app,rdx,1
 and eax,1
 mov [rip+rt_keep],eax
 LEAVE_
PROC rt_ktoggle
 xor dword ptr [rip+rt_keep],1
 STR rdx,"KeepLook"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+rt_keep]"
 call redraw               # (the panes learn it while drawing)
 STR rcx,"Ctrl+C와 Ctrl+V가 서식을 유지합니다"
 cmp dword ptr [rip+rt_keep],0
 jne 1f
 STR rcx,"Ctrl+C와 Ctrl+V가 텍스트만 다룹니다"
1: inv toast,rcx,0,0
 LEAVE_
