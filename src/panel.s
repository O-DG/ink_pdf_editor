# ============================================================================
#  panel.s - page panel on the left (thumbnails, selection, drag and drop order)
#            and the merge screen (list of files, drag and drop order)
# ============================================================================
.set MGMAX,256
.set ACCENT,0xB85A1A

.macro RC r,a,b,c,d         # fill a RECT from 32-bit registers
 mov [rbp+\r],\a
 mov [rbp+\r+4],\b
 mov [rbp+\r+8],\c
 mov [rbp+\r+12],\d
.endm

# ---- view geometry -------------------------------------------------------------------
PROC set_view              # split the window into panel and pages. Caller holds [g_lock]
 xor ecx,ecx
 cmp dword ptr [rip+npages],0
 je 2f
 mov ecx,[rip+pan_cur]      # sliding
 test ecx,ecx
 jns 2f
 call pan_eff
 xor ecx,ecx
 test eax,eax
 jz 2f
 mov ecx,[rip+pan_w]
2: mov [rip+viewx],ecx
 mov eax,[rip+clientw]
 sub eax,ecx
 mov edx,1
 cmp eax,edx
 cmovl eax,edx
 mov edx,[rip+vieww]       # keep the horizontal centre
 mov [rip+vieww],eax
 sub edx,eax
 sar edx,1
 add [rip+scrollx],edx
 LEAVE_
sel_clear:
 push rdi
 lea rdi,[rip+psel]
 xor eax,eax
 mov ecx,MAXPAGES/8
 rep stosq
 pop rdi
 ret
pan_height:                # -> r9d = height of all cells, r8d = visible height
 mov r9d,[rip+npages]
 imul r9d,[rip+pan_cell]
 add r9d,[rip+pan_pad]
 mov r8d,[rip+clienth]
 sub r8d,[rip+barh]
 ret
pan_top:                   # ebx = cell -> eax = its top in client pixels
 mov eax,ebx
 imul eax,[rip+pan_cell]
 add eax,[rip+pan_pad]
 add eax,[rip+barh]
 sub eax,[rip+pscroll]
 ret
# pan_follow: after the view moved keep the current page visible in the panel
PROC pan_follow
 mov ebx,[rip+curpage]
 cmp ebx,[rip+pancur]
 je 4f
 mov [rip+pancur],ebx
 call pan_height
 imul ebx,[rip+pan_cell]
 cmp ebx,[rip+pscroll]
 jge 2f
 mov [rip+pscroll],ebx
2: add ebx,[rip+pan_cell]
 add ebx,[rip+pan_pad]
 sub ebx,r8d
 cmp ebx,[rip+pscroll]
 jle 4f
 mov [rip+pscroll],ebx
4: call pan_changed
 LEAVE_
PROC pan_changed           # clamp the panel's scroll position, publish the visible cells
 inv EnterCriticalSection,+g_lock
 call pan_height
 sub r9d,r8d
 xor edx,edx
 test r9d,r9d
 cmovs r9d,edx
 mov ecx,[rip+pscroll]
 cmp ecx,r9d
 cmovg ecx,r9d
 test ecx,ecx
 cmovs ecx,edx
 mov [rip+pscroll],ecx
 mov ebx,ecx
 mov eax,ecx
 sub eax,[rip+pan_pad]
 cmovs eax,edx
 mov esi,[rip+pan_cell]
 cdq
 idiv esi
 mov [rip+pvis0],eax
 lea eax,[rbx+r8]
 cdq
 idiv esi
 mov ecx,[rip+npages]
 dec ecx
 cmp eax,ecx
 cmovg eax,ecx
 mov [rip+pvis1],eax
 inv LeaveCriticalSection,+g_lock
 inv SetEvent,[rip+ev_work]
 call redraw
 LEAVE_
pan_thumb:                 # scroll thumb of the panel -> eax = top or 0, edx = height
 call pan_height
 mov r11d,[rip+pscroll]
 jmp thumb_calc

# ---- panel painting --------------------------------------------------------------------
PROC paint_panel,96        # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _top,32
 LOC _w,36
 LOC _h,40
 mov r12,rcx
 cmp dword ptr [rip+viewx],0
 je 9f
 xor eax,eax
 mov ecx,[rip+barh]
 mov edx,[rip+viewx]
 mov r8d,[rip+clienth]
 RC _rc,eax,ecx,edx,r8d
 inv fill,r12,_rc,0xF7F5F4
 mov eax,[rip+viewx]
 dec eax
 mov [rbp+_rc],eax
 inv fill,r12,_rc,0xDDD9D6
 inv SelectObject,r12,[rip+font_ui]
 mov ebx,[rip+pvis0]
.Lpn_next:
 cmp ebx,[rip+pvis1]
 jg .Lpn_done
 cmp ebx,[rip+npages]
 jae .Lpn_done
 call pan_top
 mov [rbp+_top],eax
 lea rdx,[rip+psel]
 cmp byte ptr [rdx+rbx],0
 je 2f
 SCALE ecx,5
 mov r8d,[rbp+_top]
 sub r8d,ecx
 mov r9d,[rip+viewx]
 SCALE edx,12
 sub r9d,edx
 mov r10d,r8d
 add r10d,[rip+pan_cell]
 sub r10d,2
 RC _rc,ecx,r8d,r9d,r10d
 inv fill,r12,_rc,0xF3D9C2
2: call thumb_px
 mov [rbp+_w],eax
 mov [rbp+_h],edx
 SCALE ecx,8               # centred in the cell, the scroll bar lies to the right
 mov esi,[rip+viewx]
 sub esi,ecx
 sub esi,[rbp+_w]
 sar esi,1
 mov edi,[rip+th_h]
 sub edi,[rbp+_h]
 sar edi,1
 add edi,[rbp+_top]
 mov r13d,1                # border: thick and blue for the current page
 mov r14d,0xC4BEBA
 cmp ebx,[rip+curpage]
 jne 3f
 SCALE r13d,2
 mov r14d,ACCENT
