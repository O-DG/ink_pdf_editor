# ============================================================================
#  show.s - how the pages are laid out (one, two side by side, one row at a time) and the
#           presentation: a page at a time over the whole screen
# ============================================================================
.set PV_TWO,1              # two pages side by side
.set PV_ROW,2              # one row at a time, not all of them below each other
.set PV_COVER,4            # with PV_TWO: the first page alone, on the right
.data
 .globl pv_mode
pv_mode: .long 0
pv_cur: .long 0            # the page in use: of the two shown, the one gone to
pv_fit: .long 1            # a row alone fits the window until another zoom is asked for
pv_acc: .long 0            # wheel and arrow keys at the edge of a row, until the next one comes
.text
# pv_row: ebx = page -> eax = the first page of its row, ecx = how many are in it (edx is lost)
pv_row:
 mov ecx,1
 mov eax,ebx
 test dword ptr [rip+pv_mode],PV_TWO
 jz 9f
 test dword ptr [rip+pv_mode],PV_COVER
 jz 2f
 test ebx,ebx
 jz 9f
 dec eax
 and eax,-2
 inc eax
 jmp 3f
2: and eax,-2
3: mov edx,[rip+npages]
 sub edx,eax
 mov ecx,2
 cmp edx,ecx
 jge 9f
 mov ecx,1                 # the last one alone (and never none, without a document)
9: ret
# pv_two: ZF clear when the pages stand in pairs now
pv_two:
 cmp dword ptr [rip+ov_on],0
 jne 1f
 test dword ptr [rip+pv_mode],PV_TWO
 ret
1: cmp eax,eax
 ret
# pv_one: ZF clear when one row shows at a time (without a document there is none)
pv_one:
 cmp dword ptr [rip+ov_on],0
 jne 1f
 cmp dword ptr [rip+npages],0
 je 1f
 test dword ptr [rip+pv_mode],PV_ROW
 ret
1: cmp eax,eax
 ret
# pv_wide: eax = width of a page -> what its row takes: a pair is centred on the fold
pv_wide:
 call pv_two
 jz 9f
 add eax,eax
 add eax,[rip+gap]
9: ret
# pv_pairs: the pages in pairs (relayout). Caller holds [g_lock]
PROC pv_pairs
 xor ebx,ebx
 xor edi,edi               # widest page
 mov esi,[rip+gap]
1: cmp ebx,[rip+npages]
 jae 4f
 call pv_row
 lea r13d,[rbx+rcx]
 xor r12d,r12d             # the higher one of the two
2: call page_px
 mov rcx,[rip+pgy]
 mov [rcx+rbx*4],esi
 cmp eax,edi
 cmovg edi,eax
 cmp edx,r12d
 cmovg r12d,edx
 inc ebx
 cmp ebx,r13d
 jb 2b
 add esi,r12d
 add esi,[rip+gap]
 jmp 1b
4: mov [rip+doch],esi
 mov eax,[rip+gap]
 lea eax,[rax+rax*2]
 lea eax,[rax+rdi*2]
 mov [rip+docw],eax
 mov r14d,eax              # the fold
 sar r14d,1
 xor ebx,ebx
5: cmp ebx,[rip+npages]
 jae 9f
 call pv_row
 mov r12d,eax
 call page_px
 mov ecx,[rip+gap]
 sar ecx,1
 cmp ebx,r12d
 jne 6f
 test ebx,ebx
 jnz 7f
 test dword ptr [rip+pv_mode],PV_COVER
 jz 7f
6: mov edx,[rip+gap]       # on the right
 sub edx,ecx
 lea eax,[r14+rdx]
 jmp 8f
7: add ecx,eax             # on the left
 mov eax,r14d
 sub eax,ecx
8: mov rcx,[rip+pgx]
 mov [rcx+rbx*4],eax
 inc ebx
 jmp 5b
