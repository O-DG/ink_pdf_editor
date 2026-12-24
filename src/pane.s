# ============================================================================
#  pane.s - one window, several documents side by side or one above the other.
#  Every pane past the first is another start of this program whose window has
#  become a child of the host window; the host keeps its own document in the
#  first pane, lays the others out, and draws the bars between them, which can
#  be dragged. A pane can close (its tabs go to the first pane), become a window
#  of its own again, and other windows can join as tabs or as panes.
#
#  messages: 0x8013 a pane joins the host (wParam = its window, lParam = direction)
#            0x8014 to a pane: become a window of its own
#            0x8015 a pane leaves the host (wParam = its window)
#            0x8016 send every tab to the window wParam, then close
#            0x8017 to the host: -> how many panes
#            0x8018 to a window: join the host wParam as a pane (lParam = direction)
#            0x801A to the host: the pane wParam was clicked, it gets the toolbar
#            0x801B to itself: send what changed (tools, state for the toolbar)
#            0x801C to the host: pass the tools on to the panes but wParam
#            0x801D to a pane: wParam = 1 when it is the one the toolbar works on
#  One toolbar for the window: the host draws it across the whole width, the panes
#  have none. Tools (tool, colours, size, text styles, stamp) are the same in every
#  pane; the document buttons act on the pane clicked last.
# ============================================================================
.set PN_MAX,4
.set D_SPLIT,13            # a bar between panes held
.set TAG_TOOLS,0x494E54    # WM_COPYDATA between panes of one window: tools,
.set TAG_STAT,0x494E53     #  and a pane's state for the toolbar

.data
 .p2align 3
 .globl pn_n,pn_dir,pn_hw,pn_sz,pn_host,pn_W,pn_H,pn_act,pn_isact,barw,pn_stgen
pn_n: .long 1              # panes in this window, this one's own included
pn_dir: .long 0            # 0 side by side, 1 one above the other
pn_W: .long 0              # the whole client area
pn_H: .long 0
pn_drag: .long -1          # the bar held
pn_d0: .long 0
pn_s0: .long 0
pn_s1: .long 0
pn_argdir: .long 0
pn_act: .long 0            # host: the pane the toolbar works on
pn_isact: .long 0          # pane: it is that one
pn_barw: .long 0           # host with panes: the toolbar's width, the whole window
barw: .long 0              # width of the toolbar
pn_stgen: .long 0          # counts stamp choices: the others load it again
pn_tready: .long 0         # pane: tools came from the host (until then it sends none)
pn_posted: .long 0
 .p2align 3
pn_tsent: .fill 36,4,0     # tools as last sent or taken
pn_ssent: .fill 4,4,0      # state for the toolbar, as last sent
pn_tnow: .fill 36,4,0
pn_snow: .fill 4,4,0
pn_rs: .fill 16,4,0        # host: each pane's state for the toolbar
 .p2align 3
pn_hw: .quad 0,0,0,0       # the panes' windows (0: this one)
pn_sz: .long 0,0,0,0       # their lengths along the direction
pn_host: .quad 0           # this window is a pane of that window
pn_arghost: .quad 0        # "/pane host direction ...": to join it when started
pn_list: .fill 32,8,0
.text

pn_gap:                    # -> eax = width of a bar
 mov eax,6
 imul eax,[rip+dpi]
 add eax,48
 cdq
 push rcx
 mov ecx,96
 idiv ecx
 pop rcx
 ret

# pn_layout: the client area pn_W x pn_H shared by the panes, under the one toolbar
PROC pn_layout
 call pn_layout0
 call uc_place             # the update card stays in its corner, above the panes
 LEAVE_
PROC pn_layout0,16
 LOC _try,0
 mov r12d,[rip+pn_W]
 mov r13d,[rip+pn_H]
 test r12d,r12d
 jz 9f
 xor eax,eax               # the toolbar: as wide as the window when it has panes
 cmp qword ptr [rip+pn_host],0
 jne 1f
 cmp dword ptr [rip+pn_n],1
 jbe 1f
 mov eax,r12d
1: mov [rip+pn_barw],eax
 cmp dword ptr [rip+pn_n],1
 ja 2f
 inv on_size,r12,r13
 LEAVE_
2: mov dword ptr [rbp+_try],2  # twice at most: the toolbar's height may change
20: call pn_gap
 mov r15d,eax
 mov ecx,[rip+pn_n]        # length to share
 dec ecx
 imul ecx,eax
 mov r14d,r12d
 cmp dword ptr [rip+pn_dir],0
 je 3f
 mov r14d,r13d
 sub r14d,[rip+tbh]
3: sub r14d,ecx
 jg 31f
 mov r14d,1
31: xor eax,eax            # the lengths kept in proportion
 xor ecx,ecx
 lea rsi,[rip+pn_sz]
4: mov edx,[rsi+rcx*4]
 test edx,edx
 jg 41f
 mov edx,1
 mov [rsi+rcx*4],edx
41: add eax,edx
 inc ecx
 cmp ecx,[rip+pn_n]
 jb 4b
 mov edi,eax               # sum
 xor ecx,ecx
 xor ebx,ebx               # given out
5: lea eax,[rcx+1]
 cmp eax,[rip+pn_n]
 jae 51f
 mov eax,[rsi+rcx*4]
 imul eax,r14d
 cdq
 idiv edi
 cmp eax,1
 adc eax,0
 mov [rsi+rcx*4],eax
 add ebx,eax
 inc ecx
 jmp 5b
51: mov eax,r14d           # the last one: what is left
 sub eax,ebx
 cmp eax,1
 jge 52f
 mov eax,1
52: mov [rsi+rcx*4],eax
 mov ebx,[rip+tbh]         # the first pane, toolbar included
 mov eax,[rip+pn_sz]
 cmp dword ptr [rip+pn_dir],0
 jne 61f
 inv on_size,rax,r13
 jmp 62f