3: mov eax,esi
 sub eax,r13d
 mov ecx,edi
 sub ecx,r13d
 mov edx,esi
 add edx,[rbp+_w]
 add edx,r13d
 mov r8d,edi
 add r8d,[rbp+_h]
 add r8d,r13d
 RC _rc,eax,ecx,edx,r8d
 inv fill,r12,_rc,r14
 mov edx,esi
 add edx,[rbp+_w]
 mov r8d,edi
 add r8d,[rbp+_h]
 RC _rc,esi,edi,edx,r8d
 inv fill,r12,_rc,0xFFFFFF
 mov ecx,2
 call slot_find
 test rax,rax
 jz 4f
 inc dword ptr [rip+usetick]
 mov ecx,[rip+usetick]
 mov [rax+C_USE],ecx
 mov ecx,[rbp+_w]
 mov edx,[rbp+_h]
 RC _r2,esi,edi,ecx,edx
 inv blit,r12,rax,_r2
4: mov eax,[rbp+_top]
 add eax,[rip+th_h]
 SCALE ecx,4
 mov eax,[rbp+_top]
 add eax,[rip+th_h]
 add eax,ecx
 mov r9d,eax
 SCALE ecx,18
 lea r8d,[r9+rcx]
 xor eax,eax
 SCALE ecx,8
 mov edx,[rip+viewx]
 sub edx,ecx
 xor eax,eax
 RC _rc,eax,r9d,edx,r8d
 mov edx,0x6A625C
 cmp ebx,[rip+curpage]
 jne 5f
 mov edx,ACCENT
5: inv SetTextColor,r12,edx
 STR rcx,"%u"
 call u8w
 lea r8d,[rbx+1]
 inv wsprintfW,+statbuf,rax,r8
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
 inc ebx
 jmp .Lpn_next
.Lpn_done:
 cmp dword ptr [rip+drag],D_PAGES
 jne 7f
 mov ebx,[rip+pdrop]       # where the pages would go
 test ebx,ebx
 js 6f
 call pan_top
 mov edi,eax
 SCALE ecx,9
 sub edi,ecx
 SCALE ecx,3
 lea r8d,[rdi+rcx]
 SCALE ecx,8
 mov edx,[rip+viewx]
 SCALE esi,14
 sub edx,esi
 RC _rc,ecx,edi,edx,r8d
 inv fill,r12,_rc,ACCENT
6: # badge at the pointer: how many pages are on the move
 SCALE esi,12
 add esi,[rip+curx]
 SCALE edi,10
 add edi,[rip+cury]
 SCALE ecx,44
 add ecx,esi
 SCALE edx,22
 add edx,edi
 RC _rc,esi,edi,ecx,edx
 inv fill,r12,_rc,ACCENT
 call sel_count
 mov ebx,eax
 STR rcx,"%u쪽"
 call u8w
 inv wsprintfW,+statbuf,rax,rbx
 inv SetTextColor,r12,0xFFFFFF
 inv DrawTextW,r12,+statbuf,~0,_rc,0x25
7: call pan_thumb
 test eax,eax
 jz 9f
 mov r9d,eax
 lea r10d,[rax+rdx]
 SCALE ecx,9
 mov r8d,[rip+viewx]
 sub r8d,ecx
 SCALE ecx,6
 add ecx,r8d
 RC _rc,r8d,r9d,ecx,r10d
 mov r8d,0xBDB7B2
 cmp dword ptr [rip+drag],D_PTHUMB
 jne 8f
 mov r8d,0x6A625C
8: inv fill,r12,_rc,r8
9: LEAVE_
sel_count:                 # -> eax = number of selected pages
 xor eax,eax
 xor ecx,ecx
 lea r8,[rip+psel]
2: cmp ecx,[rip+npages]
 jae 3f
 movzx edx,byte ptr [r8+rcx]
 add eax,edx
 inc ecx
 jmp 2b
3: ret

# ---- panel input ---------------------------------------------------------------------------
PROC pan_down              # ecx, edx = client point, r8d = MK_ flags
 mov r12d,ecx
 mov r13d,edx
 mov r14d,r8d
 call pan_thumb            # scroll bar
 test eax,eax
 jz 3f
 mov esi,eax
 SCALE ecx,12
 add ecx,r12d
 cmp ecx,[rip+viewx]
 jl 3f
 mov eax,r13d
 sub eax,esi
 js 2f
 cmp eax,edx
 jl 25f
2: mov eax,edx
 sar eax,1
25: mov [rip+dragy],eax
 mov dword ptr [rip+drag],D_PTHUMB
 inv SetCapture,[rip+hwnd]
 inv pan_move,r12,r13
 LEAVE_
3: mov eax,r13d            # cell under the pointer
 sub eax,[rip+barh]
 sub eax,[rip+pan_pad]
 add eax,[rip+pscroll]
 js .Lpd_none
 cdq
 idiv dword ptr [rip+pan_cell]
 cmp eax,[rip+npages]
 jae .Lpd_none
 mov ebx,eax
 lea rdi,[rip+psel]
 mov dword ptr [rip+pgoto],-1
 test r14d,4               # Shift: range from the anchor
 jz 5f
 test r14d,8
 jnz 35f
 call sel_clear
35: mov ecx,[rip+panchor]
 cmp ecx,[rip+npages]
 jb 36f
 xor ecx,ecx
36: mov edx,ebx
 cmp ecx,edx
 jle 4f
 xchg ecx,edx
4: mov byte ptr [rdi+rcx],1
 inc ecx
 cmp ecx,edx
 jle 4b
 jmp 8f
5: mov [rip+panchor],ebx
 test r14d,8               # Ctrl: toggle
 jz 6f
 xor byte ptr [rdi+rbx],1
 jz 9f                     # taken out: nothing to drag
 jmp 8f