9: LEAVE_
# pv_refit: a row shown alone is as large as the window lets it be: another row, another window.
#  Caller holds [g_lock]
PROC pv_refit
 cmp dword ptr [rip+pv_fit],0
 je 9f
 mov eax,[rip+pv_cur]
 mov [rip+curpage],eax
 mov ecx,1
 call fit_zoom
 maxsd xmm0,[rip+zmin]
 minsd xmm0,[rip+zmax]
 ucomisd xmm0,[rip+zoom]
 je 9f
 movsd [rip+zoom],xmm0
 call relayout
 mov eax,[rip+docw]
 sub eax,[rip+vieww]
 sar eax,1
 mov [rip+scrollx],eax
9: LEAVE_
# pv_place: one row at a time: scrolly kept within the row of pv_cur
#  -> eax = its first page, edx = its last one, ecx = its width. Caller holds [g_lock]
PROC pv_place
 call pv_refit
 mov ebx,[rip+pv_cur]
 mov [rip+curpage],ebx
 call pv_row
 mov r12d,eax
 lea r13d,[rax+rcx-1]
 mov rcx,[rip+pgy]
 mov r14d,[rcx+rax*4]
 sub r14d,[rip+gap]        # its top
 xor esi,esi
 xor edi,edi
 mov ebx,r12d
1: call page_px
 cmp edx,esi
 cmovg esi,edx
 cmp eax,edi
 cmovg edi,eax
 inc ebx
 cmp ebx,r13d
 jbe 1b
 mov eax,[rip+gap]
 lea esi,[rsi+rax*2]
 mov eax,[rip+clienth]
 sub eax,[rip+barh]
 sub esi,eax               # how much of it does not fit
 mov eax,[rip+scrolly]
 jg 2f
 sar esi,1
 lea eax,[r14+rsi]
 jmp 3f
2: add esi,r14d
 cmp eax,esi
 cmovg eax,esi
 cmp eax,r14d
 cmovl eax,r14d
3: mov [rip+scrolly],eax
 mov eax,edi
 call pv_wide
 mov ecx,eax
 mov eax,r12d
 mov edx,r13d
 LEAVE_
# pv_step: ecx = 1 the next row, -1 the one before -> eax = 1 when there was one
PROC pv_step
 mov esi,ecx
 mov ebx,[rip+curpage]
 mov r12d,ebx
 cmp dword ptr [rip+ov_on],0
 je 1f
 add ebx,esi               # the overview: as it is numbered
 jmp 3f
1: call pv_row
 mov r12d,eax
 mov ebx,eax
 add ebx,ecx
 test esi,esi
 jns 3f
 lea ebx,[rax-1]
 test ebx,ebx
 js 3f
 call pv_row
 mov ebx,eax
3: test ebx,ebx
 js 8f
 cmp ebx,[rip+npages]
 jae 8f
 inv goto_page,rbx
 mov eax,1
 LEAVE_
8: inv goto_page,r12       # the first or the last: its top
 xor eax,eax
 LEAVE_
# pv_scroll: ecx, edx = pixels to the right and down. At the end of a row shown alone the next
#  one comes
PROC pv_scroll
 mov esi,ecx
 mov edi,edx
 mov r12d,[rip+scrollx]
 mov r13d,[rip+scrolly]
 add [rip+scrollx],esi
 add [rip+scrolly],edi
 call view_changed
 call pv_one
 jz 9f
 cmp r12d,[rip+scrollx]
 jne 8f
 cmp r13d,[rip+scrolly]
 jne 8f
 lea ebx,[rsi+rdi]
 mov eax,[rip+pv_acc]      # the other way: from the start
 xor eax,ebx
 jns 1f
 mov dword ptr [rip+pv_acc],0
1: add [rip+pv_acc],ebx
 SCALE ecx,72
 mov eax,[rip+pv_acc]
 cdq
 xor eax,edx
 sub eax,edx
 cmp eax,ecx
 jl 9f
 mov dword ptr [rip+pv_acc],0
 mov ecx,1
 test ebx,ebx
 jns 2f
 mov ecx,-1
2: call pv_step
 test eax,eax
 jz 9f
 test edi,edi              # back up: the end of that row
 jns 9f
 mov dword ptr [rip+scrolly],0x3FFFFFFF
 call view_changed
 jmp 9f
