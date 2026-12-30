# ============================================================================
#  find.s - finding text (Ctrl+F). A small box at the top right of the pages takes the
#  words; typing looks for them from the page shown, Enter / F3 goes on, Shift+Enter /
#  Shift+F3 goes back, Esc closes. The text of a page is the text of its runs (text.s)
#  without blanks and with small letters, so words split over runs are still found.
#  A hit is drawn as orange frames in page units, so zoom and scrolling keep it in place.
# ============================================================================
.set FD_MAX,65536          # characters of one page that are looked through
.set FD_RECTS,16

.data
 .p2align 3
 .globl fd_edit,fd_state,fd_page,fd_pos,fd_n,fd_rc
fd_edit: .quad 0           # the box, while it is open
fd_old: .quad 0            # its own window procedure
fd_t: .quad 0              # one page: characters, their run, their place in the run
fd_r: .quad 0
fd_c: .quad 0
fd_tbuf: .quad 0           # whose page that is: document, revision, page
fd_tgen: .long 0
fd_tpage: .long -1
fd_tn: .long 0
fd_hbuf: .quad 0           # the hit: document, revision, page, first character
fd_hgen: .long 0
fd_page: .long -1
fd_pos: .long 0
fd_state: .long 0          # 0 nothing yet, 1 found, 2 not found
fd_qn: .long 0
fd_n: .long 0
fd_x: .long 0              # the box in client pixels
fd_y: .long 0
fd_w: .long 0
fd_h: .long 0
.bss
 .p2align 3
fd_q: .skip 512            # the words, as they are compared
fd_raw: .skip 512
fd_msg: .skip 64
fd_rc: .skip FD_RECTS*32   # x0 y0 x1 y1 in page units (DIP)
.text

# fd_norm: eax = UTF-16 unit -> eax = as compared, 0 for a blank (leaf; uses r8)
fd_norm:
 cmp eax,32
 jbe 8f
 cmp eax,0xA0
 je 8f
 cmp eax,0x3000
 je 8f
 cmp eax,0x200B
 je 8f
 cmp eax,0xFEFF
 je 8f
 lea r8d,[rax-0x41]        # A-Z
 cmp r8d,25
 ja 2f
 add eax,32
 ret
2: lea r8d,[rax-0xFF21]    # full width A-Z and a-z
 cmp r8d,25
 ja 3f
 sub eax,0xFF21-0x61
 ret
3: lea r8d,[rax-0xFF41]
 cmp r8d,25
 ja 4f
 sub eax,0xFF41-0x61
4: ret
8: xor eax,eax
 ret

# fd_valid: -> eax = 1 when the hit belongs to the document shown now
fd_valid:
 xor eax,eax
 cmp dword ptr [rip+fd_page],0
 jl 9f
 mov rcx,[rip+docbuf]
 cmp rcx,[rip+fd_hbuf]
 jne 9f
 mov ecx,[rip+docgen]
 cmp ecx,[rip+fd_hgen]
 jne 9f
 cmp dword ptr [rip+npages],0
 je 9f
 mov eax,1
9: ret

# fd_build: ecx = page -> fd_t, fd_r, fd_c, fd_tn. eax = 1 when its text could be read
PROC fd_build
 mov ebx,ecx
 mov rax,[rip+docbuf]
 cmp rax,[rip+fd_tbuf]
 jne 2f
 mov eax,[rip+docgen]
 cmp eax,[rip+fd_tgen]
 jne 2f
 cmp ebx,[rip+fd_tpage]
 jne 2f
 mov eax,1
 LEAVE_
2: cmp qword ptr [rip+fd_t],0
 jne 21f
 inv VirtualAlloc,0,FD_MAX*10,0x3000,4
 test rax,rax
 jz 9f
 mov [rip+fd_t],rax
 add rax,FD_MAX*2
 mov [rip+fd_r],rax
 add rax,FD_MAX*4
 mov [rip+fd_c],rax
21: mov rax,[rip+docbuf]
 mov [rip+fd_tbuf],rax
 mov eax,[rip+docgen]
 mov [rip+fd_tgen],eax
 mov [rip+fd_tpage],ebx
 mov dword ptr [rip+fd_tn],0
 mov ecx,ebx
 call analyze
 test eax,eax
 jz 9f
 xor r12d,r12d             # run
 xor r13d,r13d             # characters kept
 mov r14,[rip+fd_t]
 mov r15,[rip+fd_r]
 mov rdi,[rip+fd_c]