61: add eax,ebx
 inv on_size,r12,rax
62: cmp ebx,[rip+tbh]      # the toolbar changed height: once more
 je 63f
 dec dword ptr [rbp+_try]
 jnz 20b
63: mov ebx,[rip+pn_sz]    # position along, past the first pane
 add ebx,r15d
 mov edi,1
6: lea rsi,[rip+pn_sz]
 mov esi,[rsi+rdi*4]       # its length
 lea rcx,[rip+pn_hw]
 mov rcx,[rcx+rdi*8]
 mov r10d,[rip+tbh]
 cmp dword ptr [rip+pn_dir],0
 jne 71f
 mov r11d,r13d
 sub r11d,r10d
 inv SetWindowPos,rcx,0,rbx,r10,rsi,r11,0x4014 # NOZORDER NOACTIVATE ASYNC
 jmp 8f
71: add r10d,ebx
 inv SetWindowPos,rcx,0,0,r10,r12,rsi,0x4014
8: lea rsi,[rip+pn_sz]
 add ebx,[rsi+rdi*4]
 add ebx,r15d
 inc edi
 cmp edi,[rip+pn_n]
 jb 6b
 inv InvalidateRect,[rip+hwnd],0,0
9: LEAVE_

# pn_bar: ecx, edx = client point -> eax = the bar under it, or -1
PROC pn_bar
 mov eax,-1
 cmp dword ptr [rip+pn_n],1
 jbe 9f
 mov r8d,ecx               # along the direction, under the toolbar
 sub edx,[rip+tbh]
 js 9f
 cmp dword ptr [rip+pn_dir],0
 je 2f
 mov r8d,edx
2: call pn_gap
 mov r9d,eax
 xor ecx,ecx
 xor edx,edx               # end of pane ecx
 lea rsi,[rip+pn_sz]
3: lea eax,[rcx+1]
 cmp eax,[rip+pn_n]
 jae 8f
 add edx,[rsi+rcx*4]
 cmp r8d,edx
 jl 8f
 lea eax,[rdx+r9]
 cmp r8d,eax
 jl 4f
 mov edx,eax
 inc ecx
 jmp 3b
4: mov eax,ecx
 LEAVE_
8: mov eax,-1
9: LEAVE_

# pn_mouse: esi = message, ecx, edx = client point -> eax = 1 when it was for a bar
PROC pn_mouse
 mov r12d,ecx
 mov r13d,edx
 mov ebx,esi
 cmp dword ptr [rip+pn_n],1
 jbe 8f
 cmp ebx,0x202
 je 5f
 cmp dword ptr [rip+drag],D_SPLIT
 je 4f
 cmp dword ptr [rip+drag],D_NONE
 jne 8f
 inv pn_bar,r12,r13
 test eax,eax
 js 8f
 mov [rip+curx],r12d       # for the cursor
 mov [rip+cury],r13d
 cmp ebx,0x201
 jne 7f
 mov [rip+pn_drag],eax     # pressed: held
 lea rcx,[rip+pn_sz]
 mov edx,[rcx+rax*4]
 mov [rip+pn_s0],edx
 mov edx,[rcx+rax*4+4]
 mov [rip+pn_s1],edx
 mov eax,r12d
 cmp dword ptr [rip+pn_dir],0
 je 3f
 mov eax,r13d
3: mov [rip+pn_d0],eax
 mov dword ptr [rip+drag],D_SPLIT
 inv SetCapture,[rip+hwnd]
 jmp 7f
4: cmp ebx,0x200           # moved while held: the two panes beside it
 jne 7f
 mov eax,r12d
 cmp dword ptr [rip+pn_dir],0
 je 41f
 mov eax,r13d
41: sub eax,[rip+pn_d0]
 mov r14d,eax
 SCALE esi,120             # the smallest a pane gets
 mov eax,[rip+pn_s0]
 add eax,r14d
 cmp eax,esi
 jge 42f
 mov eax,esi
42: mov ecx,[rip+pn_s0]
 add ecx,[rip+pn_s1]
 sub ecx,esi
 cmp eax,ecx
 jle 43f
 mov eax,ecx
43: cmp eax,esi            # both too small: as it was
 jl 7f
 mov edx,[rip+pn_s0]
 add edx,[rip+pn_s1]
 sub edx,eax
 mov ecx,[rip+pn_drag]
 lea r8,[rip+pn_sz]
 mov [r8+rcx*4],eax
 mov [r8+rcx*4+4],edx
 call pn_layout
 call pn_paint
 jmp 7f
5: cmp dword ptr [rip+drag],D_SPLIT
 jne 8f
 mov dword ptr [rip+drag],D_NONE
 mov dword ptr [rip+pn_drag],-1
 call ReleaseCapture
7: call set_cursor
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# pn_cursor: -> eax = the cursor over a bar, or 0
pn_cursor:
 xor eax,eax
 cmp dword ptr [rip+pn_n],1
 jbe 9f
 cmp dword ptr [rip+drag],D_SPLIT
 je 2f
 mov ecx,[rip+cury]
 cmp ecx,[rip+tbh]
 jl 9f
 cmp ecx,[rip+clienth]
 jge 2f
 mov ecx,[rip+curx]
 cmp ecx,[rip+clientw]
 jl 9f
2: mov eax,32644           # SIZEWE
 cmp dword ptr [rip+pn_dir],0
 je 9f
 mov eax,32645             # SIZENS
9: ret

# pn_paint: the bars between the panes
PROC pn_paint,48
 LOC _rc,0
 cmp dword ptr [rip+pn_n],1
 jbe 9f
 inv GetDC,[rip+hwnd]
 mov r12,rax
 call pn_gap
 mov r13d,eax
 xor ebx,ebx               # position
 xor edi,edi