8: mov dword ptr [rip+pv_acc],0
9: LEAVE_
# pv_at: eax = scroll position wanted: the page there becomes the one in use (the scroll thumb)
pv_at:
 mov ecx,[rip+clienth]
 sub ecx,[rip+barh]
 sar ecx,1
 add ecx,eax
 xor eax,eax
 mov rdx,[rip+pgy]
1: inc eax
 cmp eax,[rip+npages]
 jae 2f
 cmp [rdx+rax*4],ecx
 jle 1b
2: dec eax
 mov [rip+pv_cur],eax
 ret
# pv_menu_fill: rcx = menu: the choices
PROC pv_menu_fill
 mov rbx,rcx
 .macro PVITEM id,want,s
 mov eax,[rip+pv_mode]
 and eax,PV_TWO|PV_ROW
 xor esi,esi
 cmp eax,\want
 jne 1f
 mov esi,8                 # MF_CHECKED
1: MITEM \id,"\s",rsi
 .endm
 PVITEM 121,PV_ROW,"한 쪽씩\t3"
 PVITEM 122,0,"한 쪽 연속\t4"
 PVITEM 123,PV_TWO|PV_ROW,"두 쪽씩\t5"
 PVITEM 124,PV_TWO,"두 쪽 연속\t6"
 MSEP
 mov eax,[rip+pv_mode]
 mov esi,1                 # grey without pairs
 test eax,PV_TWO
 jz 2f
 xor esi,esi
2: test eax,PV_COVER
 jz 3f
 or esi,8
3: MITEM 125,"첫 쪽은 표지로 따로\t7",rsi
 LEAVE_
PROC pv_menu,16            # the toolbar's button
 LOC _pt,0
 inv CreatePopupMenu
 test rax,rax
 jz 9f
 mov rbx,rax
 inv pv_menu_fill,rbx
 inv GetCursorPos,_pt
 inv TrackPopupMenu,rbx,0x102,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",0,[rip+hwnd],0
 mov r12d,eax
 inv DestroyMenu,rbx
 test r12d,r12d
 jz 9f
 inv command,r12
9: LEAVE_
PROC pv_load               # as it was left
 STR rdx,"PageView"
 inv reg_getd,+k_app,rdx,0
 and eax,7
 mov [rip+pv_mode],eax
 LEAVE_
# pv_command: ecx = 120 menu, 121 .. 124 the layouts, 125 the cover, 126 presentation from the page
#  in view, 127 from the first one
PROC pv_command
 mov ebx,ecx
 cmp ebx,120
 jne 1f
 call pv_menu
 LEAVE_
1: cmp dword ptr [rip+ov_on],0
 je 2f
 inv overview,~0
2: cmp ebx,126
 jb 3f
 xor ecx,ecx
 cmp ebx,127
 je 21f
 mov ecx,[rip+curpage]
21: call show_start
 LEAVE_
3: mov r12d,[rip+curpage]
 mov eax,[rip+pv_mode]
 cmp ebx,125
 jne 4f
 xor eax,PV_COVER
 jmp 5f
4: and eax,PV_COVER
 lea rcx,[rip+pv_bits]
 movzx ecx,byte ptr [rcx+rbx-121]
 or eax,ecx
5: mov [rip+pv_mode],eax
 STR rdx,"PageView"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+pv_mode]"
 mov dword ptr [rip+pv_acc],0
 inv EnterCriticalSection,+g_lock
 cmp ebx,125
 je 6f
 mov dword ptr [rip+pv_fit],1
 mov [rip+curpage],r12d
 mov ecx,[rip+pv_mode]     # one row at a time: all of it in the window; else as wide as there is room
 shr ecx,1
 and ecx,1
 call fit_zoom
 maxsd xmm0,[rip+zmin]
 minsd xmm0,[rip+zmax]
 test dword ptr [rip+pv_mode],PV_ROW
 jnz 51f
 minsd xmm0,[rip+zopen]
