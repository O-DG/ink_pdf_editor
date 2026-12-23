# ============================================================================
#  table.s - the tables of a page, for export.s. The page is drawn without its text; where the
#  colour changes along a straight line there is a rule or the edge of a filled cell (tb_edges).
#  Lines that touch belong together (tb_join*), their places make a grid (tb_grid), and squares
#  of it with nothing between them are one cell. Where only lines across are drawn, the gaps in
#  the text tell the columns. Places are pixels of the drawing (150 an inch) until a table is
#  written down; then twips, as everything in export.s.
#  A table stands among the runs of its page as one more run, with XF_TAB; runs in its cells
#  carry the number of their cell (XR_CELL).
# ============================================================================
.set SG_P0,0               # a line: its place (first and last edge), from, to, parent
.set SG_P1,4
.set SG_A,8
.set SG_B,12
.set SG_UP,16
.set SG_N,20               # (root) how many lines across, down
.set SG_M,24
.set SG_OFF,28             # not to be used
.set SGMAX,2048
.set TBX,64                # columns, rows at most
.set TBY,200
.set TB_L,0
.set TB_T,4
.set TB_R,8
.set TB_B,12
.set TB_NX,16
.set TB_NY,20
.set TB_X,24               # places of the columns' edges in eb_tv: NX+1 of them, of the rows': NY+1
.set TB_Y,28
.set TB_C0,32
.set TB_CN,36
.set TB_COL,40
.set TC_L,0
.set TC_T,4
.set TC_R,8
.set TC_B,12
.set TC_ROW,16
.set TC_COL,20
.set TC_RS,24
.set TC_CS,28
.set TC_BD,32              # lines around it: 1 left, 2 top, 4 right, 8 bottom
.set TC_FILL,36            # RRGGBB, -1 none
.set TC_VA,40              # text at the top, in the middle, at the bottom
.set TC_TXT,44             # runs in it
.section .rdata,"dr"
 .p2align 4
tb_rgb: .long 0xFFFFFF,0,0,0
.data
 .p2align 2
tb_vis: .long 0            # the text is on the drawing
tb_full: .long 0
tb_nh: .long 0
tb_nv: .long 0
tb_root: .long 0
.bss
 .p2align 4
tb_sg: .skip SGMAX*2*32    # lines across, then lines down
tb_x: .skip (TBX+4)*4
tb_xf: .skip (TBX+4)*4     # not a line: found by the text
tb_y: .skip (TBY+4)*4
tb_yf: .skip (TBY+4)*4
tb_nx: .skip 4             # edges
tb_ny: .skip 4
tb_xm: .skip (TBX+4)*4
tb_ym: .skip (TBY+4)*4
tb_gx: .skip (TBX+4)*4     # gaps found by tb_gaps
tb_cov: .skip 32768
tb_lab: .skip TBX*TBY*4
tb_bb: .skip TBX*TBY*16
tb_box: .skip 16           # what is looked at
.text
# tb_edges: ecx = 0 lines across, 1 lines down
PROC tb_edges,64
 LOC _si,0
 LOC _sj,8
 LOC _ni,16
 LOC _nj,20
 LOC _gap,24
 LOC _min,28
 LOC _hits,32
 LOC _kd,36
 mov [rbp+_kd],ecx
 mov eax,[rip+mk_pw]
 lea r8,[rax+rax*2]
 lea edx,[rax-1]
 mov eax,[rip+mk_ph]
 mov dword ptr [rbp+_min],24
 test ecx,ecx
 jnz 1f
 mov [rbp+_si],r8
 mov qword ptr [rbp+_sj],3
 mov [rbp+_ni],eax
 mov [rbp+_nj],edx
 jmp 2f
1: mov qword ptr [rbp+_si],3
 mov [rbp+_sj],r8
 mov [rbp+_ni],edx
 mov [rbp+_nj],eax
 mov dword ptr [rbp+_min],14
2: mov dword ptr [rbp+_gap],8
 cmp dword ptr [rip+tb_vis],0
 je 3f
 mov dword ptr [rbp+_gap],1
 mov dword ptr [rbp+_min],50
3: movdqa xmm4,[rip+tb_rgb]
 mov ebx,1
4: cmp ebx,[rbp+_ni]
 jae 99f
 mov eax,ebx
 imul rax,[rbp+_si]
 add rax,[rip+ex_px]
 mov r12,rax               # here, and the line before it
 mov r13,rax
 sub r13,[rbp+_si]
 mov r14,[rbp+_sj]
 xor esi,esi
 mov edi,-1                # start of the stretch
5: cmp esi,[rbp+_nj]
 jae 8f
 movd xmm0,dword ptr [r12]
 movd xmm1,dword ptr [r13]
 pand xmm0,xmm4
 pand xmm1,xmm4
 psadbw xmm0,xmm1
 movd eax,xmm0
 cmp eax,36
 jb 7f
 cmp edi,0
 jl 6f
 mov eax,esi
 sub eax,r15d
 dec eax
 cmp eax,[rbp+_gap]
 jle 61f
 call .Ltb_close
6: mov edi,esi
 mov dword ptr [rbp+_hits],0
61: mov r15d,esi            # its end so far
 inc dword ptr [rbp+_hits]
7: add r12,r14
 add r13,r14
 inc esi
 jmp 5b
8: cmp edi,0
 jl 81f
 call .Ltb_close
81: inc ebx
 cmp dword ptr [rip+tb_full],0
 je 4b
99: LEAVE_
.Ltb_close:
 sub rsp,40
 mov eax,r15d
 sub eax,edi
 inc eax
 cmp eax,[rbp+_min]
 jl 1f
 mov ecx,[rbp+_hits]
 add ecx,ecx
 cmp ecx,eax
 jl 1f
 inv tb_addseg,"dword ptr [rbp+_kd]",rbx,rdi,r15
 movdqa xmm4,[rip+tb_rgb]
1: add rsp,40
 ret
# tb_addseg: ecx = kind, edx = place, r8d, r9d = from, to: a new line, or more of one that is there
PROC tb_addseg
 lea rsi,[rip+tb_sg]
 lea rdi,[rip+tb_nh]
 test ecx,ecx
 jz 1f
 add rsi,SGMAX*32
 lea rdi,[rip+tb_nv]
1: mov ebx,[rdi]
 mov eax,ebx
 shl rax,5
 lea r10,[rsi+rax]
2: dec ebx
 js 5f
 sub r10,32
 mov eax,edx
 sub eax,[r10+SG_P1]
 cmp eax,5
 jg 2b
 mov eax,edx
 sub eax,[r10+SG_P0]
 cmp eax,10
 jg 2b
 lea eax,[r8-10]
 cmp eax,[r10+SG_B]
 jg 2b
 lea eax,[r9+10]
 cmp eax,[r10+SG_A]
 jl 2b
 mov [r10+SG_P1],edx
 cmp r8d,[r10+SG_A]
 jge 3f
 mov [r10+SG_A],r8d
3: cmp r9d,[r10+SG_B]
 jle 9f
 mov [r10+SG_B],r9d
 LEAVE_
5: mov eax,[rdi]
 cmp eax,SGMAX
 jb 6f
 mov dword ptr [rip+tb_full],1
 LEAVE_
6: inc dword ptr [rdi]
 shl rax,5
 add rsi,rax
 mov [rsi+SG_P0],edx
 mov [rsi+SG_P1],edx
 mov [rsi+SG_A],r8d
 mov [rsi+SG_B],r9d
 lea rax,[rip+tb_sg]
 mov rcx,rsi
 sub rcx,rax
 shr rcx,5
 mov [rsi+SG_UP],ecx
 mov dword ptr [rsi+SG_N],0
 mov dword ptr [rsi+SG_M],0
 mov dword ptr [rsi+SG_OFF],0
9: LEAVE_
tb_find:                   # ecx = line -> eax = the first of those it belongs to (keeps r8..r11)
 lea rdx,[rip+tb_sg]
1: mov eax,ecx
 shl rax,5
 mov eax,[rdx+rax+SG_UP]
 cmp eax,ecx
 je 2f
 mov ecx,eax
 jmp 1b
2: ret
tb_unite:                  # ecx, r8d = two lines
 call tb_find
 mov r9d,eax
 mov ecx,r8d
 call tb_find
 mov ecx,r9d
 shl rcx,5
 mov [rdx+rcx+SG_UP],eax
 ret
tb_mid:                    # rcx = line -> eax = where it is
 mov eax,[rcx+SG_P0]
 add eax,[rcx+SG_P1]
 sar eax,1
 ret