3: cmp r12d,[rip+nruns]
 jae 8f
 lea rax,[rip+runlist]
 mov rsi,[rax+r12*8]
 mov ecx,[rsi+R_LEN]
 mov rsi,[rsi+R_TEXT]
 xor edx,edx
4: cmp edx,ecx
 jae 7f
 movzx eax,word ptr [rsi+rdx*2]
 call fd_norm
 test eax,eax
 jz 6f
 cmp r13d,FD_MAX
 jae 8f
 mov [r14+r13*2],ax
 mov [r15+r13*4],r12d
 mov [rdi+r13*4],edx
 inc r13d
6: inc edx
 jmp 4b
7: inc r12d
 jmp 3b
8: mov [rip+fd_tn],r13d
 mov eax,1
 LEAVE_
9: xor eax,eax
 LEAVE_

# fd_query: the words in the box -> fd_q, fd_qn
PROC fd_query
 mov dword ptr [rip+fd_qn],0
 mov rcx,[rip+fd_edit]
 test rcx,rcx
 jz 9f
 inv GetWindowTextW,rcx,+fd_raw,255
 mov r13d,eax
 xor ebx,ebx
 xor r12d,r12d
 lea rsi,[rip+fd_raw]
 lea rdi,[rip+fd_q]
2: cmp ebx,r13d
 jae 8f
 movzx eax,word ptr [rsi+rbx*2]
 call fd_norm
 inc ebx
 test eax,eax
 jz 2b
 mov [rdi+r12*2],ax
 inc r12d
 jmp 2b
8: mov [rip+fd_qn],r12d
9: LEAVE_

# fd_find: ecx = 1 the next hit, -1 the one before, 0 again from the hit (the words changed)
PROC fd_find,16
 LOC _km,0
 mov r15d,ecx
 call fd_query
 cmp dword ptr [rip+fd_qn],0
 jne 1f
 mov dword ptr [rip+fd_state],0 # nothing to look for
 mov dword ptr [rip+fd_page],-1
 call redraw
 LEAVE_
1: cmp dword ptr [rip+npages],0
 je 99f
 call fd_valid             # from the hit, or from the page shown
 test eax,eax
 jz 2f
 mov r12d,[rip+fd_page]
 mov r13d,[rip+fd_pos]
 add r13d,r15d
 jmp 3f
2: mov r12d,[rip+curpage]
 xor r13d,r13d
 test r15d,r15d
 jns 3f
 mov r13d,0x7FFFFFFF
3: STR rcx,"찾는 중"
 inv bz_begin,rcx,BZ_CAN|BZ_LOCK|BZ_KEYS
 mov ebx,[rip+npages]      # every page once, and the first again for the part before
 inc ebx
4: mov edx,[rip+npages]
 lea ecx,[rdx+1]
 sub ecx,ebx
 call bz_step
 test eax,eax
 jz 8f
 inv fd_build,r12
 mov eax,[rip+fd_tn]
 sub eax,[rip+fd_qn]
 js 6f
 mov [rbp+_km],eax
 test r15d,r15d
 js 5f
 test r13d,r13d            # forwards
 jns 41f
 xor r13d,r13d
41: cmp r13d,[rbp+_km]
 jg 6f
 call .Lfd_at
 je 7f
 inc r13d
 jmp 41b
5: cmp r13d,eax            # backwards
 jle 51f
 mov r13d,eax
51: test r13d,r13d
 js 6f
 call .Lfd_at
 je 7f
 dec r13d
 jmp 51b
6: test r15d,r15d          # the next page
 js 61f
 inc r12d
 cmp r12d,[rip+npages]
 jb 62f
 xor r12d,r12d
 jmp 62f
61: dec r12d
 jns 62f
 mov r12d,[rip+npages]
 dec r12d
62: xor r13d,r13d
 test r15d,r15d
 jns 63f
 mov r13d,0x7FFFFFFF
63: dec ebx
 jnz 4b
 mov dword ptr [rip+fd_state],2 # nowhere
 mov dword ptr [rip+fd_page],-1
81: call bz_end
 call redraw
 LEAVE_
8: test r15d,r15d          # given up: the hit there was stays, unless the words changed
 jnz 81b
 mov dword ptr [rip+fd_state],0
 mov dword ptr [rip+fd_page],-1
 jmp 81b