51: movsd [rip+zoom],xmm0
6: call relayout
 mov eax,[rip+docw]
 sub eax,[rip+vieww]
 sar eax,1
 mov [rip+scrollx],eax
 inv LeaveCriticalSection,+g_lock
 inv goto_page,r12
 call redraw
 LEAVE_
pv_bits: .byte PV_ROW,0,PV_TWO|PV_ROW,PV_TWO

# ---- presentation ------------------------------------------------------------------------
# A window without a frame over the monitor the program is on. Every page is drawn once for the
# size of that screen; the next one is made ready as soon as a page is shown.
.set SW_N,4                # pages kept
.set SW_PAGE,0             # -1 = free
.set SW_W,4
.set SW_H,8
.set SW_PX,16              # BGRA rows, the top one first (VirtualAlloc)
.set SWSIZE,24
.data
 .p2align 3
show_hwnd: .quad 0
show_cls: .long 0
show_page: .long 0
show_from: .long 0
show_blank: .long 0        # 0 a page, 1 black, 2 white, 3 the end
show_ui: .long 0           # the pointer and the page number show
show_num: .long 0          # a page number being typed
show_gen: .long 0
show_wh: .long 0
show_mx: .long -1
show_my: .long -1
.bss
 .p2align 3
show_w: .skip 4            # the screen
show_h: .skip 4
show_sl: .skip SW_N*SWSIZE
show_t: .skip 200
.text
PROC show_start,176        # ecx = page
 LOC _wc,0
 LOC _mi,80
 LOC _rc,120
 mov esi,ecx
 mov rcx,[rip+show_hwnd]
 test rcx,rcx
 jz 1f
 call SetFocus
 LEAVE_
1: cmp dword ptr [rip+npages],0
 je 9f
 call tp_close
 mov [rip+show_page],esi
 mov [rip+show_from],esi
 xor eax,eax
 mov [rip+show_blank],eax
 mov [rip+show_ui],eax
 mov [rip+show_num],eax
 mov [rip+show_wh],eax
 mov dword ptr [rip+show_mx],-1
 mov eax,[rip+docgen]
 mov [rip+show_gen],eax
 lea rcx,[rip+show_sl]
 mov eax,SW_N
11: mov dword ptr [rcx+SW_PAGE],-1
 mov qword ptr [rcx+SW_PX],0
 add rcx,SWSIZE
 dec eax
 jnz 11b
 cmp dword ptr [rip+show_cls],0
 jne 2f
 mov dword ptr [rip+show_cls],1
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+show_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 inv LoadIconW,rax,1
 mov [rbp+_wc+32],rax
 STR rcx,"InkShow"
 call u8w
 mov [rbp+_wc+64],rax
 inv RegisterClassExW,_wc
2: inv GetAncestor,[rip+hwnd],2
 mov r12,rax
 inv GetWindowRect,r12,_rc
 mov eax,[rbp+_rc]         # the screen its middle is on
 add eax,[rbp+_rc+8]
 sar eax,1
 mov ecx,[rbp+_rc+4]
 add ecx,[rbp+_rc+12]
 sar ecx,1
 shl rcx,32
 or rax,rcx
 mov dword ptr [rbp+_mi],40
 inv MonitorFromPoint,rax,2
 inv GetMonitorInfoW,rax,_mi
 test eax,eax
 jz 9f
 mov r13d,[rbp+_mi+4]
 mov r14d,[rbp+_mi+8]
 mov esi,[rbp+_mi+12]
 sub esi,r13d
 mov edi,[rbp+_mi+16]
 sub edi,r14d
 mov [rip+show_w],esi
 mov [rip+show_h],edi
 STR rcx,"InkShow"
 call u8w
 mov rbx,rax
 STR rcx,"프레젠테이션"
 call u8w
 mov r15,rax
 inv CreateWindowExW,0,rbx,r15,0x90000000,r13,r14,rsi,rdi,r12,0,[rip+hinst],0
 mov [rip+show_hwnd],rax
 test rax,rax
 jz 9f
 mov rbx,rax
 inv SetFocus,rbx
 inv SetThreadExecutionState,0x80000003 # the screen stays on
 inv SetTimer,rbx,3,400,0  # is it still the same document?
 inv SetCursor,0