tb_px:                     # eax = twips -> pixels (keeps all but edx)
 push rcx
 lea eax,[rax+rax*4]
 mov ecx,48
 cdq
 idiv ecx
 pop rcx
 ret
tb_tw:                     # eax = pixels -> twips
 imul eax,eax,48
 push rcx
 mov ecx,5
 cdq
 idiv ecx
 pop rcx
 ret
# tb_pic: rcx = 4 pixels l, t, r, b, edx = 0 touches a picture of the page, 1 lies in one -> eax = 1
PROC tb_pic
 mov rsi,rcx
 mov r12d,edx
 mov rdi,[rip+tb_xp]
 mov ebx,[rdi+XP_BX0]
 shl rbx,4
 add rbx,[rip+eb_bx]
 mov r13d,[rdi+XP_BXN]
1: dec r13d
 js 8f
 .irp o,0,4,8,12
 mov eax,[rbx+\o]
 call tb_px
 mov [rip+tb_pr+\o],eax
 .endr
 add rbx,16
 mov eax,[rsi]
 mov ecx,[rsi+4]
 mov edx,[rsi+8]
 mov r8d,[rsi+12]
 test r12d,r12d
 jnz 2f
 cmp eax,[rip+tb_pr+8]
 jge 1b
 cmp ecx,[rip+tb_pr+12]
 jge 1b
 cmp edx,[rip+tb_pr]
 jle 1b
 cmp r8d,[rip+tb_pr+4]
 jle 1b
 jmp 7f
2: add eax,4
 add ecx,4
 sub edx,4
 sub r8d,4
 cmp eax,[rip+tb_pr]
 jl 1b
 cmp ecx,[rip+tb_pr+4]
 jl 1b
 cmp edx,[rip+tb_pr+8]
 jg 1b
 cmp r8d,[rip+tb_pr+12]
 jg 1b
7: mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
.bss
 .p2align 3
tb_xp: .skip 8
tb_pr: .skip 16
tb_sq: .skip 16
.text
# tb_gaps: ecx, edx, r8d, r9d = l, t, r, b: the gaps all the text in there leaves -> tb_gx, eax =
#  how many (0 also when there is no text)
PROC tb_gaps,32
 LOC _t,0
 LOC _b,4
 LOC _sz,8
 LOC _n,12
 mov r12d,ecx
 mov r13d,r8d
 mov [rbp+_t],edx
 mov [rbp+_b],r9d
 mov dword ptr [rbp+_sz],0
 mov dword ptr [rbp+_n],0
 lea rdi,[rip+tb_cov]
 xor eax,eax
 mov ecx,4096
 rep stosq
 mov rsi,[rip+tb_xp]
 mov ebx,[rsi+XP_R0]
 shl rbx,6
 add rbx,[rip+eb_xr]
 mov r14d,[rsi+XP_RN]
1: dec r14d
 js 5f
 mov eax,[rbx+XR_CY]
 call tb_px
 cmp eax,[rbp+_t]
 jl 4f
 cmp eax,[rbp+_b]
 jge 4f
 mov eax,[rbx+XR_L]
 call tb_px
 mov esi,eax
 mov eax,[rbx+XR_R]
 call tb_px
 mov r8d,eax
 lea ecx,[rsi+rax]
 sar ecx,1
 cmp ecx,r12d
 jl 4f
 cmp ecx,r13d
 jge 4f
 cmp esi,r12d
 cmovl esi,r12d
 cmp r8d,r13d
 cmovg r8d,r13d
 mov ecx,r8d
 sub ecx,esi
 jle 4f
 mov edx,esi
 add edx,ecx
 cmp edx,32000
 ja 4f
 lea rdi,[rip+tb_cov]
 add rdi,rsi
 mov al,1
 rep stosb
 mov eax,[rbx+XR_SZ]
 add [rbp+_sz],eax
 inc dword ptr [rbp+_n]
4: add rbx,XRSZ
 jmp 1b
5: mov ecx,[rbp+_n]
 test ecx,ecx
 jz 9f
 mov eax,[rbp+_sz]         # nine tenths of a letter's height, at least
 xor edx,edx
 div ecx
 imul eax,eax,9
 cdq
 mov ecx,10
 idiv ecx
 call tb_px
 mov r8d,eax
 lea rsi,[rip+tb_cov]
 xor ebx,ebx               # gaps
 mov ecx,r12d
6: cmp ecx,r13d            # the first text
 jge 8f
 cmp byte ptr [rsi+rcx],0
 jne 61f
 inc ecx
 jmp 6b
61: mov edx,ecx             # edx = the last column with text
7: inc ecx
 cmp ecx,r13d
 jge 8f
 cmp byte ptr [rsi+rcx],0
 je 7b
 mov eax,ecx
 sub eax,edx
 cmp eax,r8d
 jle 71f
 cmp ebx,TBX-2
 jae 71f
 add eax,edx
 add eax,edx
 sar eax,1
 lea r9,[rip+tb_gx]
 mov [r9+rbx*4],eax
 inc ebx
71: mov edx,ecx
 jmp 7b
8: mov eax,ebx
 LEAVE_
9: xor eax,eax
 LEAVE_
# tb_put: rcx = list, rdx = its flags, r8 = its length, r9d = place, eax = flag, r10d = most:
#  a place more, in order, unless it is there. r11d is set when there are too many
tb_put:
 mov r11d,[r8]
 push rbx
 push rsi
 mov esi,eax
1: test r11d,r11d
 jz 3f
 mov ebx,[rcx+r11*4-4]
 sub ebx,r9d
 jle 2f
 cmp ebx,6
 jle 5f
 dec r11d
 jmp 1b
2: cmp ebx,-6
 jge 5f
3: mov ebx,[r8]            # it comes in at r11
 cmp ebx,r10d
 jae 6f
4: cmp ebx,r11d
 jbe 41f
 mov eax,[rcx+rbx*4-4]
 mov [rcx+rbx*4],eax
 mov eax,[rdx+rbx*4-4]
 mov [rdx+rbx*4],eax
 dec ebx
 jmp 4b
41: mov [rcx+rbx*4],r9d
 mov [rdx+rbx*4],esi
 inc dword ptr [r8]
5: xor r11d,r11d
 pop rsi
 pop rbx
 ret
6: mov dword ptr [rip+tb_full],1
 jmp 5b
# tb_line: ecx = kind, edx = place, r8d, r9d = from, to: does the table have a line there? eax = 1
PROC tb_line
 mov esi,edx
 mov r12d,r8d
 mov r13d,r9d
 lea rbx,[rip+tb_sg]
 mov edi,[rip+tb_nh]
 test ecx,ecx
 jz 1f
 add rbx,SGMAX*32
 mov edi,[rip+tb_nv]
1: xor r14d,r14d
2: dec edi
 js 5f
 cmp dword ptr [rbx+SG_OFF],0
 jne 4f
 mov eax,[rbx+SG_P0]
 sub eax,6
 cmp esi,eax
 jl 4f
 mov eax,[rbx+SG_P1]
 add eax,6
 cmp esi,eax
 jg 4f
 mov r8d,[rbx+SG_A]
 cmp r8d,r12d
 cmovl r8d,r12d
 mov r9d,[rbx+SG_B]
 cmp r9d,r13d
 cmovg r9d,r13d
 sub r9d,r8d
 jle 4f
 add r14d,r9d
4: add rbx,32
 jmp 2b
5: imul r14d,r14d,10
 sub r13d,r12d
 imul r13d,r13d,6
 xor eax,eax
 cmp r14d,r13d
 setge al
 LEAVE_
# tb_cross: ecx = x, edx, r8d = from, to: does text run over x there? eax = 1
PROC tb_cross
 mov r12d,ecx
 mov r13d,edx
 mov r14d,r8d
 mov rsi,[rip+tb_xp]
 mov ebx,[rsi+XP_R0]
 shl rbx,6
 add rbx,[rip+eb_xr]
 mov edi,[rsi+XP_RN]
1: dec edi
 js 8f
 add rbx,XRSZ
 mov eax,[rbx-XRSZ+XR_CY]
 call tb_px
 cmp eax,r13d
 jl 1b
 cmp eax,r14d
 jge 1b
 mov eax,[rbx-XRSZ+XR_L]
 call tb_px
 add eax,3
 cmp eax,r12d
 jge 1b
 mov eax,[rbx-XRSZ+XR_R]
 call tb_px
 sub eax,3
 cmp eax,r12d
 jle 1b
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# tb_merge: ecx, edx = two cells: one now, and with it all that the rectangle around them cuts
PROC tb_merge,32
 LOC _r,0
 lea rdi,[rip+tb_lab]
 lea rsi,[rip+tb_bb]
 mov r12d,ecx
 mov eax,ecx
 shl rax,4
 movdqu xmm0,[rsi+rax]
 mov eax,edx
 shl rax,4
 movdqu xmm1,[rsi+rax]
 call .Lme_add