6: mov [rip+pgoto],ebx     # plain click: jump there on release
 cmp byte ptr [rdi+rbx],0
 jne 8f                    # part of the selection: maybe the start of a drag
 call sel_clear
 mov byte ptr [rdi+rbx],1
8: mov dword ptr [rip+drag],D_PRESS
 mov [rip+dragx],r12d
 mov [rip+dragy],r13d
 inv SetCapture,[rip+hwnd]
 jmp 9f
.Lpd_none:
 call sel_clear
9: call redraw
 LEAVE_
pan_target:                # insertion position for the pointer -> [pdrop]
 mov eax,[rip+cury]
 sub eax,[rip+barh]
 sub eax,[rip+pan_pad]
 add eax,[rip+pscroll]
 mov ecx,[rip+pan_cell]
 sar ecx,1
 add eax,ecx
 xor edx,edx
 test eax,eax
 cmovs eax,edx
 cdq
 idiv dword ptr [rip+pan_cell]
 cmp eax,[rip+npages]
 cmovg eax,[rip+npages]
 mov [rip+pdrop],eax
 SCALE ecx,60              # far outside the panel: no drop
 add ecx,[rip+viewx]
 cmp [rip+curx],ecx
 jle 2f
 mov dword ptr [rip+pdrop],-1
2: ret
PROC pan_move              # ecx, edx: pointer moved during one of the drags D_PTHUMB..D_ROW
 mov r12d,ecx
 mov r13d,edx
 mov eax,[rip+drag]
 cmp eax,D_PTHUMB
 jne 3f
 call pan_thumb
 test eax,eax
 jz 9f
 call pan_height
 mov eax,r8d
 sub eax,edx
 jle 9f
 sub r9d,r8d
 mov r8d,eax
 mov eax,r13d
 sub eax,[rip+dragy]
 sub eax,[rip+barh]
 imul r9d
 idiv r8d
 mov [rip+pscroll],eax
 call pan_changed
 LEAVE_
3: cmp eax,D_PRESS
 jne 5f
 sub ecx,[rip+dragx]
 sub edx,[rip+dragy]
 imul ecx,ecx
 imul edx,edx
 add ecx,edx
 SCALE edx,5
 imul edx,edx
 cmp ecx,edx
 jl 9f
 mov dword ptr [rip+drag],D_PAGES
 inv SetTimer,[rip+hwnd],2,30,0 # scrolls at the edges
 mov eax,D_PAGES
5: cmp eax,D_PAGES
 jne 6f
 call pan_target
 call redraw
 LEAVE_
6: call row_move
9: LEAVE_
PROC pan_auto              # timer 2: scroll while something is held near an edge
 mov esi,[rip+barh]
 lea rdi,[rip+pscroll]
 mov ebx,[rip+clienth]
 mov eax,[rip+drag]
 cmp eax,D_PAGES
 je 2f
 cmp eax,D_ROW
 jne 9f
 lea rdi,[rip+mg_scroll]
 mov esi,[rip+mg_y]
 mov ebx,[rip+mg_b]
2: SCALE ecx,40
 mov edx,[rip+cury]
 add esi,ecx
 sub esi,edx               # > 0: above the upper zone
 jg 3f
 sub ebx,ecx
 sub edx,ebx
 jle 9f
 mov esi,edx
 neg esi
3: sar esi,1
 sub [rdi],esi
 cmp dword ptr [rip+drag],D_ROW
 je 4f
 call pan_changed
 call pan_target
 jmp 9f
4: call row_move
9: LEAVE_
PROC pan_up                # ecx = the drag that ended
 mov ebx,ecx
 inv KillTimer,[rip+hwnd],2
 cmp ebx,D_PRESS
 jne 3f
 mov ebx,[rip+pgoto]
 test ebx,ebx
 js 9f
 call sel_clear
 lea rdi,[rip+psel]
 mov byte ptr [rdi+rbx],1
 inv goto_page,ebx
 jmp 9f
3: cmp ebx,D_PAGES
 jne 9f
 call pan_target
 mov ecx,[rip+pdrop]
 test ecx,ecx
 js 9f
 call move_pages
9: LEAVE_
# move_pages: ecx = position; the selected pages go there, keeping their order
PROC move_pages
 mov r12d,ecx
 lea rsi,[rip+psel]
 lea rdi,[rip+ordlist]
 xor r13d,r13d             # output index
 xor r14d,r14d             # first moved page in the result
 xor r15d,r15d             # number of moved pages
 .irp pass,0,1,2           # unselected before, selected, unselected after
 .if \pass==1
 mov r14d,r13d
 .endif
 xor ebx,ebx
 .if \pass==2
 mov r15d,r13d
 sub r15d,r14d
 mov ebx,r12d
 .endif
2: .if \pass==0
 cmp ebx,r12d
 .else
 cmp ebx,[rip+npages]
 .endif
 jae 4f
 .if \pass==1
 cmp byte ptr [rsi+rbx],0
 je 3f
 .else
 cmp byte ptr [rsi+rbx],0
 jne 3f
 .endif
 mov [rdi+r13*4],ebx
 inc r13d
3: inc ebx
 jmp 2b
4:
 .endr
 mov [rip+ordn],r13d
 xor ebx,ebx               # anything different at all?
5: cmp ebx,r13d
 jae 9f
 cmp [rdi+rbx*4],ebx
 jne 6f
 inc ebx
 jmp 5b
6: mov dword ptr [rip+ed_struct],1
 lea rax,[rip+ed_reorder]
 call do_edit
 test eax,eax
 jz 9f
 mov ecx,r14d
 mov edx,r15d
 call sel_range
 inv goto_page,r14
9: LEAVE_
sel_range:                 # ecx = first, edx = count: select them
 push rdi
 lea rdi,[rip+psel]
 add rdi,rcx
 mov [rip+panchor],ecx
 mov ecx,edx
 mov al,1
 rep stosb
 pop rdi
 ret