7: call bz_end
 mov [rip+fd_page],r12d
 mov [rip+fd_pos],r13d
 mov rax,[rip+docbuf]
 mov [rip+fd_hbuf],rax
 mov eax,[rip+docgen]
 mov [rip+fd_hgen],eax
 mov dword ptr [rip+fd_state],1
 call fd_rects
 call fd_show
 call redraw
99: LEAVE_
.Lfd_at:                   # r13d = place -> ZF set when the words are there
 push rsi
 push rdi
 mov rsi,[rip+fd_t]
 mov eax,r13d
 lea rsi,[rsi+rax*2]
 lea rdi,[rip+fd_q]
 mov ecx,[rip+fd_qn]
 repe cmpsw
 pop rdi
 pop rsi
 ret

# fd_rects: the frames of the hit, a piece of a run each, in page units
PROC fd_rects
 mov dword ptr [rip+fd_n],0
 mov ecx,[rip+fd_page]
 call analyze              # the matrix and the runs of that page
 test eax,eax
 jz 9f
 mov r12d,[rip+fd_pos]
 mov r13d,r12d
 add r13d,[rip+fd_qn]
 mov r14,[rip+fd_r]
 mov r15,[rip+fd_c]
2: cmp r12d,r13d
 jae 9f
 mov ebx,[r14+r12*4]       # the run, from its first character here to its last
 mov esi,[r15+r12*4]
 mov edi,r12d
3: lea eax,[rdi+1]
 cmp eax,r13d
 jae 4f
 cmp [r14+rax*4],ebx
 jne 4f
 mov edi,eax
 jmp 3b
4: mov ecx,[r15+rdi*4]
 lea rax,[rip+runlist]
 mov rdx,[rax+rbx*8]
 cvtsi2sd xmm4,dword ptr [rdx+R_LEN] # its box, shared out evenly among its characters
 movsd xmm5,[rdx+R_BOX+16]
 subsd xmm5,[rdx+R_BOX]
 cvtsi2sd xmm6,esi
 mulsd xmm6,xmm5
 divsd xmm6,xmm4
 addsd xmm6,[rdx+R_BOX]
 lea eax,[rcx+1]
 cvtsi2sd xmm7,eax
 mulsd xmm7,xmm5
 divsd xmm7,xmm4
 addsd xmm7,[rdx+R_BOX]
 movsd xmm8,[rdx+R_BOX+8]
 movsd xmm9,[rdx+R_BOX+24]
 movapd xmm0,xmm6
 movapd xmm1,xmm8
 call u2p
 movapd xmm10,xmm0
 movapd xmm11,xmm1
 movapd xmm0,xmm7
 movapd xmm1,xmm9
 call u2p
 movapd xmm2,xmm10
 minsd xmm2,xmm0
 maxsd xmm0,xmm10
 movapd xmm3,xmm11
 minsd xmm3,xmm1
 maxsd xmm1,xmm11
 mov eax,[rip+fd_n]
 cmp eax,FD_RECTS
 jae 5f
 shl eax,5
 lea rdx,[rip+fd_rc]
 movsd [rdx+rax],xmm2
 movsd [rdx+rax+8],xmm3
 movsd [rdx+rax+16],xmm0
 movsd [rdx+rax+24],xmm1
 inc dword ptr [rip+fd_n]
5: lea r12d,[rdi+1]
 jmp 2b
9: LEAVE_

# fd_show: scroll so that the hit is seen
PROC fd_show
 cmp dword ptr [rip+fd_n],0
 je 9f
 mov ebx,[rip+fd_page]
 mov [rip+pv_cur],ebx
 movsd xmm0,[rip+fd_rc+8]  # top and bottom in document pixels
 mulsd xmm0,[rip+scale]
 cvtsd2si r12d,xmm0
 movsd xmm0,[rip+fd_rc+24]
 mulsd xmm0,[rip+scale]
 cvtsd2si r13d,xmm0
 mov rcx,[rip+pgy]
 add r12d,[rcx+rbx*4]
 add r13d,[rcx+rbx*4]
 mov esi,[rip+clienth]
 sub esi,[rip+barh]
 mov eax,[rip+scrolly]
 cmp r12d,eax
 jl 2f
 add eax,esi
 cmp r13d,eax
 jle 3f
2: mov eax,esi             # a third from the top
 xor edx,edx
 mov ecx,3
 div ecx
 mov ecx,r12d
 sub ecx,eax
 mov [rip+scrolly],ecx