1: xor r13d,r13d            # changed
 mov ebx,[rbp+_r]
2: cmp ebx,[rbp+_r+8]
 jg 4f
 mov r14d,[rbp+_r+4]
3: cmp r14d,[rbp+_r+12]
 jg 31f
 mov eax,ebx
 imul eax,eax,TBX
 add eax,r14d
 mov eax,[rdi+rax*4]
 shl rax,4
 movdqu xmm1,[rsi+rax]
 movdqu xmm0,[rbp+_r]
 movdqa xmm3,xmm0
 call .Lme_add
 movdqu xmm5,[rbp+_r]
 pcmpeqd xmm3,xmm5
 pmovmskb eax,xmm3
 cmp eax,0xFFFF
 je 30f
 mov r13d,1
30: inc r14d
 jmp 3b
31: inc ebx
 jmp 2b
4: test r13d,r13d
 jnz 1b
 mov ebx,[rbp+_r]
5: cmp ebx,[rbp+_r+8]
 jg 7f
 mov r14d,[rbp+_r+4]
6: cmp r14d,[rbp+_r+12]
 jg 61f
 mov eax,ebx
 imul eax,eax,TBX
 add eax,r14d
 mov [rdi+rax*4],r12d
 inc r14d
 jmp 6b
61: inc ebx
 jmp 5b
7: mov eax,r12d
 shl rax,4
 movdqu xmm0,[rbp+_r]
 movdqu [rsi+rax],xmm0
 LEAVE_
.Lme_add:                  # the rectangle around xmm0 and xmm1 -> _r
 movdqa xmm2,xmm0
 pminsd xmm0,xmm1
 pmaxsd xmm2,xmm1
 movq [rbp+_r],xmm0
 psrldq xmm2,8
 movq [rbp+_r+8],xmm2
 ret
# tb_split: ecx = first of the edges of the rows, a band whose text has several lines: a row for
#  each line that starts in the first column and has something in another one
PROC tb_split,32
 LOC _t,0
 LOC _b,4
 LOC _last,8
 LOC _x1,12
 lea rax,[rip+tb_y]
 mov edx,[rax+rcx*4]
 mov [rbp+_t],edx
 mov edx,[rax+rcx*4+4]
 mov [rbp+_b],edx
 lea rax,[rip+tb_x]
 mov eax,[rax+4]
 mov [rbp+_x1],eax
 mov dword ptr [rbp+_last],-1
1: mov r12d,0x7FFFFFFF     # the next line of text
 call .Lsp_runs
2: dec edi
 js 3f
 call .Lsp_run
 jc 2b
 mov ecx,[rbp+_last]
 cmp ecx,0
 jl 21f
 mov edx,[rbx-XRSZ+XR_SZ]  # (half a letter lower than the one before)
 push rax
 mov eax,edx
 call tb_px
 mov edx,eax
 pop rax
 sar edx,1
 add ecx,edx
 cmp eax,ecx
 jle 2b
21: cmp eax,r12d
 cmovl r12d,eax
 jmp 2b
3: cmp r12d,0x7FFFFFFF
 je 9f
 xor r13d,r13d             # text in the first column, in others
 call .Lsp_runs
4: dec edi
 js 5f
 call .Lsp_run
 jc 4b
 sub eax,r12d
 cmp eax,8
 jg 4b
 cmp eax,-3
 jl 4b
 mov eax,[rbx-XRSZ+XR_L]
 call tb_px
 mov ecx,1
 cmp eax,[rbp+_x1]
 jl 41f
 mov ecx,2
41: or r13d,ecx
 jmp 4b
5: cmp dword ptr [rbp+_last],0
 jl 6f
 cmp r13d,3
 jne 6f
 mov r9d,[rbp+_last]
 add r9d,r12d
 sar r9d,1
 lea rcx,[rip+tb_y]
 lea rdx,[rip+tb_yf]
 lea r8,[rip+tb_ny]
 mov r10d,TBY
 mov eax,1
 call tb_put
6: mov [rbp+_last],r12d
 jmp 1b
9: LEAVE_
.Lsp_runs:
 mov rsi,[rip+tb_xp]
 mov ebx,[rsi+XP_R0]
 shl rbx,6
 add rbx,[rip+eb_xr]
 mov edi,[rsi+XP_RN]
 ret
.Lsp_run:                  # -> eax = where it stands, carry when it is not in the band
 add rbx,XRSZ
 mov eax,[rbx-XRSZ+XR_L]
 call tb_px
 cmp eax,[rip+tb_box]
 jl 1f
 cmp eax,[rip+tb_box+8]
 jge 1f
 mov eax,[rbx-XRSZ+XR_CY]
 call tb_px
 cmp eax,[rbp+_t]
 jl 1f
 cmp eax,[rbp+_b]
 jge 1f
 clc
 ret
1: stc
 ret
# tb_grid: tb_box, tb_root (lines of others are off): the edges of columns and rows -> eax = 1
PROC tb_grid,48
 LOC _n,0
 LOC _best,4
 LOC _bi,8
 LOC _bands,12
 mov dword ptr [rip+tb_nx],0
 mov dword ptr [rip+tb_ny],0
 mov dword ptr [rip+tb_full],0
 xor r14d,r14d              # the ends first, then every line
1: lea rcx,[rip+tb_x]
 lea rdx,[rip+tb_xf]
 lea r8,[rip+tb_nx]
 mov r10d,TBX
 test r14d,1
 jz 2f
 lea rcx,[rip+tb_y]
 lea rdx,[rip+tb_yf]
 lea r8,[rip+tb_ny]
 mov r10d,TBY
2: lea rax,[rip+tb_box]
 mov r9d,[rax+r14*4]
 xor eax,eax
 call tb_put
 inc r14d
 cmp r14d,4
 jb 1b
 lea rbx,[rip+tb_sg]
 xor r14d,r14d
3: cmp dword ptr [rbx+SG_OFF],0
 jne 5f
 mov rcx,rbx
 call tb_mid
 mov r9d,eax
 lea rcx,[rip+tb_y]
 lea rdx,[rip+tb_yf]
 lea r8,[rip+tb_ny]
 mov r10d,TBY
 mov eax,[rip+tb_nh]
 cmp r14d,SGMAX
 jae 4f
 cmp r14d,eax
 jae 5f
 jmp 41f
4: lea eax,[r14-SGMAX]
 cmp eax,[rip+tb_nv]
 jae 5f
 lea rcx,[rip+tb_x]
 lea rdx,[rip+tb_xf]
 lea r8,[rip+tb_nx]
 mov r10d,TBX
41: xor eax,eax
 call tb_put
5: add rbx,32
 inc r14d
 cmp r14d,SGMAX*2
 jb 3b
 cmp dword ptr [rip+tb_full],0
 jne 8f
 cmp dword ptr [rip+tb_ny],2
 jb 8f
 cmp dword ptr [rip+tb_nx],2
 jb 8f
 ja 7f
 cmp dword ptr [rip+tb_ny],2 # a frame around something
 je 8f
 # no lines down inside: the columns are where most gaps are in the text between two lines
 mov dword ptr [rbp+_best],0
 xor ebx,ebx
 lea rsi,[rip+tb_y]
6: lea eax,[rbx+1]
 cmp eax,[rip+tb_ny]
 jae 61f
 inv tb_gaps,"dword ptr [rip+tb_box]","dword ptr [rsi+rbx*4]","dword ptr [rip+tb_box+8]","dword ptr [rsi+rbx*4+4]"
 cmp eax,[rbp+_best]
 jle 60f
 mov [rbp+_best],eax
 mov [rbp+_bi],ebx
60: inc ebx
 jmp 6b
61: cmp dword ptr [rbp+_best],0
 je 7f                     # one column: boxes one under the other
 mov ebx,[rbp+_bi]
 inv tb_gaps,"dword ptr [rip+tb_box]","dword ptr [rsi+rbx*4]","dword ptr [rip+tb_box+8]","dword ptr [rsi+rbx*4+4]"
 mov [rbp+_n],eax
 xor ebx,ebx
62: lea rcx,[rip+tb_gx]
 mov r9d,[rcx+rbx*4]
 lea rcx,[rip+tb_x]
 lea rdx,[rip+tb_xf]
 lea r8,[rip+tb_nx]
 mov r10d,TBX
 mov eax,1
 call tb_put
 inc ebx
 cmp ebx,[rbp+_n]
 jb 62b
 mov ebx,[rip+tb_ny]       # rows without lines, too, when there are only a few lines
 cmp ebx,5
 ja 7f
 dec ebx