# pan_wheel: ecx = client x, edx = delta -> eax = 1 when the panel or list took it
PROC pan_wheel
 mov ebx,ecx
 SCALE eax,100
 imul edx
 mov ecx,120
 idiv ecx
 cmp dword ptr [rip+mg_on],0
 je 2f
 sub [rip+mg_scroll],eax
 call mg_geom
 call redraw
 jmp 3f
2: cmp ebx,[rip+viewx]
 jge 4f
 sub [rip+pscroll],eax
 call pan_changed
 cmp dword ptr [rip+drag],D_PAGES
 jne 3f
 call pan_target
3: mov eax,1
 LEAVE_
4: xor eax,eax
 LEAVE_

# ---- merge list ----------------------------------------------------------------------------
# mg_rows[i] = 0 for the open document, else a heap block {size, UTF-16 path}
PROC mg_add                # rcx = path -> appended to the list; eax = 0 when it is unusable
 mov rbx,rcx
 cmp dword ptr [rip+mg_n],MGMAX
 jae 8f
 inv CreateFileW,rbx,0x80000000,7,0,3,0,0
 mov r12,rax
 cmp rax,-1
 je 8f
 inv lstrlenW,rbx
 lea esi,[rax+rax+32]
 inv GetProcessHeap
 inv HeapAlloc,rax,8,rsi
 mov rdi,rax
 test rax,rax
 jz 7f
 inv GetFileSizeEx,r12,rdi
 lea rcx,[rdi+8]
 inv lstrcpynW,rcx,rbx,1024
 mov eax,[rip+mg_n]
 inc dword ptr [rip+mg_n]
 lea rdx,[rip+mg_rows]
 mov [rdx+rax*8],rdi
7: inv CloseHandle,r12
 mov eax,1
 LEAVE_
8: STR rcx,"파일을 읽을 수 없습니다."
 call message
 xor eax,eax
 LEAVE_
PROC mg_remove             # ecx = row
 mov ebx,ecx
 lea rsi,[rip+mg_rows]
 mov r12,[rsi+rbx*8]
2: inc ebx
 cmp ebx,[rip+mg_n]
 jae 3f
 mov rax,[rsi+rbx*8]
 mov [rsi+rbx*8-8],rax
 jmp 2b
3: dec dword ptr [rip+mg_n]
 test r12,r12
 jz 4f
 inv GetProcessHeap
 inv HeapFree,rax,0,r12
4: LEAVE_
PROC merge_close           # leave the merge screen, forget the list
 mov dword ptr [rip+mg_on],0
2: mov ecx,[rip+mg_n]
 test ecx,ecx
 jz 3f
 dec ecx
 call mg_remove
 jmp 2b
3: mov dword ptr [rip+mg_scroll],0
 call redraw
 LEAVE_
PROC merge_open            # show the list, starting with the open document
 cmp dword ptr [rip+mg_on],0
 jne 9f
 call merge_close
 inv KillTimer,[rip+hwnd],1
 mov dword ptr [rip+hov_on],0
 mov dword ptr [rip+mg_hot],0
 mov dword ptr [rip+mg_on],1
 cmp dword ptr [rip+npages],0
 je 9f
 mov qword ptr [rip+mg_rows],0
 mov dword ptr [rip+mg_n],1
9: call redraw
 LEAVE_
PROC mg_pick               # let the user choose files for the list
 inv file_dialog,2
 test eax,eax
 jz 9f
 lea rsi,[rip+mselbuf]
 inv lstrlenW,rsi
 lea rdi,[rsi+rax*2+2]     # "folder\0name\0name\0\0" or a single full path
 cmp word ptr [rdi],0
 jne 2f
 inv mg_add,rsi
 jmp 9f
2: cmp word ptr [rdi],0
 je 9f
 inv lstrcpynW,+tmppath,rsi,800
 inv lstrlenW,+tmppath
 lea rdx,[rip+tmppath]
 cmp word ptr [rdx+rax*2-2],0x5C # a drive root already ends with one
 je 3f
 mov dword ptr [rdx+rax*2],0x5C
 inc eax
3: lea rcx,[rdx+rax*2]
 mov r8d,1030
 sub r8d,eax
 inv lstrcpynW,rcx,rdi,r8
 inv mg_add,+tmppath
 inv lstrlenW,rdi
 lea rdi,[rdi+rax*2+2]
 jmp 2b
9: call mg_geom
 call redraw
 LEAVE_
# pan_slide (timer 5): one step of the panel sliding in or out, 150 ms, slowing at the end
PROC pan_slide
 inv GetTickCount
 sub eax,[rip+pan_t0]
 cmp dword ptr [rip+npages],0
 je 3f
 cmp eax,150
 jae 3f
 cvtsi2sd xmm0,eax
 mov eax,150
 cvtsi2sd xmm1,eax
 divsd xmm0,xmm1           # f
 movsd xmm1,[rip+c1]
 subsd xmm1,xmm0
 mulsd xmm1,xmm1           # (1-f)^2: what is left of the way
 call pan_eff
 test eax,eax
 jz 2f
 mov eax,[rip+pan_w]
2: mov ecx,[rip+pan_from]
 sub ecx,eax
 cvtsi2sd xmm0,ecx
 mulsd xmm0,xmm1
 cvtsd2si ecx,xmm0
 add eax,ecx
 mov [rip+pan_cur],eax
 jmp 5f
3: mov dword ptr [rip+pan_cur],-1
 inv KillTimer,[rip+hwnd],5
5: inv EnterCriticalSection,+g_lock
 call set_view
 inv LeaveCriticalSection,+g_lock
 call view_changed
 LEAVE_
# pan_eff: -> eax = 1 when the panel is to be seen (asked for, and room for it or asked again)
pan_eff:
 xor eax,eax
 cmp dword ptr [rip+pan_on],0
 je 9f
 cmp dword ptr [rip+pan_narrow],0
 je 8f
 cmp dword ptr [rip+pan_force],0
 je 9f