2: lea eax,[rdi+1]
 cmp eax,[rip+pn_n]
 jae 8f
 lea rsi,[rip+pn_sz]
 add ebx,[rsi+rdi*4]
 mov dword ptr [rbp+_rc],0
 mov eax,[rip+tbh]
 mov [rbp+_rc+4],eax
 mov eax,[rip+pn_W]
 mov [rbp+_rc+8],eax
 mov eax,[rip+pn_H]
 mov [rbp+_rc+12],eax
 lea eax,[rbx+r13]
 cmp dword ptr [rip+pn_dir],0
 jne 3f
 mov [rbp+_rc],ebx
 mov [rbp+_rc+8],eax
 jmp 4f
3: mov ecx,[rip+tbh]
 add ecx,ebx
 mov [rbp+_rc+4],ecx
 add eax,[rip+tbh]
 mov [rbp+_rc+12],eax
4: mov r14d,0xD6D0CA
 cmp edi,[rip+pn_drag]
 jne 41f
 mov r14d,0xD9A066
41: inv fill,r12,_rc,r14
 mov eax,r13d              # a short grip in the middle
 shr eax,1
 cmp dword ptr [rip+pn_dir],0
 jne 5f
 add eax,ebx
 mov [rbp+_rc],eax
 inc eax
 mov [rbp+_rc+8],eax
 SCALE r14d,20
 mov eax,[rip+pn_H]
 add eax,[rip+tbh]
 shr eax,1
 mov ecx,eax
 sub ecx,r14d
 mov [rbp+_rc+4],ecx
 add eax,r14d
 mov [rbp+_rc+12],eax
 jmp 6f
5: add eax,ebx
 add eax,[rip+tbh]
 mov [rbp+_rc+4],eax
 inc eax
 mov [rbp+_rc+12],eax
 SCALE r14d,20
 mov eax,[rip+pn_W]
 shr eax,1
 mov ecx,eax
 sub ecx,r14d
 mov [rbp+_rc],ecx
 add eax,r14d
 mov [rbp+_rc+8],eax
6: inv fill,r12,_rc,0x9A928C
 add ebx,r13d
 inc edi
 jmp 2b
8: inv ReleaseDC,[rip+hwnd],r12
9: LEAVE_

# ---- the host ------------------------------------------------------------------------------------
# pn_add: rcx = window of a pane that joined, edx = direction
PROC pn_add
 mov rbx,rcx
 mov r12d,edx
 inv IsWindow,rbx
 test eax,eax
 jz 9f
 mov eax,[rip+pn_n]
 cmp eax,PN_MAX
 jb 2f
 inv PostMessageW,rbx,0x8014,0,0 # no room: a window of its own
 LEAVE_
2: mov r13d,r12d           # the place asked for (0: at the end)
 shr r13d,1
 and r12d,1
 mov [rip+pn_dir],r12d
 cmp r13d,1
 jb 21f
 cmp r13d,eax
 jbe 22f
21: mov r13d,eax
22: mov ecx,eax            # room there: the ones after it move on
23: cmp ecx,r13d
 jbe 24f
 lea rdx,[rip+pn_hw]
 mov r8,[rdx+rcx*8-8]
 mov [rdx+rcx*8],r8
 lea rdx,[rip+pn_rs]
 mov r9d,ecx
 shl r9d,4
 movups xmm0,[rdx+r9-16]
 movups [rdx+r9],xmm0
 dec ecx
 jmp 23b
24: lea rcx,[rip+pn_hw]
 mov [rcx+r13*8],rbx
 mov ecx,[rip+pn_act]
 cmp ecx,r13d
 jb 25f
 inc dword ptr [rip+pn_act]
25: inc dword ptr [rip+pn_n]
 xor ecx,ecx               # all the same size
 lea rdx,[rip+pn_sz]
3: mov dword ptr [rdx+rcx*4],100
 inc ecx
 cmp ecx,PN_MAX
 jb 3b
 imul eax,r13d,16          # its state for the toolbar comes later
 lea rcx,[rip+pn_rs]
 xor edx,edx
 mov [rcx+rax],rdx
 mov [rcx+rax+8],rdx
 call pn_layout
 call pn_tpack             # the window's tools are its tools
 lea rsi,[rip+pn_tnow]
 lea rdi,[rip+pn_tsent]
 mov ecx,34
 rep movsd
 inv pn_send,rbx,TAG_TOOLS,+pn_tsent,136
 inv pn_setact,r13         # the toolbar works on it, the keys go to it
 inv SetFocus,rbx
9: LEAVE_
# pn_remove: rcx = window of a pane that left
PROC pn_remove
 lea rsi,[rip+pn_hw]
 mov eax,1
2: cmp eax,[rip+pn_n]
 jae 9f
 cmp [rsi+rax*8],rcx
 je 3f
 inc eax
 jmp 2b
3: lea rdx,[rip+pn_sz]     # the one before it takes its room
 mov ecx,[rdx+rax*4]
 add [rdx+rax*4-4],ecx
 mov r12d,eax              # the toolbar: on the first pane if it was on this one
 mov ecx,[rip+pn_act]
 cmp ecx,eax
 jb 33f
 jne 32f
 xor ecx,ecx
 jmp 33f
32: dec ecx
33: mov [rip+pn_act],ecx
 mov eax,r12d
4: lea ecx,[rax+1]
 cmp ecx,[rip+pn_n]
 jae 5f
 mov r8,[rsi+rcx*8]
 mov [rsi+rax*8],r8
 mov r8d,[rdx+rcx*4]
 mov [rdx+rax*4],r8d
 lea r9,[rip+pn_rs]
 mov r10d,ecx
 shl r10d,4
 movups xmm0,[r9+r10]
 mov r10d,eax
 shl r10d,4
 movups [r9+r10],xmm0
 mov eax,ecx
 jmp 4b