63: dec ebx
 js 7f
 inv tb_split,rbx
 jmp 63b
7: cmp dword ptr [rip+tb_full],0
 jne 8f
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# tb_cells: the grid's squares -> cells. Rows and columns in which none starts go. eax = cells
PROC tb_cells,48
 LOC _nc,0
 LOC _nr,4
 mov eax,[rip+tb_nx]
 dec eax
 mov [rbp+_nc],eax
 mov eax,[rip+tb_ny]
 dec eax
 mov [rbp+_nr],eax
 xor ebx,ebx
1: xor esi,esi
2: mov eax,ebx
 imul eax,eax,TBX
 add eax,esi
 lea rdx,[rip+tb_lab]
 mov [rdx+rax*4],eax
 shl rax,4
 lea rdx,[rip+tb_bb]
 add rdx,rax
 mov [rdx],ebx
 mov [rdx+4],esi
 mov [rdx+8],ebx
 mov [rdx+12],esi
 inc esi
 cmp esi,[rbp+_nc]
 jb 2b
 inc ebx
 cmp ebx,[rbp+_nr]
 jb 1b
 xor ebx,ebx               # what nothing parts
3: xor esi,esi
4: lea r12,[rip+tb_x]
 lea r13,[rip+tb_y]
 lea eax,[rsi+1]
 cmp eax,[rbp+_nc]
 jae 6f
 lea rdx,[rip+tb_xf]
 cmp dword ptr [rdx+rsi*4+4],0
 je 5f
 inv tb_cross,"dword ptr [r12+rsi*4+4]","dword ptr [r13+rbx*4]","dword ptr [r13+rbx*4+4]"
 xor eax,1
 jmp 51f
5: inv tb_line,1,"dword ptr [r12+rsi*4+4]","dword ptr [r13+rbx*4]","dword ptr [r13+rbx*4+4]"
51: test eax,eax
 jnz 6f
 mov eax,ebx
 imul eax,eax,TBX
 add eax,esi
 lea rdx,[rip+tb_lab]
 mov ecx,[rdx+rax*4]
 mov edx,[rdx+rax*4+4]
 cmp ecx,edx
 je 6f
 call tb_merge
6: lea eax,[rbx+1]
 cmp eax,[rbp+_nr]
 jae 7f
 lea rdx,[rip+tb_yf]
 cmp dword ptr [rdx+rbx*4+4],0
 jne 7f
 inv tb_line,0,"dword ptr [r13+rbx*4+4]","dword ptr [r12+rsi*4]","dword ptr [r12+rsi*4+4]"
 test eax,eax
 jnz 7f
 mov eax,ebx
 imul eax,eax,TBX
 add eax,esi
 lea rdx,[rip+tb_lab]
 mov ecx,[rdx+rax*4]
 mov edx,[rdx+rax*4+TBX*4]
 cmp ecx,edx
 je 7f
 call tb_merge
7: inc esi
 cmp esi,[rbp+_nc]
 jb 4b
 inc ebx
 cmp ebx,[rbp+_nr]
 jb 3b
 lea rdi,[rip+tb_xm]       # which rows and columns have a cell that starts in them
 xor eax,eax
 mov ecx,TBX+4+TBY+4
 rep stosd
 xor r12d,r12d
 xor ebx,ebx
8: xor esi,esi
81: call .Lce_first
 jne 82f
 inc r12d
 lea rdx,[rip+tb_xm]
 mov dword ptr [rdx+rsi*4],1
 lea rdx,[rip+tb_ym]
 mov dword ptr [rdx+rbx*4],1
82: inc esi
 cmp esi,[rbp+_nc]
 jb 81b
 inc ebx
 cmp ebx,[rbp+_nr]
 jb 8b
 mov eax,r12d
 LEAVE_
.Lce_first:                # ebx, esi = row, column -> equal when a cell starts there; rcx = its rectangle
 mov eax,ebx
 imul eax,eax,TBX
 add eax,esi
 lea rdx,[rip+tb_lab]
 mov ecx,[rdx+rax*4]
 shl rcx,4
 lea rdx,[rip+tb_bb]
 add rcx,rdx
 cmp [rcx],ebx
 jne 1f
 cmp [rcx+4],esi
1: ret
# tb_paint: rcx = cell, edx = the colour around the table -> TC_FILL, eax = 1 when there is a drawing in it
PROC tb_paint,32
 LOC _bx,0
 mov rbx,rcx
 mov r12d,edx
 mov dword ptr [rbx+TC_FILL],-1
 .irp o,0,4,8,12
 mov eax,[rbx+\o]
 call tb_px
 .if \o<8
 add eax,5
 .else
 sub eax,5
 .endif
 mov [rbp+_bx+\o],eax
 .endr
 mov eax,[rbp+_bx+8]
 sub eax,[rbp+_bx]
 cmp eax,4
 jl 8f
 mov eax,[rbp+_bx+12]
 sub eax,[rbp+_bx+4]
 cmp eax,2
 jl 8f
 lea rcx,[rbp+_bx]
 xor edx,edx
 call tb_pic
 test eax,eax
 jnz 8f
 mov ecx,[rbp+_bx]
 mov edx,[rbp+_bx+4]
 call tb_pixel
 mov r13d,eax
 xor r14d,r14d             # points that differ, points
 xor r15d,r15d
 mov edi,[rbp+_bx+4]
1: mov esi,[rbp+_bx]
2: mov ecx,esi
 mov edx,edi
 call tb_pixel
 mov ecx,r13d
 call tb_diff
 inc r15d
 cmp eax,60
 jl 3f
 inc r14d
3: add esi,2
 cmp esi,[rbp+_bx+8]
 jl 2b
 add edi,2
 cmp edi,[rbp+_bx+12]
 jl 1b
 mov eax,r13d
 mov ecx,r12d
 call tb_diff
 cmp eax,12
 jle 4f
 mov eax,r13d
 mov ecx,0xFFFFFF
 call tb_diff
 cmp eax,12
 jle 4f
 mov [rbx+TC_FILL],r13d
4: xor eax,eax
 cmp dword ptr [rip+tb_vis],0
 jne 9f
 imul r14d,r14d,12
 cmp r14d,r15d
 setg al
 LEAVE_
8: xor eax,eax
9: LEAVE_
tb_pixel:                  # ecx, edx = x, y -> eax = RRGGBB (the nearest one that exists)
 xor eax,eax
 test ecx,ecx
 cmovs ecx,eax
 test edx,edx
 cmovs edx,eax
 mov eax,[rip+mk_pw]
 sub eax,2
 cmp ecx,eax
 cmovg ecx,eax
 mov eax,[rip+mk_ph]
 dec eax
 cmp edx,eax
 cmovg edx,eax
 mov eax,[rip+mk_pw]
 lea rax,[rax+rax*2]
 imul rax,rdx
 lea rcx,[rcx+rcx*2]
 add rax,rcx
 add rax,[rip+ex_px]
 mov eax,[rax]
 and eax,0xFFFFFF
 ret
tb_diff:                   # eax, ecx = two colours -> eax = how far apart
 movd xmm0,eax
 movd xmm1,ecx
 psadbw xmm0,xmm1
 movd eax,xmm0
 ret
.bss
 .p2align 4
tb_rb: .skip SGMAX*2*16    # rectangles around the lines that belong together
.text
# tb_group: the lines that touch, and lines across of one length with columns of text between
PROC tb_group
 lea r12,[rip+tb_sg]
 xor ebx,ebx
1: cmp ebx,[rip+tb_nh]
 jae 5f
 cmp dword ptr [r12+SG_OFF],0
 jne 4f
 lea r13,[rip+tb_sg+SGMAX*32]
 xor esi,esi
2: cmp esi,[rip+tb_nv]
 jae 4f
 cmp dword ptr [r13+SG_OFF],0
 jne 3f
 mov eax,[r13+SG_P1]
 add eax,8
 cmp eax,[r12+SG_A]
 jl 3f
 mov eax,[r13+SG_P0]
 sub eax,8
 cmp eax,[r12+SG_B]
 jg 3f
 mov eax,[r12+SG_P1]
 add eax,8
 cmp eax,[r13+SG_A]
 jl 3f
 mov eax,[r12+SG_P0]
 sub eax,8
 cmp eax,[r13+SG_B]
 jg 3f
 mov ecx,ebx
 lea r8d,[rsi+SGMAX]
 call tb_unite