8: mov eax,1
9: ret
# pan_fit: the panel for the window's width (clientw). Caller holds [g_lock]
#  176 wide from a 880 wide window down, a fifth of it, at least 112; under 560 it stays out
PROC pan_fit
 mov eax,[rip+clientw]
 cdq
 mov ecx,5
 idiv ecx
 mov esi,eax
 SCALE ecx,176
 cmp esi,ecx
 cmovg esi,ecx
 SCALE ecx,112
 cmp esi,ecx
 cmovl esi,ecx
 mov [rip+pan_w],esi
 SCALE ecx,52              # thumbnails: what is left beside the margins and the scroll bar
 mov eax,esi
 sub eax,ecx
 mov edi,eax
 SCALE r8d,32              # the number under it (SCALE takes eax: first)
 mov eax,edi
 imul eax,146              # the same shape as before
 cdq
 mov ecx,124
 idiv ecx
 mov [rip+th_h],eax
 add eax,r8d
 mov [rip+pan_cell],eax
 cmp edi,[rip+th_w]
 mov [rip+th_w],edi
 je 2f
 call thumbs_clear
2: SCALE ecx,560
 xor eax,eax
 cmp [rip+clientw],ecx
 setl al
 mov [rip+pan_narrow],eax
 test eax,eax
 jnz 9f
 mov [rip+pan_force],eax   # wide again: the next narrowing hides it again
9: LEAVE_
# ph_rect: rcx = RECT*: the handle at the panel's edge (also when it is hidden) -> eax = 0 when
#  there is none (no document, the merge screen)
PROC ph_rect
 mov rsi,rcx
 xor eax,eax
 cmp dword ptr [rip+npages],0
 je 9f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 SCALE ecx,14              # (SCALE takes eax)
 mov eax,[rip+viewx]
 mov [rsi],eax
 add eax,ecx
 mov [rsi+8],eax
 SCALE ecx,22
 mov eax,[rip+clienth]
 add eax,[rip+barh]
 sar eax,1
 mov edx,eax
 sub eax,ecx
 mov [rsi+4],eax
 add edx,ecx
 mov [rsi+12],edx
 mov eax,1
9: LEAVE_
# ph_in: ecx, edx = client point -> eax = 1 when on the handle
PROC ph_in,16
 LOC _rc,0
 mov r12d,ecx
 mov r13d,edx
 inv ph_rect,_rc
 test eax,eax
 jz 9f
 xor eax,eax
 cmp r12d,[rbp+_rc]
 jl 9f
 cmp r12d,[rbp+_rc+8]
 jge 9f
 cmp r13d,[rbp+_rc+4]
 jl 9f
 cmp r13d,[rbp+_rc+12]
 jge 9f
 mov eax,1
9: LEAVE_
# ph_hover: ecx, edx = pointer: the handle lights up under it
PROC ph_hover
 xor eax,eax
 cmp dword ptr [rip+drag],D_NONE
 jne 2f
 call ph_in
2: cmp eax,[rip+ph_hot]
 je 9f
 mov [rip+ph_hot],eax
 call redraw
9: LEAVE_
# ph_paint: rcx = dc: a small tab on the edge with an arrow: in when the panel shows, out when not
PROC ph_paint,32
 LOC _rc,0
 LOC _ch,16
 mov r12,rcx
 inv ph_rect,_rc
 test eax,eax
 jz 9f
 dec dword ptr [rbp+_rc]   # over the panel's edge line
 inv fill,r12,_rc,0xDDD9D6
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 mov r8d,0xF7F5F4
 cmp dword ptr [rip+ph_hot],0
 je 2f
 mov r8d,0xE8E3DF
2: inv fill,r12,_rc,r8
 call pan_eff
 test eax,eax
 mov eax,0xE76C            # chevron right: it comes out
 jz 3f
 mov eax,0xE76B            # chevron left: it goes in
3: mov [rbp+_ch],ax
 inv SetBkMode,r12,1
 inv SelectObject,r12,[rip+font_sm_ico]
 mov r8d,0x8A827C
 cmp dword ptr [rip+ph_hot],0
 je 4f
 mov r8d,0x3A322C
4: inv SetTextColor,r12,r8
 inv DrawTextW,r12,_ch,1,_rc,0x25
9: LEAVE_
# pan_paint: rcx = dc: the panel; while it slides, cut at its edge and moved left by what is hidden
PROC pan_paint
 mov r12,rcx
 cmp dword ptr [rip+pan_cur],0
 jge 2f
 inv paint_panel,r12
 LEAVE_
2: je 9f
 inv SaveDC,r12
 inv IntersectClipRect,r12,0,0,"dword ptr [rip+viewx]","dword ptr [rip+clienth]"
 mov eax,[rip+viewx]
 sub eax,[rip+pan_w]
 inv SetViewportOrgEx,r12,rax,0,0
 inv EnterCriticalSection,+g_lock
 mov ebx,[rip+viewx]
 mov eax,[rip+pan_w]
 mov [rip+viewx],eax
 inv paint_panel,r12
 mov [rip+viewx],ebx
 inv LeaveCriticalSection,+g_lock
 inv RestoreDC,r12,-1
9: LEAVE_
PROC merge_command         # eax = command id - 60
 mov ebx,eax
 test ebx,ebx
 jnz 2f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 call pan_eff               # 60: panel on / off, remembered; in a narrow window only for now
 cmp dword ptr [rip+pan_narrow],0
 je 11f
 xor eax,1
 mov [rip+pan_force],eax
 jz 13f                    # put away for now: the choice kept stays
 mov dword ptr [rip+pan_on],1
 jmp 12f
