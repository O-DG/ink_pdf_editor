# ============================================================================
#  pick.s - choosing without changing, in the select state (no tool):
#  - a click on a line of text chooses the line (a blue frame); a double click, Enter or F2
#    opens it for editing, Ctrl+C copies it
#  - a drag from an empty place draws a box: the objects wholly inside it are chosen; with
#    several, Delete takes them all away and Esc lets them go
#  Moving and resizing stay with an object that was already chosen (select.s).
# ============================================================================

.set MS_MAX,64

.data
 .p2align 3
 .globl tl_on,ms_n,bd_rc,pk_dbl
pk_dbl: .long 0            # the press is the second of a double click
tl_buf: .quad 0            # the chosen line: document, revision, page, frame in page units
tl_gen: .long 0
tl_on: .long 0
tl_page: .long 0
tl_len: .long 0
 .p2align 3
tl_rc: .double 0,0,0,0      # user space
ms_n: .long 0              # objects chosen together: their stream numbers on page ms_page
ms_page: .long -1
ms_gen: .long -1
bd_rc: .long 0,0,0,0       # the box being drawn: where it began, where the pointer is
ms_num: .fill MS_MAX,4,0
.bss
 .p2align 3
tl_text: .skip 4002*2
.text

# pk_clear: nothing chosen here any more
pk_clear:
 mov dword ptr [rip+cs_n],0
 mov dword ptr [rip+tl_on],0
 mov dword ptr [rip+ms_n],0
 ret
# tl_valid: -> eax = 1 when the chosen line belongs to the document shown
tl_valid:
 xor eax,eax
 cmp dword ptr [rip+tl_on],0
 je 9f
 mov rcx,[rip+docbuf]
 cmp rcx,[rip+tl_buf]
 jne 9f
 mov ecx,[rip+docgen]
 cmp ecx,[rip+tl_gen]
 jne 9f
 mov eax,1
9: ret

# tl_pick: rax = run under the pointer on page an_page: its line is chosen
PROC tl_pick
 mov rcx,rax
 call group                # grpbox, grptext, grplen
 mov dword ptr [rip+hov_on],0
 mov eax,[rip+an_page]
 mov [rip+tl_page],eax
 mov rax,[rip+docbuf]
 mov [rip+tl_buf],rax
 mov eax,[rip+docgen]
 mov [rip+tl_gen],eax
 movups xmm0,[rip+grpbox]  # the frame in user space
 movups [rip+tl_rc],xmm0
 movups xmm0,[rip+grpbox+16]
 movups [rip+tl_rc+16],xmm0
 mov ecx,[rip+grplen]
 cmp ecx,4000
 jbe 2f
 mov ecx,4000
2: mov [rip+tl_len],ecx
 lea rsi,[rip+grptext]
 lea rdi,[rip+tl_text]
 rep movsw
 mov word ptr [rdi],0
 mov dword ptr [rip+tl_on],1
 call redraw
 LEAVE_

# tl_rect: rcx = RECT*: the chosen line in client pixels
PROC tl_rect
 mov rsi,rcx
 mov ebx,[rip+tl_page]
 movsd xmm0,[rip+tl_rc]
 movsd xmm1,[rip+tl_rc+8]
 call user2client
 mov r12d,eax
 mov r13d,edx
 movsd xmm0,[rip+tl_rc+16]
 movsd xmm1,[rip+tl_rc+24]
 call user2client
 cmp eax,r12d
 jge 2f
 xchg eax,r12d
2: cmp edx,r13d
 jge 3f
 xchg edx,r13d
3: mov [rsi],r12d
 mov [rsi+4],r13d
 mov [rsi+8],eax
 mov [rsi+12],edx
 LEAVE_

# tl_edit (Enter, F2): the chosen line opens for editing. eax = 1 when there was one
PROC tl_edit,16
 LOC _rc,0
 call tl_valid
 test eax,eax
 jz 9f
 cmp dword ptr [rip+mode],M_HAND
 jne 8f
 inv tl_rect,_rc
 mov ecx,[rbp+_rc]
 add ecx,[rbp+_rc+8]
 sar ecx,1
 mov edx,[rbp+_rc+4]
 add edx,[rbp+_rc+12]
 sar edx,1
 mov dword ptr [rip+tl_on],0
 inv text_click,rcx,rdx
 mov eax,1
 LEAVE_
8: xor eax,eax
9: LEAVE_

# tl_copy (Ctrl+C): the chosen line to the clipboard
PROC tl_copy
 call tl_valid
 test eax,eax
 jz 9f
 mov ebx,[rip+tl_len]
 lea edx,[rbx*2+2]
 inv GlobalAlloc,2,rdx     # GMEM_MOVEABLE
 test rax,rax
 jz 9f
 mov r12,rax
 inv GlobalLock,r12
 mov rdi,rax
 lea rsi,[rip+tl_text]
 mov ecx,ebx
 rep movsw
 mov word ptr [rdi],0
 inv GlobalUnlock,r12
 inv OpenClipboard,[rip+hwnd]
 test eax,eax
 jz 8f
 inv EmptyClipboard
 inv SetClipboardData,13,r12 # CF_UNICODETEXT: the clipboard owns it now
 inv CloseClipboard
 LEAVE_
8: inv GlobalFree,r12
9: LEAVE_

# band_start: ecx, edx = where a drag on an empty place began
PROC band_start
 mov [rip+bd_rc],ecx
 mov [rip+bd_rc+4],edx
 mov [rip+bd_rc+8],ecx
 mov [rip+bd_rc+12],edx
 mov dword ptr [rip+drag],D_BAND
 inv SetCapture,[rip+hwnd]
 LEAVE_