9: LEAVE_
# show_get: ecx = page -> rax = it, drawn for the screen, or 0
PROC show_get
 mov ebx,ecx
 cmp ebx,[rip+npages]
 jae 8f
 lea rsi,[rip+show_sl]
 xor edx,edx
1: cmp [rsi+SW_PAGE],ebx
 je 7f
 add rsi,SWSIZE
 inc edx
 cmp edx,SW_N
 jb 1b
 mov eax,[rip+show_gen]
 cmp eax,[rip+docgen]
 jne 8f
 lea rcx,[rip+show_sl]     # its place: a free one, else the one furthest from the page shown
 mov rsi,rcx
 mov r8d,-1
 xor edx,edx
2: mov eax,[rcx+SW_PAGE]
 cmp eax,-1
 je 3f
 sub eax,[rip+show_page]
 mov r9d,eax
 neg r9d
 cmovns eax,r9d
 cmp eax,r8d
 jle 4f
 mov r8d,eax
 mov rsi,rcx
 jmp 4f
3: mov rsi,rcx
 jmp 5f
4: add rcx,SWSIZE
 inc edx
 cmp edx,SW_N
 jb 2b
5: mov rcx,[rsi+SW_PX]
 mov qword ptr [rsi+SW_PX],0
 mov dword ptr [rsi+SW_PAGE],-1
 call vfree
 mov rax,[rip+pgw]         # as large as the screen lets it be
 cvtss2sd xmm4,dword ptr [rax+rbx*4]
 mov rax,[rip+pgh]
 cvtss2sd xmm5,dword ptr [rax+rbx*4]
 cvtsi2sd xmm0,dword ptr [rip+show_w]
 divsd xmm0,xmm4
 cvtsi2sd xmm1,dword ptr [rip+show_h]
 divsd xmm1,xmm5
 minsd xmm0,xmm1
 mulsd xmm4,xmm0
 mulsd xmm5,xmm0
 cvtsd2si eax,xmm4
 cvtsd2si ecx,xmm5
 cmp eax,1
 jl 8f
 cmp ecx,1
 jl 8f
 mov [rip+mk_rw],eax
 mov [rip+mk_rh],ecx
 mov [rip+mk_rpage],ebx
 call mk_pixels
 test rax,rax
 jz 8f
 mov r12,rax
 mov r13d,[rip+mk_pw]
 mov r14d,[rip+mk_ph]
 imul r13,r14              # pixels
 lea rdx,[r13*4]
 inv VirtualAlloc,0,rdx,0x3000,4
 mov r15,rax
 test rax,rax
 jz 6f
 mov rdx,r12
 mov rdi,rax
 mov rcx,r13
51: movzx eax,word ptr [rdx]
 movzx r8d,byte ptr [rdx+2]
 shl r8d,16
 or eax,r8d
 stosd
 add rdx,3
 dec rcx
 jnz 51b
 mov [rsi+SW_PAGE],ebx
 mov eax,[rip+mk_pw]
 mov [rsi+SW_W],eax
 mov [rsi+SW_H],r14d
 mov [rsi+SW_PX],r15
6: mov rcx,r12
 call vfree
 test r15,r15
 jz 8f
7: mov rax,rsi
 LEAVE_
8: xor eax,eax
 LEAVE_
# show_to: ecx = page, or behind the last one: the end
PROC show_to
 mov ebx,ecx
 mov dword ptr [rip+show_num],0
 mov dword ptr [rip+show_blank],0
 test ebx,ebx
 jns 1f
 xor ebx,ebx
1: mov eax,[rip+npages]
 cmp ebx,eax
 jb 2f
 lea ebx,[rax-1]
 mov dword ptr [rip+show_blank],3
2: mov [rip+show_page],ebx
 inv InvalidateRect,[rip+show_hwnd],0,0
 inv SetTimer,[rip+show_hwnd],1,20,0 # then the next one is made ready
 LEAVE_
