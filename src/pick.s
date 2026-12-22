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
6: cmp dword ptr [rip+ms_n],1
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
5: cmp dword ptr [rip+drag],D_BAND # the box being drawn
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
2: cmp dword ptr [rip+ms_n],0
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
 call redraw
9: LEAVE_