PROC band_move             # ecx, edx = the pointer
 mov [rip+bd_rc+8],ecx
 mov [rip+bd_rc+12],edx
 call redraw
 LEAVE_
# band_norm: -> r12d, r13d, r14d, r15d = left, top, right, bottom of the box
band_norm:
 mov r12d,[rip+bd_rc]
 mov r14d,[rip+bd_rc+8]
 cmp r12d,r14d
 jle 2f
 xchg r12d,r14d
2: mov r13d,[rip+bd_rc+4]
 mov r15d,[rip+bd_rc+12]
 cmp r13d,r15d
 jle 3f
 xchg r13d,r15d
3: ret
# band_up: the box let go: the objects inside it are chosen
PROC band_up,32
 LOC _rc,0
 call band_norm
 mov eax,r14d
 sub eax,r12d
 mov ecx,r15d
 sub ecx,r13d
 or eax,ecx
 cmp eax,4                 # hardly moved: a click on nothing
 jb 8f
 lea ecx,[r12+r14]         # the page under its middle
 sar ecx,1
 lea edx,[r13+r15]
 sar edx,1
 call pick_page
 test eax,eax
 jns 2f
 mov ecx,[rip+bd_rc]       # or where it began
 mov edx,[rip+bd_rc+4]
 call pick_page
 test eax,eax
 js 8f
2: mov ebx,eax
 mov ecx,eax
 call ob_ensure
 cmp ebx,[rip+ob_page]
 jne 8f
 mov dword ptr [rip+ms_n],0
 mov [rip+ms_page],ebx
 mov eax,[rip+docgen]
 mov [rip+ms_gen],eax
 xor esi,esi
3: cmp esi,[rip+ob_n]
 jae 6f
 inv ob_crect,rsi,_rc
 cmp [rbp+_rc],r12d
 jl 5f
 cmp [rbp+_rc+4],r13d
 jl 5f
 cmp [rbp+_rc+8],r14d
 jg 5f
 cmp [rbp+_rc+12],r15d
 jg 5f
 mov eax,[rip+ms_n]
 cmp eax,MS_MAX
 jae 6f
 mov edi,eax
 mov eax,esi
 call ob_rec
 mov eax,[rax+OB_NUM]
 lea rcx,[rip+ms_num]
 mov [rcx+rdi*4],eax
 mov [rip+ob_sel],esi      # (the last one, for one alone)
 inc dword ptr [rip+ms_n]
5: inc esi
 jmp 3b
6: call cs_band            # the text and pictures in the box
 cmp dword ptr [rip+ms_n],1
 jne 7f
 mov dword ptr [rip+ms_n],0 # one: the usual selection with its corners
 mov [rip+ob_selpg],ebx
 mov eax,[rip+ms_num]
 mov [rip+ob_selnum],eax
 jmp 8f
7: mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
8: call redraw
 LEAVE_

# ms_index: eax = object index on ob_page -> ZF set when it is among the chosen ones
ms_index:
 call ob_rec
 mov eax,[rax+OB_NUM]
 lea rcx,[rip+ms_num]
 mov edx,[rip+ms_n]
2: dec edx
 js 3f
 cmp [rcx+rdx*4],eax
 jne 2b
 ret                       # ZF set
3: or edx,1                # ZF clear
 ret

# ms_delete (Delete): every chosen object goes. eax = 1 when there were several
PROC ms_delete
 xor eax,eax
 cmp dword ptr [rip+ms_n],0
 je 9f
 mov eax,[rip+docgen]
 cmp eax,[rip+ms_gen]
 jne 8f
 lea rax,[rip+ms_del_g]     # one edit: one undo brings them all back
 call do_edit
 mov dword ptr [rip+ob_e_in],0 # (also when it failed half way)
8: mov dword ptr [rip+ms_n],0
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
 call ob_fresh
 call redraw
 mov eax,1
9: LEAVE_

# ms_del_g (guarded, from do_edit): every chosen object deleted in one revision
PROC ms_del_g
 call tx_begin
 mov dword ptr [rip+ob_e_in],1
 xor ebx,ebx
2: cmp ebx,[rip+ms_n]
 jae 8f
 lea rax,[rip+ms_num]
 mov eax,[rax+rbx*4]
 mov [rip+ob_e_num],eax
 mov dword ptr [rip+ob_e_mode],2
 call ob_edit_g
 inc ebx
 jmp 2b
8: mov dword ptr [rip+ob_e_in],0
 call tx_end
 LEAVE_

# pk_paint: rcx = dc: the chosen line, the objects chosen together, the box being drawn
PROC pk_paint,64
 LOC _rc,0
 LOC _pen,16
 LOC _old,24
 mov r12,rcx
 call sel_ok
 jne 9f
 inv GetStockObject,5      # NULL_BRUSH
 inv SelectObject,r12,rax
 call tl_valid
 test eax,eax
 jz 3f
 inv tl_rect,_rc
 mov r8d,0xD07828
 xor r9d,r9d
 call .Lpk_box
3: cmp dword ptr [rip+ms_n],0 # objects chosen together
 je 5f
 mov eax,[rip+ms_page]
 cmp eax,[rip+ob_page]
 jne 5f
 mov eax,[rip+docgen]
 cmp eax,[rip+ms_gen]
 jne 5f
 xor r13d,r13d
4: cmp r13d,[rip+ob_n]
 jae 5f
 mov eax,r13d
 call ms_index
 jne 41f
 inv ob_crect,r13,_rc
 mov r8d,0xD07828
 xor r9d,r9d
 call .Lpk_box
41: inc r13d
 jmp 4b
5: call cs_valid           # text and pictures chosen: tinted like a highlight
 test eax,eax
 jz 6f
 inv analyze,"dword ptr [rip+cs_page]"
 test eax,eax
 jz 74f
 inv CreateSolidBrush,0xFFD9A8
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 xor esi,esi
 mov ebx,[rip+nruns]
 add ebx,[rip+nimg]