5: mov qword ptr [rsi+rax*8],0
 dec dword ptr [rip+pn_n]
 mov dword ptr [rip+pn_drag],-1
 cmp dword ptr [rip+drag],D_SPLIT
 jne 6f
 mov dword ptr [rip+drag],D_NONE
6: call pn_layout
 call pn_tellact
 mov eax,[rip+pn_act]
 test eax,eax
 jnz 7f
 inv SetFocus,[rip+hwnd]
 LEAVE_
7: lea rcx,[rip+pn_hw]
 inv SetFocus,[rcx+rax*8]
9: LEAVE_
# pn_close: the host is closing: -> eax = 1 when every pane closed (each may ask first)
PROC pn_close
2: mov eax,[rip+pn_n]
 cmp eax,1
 jbe 8f
 dec eax
 lea rcx,[rip+pn_hw]
 mov rbx,[rcx+rax*8]
 inv SendMessageW,rbx,0x10,0,0 # WM_CLOSE: its edits may ask
 inv IsWindow,rbx
 test eax,eax
 jnz 7f
 inv pn_remove,rbx         # its 0x8015 may still be on the way
 jmp 2b
7: xor eax,eax
 LEAVE_
8: mov eax,1
 LEAVE_

# ---- a pane ---------------------------------------------------------------------------------------
# pn_join: rcx = host window, edx = direction: this window becomes a pane there. eax = 1 done
PROC pn_join
 mov r12,rcx
 mov r13d,edx
 inv IsWindow,r12
 test eax,eax
 jz 8f
 cmp r12,[rip+hwnd]
 je 8f
 cmp qword ptr [rip+pn_host],0
 jne 8f
 cmp dword ptr [rip+pn_n],1 # panes of its own: they come along as tabs first
 jbe 2f
 inv pn_gather,[rip+hwnd]
 cmp dword ptr [rip+pn_n],1
 ja 8f
2: inv IsZoomed,[rip+hwnd]   # not full screen any more
 test eax,eax
 jz 21f
 inv ShowWindow,[rip+hwnd],9
21: inv SetWindowLongPtrW,[rip+hwnd],-16,0x56000000 # WS_CHILD VISIBLE CLIPSIBLINGS CLIPCHILDREN
 inv SetParent,[rip+hwnd],r12
 mov [rip+pn_host],r12
 mov dword ptr [rip+pn_tready],0
 mov dword ptr [rip+pn_isact],0
 inv SetWindowPos,[rip+hwnd],0,0,0,0,0,0x37 # the frame goes; the host gives the place
 inv on_size,"dword ptr [rip+clientw]","dword ptr [rip+clienth]" # no toolbar here
 inv PostMessageW,r12,0x8013,[rip+hwnd],r13
 inv SetTimer,0,0,2000,0   # the host may end without a word, taking this window with it: see the loop
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# pn_float: this pane becomes a window of its own, where it was on the screen
PROC pn_float,32
 LOC _rc,0
 mov rbx,[rip+pn_host]
 test rbx,rbx
 jz 9f
 inv GetWindowRect,[rip+hwnd],_rc
 mov qword ptr [rip+pn_host],0
 mov dword ptr [rip+pn_isact],0
 mov dword ptr [rip+tab_solo],1 # its one tab shows, to drag it back
 inv PostMessageW,rbx,0x8015,[rip+hwnd],0
 inv SetParent,[rip+hwnd],0
 inv SetWindowLongPtrW,[rip+hwnd],-16,0x12CF0000 # WS_OVERLAPPEDWINDOW VISIBLE CLIPCHILDREN
 SCALE esi,30              # a little lower and to the right, not too small
 mov r12d,[rbp+_rc+8]
 sub r12d,[rbp+_rc]
 SCALE eax,640
 cmp r12d,eax
 cmovl r12d,eax
 mov r13d,[rbp+_rc+12]
 sub r13d,[rbp+_rc+4]
 SCALE eax,480
 cmp r13d,eax
 cmovl r13d,eax
 mov edi,[rbp+_rc+4]
 add edi,esi
 add esi,[rbp+_rc]
 inv SetWindowPos,[rip+hwnd],0,rsi,rdi,r12,r13,0x0024 # FRAMECHANGED NOZORDER
 inv SetForegroundWindow,[rip+hwnd]
 call set_title
9: LEAVE_
# pn_gather: rcx = window: every tab of this window and of its panes goes there, then this
#  window closes. Tabs that cannot go stay, and so does the window
PROC pn_gather
 mov r12,rcx
 cmp r12,[rip+hwnd]
 je 3f
 inv IsWindow,r12
 test eax,eax
 jz 9f
3: mov eax,[rip+pn_n]      # the panes first, the last one first
 cmp eax,1
 jbe 4f
 dec eax
 lea rcx,[rip+pn_hw]
 mov rbx,[rcx+rax*8]
 inv SendMessageW,rbx,0x8016,r12,0
 inv IsWindow,rbx
 test eax,eax
 jnz 4f                    # it kept something: stop here
 inv pn_remove,rbx
 jmp 3b
4: cmp r12,[rip+hwnd]      # its own panes only: done
 je 9f
5: cmp dword ptr [rip+npages],0
 jne 6f
 cmp dword ptr [rip+tab_n],1
 jbe 8f                    # nothing left: the window goes
 mov dword ptr [rip+tab_noask],1 # an empty tab
 inv tab_close,"dword ptr [rip+tab_cur]"
 jmp 5b
6: inv tab_send,r12
 test eax,eax
 jz 9f
 mov dword ptr [rip+tab_noask],1
 inv tab_close,"dword ptr [rip+tab_cur]"
 test eax,eax
 jnz 5b
 jmp 9f
8: inv DestroyWindow,[rip+hwnd]
9: LEAVE_

# pn_spawn: ecx = direction: the open tab (or, with one tab, the same file) in a new pane
PROC pn_spawn
 mov ebx,ecx
 mov rax,[rip+pn_host]     # the host: this window, or the one this pane is in
 test rax,rax
 jnz 2f
 mov rax,[rip+hwnd]