# show_step: ecx = 1 on, -1 back
PROC show_step
 mov esi,ecx
 mov eax,[rip+show_blank]
 test eax,eax
 jz 3f
 mov ecx,[rip+show_page]
 cmp eax,3
 jne 4f                    # black or white: the page again
 test esi,esi
 js 4f                     # from the end back to the last page
 inv DestroyWindow,[rip+show_hwnd]
 LEAVE_
3: mov ecx,[rip+show_page]
 add ecx,esi
4: call show_to
 LEAVE_
show_strip:                # rcx = RECT*: where the page number is
 push rbx
 mov rbx,rcx
 mov eax,[rip+show_w]
 mov ecx,eax
 mov [rbx+8],ecx
 SCALE eax,300
 sub [rbx+8],eax           # (left: right - 300)
 mov eax,[rbx+8]
 mov [rbx],eax
 mov eax,[rip+show_w]
 mov [rbx+8],eax
 SCALE eax,64
 mov ecx,[rip+show_h]
 mov [rbx+12],ecx
 sub ecx,eax
 mov [rbx+4],ecx
 pop rbx
 ret
PROC show_uiset,16         # ecx = 1 the pointer and the number, 0 without
 LOC _r,0
 cmp ecx,[rip+show_ui]
 je 1f
 mov [rip+show_ui],ecx
 lea rcx,[rbp+_r]
 call show_strip
 inv InvalidateRect,[rip+show_hwnd],_r,0
 call show_cursor
1: LEAVE_
PROC show_cursor
 xor eax,eax
 cmp [rip+show_ui],eax
 je 1f
 inv LoadCursorW,0,32512
1: inv SetCursor,rax
 LEAVE_
PROC show_paint,208
 LOC _ps,0
 LOC _r,80
 LOC _bi,96
 LOC _sc,176
 LOC _bm,184
 LOC _old,192
 inv BeginPaint,[rip+show_hwnd],_ps
 mov [rbp+_sc],rax         # all of it at once: the number does not flicker over the page
 mov r12,rax
 inv CreateCompatibleDC,r12
 mov r13,rax
 inv CreateCompatibleBitmap,r12,"dword ptr [rip+show_w]","dword ptr [rip+show_h]"
 mov [rbp+_bm],rax
 inv SelectObject,r13,rax
 mov [rbp+_old],rax
 mov r12,r13
 xor eax,eax
 mov [rbp+_r],rax
 mov eax,[rip+show_w]
 mov [rbp+_r+8],eax
 mov eax,[rip+show_h]
 mov [rbp+_r+12],eax
 inv SetBkMode,r12,1
 mov eax,[rip+show_blank]
 test eax,eax
 jz 3f
 xor r8d,r8d
 cmp eax,2
 jne 1f
 mov r8d,0xFFFFFF
1: inv fill,r12,_r,r8
 cmp dword ptr [rip+show_blank],3
 jne 8f
 inv SelectObject,r12,[rip+font_big]
 inv SetTextColor,r12,0xB0B0B0
 STR rcx,"프레젠테이션이 끝났습니다. 한 번 더 넘기면 닫힙니다."
 call u8w
 inv DrawTextW,r12,rax,~0,_r,0x25
 jmp 8f
3: inv show_get,"dword ptr [rip+show_page]"
 mov rbx,rax
 test rax,rax
 jnz 4f
 inv fill,r12,_r,0
 jmp 6f