85: cmp esi,ebx
 jae 86f
 cmp esi,[rip+nruns]
 jae 81f
 lea rdx,[rip+runlist]
 mov rax,[rdx+rsi*8]
 inc esi
 cmp dword ptr [rax+R_LEN],0
 je 85b
 add rax,R_BOX
 jmp 82f
81: mov eax,esi
 sub eax,[rip+nruns]
 shl eax,5
 lea rdx,[rip+imglist]
 add rax,rdx
 inc esi
82: mov rdi,rax
 call cs_inany
 test eax,eax
 jz 85b
 movsd xmm0,[rdi]
 movsd xmm1,[rdi+8]
 push rbx
 mov ebx,[rip+cs_page]
 call user2client
 pop rbx
 mov [rbp+_rc],eax
 mov [rbp+_rc+4],edx
 movsd xmm0,[rdi+16]
 movsd xmm1,[rdi+24]
 push rbx
 mov ebx,[rip+cs_page]
 call user2client
 pop rbx
 mov [rbp+_rc+8],eax
 mov [rbp+_rc+12],edx
 mov eax,[rbp+_rc]
 mov ecx,[rbp+_rc+8]
 cmp eax,ecx
 jle 83f
 mov [rbp+_rc],ecx
 mov [rbp+_rc+8],eax
83: mov eax,[rbp+_rc+4]
 mov ecx,[rbp+_rc+12]
 cmp eax,ecx
 jle 84f
 mov [rbp+_rc+4],ecx
 mov [rbp+_rc+12],eax
84: mov r9d,[rbp+_rc+8]
 sub r9d,[rbp+_rc]
 mov eax,[rbp+_rc+12]
 sub eax,[rbp+_rc+4]
 inv PatBlt,r12,"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]",r9,rax,0xA000C9
 jmp 85b
86: inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_pen]
 jmp 6f
74: xor r13d,r13d          # (the page could not be read: frames instead)
7: cmp r13d,[rip+cs_n]
 jae 6f
 mov eax,r13d
 shl eax,5
 lea r14,[rip+cs_r]
 add r14,rax
 movsd xmm0,[r14]
 movsd xmm1,[r14+8]
 mov ebx,[rip+cs_page]
 call user2client
 mov [rbp+_rc],eax
 mov [rbp+_rc+4],edx
 movsd xmm0,[r14+16]
 movsd xmm1,[r14+24]
 mov ebx,[rip+cs_page]
 call user2client
 mov [rbp+_rc+8],eax
 mov [rbp+_rc+12],edx
 mov eax,[rbp+_rc]
 mov ecx,[rbp+_rc+8]
 cmp eax,ecx
 jle 71f
 mov [rbp+_rc],ecx
 mov [rbp+_rc+8],eax
71: mov eax,[rbp+_rc+4]
 mov ecx,[rbp+_rc+12]
 cmp eax,ecx
 jle 72f
 mov [rbp+_rc+4],ecx
 mov [rbp+_rc+12],eax
72: mov r8d,0xD07828
 xor r9d,r9d
 call .Lpk_box
 inc r13d
 jmp 7b
6: cmp dword ptr [rip+drag],D_BAND # the box being drawn
 jne 9f
 mov eax,[rip+bd_rc]
 mov ecx,[rip+bd_rc+8]
 mov edx,eax
 cmp eax,ecx
 cmovg eax,ecx
 cmovg ecx,edx
 mov [rbp+_rc],eax
 mov [rbp+_rc+8],ecx
 mov eax,[rip+bd_rc+4]
 mov ecx,[rip+bd_rc+12]
 mov edx,eax
 cmp eax,ecx
 cmovg eax,ecx
 cmovg ecx,edx
 mov [rbp+_rc+4],eax
 mov [rbp+_rc+12],ecx
 mov r8d,0xD07828
 mov r9d,2                 # PS_DOT
 call .Lpk_box
9: LEAVE_
.Lpk_box:                  # _rc, r8d = colour, r9d = pen style
 push rbx
 sub rsp,48
 mov ebx,r8d
 SCALE edx,2
 cmp r9d,0
 je 2f
 mov edx,1
2: inv CreatePen,r9,rdx,rbx
 mov [rbp+_pen],rax
 inv SelectObject,r12,rax
 mov [rbp+_old],rax
 mov edx,[rbp+_rc]
 sub edx,3
 mov r8d,[rbp+_rc+4]
 sub r8d,3
 mov r9d,[rbp+_rc+8]
 add r9d,3
 mov eax,[rbp+_rc+12]
 add eax,3
 inv Rectangle,r12,rdx,r8,r9,rax
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_pen]
 add rsp,48
 pop rbx
 ret

# ---- several objects: Shift / Ctrl + click adds one, Ctrl+C copies, Ctrl+V pastes ----------
.data
 .p2align 3
cp_dx: .double 0
cp_dy: .double 0
cp_n: .long 0              # the copied objects (stream numbers) and the page they are on
cp_page: .long 0
cp_k: .long 0              # pastes so far: each lands a little further on
cp_num: .fill MS_MAX,4,0
cp_new: .fill MS_MAX+1,4,0 # the streams a paste made: the wrapper, then one per object
.text
# mods_down: -> eax = 1 while Shift or Ctrl is held
mods_down:
 sub rsp,40
 mov ecx,16
 call GetKeyState
 test ax,ax
 js 1f
 mov ecx,17
 call GetKeyState
 test ax,ax
 js 1f
 xor eax,eax
 jmp 2f
1: mov eax,1
2: add rsp,40
 ret