3: add r13,32
 inc esi
 jmp 2b
4: add r12,32
 inc ebx
 jmp 1b
5: call tb_count
 lea r12,[rip+tb_sg]
 xor ebx,ebx
6: cmp ebx,[rip+tb_nh]
 jae 9f
 mov rcx,r12
 call .Lgr_single
 jne 8f
 lea r13,[rip+tb_sg]       # the next one under it
 xor esi,esi
 xor r14d,r14d
7: cmp esi,[rip+tb_nh]
 jae 77f
 mov rcx,r13
 call .Lgr_single
 jne 76f
 mov eax,[r13+SG_P0]
 mov ecx,[r12+SG_P1]
 add ecx,5
 cmp eax,ecx
 jle 76f
 .irp o,SG_A,SG_B
 mov eax,[r13+\o]
 sub eax,[r12+\o]
 add eax,12
 cmp eax,24
 ja 76f
 .endr
 test r14,r14
 jz 75f
 mov eax,[r13+SG_P0]
 cmp eax,[r14+SG_P0]
 jge 76f
75: mov r14,r13
 mov edi,esi
76: add r13,32
 inc esi
 jmp 7b
77: test r14,r14
 jz 8f
 inv tb_gaps,"dword ptr [r12+SG_A]","dword ptr [r12+SG_P1]","dword ptr [r12+SG_B]","dword ptr [r14+SG_P0]"
 test eax,eax
 jz 8f
 mov ecx,ebx
 mov r8d,edi
 call tb_unite
8: add r12,32
 inc ebx
 jmp 6b
9: call tb_count
 LEAVE_
.Lgr_single:               # equal when nothing touches the line rcx
 cmp dword ptr [rcx+SG_OFF],0
 jne 1f
 cmp dword ptr [rcx+SG_N],1
 jne 1f
 cmp dword ptr [rcx+SG_M],0
1: ret
PROC tb_count              # for each group: its lines, the rectangle around them
 lea r12,[rip+tb_sg]
 lea r13,[rip+tb_rb]
 xor ebx,ebx
1: mov dword ptr [r12+SG_N],0
 mov dword ptr [r12+SG_M],0
 mov dword ptr [r13],0x7FFFFFFF
 mov dword ptr [r13+4],0x7FFFFFFF
 mov dword ptr [r13+8],-1
 mov dword ptr [r13+12],-1
 add r12,32
 add r13,16
 inc ebx
 cmp ebx,SGMAX*2
 jb 1b
 lea r12,[rip+tb_sg]
 xor ebx,ebx
2: call .Lct_used
 jc 6f
 mov ecx,ebx
 call tb_find
 mov edi,eax
 shl rdi,5
 lea rcx,[rip+tb_sg]
 add rdi,rcx
 mov rcx,r12
 call tb_mid
 mov esi,eax
 mov r8d,[r12+SG_A]        # l, t, r, b
 mov r9d,esi
 mov r10d,[r12+SG_B]
 mov r11d,esi
 cmp ebx,SGMAX
 jae 3f
 inc dword ptr [rdi+SG_N]
 jmp 4f
3: inc dword ptr [rdi+SG_M]
 xchg r8d,r9d
 xchg r10d,r11d
4: lea rcx,[rip+tb_sg]
 sub rdi,rcx
 shr rdi,1
 lea rcx,[rip+tb_rb]
 add rdi,rcx
 cmp r8d,[rdi]
 jge 51f
 mov [rdi],r8d
51: cmp r9d,[rdi+4]
 jge 52f
 mov [rdi+4],r9d
52: cmp r10d,[rdi+8]
 jle 53f
 mov [rdi+8],r10d
53: cmp r11d,[rdi+12]
 jle 6f
 mov [rdi+12],r11d
6: add r12,32
 inc ebx
 cmp ebx,SGMAX*2
 jb 2b
 LEAVE_
.Lct_used:                 # ebx, r12 = a line -> carry when there is none, or it is not to be used
 mov eax,ebx
 mov ecx,[rip+tb_nh]
 cmp eax,SGMAX
 jb 1f
 sub eax,SGMAX
 mov ecx,[rip+tb_nv]
1: cmp eax,ecx
 jae 2f
 test dword ptr [r12+SG_OFF],1
 jnz 2f
 clc
 ret
2: stc
 ret
tb_prefix:                 # rcx = flags, edx = how many: how many are set before each
 xor eax,eax
1: mov r8d,[rcx]
 mov [rcx],eax
 add eax,r8d
 add rcx,4
 dec edx
 jnz 1b
 mov [rcx],eax
 ret
# tb_edgesout: rcx = places, rdx = columns before each, r8d = columns -> into eb_tv, eax = where
PROC tb_edgesout
 mov rsi,rcx
 mov rdi,rdx
 mov r12d,r8d
 EB eb_tv
 mov rcx,[rip+eb_tv+8]
 sub rcx,[rip+eb_tv]
 shr rcx,2
 mov r13d,ecx
 xor ebx,ebx
1: cmp ebx,r12d
 je 2f
 mov eax,[rdi+rbx*4]
 cmp eax,[rdi+rbx*4+4]
 je 3f
2: mov ecx,4
 call eb_room
 mov r14,rax
 mov eax,[rsi+rbx*4]
 call tb_tw
 mov [r14],eax
3: inc ebx
 cmp ebx,r12d
 jbe 1b
 mov eax,r13d
 LEAVE_
# tb_write: the grid and its cells become a table of the page. eax = 1, 0 when it is none
PROC tb_write,64
 LOC _tc,0                 # the buffers as they were
 LOC _tv,8
 LOC _tb,16
 LOC _out,24
 LOC _busy,28
 LOC _full,32
 LOC _ink,40
 LOC _area,48
 mov rax,[rip+eb_tc+8]
 mov [rbp+_tc],rax
 mov rax,[rip+eb_tv+8]
 mov [rbp+_tv],rax
 xor eax,eax
 mov [rbp+_busy],eax
 mov [rbp+_full],eax
 mov [rbp+_ink],rax
 mov [rbp+_area],rax
 mov ecx,[rip+tb_box]
 mov edx,[rip+tb_box+4]
 sub ecx,6
 sub edx,6
 call tb_pixel
 mov [rbp+_out],eax
 mov edx,[rip+tb_nx]
 dec edx
 lea rcx,[rip+tb_xm]
 call tb_prefix
 mov edx,[rip+tb_ny]
 dec edx
 lea rcx,[rip+tb_ym]
 call tb_prefix
 EB eb_tb
 mov ecx,64
 call eb_room
 mov r15,rax
 mov [rbp+_tb],rax
 .irp o,0,4,8,12
 mov eax,[rip+tb_box+\o]
 call tb_tw
 mov [r15+\o],eax
 .endr
 mov r8d,[rip+tb_nx]
 dec r8d
 lea rdx,[rip+tb_xm]
 mov eax,[rdx+r8*4]
 mov [r15+TB_NX],eax
 lea rcx,[rip+tb_x]
 call tb_edgesout
 mov [r15+TB_X],eax
 mov r8d,[rip+tb_ny]
 dec r8d
 lea rdx,[rip+tb_ym]
 mov eax,[rdx+r8*4]
 mov [r15+TB_NY],eax
 lea rcx,[rip+tb_y]
 call tb_edgesout
 mov [r15+TB_Y],eax
 mov rax,[rip+eb_tc+8]
 sub rax,[rip+eb_tc]
 shr rax,6
 mov [r15+TB_C0],eax
 mov dword ptr [r15+TB_CN],0
 call tb_rule
 mov [r15+TB_COL],eax
 xor ebx,ebx
