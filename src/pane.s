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
# ============================================================================
.set PN_MAX,4
.set D_SPLIT,13            # a bar between panes held

.data
 .p2align 3
 .globl pn_n,pn_dir,pn_hw,pn_sz,pn_host,pn_W,pn_H
pn_n: .long 1              # panes in this window, this one's own included
pn_dir: .long 0            # 0 side by side, 1 one above the other
pn_W: .long 0              # the whole client area
pn_H: .long 0
pn_drag: .long -1          # the bar held
pn_d0: .long 0
pn_s0: .long 0
pn_s1: .long 0
pn_argdir: .long 0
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

# pn_layout: the client area pn_W x pn_H shared by the panes
PROC pn_layout
 mov r12d,[rip+pn_W]
 mov r13d,[rip+pn_H]
 test r12d,r12d
 jz 9f
 cmp dword ptr [rip+pn_n],1
 ja 2f
 inv on_size,r12,r13
 LEAVE_
2: call pn_gap
 mov r15d,eax
 mov ecx,[rip+pn_n]        # length to share
 dec ecx
 imul ecx,eax
 mov r14d,r12d
 cmp dword ptr [rip+pn_dir],0
 je 3f
 mov r14d,r13d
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
 xor ebx,ebx               # position
 xor edi,edi               # pane
6: lea rsi,[rip+pn_sz]
 mov eax,[rsi+rdi*4]
 test edi,edi
 jnz 7f
 cmp dword ptr [rip+pn_dir],0
 jne 61f
 inv on_size,rax,r13
 jmp 8f
61: inv on_size,r12,rax
 jmp 8f
7: lea rcx,[rip+pn_hw]
 mov rcx,[rcx+rdi*8]
 cmp dword ptr [rip+pn_dir],0
 jne 71f
 inv SetWindowPos,rcx,0,rbx,0,rax,r13,0x4014 # NOZORDER NOACTIVATE ASYNC
 jmp 8f
71: inv SetWindowPos,rcx,0,0,rbx,r12,rax,0x4014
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
 mov r8d,ecx               # along the direction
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
 mov ecx,[rip+curx]
 cmp ecx,[rip+clientw]
 jge 2f
 mov ecx,[rip+cury]
 cmp ecx,[rip+clienth]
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
 xor eax,eax
 mov [rbp+_rc],rax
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
3: mov [rbp+_rc+4],ebx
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
 mov eax,[rip+pn_H]
 shr eax,1
 SCALE r14d,20
 mov ecx,eax
 sub ecx,r14d
 mov [rbp+_rc+4],ecx
 add eax,r14d
 mov [rbp+_rc+12],eax
 jmp 6f
5: add eax,ebx
 mov [rbp+_rc+4],eax
 inc eax
 mov [rbp+_rc+12],eax
 mov eax,[rip+pn_W]
 shr eax,1
 SCALE r14d,20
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
2: and r12d,1
 mov [rip+pn_dir],r12d
 lea rcx,[rip+pn_hw]
 mov [rcx+rax*8],rbx
 inc dword ptr [rip+pn_n]
 xor ecx,ecx               # all the same size
 lea rdx,[rip+pn_sz]
3: mov dword ptr [rdx+rcx*4],100
 inc ecx
 cmp ecx,PN_MAX
 jb 3b
 call pn_layout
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
4: lea ecx,[rax+1]
 cmp ecx,[rip+pn_n]
 jae 5f
 mov r8,[rsi+rcx*8]
 mov [rsi+rax*8],r8
 mov r8d,[rdx+rcx*4]
 mov [rdx+rax*4],r8d
 mov eax,ecx
 jmp 4b
5: mov qword ptr [rsi+rax*8],0
 dec dword ptr [rip+pn_n]
 mov dword ptr [rip+pn_drag],-1
 cmp dword ptr [rip+drag],D_SPLIT
 jne 6f
 mov dword ptr [rip+drag],D_NONE
6: call pn_layout
 inv SetFocus,[rip+hwnd]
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
 inv SetWindowPos,[rip+hwnd],0,0,0,0,0,0x37 # the frame goes; the host gives the place
 inv PostMessageW,r12,0x8013,[rip+hwnd],r13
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
 mov r12d,ecx
 cmp dword ptr [rip+mg_on],0
 jne 9f
 mov r13,[rip+pn_host]     # the host: this window, or the one this pane is in
 mov eax,[rip+pn_n]
 test r13,r13
 jz 2f
 inv SendMessageW,r13,0x8017,0,0
 jmp 3f
2: mov r13,[rip+hwnd]
3: cmp eax,PN_MAX
 jb 4f
 STR rcx,"화면은 네 개까지 나눌 수 있습니다."
 call message
 LEAVE_
4: STR rcx,"/pane %u %u "
 call u8w
 inv wsprintfW,+tab_args,rax,r13,r12
 cmp dword ptr [rip+npages],0
 je 7f                     # nothing open: an empty pane
 xor r14d,r14d             # 1: the tab moves there
 cmp dword ptr [rip+tab_n],2
 jb 5f
 inc r14d
 jmp 6f
5: call cur_modified       # one tab: the same file in both, when it is saved
 jne 51f
 cmp dword ptr [rip+need_as],0
 je 6f
51: STR rcx,"편집 중인 문서가 하나뿐입니다. 저장하거나 다른 문서를 연 뒤 나누세요."
 call message
 LEAVE_
6: call tab_payload
 test eax,eax
 jz 9f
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
 jbe 8f
 test r14d,r14d
 jz 9f
 mov dword ptr [rip+tab_noask],1
 inv tab_close,"dword ptr [rip+tab_cur]"
 LEAVE_
8: test r14d,r14d
 jz 81f
 call tab_unpay
81: STR rcx,"화면을 나누지 못했습니다."
 call message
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
 and eax,1
 mov [rip+pn_argdir],eax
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
# pn_focus: a click in this window: the keys come here too
pn_focus:
 sub rsp,40
 cmp qword ptr [rip+pn_host],0
 jne 2f
 cmp dword ptr [rip+pn_n],1
 jbe 9f
2: call GetFocus
 cmp rax,[rip+hwnd]
 je 9f
 test rax,rax
 jz 3f
 cmp rax,[rip+h_edit]
 je 9f
3: mov rcx,[rip+hwnd]
 call SetFocus
9: add rsp,40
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
# pn_mark: rcx = dc. With panes, the one that has the keys gets a line along its top
PROC pn_mark,16
 LOC _rc,0
 mov rbx,rcx
 cmp qword ptr [rip+pn_host],0
 jne 2f
 cmp dword ptr [rip+pn_n],1
 jbe 9f
2: call GetFocus
 cmp rax,[rip+hwnd]
 jne 9f
 xor eax,eax
 mov [rbp+_rc],rax
 mov eax,[rip+clientw]
 mov [rbp+_rc+8],eax
 SCALE eax,3
 mov [rbp+_rc+12],eax
 inv fill,rbx,_rc,0xD07828
9: LEAVE_