# ms_toggle: eax = object index on ob_page: it joins the chosen ones, or leaves them
ms_toggle:
 call ob_rec
 mov r9d,[rax+OB_NUM]
 mov eax,[rip+ob_page]
 cmp eax,[rip+ms_page]
 jne 1f
 mov eax,[rip+docgen]
 cmp eax,[rip+ms_gen]
 jne 1f
 cmp dword ptr [rip+ms_n],0
 jne 4f
1: mov dword ptr [rip+ms_n],0
 cmp dword ptr [rip+ob_sel],0 # the object chosen alone so far starts the set
 jl 4f
 mov eax,[rip+ob_selpg]
 cmp eax,[rip+ob_page]
 jne 4f
 mov eax,[rip+ob_selnum]
 mov [rip+ms_num],eax
 mov dword ptr [rip+ms_n],1
4: lea rcx,[rip+ms_num]
 mov edx,[rip+ms_n]
5: dec edx
 js 6f
 cmp [rcx+rdx*4],r9d
 jne 5b
 mov eax,[rip+ms_n]       # in it already: out
 dec eax
 mov r8d,[rcx+rax*4]
 mov [rcx+rdx*4],r8d
 mov [rip+ms_n],eax
 jmp 7f
6: mov eax,[rip+ms_n]
 cmp eax,MS_MAX
 jae 7f
 mov [rcx+rax*4],r9d
 inc dword ptr [rip+ms_n]
7: mov eax,[rip+ob_page]
 mov [rip+ms_page],eax
 mov eax,[rip+docgen]
 mov [rip+ms_gen],eax
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
 mov dword ptr [rip+tl_on],0
 ret

# pk_copy (Ctrl+C): the chosen line as text, or the chosen objects kept for a paste
PROC pk_copy
 call tl_valid
 test eax,eax
 jz 2f
 call tl_copy
 LEAVE_
2: call cs_valid           # chosen text and pictures: to the clipboard
 test eax,eax
 jz 21f
 call cs_copy
21: cmp dword ptr [rip+ms_n],0
 je 3f
 mov eax,[rip+docgen]
 cmp eax,[rip+ms_gen]
 jne 9f
 mov ecx,[rip+ms_n]
 mov [rip+cp_n],ecx
 mov eax,[rip+ms_page]
 mov [rip+cp_page],eax
 lea rsi,[rip+ms_num]
 lea rdi,[rip+cp_num]
 rep movsd
 mov dword ptr [rip+cp_k],0
 LEAVE_
3: mov eax,[rip+ob_sel]
 test eax,eax
 js 9f
 mov ecx,[rip+ob_selpg]
 test ecx,ecx
 js 9f
 mov [rip+cp_page],ecx
 mov eax,[rip+ob_selnum]
 mov [rip+cp_num],eax
 mov dword ptr [rip+cp_n],1
 mov dword ptr [rip+cp_k],0
9: LEAVE_

# pk_paste (Ctrl+V): the copied objects again on their page, a little to the side
PROC pk_paste
 cmp dword ptr [rip+cp_n],0
 je 9f
 inc dword ptr [rip+cp_k]
 mov eax,[rip+cp_k]
 imul eax,eax,14
 cvtsi2sd xmm0,eax
 movsd [rip+cp_dx],xmm0
 xorpd xmm1,xmm1
 subsd xmm1,xmm0
 movsd [rip+cp_dy],xmm1
 inv need_page,"dword ptr [rip+cp_page]"
 test eax,eax
 jz 9f
 lea rax,[rip+ed_paste]
 call do_edit
 test eax,eax
 jz 9f
 mov dword ptr [rip+tl_on],0
 mov ecx,[rip+cp_page]
 cmp dword ptr [rip+cp_n],1
 jne 5f
 mov [rip+ob_selpg],ecx    # one: chosen as usual, with its corners
 mov eax,[rip+cp_new+4]
 mov [rip+ob_selnum],eax
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ms_n],0
 call ob_fresh
 jmp 8f
5: mov [rip+ms_page],ecx   # several: all of them are chosen
 mov eax,[rip+docgen]
 mov [rip+ms_gen],eax
 mov ecx,[rip+cp_n]
 mov [rip+ms_n],ecx
 lea rsi,[rip+cp_new+4]
 lea rdi,[rip+ms_num]
 rep movsd
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
 inv ob_ensure,"dword ptr [rip+cp_page]"
8: call redraw
9: LEAVE_

# ed_paste (from do_edit): a stream for each copied object, its drawing again behind a
#  translation. The page gets all of them in one go
PROC ed_paste
 call tx_begin
 xor ebx,ebx
1: call newnum
 lea rdx,[rip+cp_new]
 mov [rdx+rbx*4],eax
 inc ebx
 cmp ebx,[rip+cp_n]
 jbe 1b
 mov eax,[rip+cp_new]
 call tx_obj
 call st_begin
 call st_data
 WS "q\n"
 call st_end
 mov eax,[rip+pg_num]
 call tx_obj
 WS "<< "
 lea rdx,[rip+sk_contents]
 inv dict_copy,[rip+pg_ptr],rdx
 WS "/Contents ["
 mov eax,[rip+cp_new]
 call wref
 mov rax,[rip+pg_ptr]
 DGET Contents
 mov rbx,rax
 call resolve
 test rax,rax
 jz 6f
 mov rsi,rax
 call skipws
 cmp al,'['
 je 3f
 mov rsi,rbx
 mov rbx,rsi
 call skipval
 mov rcx,rsi
 jmp 4f
3: lea rbx,[rsi+1]
 call skipval
 lea rcx,[rsi-1]
4: mov rdx,rbx
 sub rcx,rbx
 call wmem