1: xor esi,esi
2: call .Lce_first
 jne 7f
 mov r12,rcx               # its rectangle in the grid
 inc dword ptr [r15+TB_CN]
 EB eb_tc
 mov ecx,64
 call eb_room
 mov r14,rax
 lea r8,[rip+tb_xm]
 lea r9,[rip+tb_ym]
 mov eax,[r9+rbx*4]
 mov [r14+TC_ROW],eax
 mov ecx,[r12+8]
 mov ecx,[r9+rcx*4+4]
 sub ecx,eax
 mov [r14+TC_RS],ecx
 mov eax,[r8+rsi*4]
 mov [r14+TC_COL],eax
 mov ecx,[r12+12]
 mov ecx,[r8+rcx*4+4]
 sub ecx,eax
 mov [r14+TC_CS],ecx
 lea r8,[rip+tb_x]
 lea r9,[rip+tb_y]
 mov eax,[r8+rsi*4]
 mov [r14],eax
 mov eax,[r9+rbx*4]
 mov [r14+4],eax
 mov ecx,[r12+12]
 mov eax,[r8+rcx*4+4]
 mov [r14+8],eax
 mov ecx,[r12+8]
 mov eax,[r9+rcx*4+4]
 mov [r14+12],eax
 xor edi,edi               # the lines around it
 inv tb_line,1,"dword ptr [r14]","dword ptr [r14+4]","dword ptr [r14+12]"
 or edi,eax
 inv tb_line,0,"dword ptr [r14+4]","dword ptr [r14]","dword ptr [r14+8]"
 lea edi,[rdi+rax*2]
 inv tb_line,1,"dword ptr [r14+8]","dword ptr [r14+4]","dword ptr [r14+12]"
 lea edi,[rdi+rax*4]
 inv tb_line,0,"dword ptr [r14+12]","dword ptr [r14]","dword ptr [r14+8]"
 lea edi,[rdi+rax*8]
 mov [r14+TC_BD],edi
 .irp o,0,4,8,12
 mov eax,[r14+\o]
 call tb_tw
 mov [r14+\o],eax
 .endr
 mov rcx,r14
 mov edx,[rbp+_out]
 call tb_paint
 add [rbp+_busy],eax
 mov rcx,r14
 call tb_text
 add [rbp+_ink],rax
 cmp dword ptr [r14+TC_TXT],0
 je 3f
 inc dword ptr [rbp+_full]
3: mov eax,[r14+8]
 sub eax,[r14]
 mov ecx,[r14+12]
 sub ecx,[r14+4]
 imul rax,rcx
 add [rbp+_area],rax
7: inc esi
 mov eax,[rip+tb_nx]
 dec eax
 cmp esi,eax
 jb 2b
 inc ebx
 mov eax,[rip+tb_ny]
 dec eax
 cmp ebx,eax
 jb 1b
 cmp dword ptr [r15+TB_CN],2 # is it one?
 jb 8f
 cmp dword ptr [rbp+_full],2
 jb 8f
 mov eax,[rbp+_busy]       # a drawing: something else than text in many cells
 shl eax,2
 cmp eax,[r15+TB_CN]
 ja 8f
 lea rdx,[rip+tb_xf]       # columns by the text only: not running text in columns, nor a drawing
 cmp dword ptr [rdx+4],0
 je 75f
 call tb_others
 cmp eax,3
 jae 8f
 imul rax,[rbp+_ink],100
 imul rcx,[rbp+_area],45
 cmp rax,rcx
 jg 8f
75: mov eax,1
 LEAVE_
8: mov rax,[rbp+_tc]
 mov [rip+eb_tc+8],rax
 mov rax,[rbp+_tv]
 mov [rip+eb_tv+8],rax
 mov rax,[rbp+_tb]
 mov [rip+eb_tb+8],rax
 xor eax,eax
 LEAVE_
# tb_others: -> eax = lines of other things in the box, longer than a letter
PROC tb_others
 xor edi,edi
 lea rbx,[rip+tb_sg]
 xor esi,esi
1: mov eax,esi
 mov ecx,[rip+tb_nh]
 cmp eax,SGMAX
 jb 2f
 sub eax,SGMAX
 mov ecx,[rip+tb_nv]
2: cmp eax,ecx
 jae 5f
 cmp dword ptr [rbx+SG_OFF],2
 jne 5f
 mov eax,[rbx+SG_B]
 sub eax,[rbx+SG_A]
 cmp eax,40
 jl 5f
 mov eax,[rbx+SG_P0]       # x, y of its start
 mov ecx,[rbx+SG_A]
 cmp esi,SGMAX
 jae 3f
 xchg eax,ecx
3: cmp eax,[rip+tb_box]
 jl 5f
 cmp eax,[rip+tb_box+8]
 jge 5f
 cmp ecx,[rip+tb_box+4]
 jl 5f
 cmp ecx,[rip+tb_box+12]
 jge 5f
 inc edi
5: add rbx,32
 inc esi
 cmp esi,SGMAX*2
 jb 1b
 mov eax,edi
 LEAVE_
# tb_rule: -> eax = the colour of the table's lines: of the line that stands out most from its ground
PROC tb_rule,16
 LOC _n,0
 lea rbx,[rip+tb_sg]
 mov eax,[rip+tb_nh]
 mov [rbp+_n],eax
 xor r14d,r14d
 xor r15d,r15d
1: dec dword ptr [rbp+_n]
 js 7f
 add rbx,32
 cmp dword ptr [rbx-32+SG_OFF],0
 jne 1b
 mov esi,[rbx-32+SG_B]     # a third of the way along it, across it
 sub esi,[rbx-32+SG_A]
 mov eax,esi
 cdq
 mov ecx,3
 idiv ecx
 add eax,[rbx-32+SG_A]
 mov esi,eax
 mov r12d,[rbx-32+SG_P0]
 sub r12d,2
 mov ecx,esi
 mov edx,r12d
 call tb_pixel
 mov r13d,eax
2: mov ecx,esi
 mov edx,r12d
 call tb_pixel
 mov edi,eax
 mov ecx,r13d
 call tb_diff
 cmp eax,r14d
 jle 3f
 mov r14d,eax
 mov r15d,edi
3: inc r12d
 cmp r12d,[rbx-32+SG_P1]
 jle 2b
 jmp 1b
7: mov eax,r15d
 mov ecx,eax
 and ecx,0xC0C0C0
 jnz 9f
8: xor eax,eax
9: LEAVE_
# tb_text: rcx = cell: how its text stands in it -> rax = the paper its text takes
PROC tb_text
 mov r12,rcx
 mov dword ptr [r12+TC_TXT],0
 mov dword ptr [r12+TC_VA],1
 mov r13d,0x7FFFFFFF       # top, bottom of the text
 mov r14d,0x80000000
 xor r15d,r15d
 mov rsi,[rip+tb_xp]
 mov ebx,[rsi+XP_R0]
 shl rbx,6
 add rbx,[rip+eb_xr]
 mov edi,[rsi+XP_RN]
1: dec edi
 js 3f
 add rbx,XRSZ
 mov eax,[rbx-XRSZ+XR_CY]
 cmp eax,[r12+4]
 jl 1b
 cmp eax,[r12+12]
 jge 1b
 mov ecx,[rbx-XRSZ+XR_L]
 add ecx,[rbx-XRSZ+XR_R]
 sar ecx,1
 cmp ecx,[r12]
 jl 1b
 cmp ecx,[r12+8]
 jge 1b
 inc dword ptr [r12+TC_TXT]
 mov edx,[rbx-XRSZ+XR_R]
 sub edx,[rbx-XRSZ+XR_L]
 mov ecx,[rbx-XRSZ+XR_SZ]
 imul rdx,rcx
 add r15,rdx
 sar ecx,1
 mov edx,eax
 sub edx,ecx
 cmp edx,r13d
 cmovl r13d,edx
 add eax,ecx
 cmp eax,r14d
 cmovg r14d,eax
 jmp 1b
3: cmp dword ptr [r12+TC_TXT],0
 je 9f
 sub r13d,[r12+4]
 mov ecx,[r12+12]
 sub ecx,r14d
 mov eax,r13d
 sub eax,ecx
 cdq
 xor eax,edx
 sub eax,edx
 mov edx,[r12+12]
 sub edx,[r12+4]
 sar edx,3
 mov r8d,80
 cmp edx,r8d
 cmovl edx,r8d
 cmp eax,edx
 jle 9f
 xor eax,eax
 cmp r13d,ecx
 jl 4f
 mov eax,2
4: mov [r12+TC_VA],eax
9: mov rax,r15
 LEAVE_
# tb_erase: tb_box goes from the drawing, except the pictures in it
PROC tb_erase,16
 LOC _q,0
 mov ecx,[rip+tb_box]
 mov edx,[rip+tb_box+4]
 sub ecx,6
 sub edx,6
 call tb_pixel
 mov r14d,eax
 mov edi,[rip+tb_box+4]
 sub edi,3
1: mov esi,[rip+tb_box]
 sub esi,3
 xor r13d,r13d
2: cmp esi,0
 jl 3f
 cmp edi,0
 jl 3f
 mov eax,[rip+mk_pw]
 cmp esi,eax
 jge 3f
 cmp edi,[rip+mk_ph]
 jge 3f
 lea rax,[rax+rax*2]
 mov ecx,edi
 imul rax,rcx
 lea rcx,[rsi+rsi*2]
 add rax,rcx
 add rax,[rip+ex_px]
 mov r12,rax
 test esi,7                # (looked up for every eighth point)
 jz 21f
 cmp r13d,0
 je 22f
 jmp 3f