11: xor dword ptr [rip+pan_on],1
12: STR rdx,"PanelOn"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+pan_on]"
13: mov eax,[rip+viewx]       # it slides from where it is
 mov [rip+pan_from],eax
 inv GetTickCount
 mov [rip+pan_t0],eax
 cmp dword ptr [rip+npages],0
 je 21f
 inv SetTimer,[rip+hwnd],5,10,0
21: call pan_slide
 jmp 9f
2: cmp ebx,1               # 61: open the merge screen and pick files at once
 jne 3f
 cmp dword ptr [rip+mg_on],0
 jne 7f
 call merge_open
 mov esi,[rip+mg_n]
 call mg_pick
 cmp esi,[rip+mg_n]
 je 7f
 jmp 9f
3: cmp dword ptr [rip+mg_on],0
 je 9f
 cmp ebx,2
 jne 4f
 call mg_pick
 jmp 9f
4: cmp ebx,3
 jne 7f
 call merge_run
 jmp 9f
7: call merge_close
9: LEAVE_
# merge_run: combine the listed files into the open document
PROC merge_run
 cmp dword ptr [rip+mg_n],2
 jb 9f
 cmp dword ptr [rip+npages],0
 jne 3f
 mov rax,[rip+mg_rows]     # nothing open: the first file becomes the document
 lea rcx,[rax+8]
 call open_path
 test eax,eax
 jz 9f
 mov rbx,[rip+mg_rows]
 mov qword ptr [rip+mg_rows],0
 inv GetProcessHeap
 inv HeapFree,rax,0,rbx
3: lea rdi,[rip+segs]
 lea rsi,[rip+mg_rows]
 mov ecx,[rip+mg_n]
 mov [rip+segn],ecx
4: mov rax,[rsi]
 add rsi,8
 lea rdx,[rax+8]
 test rax,rax
 cmovz rdx,rax
 mov [rdi],rdx
 mov dword ptr [rdi+8],0
 mov eax,[rip+npages]
 mov [rdi+12],eax
 add rdi,16
 dec ecx
 jnz 4b
 call merge_segs
 test eax,eax
 jz 9f
 call merge_close
 inv goto_page,0
9: LEAVE_
# merge_segs: run ed_merge on [segs], select what came in. eax = first new page + 1 or 0
PROC merge_segs
 inv LoadCursorW,0,32514
 inv SetCursor,rax
 mov dword ptr [rip+ed_struct],1
 lea rax,[rip+ed_merge]
 call do_edit
 mov ebx,eax
 call set_cursor
 test ebx,ebx
 jz 9f
 mov dword ptr [rip+need_as],1
 xor ebx,ebx
 xor ecx,ecx
 lea rsi,[rip+ordlist]
 lea rdi,[rip+psel]
2: cmp ecx,[rip+ordn]
 jae 4f
 mov eax,[rsi+rcx*4]
 inc ecx
 cmp eax,[rip+ed_nmain]
 jb 2b
 mov byte ptr [rdi+rcx-1],1
 test ebx,ebx
 cmovz ebx,ecx
 jmp 2b
4: lea eax,[rbx-1]
 mov [rip+panchor],eax
 call redraw
9: mov eax,ebx
 LEAVE_
# on_drop: rcx = HDROP. Onto the panel: insert there. Several files: merge list.
PROC on_drop,32
 LOC _pt,0
 LOC _pos,8
 mov r12,rcx
 inv DragQueryPoint,r12,_pt
 inv DragQueryFileW,r12,~0,0,0
 mov r13d,eax
 xor r14d,r14d             # 1 = insert at the drop position
 cmp dword ptr [rip+mg_on],0
 jne 3f
 mov eax,[rbp+_pt]
 cmp eax,[rip+viewx]
 jge 2f
 mov edx,[rbp+_pt+4]
 cmp edx,[rip+barh]
 jl 2f
 mov [rip+curx],eax
 mov [rip+cury],edx
 call pan_target
 mov eax,[rip+pdrop]
 mov [rbp+_pos],eax
 mov r14d,1
 call merge_close
 jmp 3f
2: cmp r13d,1
 ja 25f
 inv DragQueryFileW,r12,0,+dlgpath,1024
 inv DragFinish,r12
 inv stamp_file,+dlgpath   # a picture becomes the stamp
 test eax,eax
 jnz 9f
 inv tab_open,+dlgpath     # a PDF: in a tab of its own
 jmp 9f
25: call merge_open
3: xor ebx,ebx
4: cmp ebx,r13d
 jae 5f
 inv DragQueryFileW,r12,ebx,+dlgpath,1024
 inv mg_add,+dlgpath
 inc ebx
 jmp 4b
5: inv DragFinish,r12
 test r14d,r14d
 jnz 6f
 call mg_geom
 call redraw
 jmp 9f
6: mov ecx,[rip+mg_n]
 test ecx,ecx
 jz 9f
 lea rdi,[rip+segs]
 xor edx,edx
 mov eax,[rbp+_pos]
 mov [rdi],rdx
 mov [rdi+8],edx
 mov [rdi+12],eax
 lea rsi,[rip+mg_rows]
7: add rdi,16
 mov rax,[rsi]
 add rax,8
 mov [rdi],rax
 add rsi,8
 dec ecx
 jnz 7b
 add rdi,16
 mov [rdi],rdx
 mov eax,[rbp+_pos]
 mov [rdi+8],eax
 mov eax,[rip+npages]
 mov [rdi+12],eax
 mov eax,[rip+mg_n]
 add eax,2
 mov [rip+segn],eax
 call merge_segs
 mov ebx,eax
 call merge_close
 test ebx,ebx
 jz 9f
 lea ecx,[rbx-1]
 call goto_page
9: LEAVE_