6: xor r12d,r12d
7: cmp r12d,[rip+cp_n]
 jae 71f
 WS " "
 lea rdx,[rip+cp_new+4]
 mov eax,[rdx+r12*4]
 call wref
 inc r12d
 jmp 7b
71: WS "]\n>>\nendobj\n"
 xor r12d,r12d
8: cmp r12d,[rip+cp_n]
 jae 89f
 lea rdx,[rip+cp_new+4]
 mov eax,[rdx+r12*4]
 call tx_obj
 call st_begin
 call st_data
 test r12d,r12d
 jnz 81f
 mov ebx,[rip+pg_qdepth]  # the first one closes what the page left open
82: WS "\nQ"
 dec ebx
 jns 82b
 jmp 83f
81: WS "\nQ"
83: WS "\nq\n1 0 0 1 "
 movsd xmm0,[rip+cp_dx]
 call wnum
 movsd xmm0,[rip+cp_dy]
 call wnum
 WS "cm\n"
 lea rdx,[rip+cp_num]
 mov eax,[rdx+r12*4]
 shl rax,4
 add rax,[rip+objtab]
 mov rcx,[rax]
 test rcx,rcx
 jnz 84f
 THROW E_STRUCT
84: inv decode,rcx
 mov r13,rax
 lea r14,[rax+rdx]
 mov rsi,r13
85: call lex               # behind "Q .. Q q"
 cmp eax,T_KEY
 jne 86f
 cmp byte ptr [rdx],'Q'
 je 85b
 cmp byte ptr [rdx],'q'
 je 87f
86: THROW E_STRUCT
87: mov r15,rsi
 xor ebx,ebx
88: cmp r14,r15            # up to its own closing Q (not the q a paste may have added)
 jbe 880f
 movzx eax,byte ptr [r14-1]
 cmp eax,32
 jbe 881f
 test ebx,ebx
 jnz 880f
 cmp eax,'q'
 jne 880f
 mov ebx,1
881: dec r14
 jmp 88b
880: mov rdx,r15
 mov rcx,r14
 sub rcx,r15
 call wmem
 WS "\n"
 lea eax,[r12+1]
 cmp eax,[rip+cp_n]
 jae 882f
 WS "q\n"
882: call st_end
 inc r12d
 jmp 8b
89: call tx_end
 LEAVE_

# pk_all (Ctrl+A): every object of the first page in view is chosen
PROC pk_all
 cmp dword ptr [rip+npages],0
 je 9f
 mov ebx,[rip+vis0]
 inv ob_ensure,rbx
 test eax,eax
 jz 9f
 mov dword ptr [rip+tl_on],0
 mov dword ptr [rip+ms_n],0
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
 xor esi,esi
2: cmp esi,[rip+ob_n]
 jae 3f
 cmp esi,MS_MAX
 jae 3f
 mov eax,esi
 call ob_rec
 mov eax,[rax+OB_NUM]
 lea rcx,[rip+ms_num]
 mov [rcx+rsi*4],eax
 inc esi
 jmp 2b
3: mov [rip+ms_n],esi
 mov [rip+ms_page],ebx
 mov eax,[rip+docgen]
 mov [rip+ms_gen],eax
 mov dword ptr [rip+cs_n],0 # and all the text and pictures of the page
 call page_px
 mov r14d,eax
 mov r15d,edx
 call page_xy
 mov r12d,r8d
 mov r13d,r9d
 add r14d,r12d
 add r15d,r13d
 call cs_band
 call redraw
9: LEAVE_

# ---- text and pictures chosen together: rectangles on a page, copied to the clipboard ---
# A rectangle (user space) holds the text runs and pictures whose centres lie in it: a line
# chosen with Shift/Ctrl, a picture chosen so, or a box drawn over the page
.set CS_MAX,64
.data
 .p2align 3
cs_half: .double 0.5
cs_n: .long 0
cs_page: .long 0
cs_gen: .long -1
.bss
 .p2align 4
cs_r: .skip CS_MAX*32
cs_sel: .skip 2048*8
cs_text: .skip 0x10000*2
.text
# cs_valid: -> eax = 1 when rectangles are chosen on the document shown
cs_valid:
 xor eax,eax
 cmp dword ptr [rip+cs_n],0
 je 9f
 mov ecx,[rip+docgen]
 cmp ecx,[rip+cs_gen]
 jne 9f
 mov eax,1
9: ret
# cs_add: ecx = page, rdx = rectangle (4 doubles, user space)
cs_add:
 mov eax,[rip+docgen]
 cmp dword ptr [rip+cs_n],0
 je 1f
 cmp ecx,[rip+cs_page]
 jne 1f
 cmp eax,[rip+cs_gen]
 je 2f
1: mov dword ptr [rip+cs_n],0
2: mov [rip+cs_page],ecx
 mov [rip+cs_gen],eax
 mov eax,[rip+cs_n]
 cmp eax,CS_MAX
 jae 9f
 shl eax,5
 lea r8,[rip+cs_r]
 movups xmm0,[rdx]
 movups xmm1,[rdx+16]
 movups [r8+rax],xmm0
 movups [r8+rax+16],xmm1
 inc dword ptr [rip+cs_n]
9: ret
# cs_toggle: as cs_add, but a rectangle that is there already goes out
cs_toggle:
 mov eax,[rip+docgen]
 cmp dword ptr [rip+cs_n],0
 je 5f
 cmp ecx,[rip+cs_page]
 jne 5f
 cmp eax,[rip+cs_gen]
 jne 5f
 mov r9d,[rip+cs_n]
 lea r8,[rip+cs_r]