21: mov [rbp+_q],esi
 mov [rbp+_q+4],edi
 lea eax,[rsi+8]
 mov [rbp+_q+8],eax
 lea eax,[rdi+1]
 mov [rbp+_q+12],eax
 lea rcx,[rbp+_q]
 xor edx,edx
 call tb_pic
 mov r13d,eax
 test eax,eax
 jnz 3f
22: mov [r12],r14w
 mov eax,r14d
 shr eax,16
 mov [r12+2],al
3: inc esi
 mov eax,[rip+tb_box+8]
 add eax,3
 cmp esi,eax
 jle 2b
 inc edi
 mov eax,[rip+tb_box+12]
 add eax,3
 cmp edi,eax
 jle 1b
 LEAVE_
# tb_page: rcx = page, just drawn: its tables; its runs go to eb_x2, each with its cell
PROC tb_page,16
 LOC _q,0
 mov r12,rcx
 mov [rip+tb_xp],rcx
 mov rax,[rip+eb_tb+8]
 sub rax,[rip+eb_tb]
 shr rax,6
 mov [r12+XP_TB0],eax
 mov dword ptr [r12+XP_TBN],0
 cmp qword ptr [rip+ex_px],0
 je 90f
 cmp dword ptr [r12+XP_RN],0
 je 90f
 mov eax,[rip+ex_textin]
 or eax,[r12+XP_TR]
 mov [rip+tb_vis],eax
 xor eax,eax
 mov [rip+tb_nh],eax
 mov [rip+tb_nv],eax
 mov [rip+tb_full],eax
 inv tb_edges,0
 inv tb_edges,1
 cmp dword ptr [rip+tb_full],0
 jne 90f
 lea rbx,[rip+tb_sg]       # not the ones in pictures
 xor esi,esi
1: mov eax,[rbx+SG_A]
 mov ecx,[rbx+SG_P0]
 mov edx,[rbx+SG_B]
 mov r8d,[rbx+SG_P1]
 mov r9d,[rip+tb_nh]
 cmp esi,SGMAX
 jb 2f
 xchg eax,ecx
 xchg edx,r8d
 mov r9d,[rip+tb_nv]
 add r9d,SGMAX
2: cmp esi,r9d
 jae 3f
 mov [rbp+_q],eax
 mov [rbp+_q+4],ecx
 mov [rbp+_q+8],edx
 mov [rbp+_q+12],r8d
 lea rcx,[rbp+_q]
 mov edx,1
 call tb_pic
 mov [rbx+SG_OFF],eax
3: add rbx,32
 inc esi
 cmp esi,SGMAX*2
 jb 1b
 call tb_group
4: xor r15d,r15d            # the largest group left
 mov r14d,-1
 lea rbx,[rip+tb_sg]
 lea rdi,[rip+tb_rb]
 xor esi,esi
5: mov eax,[rbx+SG_N]
 mov ecx,[rbx+SG_M]
 cmp eax,2
 jb 7f
 test ecx,ecx
 jnz 6f
 cmp eax,3
 jb 7f
6: mov eax,[rdi+8]
 sub eax,[rdi]
 cmp eax,40
 jl 7f
 mov ecx,[rdi+12]
 sub ecx,[rdi+4]
 cmp ecx,20
 jl 7f
 imul eax,ecx
 cmp eax,r15d
 jbe 7f
 mov r15d,eax
 mov r14d,esi
7: add rbx,32
 add rdi,16
 inc esi
 cmp esi,SGMAX*2
 jb 5b
 cmp r14d,0
 jl 90f
 mov [rip+tb_root],r14d
 mov eax,r14d
 shl rax,4
 lea rdi,[rip+tb_rb]
 movups xmm0,[rdi+rax]
 movups [rip+tb_box],xmm0
 lea rbx,[rip+tb_sg]       # only its lines count now
 xor esi,esi
71: and dword ptr [rbx+SG_OFF],1
 mov ecx,esi
 call tb_find
 cmp eax,r14d
 je 72f
 or dword ptr [rbx+SG_OFF],2
72: add rbx,32
 inc esi
 cmp esi,SGMAX
 jne 73f
 lea rbx,[rip+tb_sg+SGMAX*32]
73: mov eax,[rip+tb_nh]
 cmp esi,SGMAX
 jae 74f
 cmp esi,eax
 jb 71b
 mov esi,SGMAX
 lea rbx,[rip+tb_sg+SGMAX*32]
74: mov eax,[rip+tb_nv]
 add eax,SGMAX
 cmp esi,eax
 jb 71b
 mov ebx,[r12+XP_TB0]      # not where one is already
 shl rbx,6
 add rbx,[rip+eb_tb]
 mov esi,[r12+XP_TBN]
75: dec esi
 js 76f
 .irp o,0,4,8,12
 mov eax,[rbx+\o]
 call tb_px
 mov [rbp+_q+\o],eax
 .endr
 add rbx,64
 mov eax,[rip+tb_box]
 cmp eax,[rbp+_q+8]
 jge 75b
 mov eax,[rip+tb_box+4]
 cmp eax,[rbp+_q+12]
 jge 75b
 mov eax,[rip+tb_box+8]
 cmp eax,[rbp+_q]
 jle 75b
 mov eax,[rip+tb_box+12]
 cmp eax,[rbp+_q+4]
 jle 75b
 jmp 8f
76: call tb_grid
 test eax,eax
 jz 8f
 call tb_cells
 cmp eax,2
 jb 8f
 call tb_write
 test eax,eax
 jz 8f
 inc dword ptr [r12+XP_TBN]
 cmp dword ptr [rip+ex_kind],1
 jne 8f
 cmp dword ptr [rip+tb_vis],0
 jne 8f
 call tb_erase
8: mov ecx,r14d            # done with that one
 shl rcx,5
 lea rbx,[rip+tb_sg]
 mov dword ptr [rbx+rcx+SG_N],0
 mov dword ptr [rbx+rcx+SG_M],0
 jmp 4b
90: call tb_copy
 LEAVE_
# tb_square: rcx = table, edx, r8d = row, column -> rax = the cell that has that square
tb_square:
 mov eax,[rcx+TB_C0]
 mov r9d,[rcx+TB_CN]
 shl rax,6
 add rax,[rip+eb_tc]
1: mov r10d,edx
 sub r10d,[rax+TC_ROW]
 cmp r10d,[rax+TC_RS]
 jae 2f
 mov r10d,r8d
 sub r10d,[rax+TC_COL]
 cmp r10d,[rax+TC_CS]
 jb 3f
2: add rax,64
 dec r9d
 jnz 1b
 sub rax,64
3: ret
# tb_at: ecx, edx = a point of the page, twips -> rax = the cell there, or 0; r8d = its number + 1
tb_at:
 mov rax,[rip+tb_xp]
 mov r9d,[rax+XP_TBN]
 mov r10d,[rax+XP_TB0]
 shl r10,6
 add r10,[rip+eb_tb]
1: dec r9d
 js 8f
 mov r8d,[r10+TB_C0]
 mov r11d,[r10+TB_CN]
 add r10,64
 mov eax,r8d
 shl rax,6
 add rax,[rip+eb_tc]
2: inc r8d
 cmp ecx,[rax]
 jl 3f
 cmp ecx,[rax+8]
 jge 3f
 cmp edx,[rax+4]
 jl 3f
 cmp edx,[rax+12]
 jl 9f
3: add rax,64
 dec r11d
 jnz 2b
 jmp 1b
8: xor eax,eax
 xor r8d,r8d
9: ret
# tb_copy: the runs of tb_xp to eb_x2; one that runs over the edge of its cell is cut at a blank
PROC tb_copy,96
 LOC _xr,0                 # the run, what is left of it
 LOC _cell,64
 LOC _w,72                 # width of its letters
 LOC _n0,80
 mov r12,[rip+tb_xp]
 mov ebx,[r12+XP_R0]
 shl rbx,6
 add rbx,[rip+eb_xr]
 mov r13d,[r12+XP_RN]
 mov rax,[rip+eb_x2+8]
 sub rax,[rip+eb_x2]
 shr rax,6
 mov [r12+XP_R0],eax
 mov dword ptr [r12+XP_RN],0
1: dec r13d
 js 8f
 lea rdi,[rbp+_xr]
 mov rsi,rbx
 mov ecx,8
 rep movsq
 add rbx,XRSZ
 mov dword ptr [rbp+_xr+XR_CELL],0
 cmp dword ptr [r12+XP_TBN],0
 je 6f