3: movsd xmm0,[rip+fd_rc]  # left and right
 mulsd xmm0,[rip+scale]
 cvtsd2si r14d,xmm0
 movsd xmm0,[rip+fd_rc+16]
 mulsd xmm0,[rip+scale]
 cvtsd2si r15d,xmm0
 mov rcx,[rip+pgx]
 add r14d,[rcx+rbx*4]
 add r15d,[rcx+rbx*4]
 mov eax,[rip+scrollx]
 cmp r14d,eax
 jl 4f
 add eax,[rip+vieww]
 cmp r15d,eax
 jle 5f
4: lea eax,[r14+r15]       # in the middle
 sar eax,1
 mov ecx,[rip+vieww]
 sar ecx,1
 sub eax,ecx
 mov [rip+scrollx],eax
5: call view_changed
9: LEAVE_

# fd_place: the box at the top right of the pages
PROC fd_place
 mov rbx,[rip+fd_edit]
 test rbx,rbx
 jz 9f
 SCALE esi,220
 SCALE edi,26
 SCALE r12d,14
 SCALE r13d,10
 mov eax,[rip+clientw]
 sub eax,esi
 sub eax,r12d
 mov [rip+fd_x],eax
 mov eax,[rip+barh]
 add eax,r13d
 mov [rip+fd_y],eax
 mov [rip+fd_w],esi
 mov [rip+fd_h],edi
 SCALE r12d,18             # the box: one line, in the middle of its frame
 mov eax,edi
 sub eax,r12d
 sar eax,1
 add eax,[rip+fd_y]
 mov r13d,eax
 mov r14d,[rip+fd_x]
 inc r14d
 sub esi,2
 inv SetWindowPos,rbx,0,r14,r13,rsi,r12,0x14
9: LEAVE_

# fd_open (Ctrl+F): the box, its words chosen
PROC fd_open
 cmp dword ptr [rip+npages],0
 je 9f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 inv edit_end,1
 mov rbx,[rip+fd_edit]
 test rbx,rbx
 jnz 5f
 STR rcx,"EDIT"
 call u8w
 mov r12,rax
 inv CreateWindowExW,0,r12,0,0x50000080,0,0,10,10,[rip+hwnd],101,[rip+hinst],0 # CHILD VISIBLE AUTOHSCROLL
 test rax,rax
 jz 9f
 mov rbx,rax
 mov [rip+fd_edit],rbx
 lea r8,[rip+fd_proc]
 inv SetWindowLongPtrW,rbx,~3,r8
 mov [rip+fd_old],rax
 inv SendMessageW,rbx,0x30,[rip+font_ui],1
 inv SendMessageW,rbx,0xC5,200,0 # EM_SETLIMITTEXT
 SCALE eax,4
 mov r12d,eax
 shl r12d,16
 or r12d,eax
 inv SendMessageW,rbx,0xD3,3,r12 # EM_SETMARGINS left and right
 call fd_place
5: inv SendMessageW,rbx,0xB1,0,~0 # all of it chosen
 inv SetFocus,rbx
 call redraw
9: LEAVE_
PROC fd_close
 mov rcx,[rip+fd_edit]
 test rcx,rcx
 jz 9f
 mov qword ptr [rip+fd_edit],0
 inv DestroyWindow,rcx
 mov dword ptr [rip+fd_state],0
 mov dword ptr [rip+fd_page],-1
 inv SetFocus,[rip+hwnd]
 call redraw
9: LEAVE_
# fd_command: ecx = 73 open, 74 next, 75 the one before
PROC fd_command
 cmp ecx,73
 je 2f
 cmp qword ptr [rip+fd_edit],0
 je 2f
 mov edx,1
 cmp ecx,75
 jne 3f
 mov edx,-1
3: inv fd_find,rdx
 LEAVE_
2: call fd_open
 LEAVE_

PROC fd_proc,16            # the box: Enter / F3 next, with Shift the one before, Esc closes
 LOC _l,0
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov [rbp+_l],r9
 cmp esi,0x100             # WM_KEYDOWN
 je 2f
 cmp esi,0x102             # WM_CHAR: no beep for these
 jne 8f
 cmp edi,13
 je 7f
 cmp edi,27
 je 7f
 jmp 8f
2: cmp edi,27
 jne 3f
 call fd_close
 jmp 7f