1: dec r9d
 js 5f
 mov eax,r9d
 shl eax,5
 lea r10,[r8+rax]
 mov rax,[rdx]
 cmp rax,[r10]
 jne 1b
 mov rax,[rdx+8]
 cmp rax,[r10+8]
 jne 1b
 mov rax,[rdx+16]
 cmp rax,[r10+16]
 jne 1b
 mov rax,[rdx+24]
 cmp rax,[r10+24]
 jne 1b
 mov eax,[rip+cs_n]       # found: the last one takes its place
 dec eax
 mov [rip+cs_n],eax
 shl eax,5
 movups xmm0,[r8+rax]
 movups xmm1,[r8+rax+16]
 movups [r10],xmm0
 movups [r10+16],xmm1
 ret
5: jmp cs_add
# cs_in1: rax = box (4 doubles), r9 = rectangle -> eax = 1 when the centre of the box is inside
cs_in1:
 movsd xmm0,[rax]
 addsd xmm0,[rax+16]
 mulsd xmm0,[rip+cs_half]
 ucomisd xmm0,[r9]
 jb 9f
 ucomisd xmm0,[r9+16]
 ja 9f
 movsd xmm0,[rax+8]
 addsd xmm0,[rax+24]
 mulsd xmm0,[rip+cs_half]
 ucomisd xmm0,[r9+8]
 jb 9f
 ucomisd xmm0,[r9+24]
 ja 9f
 mov eax,1
 ret
9: xor eax,eax
 ret
# cs_inany: rax = box -> eax = 1 when its centre is in one of the chosen rectangles
cs_inany:
 mov r8,rax
 xor r10d,r10d
1: cmp r10d,[rip+cs_n]
 jae 8f
 mov eax,r10d
 shl eax,5
 lea r9,[rip+cs_r]
 add r9,rax
 mov rax,r8
 call cs_in1
 test eax,eax
 jnz 9f
 inc r10d
 jmp 1b
8: xor eax,eax
9: ret
# cs_cnt: ebx = page analysed, r9 = rectangle -> eax = text runs and pictures in it
cs_cnt:
 xor r10d,r10d
 xor ecx,ecx
1: cmp ecx,[rip+nruns]
 jae 2f
 lea rdx,[rip+runlist]
 mov rax,[rdx+rcx*8]
 inc ecx
 cmp dword ptr [rax+R_LEN],0
 je 1b
 add rax,R_BOX
 push rcx
 call cs_in1
 pop rcx
 add r10d,eax
 jmp 1b
2: xor ecx,ecx
3: cmp ecx,[rip+nimg]
 jae 4f
 mov eax,ecx
 shl eax,5
 lea rdx,[rip+imglist]
 add rax,rdx
 push rcx
 call cs_in1
 pop rcx
 add r10d,eax
 inc ecx
 jmp 3b
4: mov eax,r10d
 ret
# cs_before: rax = run, rdx = run -> eax = 1 when the first is read first (higher line, or
#  further left on the same line)
cs_before:
 movsd xmm0,[rax+R_Y0]
 subsd xmm0,[rdx+R_Y0]
 movapd xmm1,xmm0
 andpd xmm1,[rip+absmask]
 movsd xmm2,[rax+R_SIZE]
 mulsd xmm2,[rip+cs_half]
 ucomisd xmm1,xmm2
 jbe 1f
 xorpd xmm1,xmm1
 ucomisd xmm0,xmm1
 seta al
 movzx eax,al
 ret
1: movsd xmm0,[rax+R_X0]
 ucomisd xmm0,[rdx+R_X0]
 setb al
 movzx eax,al
 ret

# cs_band: ebx = page, r12d..r15d = a box in client pixels (left, top, right, bottom): its
#  text and pictures are chosen
PROC cs_band,48
 LOC _box,0
 mov ecx,r12d
 mov edx,r13d
 call page_uv
 call pk_user
 movsd [rbp+_box],xmm0
 movsd [rbp+_box+8],xmm1
 mov ecx,r14d
 mov edx,r15d
 call page_uv
 call pk_user
 movsd [rbp+_box+16],xmm0
 movsd [rbp+_box+24],xmm1
 lea rcx,[rbp+_box]
 call normbox
 lea r9,[rbp+_box]
 call cs_cnt
 test eax,eax
 jz 9f
 call mods_down
 test eax,eax
 jnz 2f
 mov dword ptr [rip+cs_n],0
2: mov ecx,ebx
 lea rdx,[rbp+_box]
 call cs_add
 mov dword ptr [rip+tl_on],0
9: LEAVE_

# cs_click: ecx, edx = a press with Shift or Ctrl: the line of text or the picture under it
#  joins the chosen rectangles (or leaves them). eax = 1 when there was one
PROC cs_click
 mov r12d,ecx
 mov r13d,edx
 inv pick_page,r12,r13
 test eax,eax
 js 8f
 mov ebx,eax
 inv analyze,rbx
 test eax,eax
 jz 8f
 call pk_user
 movsd [rip+mk_px],xmm0
 movsd [rip+mk_py],xmm1
 call hit
 test rax,rax
 jz 4f
 mov rcx,rax
 call group
 call tl_valid             # a line chosen alone so far starts the set
 test eax,eax
 jz 3f
 cmp [rip+tl_page],ebx
 jne 3f
 mov ecx,ebx
 lea rdx,[rip+tl_rc]
 call cs_add
3: mov ecx,ebx
 lea rdx,[rip+grpbox]
 call cs_toggle
 jmp 7f
4: xor ecx,ecx             # a picture: the smallest one that has the point
 xor esi,esi
 movsd xmm5,[rip+c_big]