2: mov ecx,[rbp+_xr+XR_L]
 add ecx,[rbp+_xr+XR_R]
 sar ecx,1
 mov edx,[rbp+_xr+XR_CY]
 call tb_at
 mov [rbp+_xr+XR_CELL],r8d
 test dword ptr [rbp+_xr+XR_FL],XF_UP|XF_DOWN
 jnz 6f
 lea rcx,[rbp+_xr]
 call tb_trim
 mov ecx,[rbp+_xr+XR_R]    # where it starts
 sub ecx,[rbp+_xr+XR_L]
 mov eax,60
 cmp ecx,120
 jge 3f
 mov eax,ecx
 sar eax,1
3: mov ecx,[rbp+_xr+XR_L]
 add ecx,eax
 mov edx,[rbp+_xr+XR_CY]
 call tb_at
 test rax,rax
 jz 6f
 mov ecx,[rax+TC_R]
 add ecx,60
 cmp ecx,[rbp+_xr+XR_R]
 jge 5f
 mov [rbp+_cell],r8d
 mov ecx,[rax+TC_R]
 lea rdx,[rbp+_xr]
 call tb_cut               # -> eax = letters up to the blank, ecx = with the blanks, xmm0, xmm1 = there
 test eax,eax
 jz 6f
 mov esi,eax
 mov edi,ecx
 cvtsd2si r14d,xmm0
 cvtsd2si r15d,xmm1
 mov ecx,XRSZ              # the first part
 EB eb_x2
 mov ecx,XRSZ
 call eb_room
 inc dword ptr [r12+XP_RN]
 .irp o,0,16,32,48
 movups xmm0,[rbp+_xr+\o]
 movups [rax+\o],xmm0
 .endr
 mov [rax+XR_LEN],esi
 mov [rax+XR_R],r14d
 mov ecx,[rbp+_cell]
 mov [rax+XR_CELL],ecx
 sub [rbp+_xr+XR_LEN],edi  # and on with the rest
 mov [rbp+_xr+XR_L],r15d
 lea rax,[rdi+rdi]
 add [rbp+_xr+XR_TXT],rax
 jmp 2b
5: mov [rbp+_xr+XR_CELL],r8d
6: EB eb_x2
 mov ecx,XRSZ
 call eb_room
 inc dword ptr [r12+XP_RN]
 .irp o,0,16,32,48
 movups xmm0,[rbp+_xr+\o]
 movups [rax+\o],xmm0
 .endr
 jmp 1b
8: xor ebx,ebx              # the tables themselves
9: cmp ebx,[r12+XP_TBN]
 jae 99f
 mov esi,[r12+XP_TB0]
 add esi,ebx
 inc ebx
 EB eb_x2
 mov ecx,XRSZ
 call eb_room
 mov rdi,rax
 inc dword ptr [r12+XP_RN]
 xor eax,eax
 mov ecx,8
 rep stosq
 sub rdi,64
 mov eax,esi
 shl rax,6
 add rax,[rip+eb_tb]
 movups xmm0,[rax]
 movups [rdi],xmm0
 mov eax,[rax+TB_T]
 mov [rdi+XR_CY],eax
 mov dword ptr [rdi+XR_SZ],20
 mov dword ptr [rdi+XR_FL],XF_TAB
 mov [rdi+XR_COL],esi
 lea rax,[rip+tb_none]
 mov [rdi+XR_TXT],rax
 jmp 9b
99: LEAVE_
.section .rdata,"dr"
tb_none: .long 0,0
.text
# tb_width: rcx = run -> xmm0 = the width of its letters by the table of mask.s
PROC tb_width,16
 LOC _s,0
 mov rsi,[rcx+XR_TXT]
 mov edi,[rcx+XR_LEN]
 xorps xmm1,xmm1
 movsd [rbp+_s],xmm1
1: dec edi
 js 2f
 movzx eax,word ptr [rsi]
 add rsi,2
 call mk_cw
 addsd xmm0,[rbp+_s]
 movsd [rbp+_s],xmm0
 jmp 1b
2: movsd xmm0,[rbp+_s]
 LEAVE_
tb_blank:                  # eax = character -> equal when it is a blank
 cmp eax,32
 je 1f
 cmp eax,0xA0
 je 1f
 cmp eax,0x3000
1: ret
# tb_trim: rcx = run: without the blanks at its ends
PROC tb_trim,32
 LOC _u,0
 mov rbx,rcx
 cmp dword ptr [rbx+XR_LEN],1
 jle 9f
 call tb_width
 xorps xmm1,xmm1
 ucomisd xmm0,xmm1
 jbe 9f
 mov eax,[rbx+XR_R]
 sub eax,[rbx+XR_L]
 cvtsi2sd xmm1,eax
 divsd xmm1,xmm0
 movsd [rbp+_u],xmm1       # twips for each unit
1: cmp dword ptr [rbx+XR_LEN],1
 jle 9f
 mov rsi,[rbx+XR_TXT]
 movzx eax,word ptr [rsi]
 call tb_blank
 jne 2f
 call .Ltr_w
 add [rbx+XR_L],eax
 add qword ptr [rbx+XR_TXT],2
 dec dword ptr [rbx+XR_LEN]
 jmp 1b
2: cmp dword ptr [rbx+XR_LEN],1
 jle 9f
 mov ecx,[rbx+XR_LEN]
 movzx eax,word ptr [rsi+rcx*2-2]
 call tb_blank
 jne 9f
 call .Ltr_w
 sub [rbx+XR_R],eax
 dec dword ptr [rbx+XR_LEN]
 jmp 2b
9: LEAVE_
.Ltr_w:
 call mk_cw
 mulsd xmm0,[rbp+_u]
 cvtsd2si eax,xmm0
 ret
# tb_cut: ecx = x, rdx = run: the blank nearest to x -> eax = letters before it (0 none is near),
#  ecx = letters with it, xmm0, xmm1 = where it starts and ends
PROC tb_cut,80
 LOC _u,0
 LOC _x,8
 LOC _at,16
 LOC _b0,24
 LOC _b1,32
 LOC _d,40
 LOC _n0,48
 LOC _n1,52
 LOC _s,56
 mov rbx,rdx
 mov eax,ecx
 cvtsi2sd xmm0,eax
 movsd [rbp+_x],xmm0
 mov dword ptr [rbp+_n0],0
 mov eax,[rbx+XR_SZ]       # as near as three letters
 imul eax,eax,3
 cvtsi2sd xmm0,eax
 movsd [rbp+_d],xmm0
 mov rcx,rbx
 call tb_width
 xorps xmm1,xmm1
 ucomisd xmm0,xmm1
 jbe 9f
 mov eax,[rbx+XR_R]
 sub eax,[rbx+XR_L]
 cvtsi2sd xmm1,eax
 divsd xmm1,xmm0
 movsd [rbp+_u],xmm1
 mov eax,[rbx+XR_L]
 cvtsi2sd xmm0,eax
 movsd [rbp+_at],xmm0
 mov rsi,[rbx+XR_TXT]
 xor edi,edi
1: cmp edi,[rbx+XR_LEN]
 jae 9f
 movzx eax,word ptr [rsi+rdi*2]
 call tb_blank
 je 2f
 call .Lcu_step
 inc edi
 jmp 1b
2: mov r12d,edi             # a stretch of blanks
 movsd xmm0,[rbp+_at]
 movsd [rbp+_s],xmm0
3: call .Lcu_step
 inc edi
 cmp edi,[rbx+XR_LEN]
 jae 9f                    # (at the end: no cut)
 movzx eax,word ptr [rsi+rdi*2]
 call tb_blank
 je 3b
 test r12d,r12d
 jz 1b
 movsd xmm0,[rbp+_s]       # its middle to x
 addsd xmm0,[rbp+_at]
 mulsd xmm0,[rip+chalf]
 subsd xmm0,[rbp+_x]
 andpd xmm0,[rip+absmask]
 ucomisd xmm0,[rbp+_d]
 ja 1b
 movsd [rbp+_d],xmm0
 movsd xmm0,[rbp+_s]
 movsd [rbp+_b0],xmm0
 movsd xmm0,[rbp+_at]
 movsd [rbp+_b1],xmm0
 mov [rbp+_n0],r12d
 mov [rbp+_n1],edi
 jmp 1b
9: mov eax,[rbp+_n0]
 mov ecx,[rbp+_n1]
 movsd xmm0,[rbp+_b0]
 movsd xmm1,[rbp+_b1]
 LEAVE_
.Lcu_step:                 # eax = character: on past it
 call mk_cw
 mulsd xmm0,[rbp+_u]
 addsd xmm0,[rbp+_at]
 movsd [rbp+_at],xmm0
 ret