4: mov esi,[rip+show_w]     # in the middle, black around it
 sub esi,[rbx+SW_W]
 sar esi,1
 mov edi,[rip+show_h]
 sub edi,[rbx+SW_H]
 sar edi,1
 mov [rbp+_r+12],edi       # above
 inv fill,r12,_r,0
 mov eax,edi
 add eax,[rbx+SW_H]
 mov [rbp+_r+4],eax        # below
 mov eax,[rip+show_h]
 mov [rbp+_r+12],eax
 inv fill,r12,_r,0
 mov dword ptr [rbp+_r+4],0
 mov [rbp+_r+8],esi        # left
 inv fill,r12,_r,0
 mov eax,esi
 add eax,[rbx+SW_W]
 mov [rbp+_r],eax          # right
 mov eax,[rip+show_w]
 mov [rbp+_r+8],eax
 inv fill,r12,_r,0
 push rdi
 lea rdi,[rbp+_bi]
 xor eax,eax
 mov ecx,10
 rep stosd
 pop rdi
 mov dword ptr [rbp+_bi],40
 mov r13d,[rbx+SW_W]
 mov [rbp+_bi+4],r13d
 mov r14d,[rbx+SW_H]
 mov eax,r14d
 neg eax
 mov [rbp+_bi+8],eax
 mov dword ptr [rbp+_bi+12],0x200001
 inv StretchDIBits,r12,rsi,rdi,r13,r14,0,0,r13,r14,[rbx+SW_PX],_bi,0,0xCC0020
6: cmp dword ptr [rip+show_num],0
 jne 7f
 cmp dword ptr [rip+show_ui],0
 je 8f
7: lea rcx,[rbp+_r]        # the page number, bottom right
 call show_strip
 SCALE eax,20
 sub [rbp+_r+8],eax
 sub [rbp+_r+12],eax
 SCALE eax,8
 add [rbp+_r+4],eax
 mov edi,[rip+show_num]
 test edi,edi
 jz 71f
 STR rcx,"%u쪽으로 이동: Enter"
 call u8w
 inv wsprintfW,+show_t,rax,rdi
 jmp 72f
71: STR rcx,"%u / %u"
 call u8w
 mov edi,[rip+show_page]
 inc edi
 inv wsprintfW,+show_t,rax,rdi,"dword ptr [rip+npages]"
 SCALE ecx,110             # (short: a small box)
 mov eax,[rbp+_r+8]
 sub eax,ecx
 mov [rbp+_r],eax
72: inv fill,r12,_r,0x3A3430
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0xFFFFFF
 inv DrawTextW,r12,+show_t,~0,_r,0x25
8: inv BitBlt,[rbp+_sc],0,0,"dword ptr [rip+show_w]","dword ptr [rip+show_h]",r12,0,0,0xCC0020
 inv SelectObject,r12,[rbp+_old]
 inv DeleteObject,[rbp+_bm]
 inv DeleteDC,r12
 inv EndPaint,[rip+show_hwnd],_ps
 LEAVE_
PROC show_key              # ecx = virtual key
 mov ebx,ecx
 mov eax,ebx               # a number and Enter: that page
 sub eax,0x30
 cmp eax,9
 jbe 1f
 mov eax,ebx
 sub eax,0x60
 cmp eax,9
 ja 2f
1: mov ecx,[rip+show_num]
 cmp ecx,9999
 ja 9f
 lea ecx,[rcx+rcx*4]
 lea ecx,[rax+rcx*2]
 mov [rip+show_num],ecx
 inv InvalidateRect,[rip+show_hwnd],0,0
 LEAVE_
2: cmp ebx,0x0D
 jne 3f
 mov ecx,[rip+show_num]
 test ecx,ecx
 jz 3f
 mov eax,[rip+npages]
 cmp ecx,eax
 cmova ecx,eax
 dec ecx
 call show_to
 LEAVE_
3: lea rsi,[rip+show_keys]
4: movzx eax,byte ptr [rsi]
 test eax,eax
 jz 9f
 movzx ecx,byte ptr [rsi+1]
 add rsi,2
 cmp eax,ebx
 jne 4b
 mov esi,ecx
 cmp esi,1
 jne 5f
 inv show_step,1
 LEAVE_
5: cmp esi,2
 jne 6f
 mov ecx,-1
 call show_step
 LEAVE_
6: cmp esi,3
 jne 61f
 inv show_to,0
 LEAVE_
61: cmp esi,4
 jne 62f
 mov ecx,[rip+npages]
 dec ecx
 call show_to
 LEAVE_
62: cmp esi,7
 jne 7f
 inv DestroyWindow,[rip+show_hwnd]
 LEAVE_