5: cmp ecx,[rip+nimg]
 jae 55f
 mov eax,ecx
 shl eax,5
 lea rdx,[rip+imglist]
 add rdx,rax
 movsd xmm0,[rip+mk_px]
 ucomisd xmm0,[rdx]
 jb 52f
 ucomisd xmm0,[rdx+16]
 ja 52f
 movsd xmm1,[rip+mk_py]
 ucomisd xmm1,[rdx+8]
 jb 52f
 ucomisd xmm1,[rdx+24]
 ja 52f
 movsd xmm0,[rdx+16]
 subsd xmm0,[rdx]
 movsd xmm1,[rdx+24]
 subsd xmm1,[rdx+8]
 mulsd xmm0,xmm1
 ucomisd xmm0,xmm5
 jae 52f
 movapd xmm5,xmm0
 lea rsi,[rdx+1]
52: inc ecx
 jmp 5b
55: test rsi,rsi
 jz 8f
 dec rsi
 mov ecx,ebx
 mov rdx,rsi
 call cs_toggle
7: mov dword ptr [rip+tl_on],0
 mov dword ptr [rip+ob_sel],-1
 mov dword ptr [rip+ob_selpg],-1
 call redraw
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_

# cs_bitmap: -> rax = a picture (CF_DIB, in global memory) of the chosen rectangles as the
#  window shows them, or 0
PROC cs_bitmap,128
 LOC _r,0
 LOC _bmi,16
 LOC _bits,56
 LOC _ob1,64
 LOC _ob2,72
 LOC _w,80
 LOC _h,84
 LOC _rcf,88
 LOC _m2,104
 LOC _sz,112
 mov dword ptr [rbp+_r],0x7FFFFFFF
 mov dword ptr [rbp+_r+4],0x7FFFFFFF
 mov dword ptr [rbp+_r+8],-0x7FFFFFFF
 mov dword ptr [rbp+_r+12],-0x7FFFFFFF
 xor esi,esi
1: cmp esi,[rip+cs_n]
 jae 2f
 xor r13d,r13d
11: mov eax,esi
 shl eax,5
 lea rdi,[rip+cs_r]
 add rdi,rax
 movsd xmm0,[rdi+r13]
 movsd xmm1,[rdi+r13+8]
 mov ebx,[rip+cs_page]
 call user2client
 cmp eax,[rbp+_r]
 jge 12f
 mov [rbp+_r],eax
12: cmp eax,[rbp+_r+8]
 jle 13f
 mov [rbp+_r+8],eax
13: cmp edx,[rbp+_r+4]
 jge 14f
 mov [rbp+_r+4],edx
14: cmp edx,[rbp+_r+12]
 jle 15f
 mov [rbp+_r+12],edx
15: add r13d,16
 cmp r13d,32
 jb 11b
 inc esi
 jmp 1b
2: mov eax,[rbp+_r]        # only what the window shows
 test eax,eax
 jns 21f
 xor eax,eax
 mov [rbp+_r],eax
21: mov eax,[rbp+_r+4]
 cmp eax,[rip+tbh]
 jge 22f
 mov eax,[rip+tbh]
 mov [rbp+_r+4],eax
22: mov eax,[rip+clientw]
 cmp [rbp+_r+8],eax
 jle 23f
 mov [rbp+_r+8],eax
23: mov eax,[rip+clienth]
 cmp [rbp+_r+12],eax
 jle 24f
 mov [rbp+_r+12],eax
24: mov eax,[rbp+_r+8]
 sub eax,[rbp+_r]
 jle 90f
 mov [rbp+_w],eax
 mov eax,[rbp+_r+12]
 sub eax,[rbp+_r+4]
 jle 90f
 mov [rbp+_h],eax
 xor ebx,ebx               # the result
 xor r15d,r15d
 mov qword ptr [rbp+_m2],0
 inv GetDC,[rip+hwnd]
 mov r12,rax
 inv CreateCompatibleDC,r12
 mov r13,rax
 inv CreateCompatibleBitmap,r12,"dword ptr [rip+clientw]","dword ptr [rip+clienth]"
 mov r14,rax
 inv SelectObject,r13,r14
 mov [rbp+_ob1],rax
 xor eax,eax
 mov [rbp+_rcf],rax
 mov eax,[rip+clientw]
 mov [rbp+_rcf+8],eax
 mov eax,[rip+clienth]
 mov [rbp+_rcf+12],eax
 inv fill,r13,_rcf,0xEBE7E4
 inv SetBkMode,r13,1
 inv EnterCriticalSection,+g_lock
 inv paint_pages,r13
 inv LeaveCriticalSection,+g_lock
 xorps xmm0,xmm0
 movups [rbp+_bmi],xmm0
 movups [rbp+_bmi+16],xmm0
 mov qword ptr [rbp+_bmi+32],0
 mov dword ptr [rbp+_bmi],40
 mov eax,[rbp+_w]
 mov [rbp+_bmi+4],eax
 mov eax,[rbp+_h]
 mov [rbp+_bmi+8],eax
 mov word ptr [rbp+_bmi+12],1
 mov word ptr [rbp+_bmi+14],24
 inv CreateDIBSection,r12,_bmi,0,_bits,0,0
 mov r15,rax
 test rax,rax
 jz 80f
 inv CreateCompatibleDC,r12
 mov [rbp+_m2],rax
 inv SelectObject,rax,r15
 mov [rbp+_ob2],rax
 inv BitBlt,[rbp+_m2],0,0,"dword ptr [rbp+_w]","dword ptr [rbp+_h]",r13,"dword ptr [rbp+_r]","dword ptr [rbp+_r+4]",0xCC0020
 inv GdiFlush
 mov eax,[rbp+_w]
 lea eax,[rax+rax*2+3]
 and eax,-4
 imul eax,[rbp+_h]
 mov [rbp+_sz],eax
 lea edx,[rax+40]
 inv GlobalAlloc,2,rdx
 mov rbx,rax
 test rax,rax
 jz 80f
 inv GlobalLock,rbx
 mov rdi,rax
 mov eax,[rbp+_sz]
 mov [rbp+_bmi+20],eax
 lea rsi,[rbp+_bmi]
 mov ecx,5
 rep movsq
 mov rsi,[rbp+_bits]
 mov ecx,[rbp+_sz]
 rep movsb
 inv GlobalUnlock,rbx