2: inv pn_spawn_at,rax,rbx,0
 LEAVE_
# pn_spawn_at: rcx = host window, edx = direction | place << 1, r8d = 1 when the last tab may
#  go too (then this window or pane closes). eax = 1 when the new pane was started
PROC pn_spawn_at
 mov r13,rcx
 mov r12d,edx
 mov r15d,r8d
 cmp dword ptr [rip+mg_on],0
 jne 8f
 inv SendMessageW,r13,0x8017,0,0
 cmp eax,PN_MAX
 jb 4f
 STR rcx,"화면은 네 개까지 나눌 수 있습니다."
 call message
 jmp 8f
4: STR rcx,"/pane %u %u "
 call u8w
 inv wsprintfW,+tab_args,rax,r13,r12
 xor r14d,r14d             # afterwards: 1 the tab closes here, 2 the window or pane too
 cmp dword ptr [rip+npages],0
 jne 41f
 test r15d,r15d            # nothing open: an empty pane (not when moving)
 jnz 8f
 jmp 7f
41: cmp dword ptr [rip+tab_n],2
 jb 5f
 mov r14d,1
 jmp 6f
5: test r15d,r15d
 jz 51f
 mov r14d,2
 jmp 6f
51: call cur_modified      # one tab: the same file in both, when it is saved
 jne 52f
 cmp dword ptr [rip+need_as],0
 je 6f
52: STR rcx,"편집 중인 문서가 하나뿐입니다. 저장하거나 다른 문서를 연 뒤 나누세요."
 call message
 jmp 8f
6: call tab_payload
 test eax,eax
 jz 8f
 STR rcx,"%u "
 call u8w
 lea rcx,[rip+tab_args]
 mov rsi,rax
 inv lstrlenW,rcx
 lea rcx,[rip+tab_args]
 lea rcx,[rcx+rax*2]
 inv wsprintfW,rcx,rsi,"dword ptr [rip+tab_xfer]"
 inv lstrcatW,+tab_args,+dq_w   # "file" "name"
 inv lstrcatW,+tab_args,+tab_xfer+4
 inv lstrcatW,+tab_args,+dqsp_w
 lea rsi,[rip+tab_xfer+4]
 inv lstrlenW,rsi
 lea rsi,[rsi+rax*2+2]
 inv lstrcatW,+tab_args,rsi
 inv lstrcatW,+tab_args,+dq_w
7: inv ShellExecuteW,[rip+hwnd],0,+self_path,+tab_args,0,1
 cmp rax,32
 jbe 75f
 test r14d,r14d
 jz 9f
 call tab_gone
 jmp 9f
75: test r14d,r14d
 jz 76f
 call tab_unpay
76: STR rcx,"화면을 나누지 못했습니다."
 call message
8: xor eax,eax
 LEAVE_
9: mov eax,1
 LEAVE_
# pn_info (0x801E): ecx = what, rdx = lParam -> rax. 0: this pane's toolbar height | width << 16 |
#  height << 32; 1: the window it is in; 2: the place of pane rdx in this window (0 itself);
#  3: the direction its panes go (1 one above the other)
PROC pn_info
 cmp ecx,3
 jne 1f
 mov eax,[rip+pn_dir]
 LEAVE_
1: cmp ecx,1
 je 2f
 cmp ecx,2
 je 3f
 mov eax,[rip+clienth]
 shl rax,32
 mov ecx,[rip+clientw]
 shl ecx,16
 or ecx,[rip+tbh]
 or rax,rcx
 LEAVE_
2: mov rax,[rip+pn_host]
 test rax,rax
 jnz 9f
 mov rax,[rip+hwnd]
 LEAVE_
3: lea rsi,[rip+pn_hw]
 mov eax,1
4: cmp eax,[rip+pn_n]
 jae 5f
 cmp [rsi+rax*8],rdx
 je 9f
 inc eax
 jmp 4b
5: xor eax,eax
9: LEAVE_
# pn_args: rcx = argv, edx = argc. "/pane host direction [flags file name]"
PROC pn_args
 mov rsi,rcx
 cmp edx,4
 jb 9f
 mov ebx,edx
 STR rcx,"/pane"
 call u8w
 inv lstrcmpiW,[rsi+8],rax
 test eax,eax
 jnz 9f
 mov rcx,[rsi+16]
 call wtoi
 mov [rip+pn_arghost],rax  # a window handle fits 32 bits
 mov rcx,[rsi+24]
 call wtoi
 mov [rip+pn_argdir],eax   # direction | place << 1
 cmp ebx,7
 jb 9f
 mov rcx,[rsi+32]
 call wtoi
 mov [rip+win_flags],eax
 mov rax,[rsi+40]
 mov [rip+win_file],rax
 mov rax,[rsi+48]
 mov [rip+win_name],rax
 mov dword ptr [rip+win_on],1
9: LEAVE_
# pn_others: -> pn_list = the other windows of this program at the top, eax = how many
PROC pn_others
 xor ebx,ebx               # found
 xor r12d,r12d             # after this one
 mov r13,[rip+hwnd]        # this window's top
 inv GetAncestor,r13,2
 mov r13,rax
2: STR rcx,"InkPdfViewer"
 call u8w
 inv FindWindowExW,0,r12,rax,0
 test rax,rax
 jz 8f
 mov r12,rax
 cmp rax,r13
 je 2b
 inv same_viewer,r12
 test eax,eax
 jz 2b
 lea rcx,[rip+pn_list]
 mov [rcx+rbx*8],r12
 inc ebx
 cmp ebx,32
 jb 2b
8: mov eax,ebx
 LEAVE_