# ---- merge screen: geometry, painting, input ----------------------------------------------------
PROC mg_geom               # -> mg_x, mg_w, mg_y, mg_b, mg_rh; clamps mg_scroll
 SCALE ecx,48
 mov edx,[rip+clientw]
 sub edx,ecx
 SCALE ecx,620
 cmp edx,ecx
 cmovg edx,ecx
 mov [rip+mg_w],edx
 mov eax,[rip+clientw]
 sub eax,edx
 sar eax,1
 mov [rip+mg_x],eax
 SCALE ecx,84
 add ecx,[rip+barh]
 mov [rip+mg_y],ecx
 SCALE edx,76
 mov eax,[rip+clienth]
 sub eax,edx
 mov [rip+mg_b],eax
 sub eax,ecx
 mov ebx,eax
 SCALE ecx,46
 mov [rip+mg_rh],ecx
 imul ecx,[rip+mg_n]
 sub ecx,ebx
 xor edx,edx
 test ecx,ecx
 cmovs ecx,edx
 mov eax,[rip+mg_scroll]
 cmp eax,ecx
 cmovg eax,ecx
 test eax,eax
 cmovs eax,edx
 mov [rip+mg_scroll],eax
 LEAVE_
PROC mg_button             # ecx = 62..64, rdx = RECT*
 mov rdi,rdx
 mov ebx,ecx
 SCALE ecx,56
 mov eax,[rip+clienth]
 sub eax,ecx
 mov [rdi+4],eax
 mov esi,eax
 SCALE ecx,36
 add esi,ecx
 mov [rdi+12],esi
 mov edx,[rip+mg_x]
 cmp ebx,62                # add: left; merge: right; cancel: beside it
 jne 2f
 SCALE ecx,120
 jmp 4f
2: add edx,[rip+mg_w]
 SCALE ecx,110
 sub edx,ecx
 cmp ebx,63
 je 4f
 SCALE ecx,94
 sub edx,ecx
 SCALE ecx,84
4: mov [rdi],edx
 add edx,ecx
 mov [rdi+8],edx
 LEAVE_
# mg_hit: ecx, edx -> eax = 62..64 button, 1000 + row, 2000 + row for its remove mark, or 0
PROC mg_hit,16
 LOC _rc,0
 mov r12d,ecx
 mov r13d,edx
 call mg_geom
 mov ebx,62
2: inv mg_button,ebx,_rc
 cmp r12d,[rbp+_rc]
 jl 3f
 cmp r12d,[rbp+_rc+8]
 jge 3f
 cmp r13d,[rbp+_rc+4]
 jl 3f
 cmp r13d,[rbp+_rc+12]
 jge 3f
 mov eax,ebx
 LEAVE_
3: inc ebx
 cmp ebx,64
 jbe 2b
 mov ecx,r12d
 sub ecx,[rip+mg_x]
 js 8f
 cmp ecx,[rip+mg_w]
 jge 8f
 cmp r13d,[rip+mg_y]
 jl 8f
 cmp r13d,[rip+mg_b]
 jge 8f
 mov eax,r13d
 sub eax,[rip+mg_y]
 add eax,[rip+mg_scroll]
 cdq
 idiv dword ptr [rip+mg_rh]
 cmp eax,[rip+mg_n]
 jae 8f
 mov ebx,eax
 lea rdx,[rip+mg_rows]
 cmp qword ptr [rdx+rbx*8],0 # the open document always takes part
 je 4f
 SCALE edx,40
 add ecx,edx
 cmp ecx,[rip+mg_w]
 jl 4f
 lea eax,[rbx+2000]
 LEAVE_
4: lea eax,[rbx+1000]
 LEAVE_
8: xor eax,eax
 LEAVE_
PROC merge_hover           # ecx, edx
 call mg_hit
 cmp eax,[rip+mg_hot]
 je 9f
 mov [rip+mg_hot],eax
 call redraw
9: LEAVE_
PROC merge_down            # ecx, edx
 mov r13d,edx
 call mg_hit
 mov ebx,eax
 cmp eax,2000
 jae 3f
 cmp eax,1000
 jae 4f
 test eax,eax
 jz 9f
 inv command,eax
 LEAVE_
3: lea ecx,[rbx-2000]
 call mg_remove
 call mg_geom
 call redraw
 LEAVE_
4: lea eax,[rbx-1000]
 mov [rip+mg_drag],eax
 mov dword ptr [rip+drag],D_ROW
 inv SetCapture,[rip+hwnd]
 inv SetTimer,[rip+hwnd],2,30,0
 call redraw
9: LEAVE_
PROC row_move              # the held row trades places until it is under the pointer
 call mg_geom
 mov eax,[rip+cury]
 sub eax,[rip+mg_y]
 add eax,[rip+mg_scroll]
 xor edx,edx
 test eax,eax
 cmovs eax,edx
 cdq
 idiv dword ptr [rip+mg_rh]
 mov ecx,[rip+mg_n]
 dec ecx
 cmp eax,ecx
 cmovg eax,ecx
 lea rdx,[rip+mg_rows]
 mov ecx,[rip+mg_drag]
2: cmp ecx,eax
 je 4f
 lea r8d,[rcx+1]
 jl 3f
 lea r8d,[rcx-1]
3: mov r9,[rdx+rcx*8]
 mov r10,[rdx+r8*8]
 mov [rdx+rcx*8],r10
 mov [rdx+r8*8],r9
 mov ecx,r8d
 jmp 2b
4: mov [rip+mg_drag],ecx
 call redraw
 LEAVE_
PROC mg_text               # rcx = dc, rdx = RECT*, r8 = UTF-8 text, r9d = DrawText flags
 mov rbx,rcx
 mov rsi,rdx
 mov edi,r9d
 mov rcx,r8
 call u8w
 inv DrawTextW,rbx,rax,~0,rsi,rdi
 LEAVE_
PROC paint_merge,96        # rcx = dc
 LOC _rc,0
 LOC _r2,16
 LOC _col,32
 mov r12,rcx
 call mg_geom
 # rows
 xor ebx,ebx