80: cmp qword ptr [rbp+_m2],0
 je 81f
 inv SelectObject,[rbp+_m2],[rbp+_ob2]
 inv DeleteDC,[rbp+_m2]
81: test r15,r15
 jz 82f
 inv DeleteObject,r15
82: inv SelectObject,r13,[rbp+_ob1]
 inv DeleteObject,r14
 inv DeleteDC,r13
 inv ReleaseDC,[rip+hwnd],r12
 mov rax,rbx
 LEAVE_
90: xor eax,eax
 LEAVE_

# cs_copy: the text of the chosen rectangles, in reading order, and a picture of them when
#  they hold pictures, to the clipboard
PROC cs_copy
 inv analyze,"dword ptr [rip+cs_page]"
 test eax,eax
 jz 9f
 xor r12d,r12d
 xor ebx,ebx
1: cmp ebx,[rip+nruns]
 jae 2f
 lea rdx,[rip+runlist]
 mov rax,[rdx+rbx*8]
 inc ebx
 cmp dword ptr [rax+R_LEN],0
 je 1b
 cmp r12d,2048
 jae 2f
 mov rsi,rax
 add rax,R_BOX
 call cs_inany
 test eax,eax
 jz 1b
 lea rdx,[rip+cs_sel]
 mov [rdx+r12*8],rsi
 inc r12d
 jmp 1b
2: xor r13d,r13d
 xor ebx,ebx
3: cmp ebx,[rip+nimg]
 jae 4f
 mov eax,ebx
 shl eax,5
 lea rdx,[rip+imglist]
 add rax,rdx
 inc ebx
 call cs_inany
 or r13d,eax
 jmp 3b
4: mov eax,r12d
 or eax,r13d
 jz 9f
 mov ebx,1                 # reading order
5: cmp ebx,r12d
 jae 6f
 lea r8,[rip+cs_sel]
 mov rsi,[r8+rbx*8]
 mov edi,ebx
51: test edi,edi
 jz 52f
 mov rax,rsi
 lea r8,[rip+cs_sel]
 mov rdx,[r8+rdi*8-8]
 call cs_before
 test eax,eax
 jz 52f
 lea r8,[rip+cs_sel]
 mov rax,[r8+rdi*8-8]
 mov [r8+rdi*8],rax
 dec edi
 jmp 51b
52: lea r8,[rip+cs_sel]
 mov [r8+rdi*8],rsi
 inc ebx
 jmp 5b
6: xor r14d,r14d
 xor ebx,ebx
 lea r15,[rip+cs_text]
7: cmp ebx,r12d
 jae 8f
 lea r8,[rip+cs_sel]
 mov rsi,[r8+rbx*8]
 test ebx,ebx
 jz 75f
 mov rdx,[r8+rbx*8-8]
 movsd xmm0,[rsi+R_Y0]
 subsd xmm0,[rdx+R_Y0]
 andpd xmm0,[rip+absmask]
 movsd xmm1,[rsi+R_SIZE]
 mulsd xmm1,[rip+cs_half]
 ucomisd xmm0,xmm1
 jbe 71f
 test r14d,r14d             # another line
 jz 75f
 mov word ptr [r15+r14*2],13
 mov word ptr [r15+r14*2+2],10
 add r14d,2
 jmp 75f
71: movsd xmm0,[rsi+R_X0]  # the same line: a blank for a gap
 subsd xmm0,[rdx+R_X1]
 movsd xmm1,[rsi+R_SIZE]
 mulsd xmm1,[rip+c018]
 ucomisd xmm0,xmm1
 jbe 75f
 test r14d,r14d
 jz 75f
 cmp word ptr [r15+r14*2-2],32
 je 75f
 mov word ptr [r15+r14*2],32
 inc r14d
75: mov ecx,[rsi+R_LEN]
 mov r8,[rsi+R_TEXT]
 lea eax,[r14+rcx]
 cmp eax,0xFFF0
 jae 8f
76: test ecx,ecx
 jz 77f
 mov ax,[r8]
 mov [r15+r14*2],ax
 add r8,2
 inc r14d
 dec ecx
 jmp 76b
77: inc ebx
 jmp 7b
8: mov word ptr [r15+r14*2],0
 xor ebx,ebx
 test r14d,r14d
 jz 81f
 lea edx,[r14*2+2]
 inv GlobalAlloc,2,rdx
 test rax,rax
 jz 81f
 mov rbx,rax
 inv GlobalLock,rbx
 mov rdi,rax
 lea rsi,[rip+cs_text]
 mov ecx,r14d
 rep movsw
 mov word ptr [rdi],0
 inv GlobalUnlock,rbx
81: test r13d,r13d
 jz 82f
 call cs_bitmap
 mov r13,rax
 jmp 83f
82: xor r13d,r13d
83: mov rax,rbx
 or rax,r13
 jz 9f
 inv OpenClipboard,[rip+hwnd]
 test eax,eax
 jz 88f
 inv EmptyClipboard
 test rbx,rbx
 jz 84f
 inv SetClipboardData,13,rbx
84: test r13,r13
 jz 85f
 inv SetClipboardData,8,r13   # CF_DIB
85: inv CloseClipboard
 LEAVE_
88: test rbx,rbx
 jz 89f
 inv GlobalFree,rbx
89: test r13,r13
 jz 9f
 inv GlobalFree,r13
9: LEAVE_