# pn_merge_all: the other windows' tabs come here as tabs
PROC pn_merge_all
 call pn_others
 test eax,eax
 jnz 2f
 STR rcx,"합칠 다른 창이 없습니다."
 call message
 LEAVE_
2: mov r12d,eax
 xor ebx,ebx
3: lea rcx,[rip+pn_list]
 mov rcx,[rcx+rbx*8]
 inv SendMessageW,rcx,0x8016,[rip+hwnd],0
 inc ebx
 cmp ebx,r12d
 jb 3b
 inv SetForegroundWindow,[rip+hwnd]
 LEAVE_
# pn_bring_all: the other windows join this window as panes, side by side
PROC pn_bring_all
 mov r13,[rip+pn_host]     # the host
 test r13,r13
 jnz 2f
 mov r13,[rip+hwnd]
2: call pn_others
 test eax,eax
 jnz 3f
 STR rcx,"가져올 다른 창이 없습니다."
 call message
 LEAVE_
3: mov r12d,eax
 xor ebx,ebx
4: lea rcx,[rip+pn_list]
 mov rcx,[rcx+rbx*8]
 inv SendMessageW,rcx,0x8018,r13,[rip+pn_dir]
 inc ebx
 cmp ebx,r12d
 jb 4b
 inv SetForegroundWindow,r13
 LEAVE_
# pn_command: ebx = command 65..71 (58 too: side by side)
PROC pn_command
 cmp dword ptr [rip+mg_on],0
 jne 9f
 cmp ebx,58
 je 2f
 cmp ebx,65
 jne 3f
2: inv pn_spawn,0
 LEAVE_
3: cmp ebx,66
 jne 4f
 inv pn_spawn,1
 LEAVE_
4: cmp ebx,67              # this pane closes: its tabs to the first pane
 jne 5f
 mov rcx,[rip+pn_host]
 test rcx,rcx
 jnz 41f
 inv pn_gather,[rip+hwnd]  # in the host: every pane's tabs come here
 LEAVE_
41: inv pn_gather,rcx
 LEAVE_
5: cmp ebx,68
 jne 6f
 call pn_merge_all
 LEAVE_
6: cmp ebx,69
 jne 7f
 call pn_bring_all
 LEAVE_
7: cmp ebx,71
 jne 9f
 call pn_float
9: LEAVE_
# pn_focus: edx = y of a click in this window: it gets the keys, and the toolbar works on it
pn_focus:
 push rbx
 sub rsp,32
 mov ebx,edx
 cmp qword ptr [rip+pn_host],0
 jne 4f
 cmp dword ptr [rip+pn_n],1
 jbe 9f
 cmp ebx,[rip+tbh]         # the toolbar: the pane stays as it is
 jl 9f
 xor ecx,ecx
 call pn_setact
 jmp 5f
4: mov rcx,[rip+pn_host]   # a pane: tell the host
 mov edx,0x801A
 mov r8,[rip+hwnd]
 xor r9d,r9d
 call PostMessageW
5: call GetFocus
 cmp rax,[rip+hwnd]
 je 9f
 test rax,rax
 jz 6f
 cmp rax,[rip+h_edit]
 je 9f
6: mov rcx,[rip+hwnd]
 call SetFocus
9: add rsp,32
 pop rbx
 ret
# pn_menu: rbx = menu: the items for panes and windows
PROC pn_menu
 MITEM 65,"오른쪽으로 화면 분할(&V)\tCtrl+\\"
 MITEM 66,"아래로 화면 분할(&B)\tCtrl+Shift+\\"
 cmp qword ptr [rip+pn_host],0
 je 2f
 MITEM 67,"이 분할 닫기 · 탭을 첫 화면으로(&Q)"
 MITEM 71,"이 분할을 새 창으로 떼어내기(&N)"
 jmp 3f
2: cmp dword ptr [rip+pn_n],1
 jbe 3f
 MITEM 67,"분할 모두 닫기 · 탭으로 합치기(&Q)"
3: call pn_others
 test eax,eax
 jz 9f
 MITEM 68,"다른 창들을 이 창의 탭으로 합치기(&J)\tCtrl+Shift+M"
 MITEM 69,"다른 창들을 이 창에 분할 화면으로 붙이기(&K)"
9: LEAVE_
# pn_mark: rcx = dc. With panes, the one the toolbar works on gets a line along its top
PROC pn_mark,16
 LOC _rc,0
 mov rbx,rcx
 xor eax,eax
 cmp qword ptr [rip+pn_host],0
 je 2f
 cmp dword ptr [rip+pn_isact],0
 je 9f
 jmp 3f
2: cmp dword ptr [rip+pn_n],1
 jbe 9f
 cmp dword ptr [rip+pn_act],0
 jne 9f
 mov eax,[rip+tbh]
3: mov dword ptr [rbp+_rc],0
 mov [rbp+_rc+4],eax
 mov ecx,[rip+clientw]
 mov [rbp+_rc+8],ecx
 SCALE ecx,3
 add ecx,[rbp+_rc+4]
 mov [rbp+_rc+12],ecx
 inv fill,rbx,_rc,0xD07828
9: LEAVE_

# ---- one toolbar for the window ---------------------------------------------------------------------
# pn_setact: ecx = pane the toolbar works on (host)
PROC pn_setact
 cmp ecx,[rip+pn_act]
 je 9f
 mov [rip+pn_act],ecx
 call pn_tellact
 call redraw
9: LEAVE_
PROC pn_tellact            # every pane learns whether it is the one
 mov ebx,1
2: cmp ebx,[rip+pn_n]
 jae 9f
 xor eax,eax
 cmp ebx,[rip+pn_act]
 sete al
 lea rcx,[rip+pn_hw]
 inv PostMessageW,[rcx+rbx*8],0x801D,rax,0
 inc ebx
 jmp 2b