7: sub esi,4               # 5 black, 6 white: again, and the page is back
 cmp dword ptr [rip+show_blank],3
 je 9f
 mov dword ptr [rip+show_num],0
 xor eax,eax
 cmp esi,[rip+show_blank]
 cmovne eax,esi
 mov [rip+show_blank],eax
 inv InvalidateRect,[rip+show_hwnd],0,0
9: LEAVE_
show_keys: .byte 0x27,1,0x28,1,0x22,1,0x20,1,0x0D,1,0x4E,1, 0x25,2,0x26,2,0x21,2,0x08,2,0x50,2
 .byte 0x24,3,0x23,4, 0x42,5,0xBE,5,0x57,6,0xBC,6, 0x1B,7,0x74,7, 0
PROC show_proc
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 mov r12,r9
 cmp esi,0x0F
 je 10f
 cmp esi,0x14
 je 11f
 cmp esi,0x100
 je 12f
 cmp esi,0x201
 je 13f
 cmp esi,0x205
 je 14f
 cmp esi,0x20A
 je 15f
 cmp esi,0x200
 je 16f
 cmp esi,0x113
 je 17f
 cmp esi,0x20
 je 18f
 cmp esi,0x7E              # another resolution
 je 19f
 cmp esi,2
 je 20f
 inv DefWindowProcW,rbx,rsi,rdi,r12
 LEAVE_
10: call show_paint
 jmp 99f
11: mov eax,1
 LEAVE_
12: inv show_key,rdi
 jmp 99f
13: inv show_step,1
 jmp 99f
14: mov ecx,-1
 call show_step
 jmp 99f
15: mov eax,edi            # the wheel: a notch, a page
 sar eax,16
 mov ecx,[rip+show_wh]     # (turned round: from the start)
 xor ecx,eax
 jns 151f
 mov dword ptr [rip+show_wh],0
151: add eax,[rip+show_wh]
 mov [rip+show_wh],eax
 mov ecx,1
 cmp eax,-120
 jle 152f
 mov ecx,-1
 cmp eax,120
 jl 99f
152: mov dword ptr [rip+show_wh],0
 call show_step
 jmp 99f
16: movsx eax,r12w          # moved by hand: the pointer for a while
 mov ecx,r12d
 sar ecx,16
 mov edx,[rip+show_mx]
 mov r8d,[rip+show_my]
 mov [rip+show_mx],eax
 mov [rip+show_my],ecx
 cmp edx,-1
 je 99f
 cmp edx,eax
 jne 161f
 cmp r8d,ecx
 je 99f
161: inv show_uiset,1
 inv SetTimer,rbx,2,2000,0
 jmp 99f
17: cmp edi,1
 jne 171f
 inv KillTimer,rbx,1       # the next page, then the one before
 cmp dword ptr [rip+show_blank],3
 je 99f
 mov ecx,[rip+show_page]
 inc ecx
 call show_get
 mov ecx,[rip+show_page]
 dec ecx
 js 99f
 call show_get
 jmp 99f
171: cmp edi,2
 jne 172f
 inv KillTimer,rbx,2
 inv show_uiset,0
 jmp 99f
172: mov eax,[rip+show_gen]
 cmp eax,[rip+docgen]
 je 99f
19: inv DestroyWindow,rbx
 jmp 99f
18: call show_cursor
 mov eax,1
 LEAVE_
20: mov qword ptr [rip+show_hwnd],0
 inv SetThreadExecutionState,0x80000000
 lea rsi,[rip+show_sl]
 mov edi,SW_N
21: mov rcx,[rsi+SW_PX]
 mov qword ptr [rsi+SW_PX],0
 mov dword ptr [rsi+SW_PAGE],-1
 call vfree
 add rsi,SWSIZE
 dec edi
 jnz 21b
 inv SetFocus,[rip+hwnd]
 mov eax,[rip+show_gen]    # the document goes to the page shown last
 cmp eax,[rip+docgen]
 jne 99f
 mov ecx,[rip+show_page]
 cmp ecx,[rip+show_from]
 je 99f
 call goto_page
99: xor eax,eax
 LEAVE_