.Lmg_row:
 cmp ebx,[rip+mg_n]
 jae .Lmg_head
 mov eax,ebx
 imul eax,[rip+mg_rh]
 sub eax,[rip+mg_scroll]
 add eax,[rip+mg_y]
 mov esi,eax
 add eax,[rip+mg_rh]
 cmp eax,[rip+mg_y]
 jle .Lmg_next
 cmp esi,[rip+mg_b]
 jge .Lmg_head
 SCALE ecx,6
 mov edi,[rip+mg_rh]
 sub edi,ecx
 add edi,esi               # bottom, leaving a gap
 mov eax,[rip+mg_x]
 mov edx,eax
 add edx,[rip+mg_w]
 RC _rc,eax,esi,edx,edi
 mov r14d,0xD2CDC9
 mov r15d,0xFFFFFF
 cmp dword ptr [rip+drag],D_ROW
 jne 2f
 cmp ebx,[rip+mg_drag]
 jne 2f
 mov r14d,ACCENT
 mov r15d,0xFBEBDD
2: inv fill,r12,_rc,r14
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,r15
 # grip
 inv SelectObject,r12,[rip+font_ico]
 inv SetTextColor,r12,0xA39C97
 mov eax,[rip+mg_x]
 SCALE ecx,40
 mov eax,[rip+mg_x]
 add ecx,eax
 RC _rc,eax,esi,ecx,edi
 STR r8,""    # U+E76F
 inv mg_text,r12,_rc,r8,0x25
 # remove mark
 lea rdx,[rip+mg_rows]
 mov r13,[rdx+rbx*8]
 mov ecx,[rip+mg_x]
 add ecx,[rip+mg_w]
 mov r8d,ecx
 SCALE edx,40
 sub ecx,edx
 RC _rc,ecx,esi,r8d,edi
 test r13,r13
 jz 3f
 lea eax,[rbx+2000]
 cmp eax,[rip+mg_hot]
 jne 25f
 inv SetTextColor,r12,0x2B2BD6
25: STR r8,""  # U+E711
 inv mg_text,r12,_rc,r8,0x25
3: # size
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x8A827C
 mov edx,[rbp+_rc]
 SCALE ecx,90
 mov eax,edx
 sub eax,ecx
 RC _rc,eax,esi,edx,edi
 mov r8,[rip+doclen]
 test r13,r13
 jz 35f
 mov r8,[r13]
35: add r8,1023
 shr r8,10
 mov [rbp+_r2],r8
 STR rcx,"%u KB"
 call u8w
 inv wsprintfW,+statbuf,rax,[rbp+_r2]
 inv DrawTextW,r12,+statbuf,~0,_rc,0x26
 # "n. name"
 inv SelectObject,r12,[rip+font_big]
 inv SetTextColor,r12,0x3A3430
 mov edx,[rbp+_rc]
 mov eax,[rip+mg_x]
 SCALE ecx,46
 add ecx,[rip+mg_x]
 RC _rc,ecx,esi,edx,edi
 lea rcx,[r13+8]
 lea rax,[rip+filepath]
 test r13,r13
 cmovz rcx,rax
 call base_name
 mov r14,rax
 STR rcx,"%u.  %.200s"
 test r13,r13
 jnz 4f
 STR rcx,"%u.  %.200s  (현재 문서)"
4: call u8w
 lea r8d,[rbx+1]
 inv wsprintfW,+titlebuf,rax,r8,r14
 inv DrawTextW,r12,+titlebuf,~0,_rc,0x8824 # left, centre, one line, ellipsis, no prefix
.Lmg_next:
 inc ebx
 jmp .Lmg_row
.Lmg_head:                 # heading and footer cover rows scrolled under them
 xor eax,eax
 mov ecx,[rip+barh]
 mov edx,[rip+clientw]
 mov r8d,[rip+mg_y]
 RC _rc,eax,ecx,edx,r8d
 inv fill,r12,_rc,0xEBE7E4
 mov eax,[rip+mg_b]
 mov [rbp+_rc+4],eax
 mov eax,[rip+clienth]
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xEBE7E4
 mov eax,[rip+mg_x]
 mov edx,eax
 add edx,[rip+mg_w]
 SCALE ecx,18
 add ecx,[rip+barh]
 mov r8d,[rip+mg_y]
 mov eax,[rip+mg_x]
 RC _rc,eax,ecx,edx,r8d
 inv SelectObject,r12,[rip+font_big]
 inv SetTextColor,r12,0x3A3430
 STR r8,"PDF 병합"
 inv mg_text,r12,_rc,r8,0x20
 SCALE ecx,44
 add ecx,[rip+barh]
 mov [rbp+_rc+4],ecx
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x6A625C
 STR r8,"파일을 끌어서 순서를 바꾸세요. 위에서부터 차례로 합쳐집니다."
 inv mg_text,r12,_rc,r8,0x20
 # buttons
 mov ebx,62
.Lmg_btn:
 inv mg_button,ebx,_rc
 mov r14d,0xC4BEBA         # border, face, text
 mov r15d,0xFFFFFF
 mov r13d,0x3A3430
 cmp ebx,[rip+mg_hot]
 jne 5f
 mov r15d,0xF4F1EF
5: STR rsi,"+ 파일 추가"
 cmp ebx,62
 je 7f
 STR rsi,"취소"
 cmp ebx,64
 je 7f
 STR rsi,"병합"
 mov r14d,ACCENT
 mov r15d,ACCENT
 mov r13d,0xFFFFFF
 cmp dword ptr [rip+mg_n],2
 jae 7f
 mov r14d,0xD2CDC9         # needs two files
 mov r15d,0xD2CDC9
7: inv fill,r12,_rc,r14
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 inv fill,r12,_rc,r15
 inv SetTextColor,r12,r13
 inv mg_text,r12,_rc,rsi,0x25
 inc ebx
 cmp ebx,64
 jbe .Lmg_btn
 LEAVE_