9: LEAVE_
pn_tpack:                  # the tools -> pn_tnow (18 numbers, the installed font's name)
 lea rdx,[rip+pn_tnow]
 mov eax,[rip+mode]
 mov [rdx],eax
 mov eax,[rip+coloridx]
 mov [rdx+4],eax
 mov eax,[rip+textsize]
 mov [rdx+8],eax
 mov eax,[rip+tx_bold]
 mov [rdx+12],eax
 mov eax,[rip+tx_italic]
 mov [rdx+16],eax
 mov eax,[rip+tx_under]
 mov [rdx+20],eax
 movups xmm0,[rip+colors]
 movups [rdx+24],xmm0
 movups xmm0,[rip+hcolors]
 movups [rdx+40],xmm0
 mov eax,[rip+pn_stgen]
 mov [rdx+56],eax
 mov eax,[rip+tx_font]
 mov [rdx+60],eax
 mov eax,[rip+pen_sz]
 mov [rdx+64],eax
 mov eax,[rip+shot_file]   # (with whether a capture goes to a file too)
 mov ecx,[rip+rt_keep]      # (and whether Ctrl+C keeps the looks)
 shl ecx,8
 or eax,ecx
 shl eax,8
 or eax,[rip+hl_style]
 mov [rdx+68],eax

 .irp o,0,16,32,48
 movups xmm0,[rip+tx_fname+\o]
 movups [rdx+72+\o],xmm0
 .endr
 ret
pn_spack:                  # the open document's state for the toolbar -> pn_snow
 lea rdx,[rip+pn_snow]
 xor eax,eax
 cmp dword ptr [rip+hist_i],0 # 1 undo, 2 redo, 4 save, 8 panel, 16 overview, 32 merge list
 je 2f
 or eax,1
2: mov ecx,[rip+hist_i]
 cmp ecx,[rip+hist_n]
 jae 3f
 or eax,2
3: cmp ecx,[rip+saved_i]
 je 4f
 or eax,4
4: cmp dword ptr [rip+viewx],0 # shown
 je 5f
 or eax,8
5: cmp dword ptr [rip+ov_on],0
 je 6f
 or eax,16
6: cmp dword ptr [rip+mg_on],0
 je 7f
 or eax,32
7: mov [rdx],eax
 mov eax,[rip+npages]
 mov [rdx+4],eax
 mov eax,[rip+curpage]
 mov [rdx+8],eax
 movsd xmm0,[rip+zoom]
 mulsd xmm0,[rip+c100]
 cvtsd2si eax,xmm0
 mov [rdx+12],eax
 ret
# pn_barstat: rcx = 16 bytes: the state the toolbar shows (its pane's)
PROC pn_barstat
 mov rdi,rcx
 call pn_spack
 lea rsi,[rip+pn_snow]
 cmp qword ptr [rip+pn_host],0
 jne 2f
 cmp dword ptr [rip+pn_n],1
 jbe 2f
 mov eax,[rip+pn_act]
 test eax,eax
 jz 2f
 shl eax,4
 lea rsi,[rip+pn_rs]
 add rsi,rax
2: movups xmm0,[rsi]
 movups [rdi],xmm0
 LEAVE_
# pn_check: after painting: when the tools or the state changed, send them soon
pn_check:
 cmp qword ptr [rip+pn_host],0
 jne 2f
 cmp dword ptr [rip+pn_n],1
 jbe 9f
2: push rsi
 push rdi
 call pn_tpack
 call pn_spack
 lea rsi,[rip+pn_tnow]
 lea rdi,[rip+pn_tsent]
 mov ecx,34
 repe cmpsd
 jne 3f
 cmp qword ptr [rip+pn_host],0
 je 8f
 lea rsi,[rip+pn_snow]
 lea rdi,[rip+pn_ssent]
 mov ecx,4
 repe cmpsd
 je 8f
3: cmp dword ptr [rip+pn_posted],0
 jne 8f
 mov dword ptr [rip+pn_posted],1
 sub rsp,40
 mov rcx,[rip+hwnd]
 mov edx,0x801B
 xor r8d,r8d
 xor r9d,r9d
 call PostMessageW
 add rsp,40
8: pop rdi
 pop rsi
9: ret
# pn_flush (0x801B): send what changed
PROC pn_flush
 mov dword ptr [rip+pn_posted],0
 call pn_tpack
 call pn_spack
 lea rsi,[rip+pn_tnow]
 lea rdi,[rip+pn_tsent]
 mov ecx,34
 repe cmpsd
 je 5f
 lea rsi,[rip+pn_tnow]
 lea rdi,[rip+pn_tsent]
 mov ecx,34
 rep movsd
 mov rcx,[rip+pn_host]
 test rcx,rcx
 jz 3f
 cmp dword ptr [rip+pn_tready],0
 je 5f
 inv pn_send,rcx,TAG_TOOLS,+pn_tsent,136
 jmp 5f
3: inv pn_bcast,0
5: mov rcx,[rip+pn_host]   # a pane: its state for the toolbar
 test rcx,rcx
 jz 9f
 lea rsi,[rip+pn_snow]
 lea rdi,[rip+pn_ssent]
 mov ecx,4
 repe cmpsd
 je 9f
 movups xmm0,[rip+pn_snow]
 movups [rip+pn_ssent],xmm0
 inv pn_send,[rip+pn_host],TAG_STAT,+pn_ssent,16
9: LEAVE_
# pn_bcast: rcx = pane window left out: the tools to every pane
PROC pn_bcast
 mov r12,rcx
 mov ebx,1
2: cmp ebx,[rip+pn_n]
 jae 9f
 lea rcx,[rip+pn_hw]
 mov rcx,[rcx+rbx*8]
 cmp rcx,r12
 je 3f
 inv pn_send,rcx,TAG_TOOLS,+pn_tsent,136
3: inc ebx
 jmp 2b