3: cmp edi,13
 je 4f
 cmp edi,0x72              # F3
 jne 8f
4: inv GetKeyState,16
 mov ecx,1
 test ax,ax
 jns 5f
 mov ecx,-1
5: inv fd_find,rcx
 jmp 7f
7: xor eax,eax
 LEAVE_
8: inv CallWindowProcW,[rip+fd_old],rbx,rsi,rdi,[rbp+_l]
 LEAVE_

# fd_paint: rcx = dc: the frames of the hit and the panel around the box
PROC fd_paint,48
 LOC _rc,0
 LOC _pen,16
 LOC _old,24
 mov r12,rcx
 call fd_valid
 test eax,eax
 jz 5f
 cmp dword ptr [rip+fd_state],1
 jne 5f
 inv GetStockObject,5      # NULL_BRUSH
 inv SelectObject,r12,rax
 SCALE edx,2
 inv CreatePen,0,edx,0x0A8CFF # orange
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov ebx,[rip+fd_page]
 call page_px
 call page_xy
 mov r14d,r8d
 mov r15d,r9d
 xor r13d,r13d
2: cmp r13d,[rip+fd_n]
 jae 4f
 mov eax,r13d
 shl eax,5
 lea rsi,[rip+fd_rc]
 add rsi,rax
 movsd xmm0,[rsi]
 mulsd xmm0,[rip+scale]
 cvtsd2si edx,xmm0
 add edx,r14d
 sub edx,2
 movsd xmm0,[rsi+8]
 mulsd xmm0,[rip+scale]
 cvtsd2si r8d,xmm0
 add r8d,r15d
 sub r8d,2
 movsd xmm0,[rsi+16]
 mulsd xmm0,[rip+scale]
 cvtsd2si r9d,xmm0
 add r9d,r14d
 add r9d,3
 movsd xmm0,[rsi+24]
 mulsd xmm0,[rip+scale]
 cvtsd2si eax,xmm0
 add eax,r15d
 add eax,3
 inv Rectangle,r12,rdx,r8,r9,rax
 inc r13d
 jmp 2b
4: inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_pen]
5: cmp qword ptr [rip+fd_edit],0 # the panel: what was found, left of the box
 je 9f
 SCALE esi,100
 SCALE edi,5
 mov eax,[rip+fd_x]
 sub eax,esi
 mov [rbp+_rc],eax
 mov eax,[rip+fd_y]
 sub eax,edi
 mov [rbp+_rc+4],eax
 mov eax,[rip+fd_x]
 add eax,[rip+fd_w]
 add eax,edi
 mov [rbp+_rc+8],eax
 mov eax,[rip+fd_y]
 add eax,[rip+fd_h]
 add eax,edi
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xC8C0B8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 mov eax,[rip+fd_x]        # the frame of the box
 mov [rbp+_rc],eax
 add eax,[rip+fd_w]
 mov [rbp+_rc+8],eax
 mov eax,[rip+fd_y]
 mov [rbp+_rc+4],eax
 add eax,[rip+fd_h]
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xD8D0C8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,0xFFFFFF
 SCALE ecx,6               # the text: right aligned before the box
 mov eax,[rip+fd_x]
 sub eax,esi
 mov [rbp+_rc],eax
 mov eax,[rip+fd_x]
 sub eax,ecx
 mov [rbp+_rc+8],eax
 mov eax,[rip+fd_y]
 mov [rbp+_rc+4],eax
 add eax,[rip+fd_h]
 mov [rbp+_rc+12],eax
 inv SelectObject,r12,[rip+font_ui]
 inv SetBkMode,r12,1
 cmp dword ptr [rip+fd_state],2
 jne 6f
 inv SetTextColor,r12,0x2B2BD6
 STR rcx,"찾을 수 없음"
 call u8w
 jmp 8f
6: inv SetTextColor,r12,0x8A827C
 call fd_valid
 test eax,eax
 jz 7f
 cmp dword ptr [rip+fd_state],1
 jne 7f
 mov ebx,[rip+fd_page]
 inc ebx
 STR rcx,"%u쪽"
 call u8w
 inv wsprintfW,+fd_msg,rax,rbx
 lea rax,[rip+fd_msg]
 jmp 8f
7: STR rcx,"찾기"
 call u8w
8: inv DrawTextW,r12,rax,~0,_rc,0x26 # right, middle, one line
9: LEAVE_