9: LEAVE_
# pn_send: rcx = window, edx = tag, r8 = data, r9d = bytes
PROC pn_send,32
 LOC _cds,0
 mov [rbp+_cds],rdx
 mov [rbp+_cds+8],r9d
 mov [rbp+_cds+16],r8
 lea r9,[rbp+_cds]
 inv SendMessageW,rcx,0x4A,[rip+hwnd],r9
 LEAVE_
# pn_copy: rcx = sender, rdx = COPYDATASTRUCT* -> eax = 1 when it was tools or state
PROC pn_copy
 mov r12,rcx
 mov rbx,rdx
 cmp qword ptr [rbx],TAG_TOOLS
 je 2f
 cmp qword ptr [rbx],TAG_STAT
 je 6f
 xor eax,eax
 LEAVE_
2: cmp dword ptr [rbx+8],136
 jne 8f
 mov esi,[rip+mode]        # as it was
 mov edi,[rip+pn_stgen]
 call .Lpc_styles
 mov r13d,eax
 mov rdx,[rbx+16]
 mov eax,[rdx]
 mov [rip+mode],eax
 mov eax,[rdx+4]
 mov [rip+coloridx],eax
 mov eax,[rdx+8]
 mov [rip+textsize],eax
 mov eax,[rdx+12]
 mov [rip+tx_bold],eax
 mov eax,[rdx+16]
 mov [rip+tx_italic],eax
 mov eax,[rdx+20]
 mov [rip+tx_under],eax
 movups xmm0,[rdx+24]
 movups [rip+colors],xmm0
 movups xmm0,[rdx+40]
 movups [rip+hcolors],xmm0
 mov eax,[rdx+56]
 mov [rip+pn_stgen],eax
 mov eax,[rdx+60]
 mov [rip+tx_font],eax
 mov eax,[rdx+64]
 mov [rip+pen_sz],eax
 movzx eax,byte ptr [rdx+68]
 mov [rip+hl_style],eax
 movzx eax,byte ptr [rdx+69]
 mov [rip+shot_file],eax
 movzx eax,byte ptr [rdx+70]
 mov [rip+rt_keep],eax
 .irp o,0,16,32,48
 movups xmm0,[rdx+72+\o]
 movups [rip+tx_fname+\o],xmm0
 .endr
 mov word ptr [rip+tx_fname+62],0
 .irp o,0,16,32,48,64,80,96,112
 movups xmm0,[rdx+\o]      # taken: not sent back
 movups [rip+pn_tsent+\o],xmm0
 .endr
 mov rax,[rdx+128]
 mov [rip+pn_tsent+128],rax
 cmp qword ptr [rip+pn_host],0
 je 21f
 cmp dword ptr [rip+pn_tready],0 # the first from the host: send the state again
 jne 21f
 mov dword ptr [rip+pn_tready],1
 xor eax,eax
 mov [rip+pn_ssent],rax
 mov dword ptr [rip+pn_ssent+8],-1
21: cmp edi,[rip+pn_stgen] # another stamp was chosen: read it again
 je 3f
 mov dword ptr [rip+st_tried],0
 call st_restore
3: cmp esi,[rip+mode]
 je 4f
 mov dword ptr [rip+hov_on],0
 mov dword ptr [rip+ob_hov],-1
 cmp dword ptr [rip+mode],M_STAMP
 jne 4f
 call st_restore
4: call .Lpc_styles
 cmp eax,r13d
 je 5f
 call edit_style
5: cmp qword ptr [rip+pn_host],0 # the host passes them on
 jne 55f
 inv PostMessageW,[rip+hwnd],0x801C,r12,0
55: call redraw
 call set_cursor
 jmp 8f
6: cmp dword ptr [rbx+8],16 # a pane's state: kept for the toolbar
 jne 8f
 lea rsi,[rip+pn_hw]
 mov eax,1
7: cmp eax,[rip+pn_n]
 jae 8f
 cmp [rsi+rax*8],r12
 je 71f
 inc eax
 jmp 7b
71: mov ecx,eax
 shl ecx,4
 lea rdx,[rip+pn_rs]
 mov r8,[rbx+16]
 movups xmm0,[r8]
 movups [rdx+rcx],xmm0
 cmp eax,[rip+pn_act]
 jne 8f
 call redraw
8: mov eax,1
 LEAVE_
.Lpc_styles:               # -> eax = the three text styles as bits
 mov eax,[rip+tx_bold]
 mov ecx,[rip+tx_italic]
 lea eax,[rax+rcx*2]
 mov ecx,[rip+tx_under]
 lea eax,[rax+rcx*4]
 ret
# pn_actof: rcx = pane window clicked (0x801A, host)
PROC pn_actof
 lea rsi,[rip+pn_hw]
 mov eax,1
2: cmp eax,[rip+pn_n]
 jae 9f
 cmp [rsi+rax*8],rcx
 je 3f
 inc eax
 jmp 2b
3: inv pn_setact,rax
9: LEAVE_
# bar_cmd: ecx = command of a toolbar button. With panes the document buttons act on the
#  pane the toolbar works on; tools stay here and reach the panes as tools
PROC bar_cmd
 mov ebx,ecx
 cmp qword ptr [rip+pn_host],0
 jne 8f
 cmp dword ptr [rip+pn_n],1
 jbe 8f
 mov eax,[rip+pn_act]
 test eax,eax
 jz 8f
 lea rdx,[rip+pn_fwd]
2: movzx ecx,byte ptr [rdx]
 test ecx,ecx
 jz 8f
 inc rdx
 cmp ecx,ebx
 jne 2b
 lea rcx,[rip+pn_hw]
 inv PostMessageW,[rcx+rax*8],0x111,rbx,0
 LEAVE_
8: inv command,rbx
 LEAVE_
pn_fwd: .byte 1,2,3,20,21,30,31,32,33,35,47,48,49,60,61,81,82,83,95,96,97,98,99,110,111,120,121,122,123,124,125,126,127,0
