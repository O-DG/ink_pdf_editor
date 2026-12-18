# ============================================================================
#  dock.s - a tab dragged out of the strip can be let go on any INK PDF window or
#  pane: in its middle it joins that pane's tabs, near an edge it becomes a new
#  pane on that side (in that window). Where it would go is shown while dragging
#  by a see-through blue box. Away from every window it opens a window of its own.
#  The last tab of a window may go too: the window closes behind it.
# ============================================================================
# the zones (DK_*) are in defs.s: tabs.s uses them first

.data
 .p2align 3
 .globl dk_zone,dk_wnd,dk_rc
dk_wnd: .quad 0            # the see-through box
.globl dk_tgt
dk_tgt: .quad 0            # the viewer under the pointer
dk_host: .quad 0           # the window it is in
dk_zone: .long 0
dk_pos: .long 0            # direction | place << 1, for a new pane
dk_rc: .long 0,0,0,0       # the box, on the screen
.text

dock_proc:                 # the box's window procedure
 jmp DefWindowProcW

# dock_init: the box, made once
PROC dock_init,96
 LOC _wc,0
 cmp qword ptr [rip+dk_wnd],0
 jne 9f
 STR rcx,"InkPdfDock"
 call u8w
 mov rsi,rax
 lea rdi,[rbp+_wc]
 xor eax,eax
 mov ecx,10
 rep stosq
 mov dword ptr [rbp+_wc],80
 lea rax,[rip+dock_proc]
 mov [rbp+_wc+8],rax
 mov rax,[rip+hinst]
 mov [rbp+_wc+24],rax
 inv CreateSolidBrush,0xF0A048
 mov [rbp+_wc+48],rax
 mov [rbp+_wc+64],rsi
 inv RegisterClassExW,_wc
 inv CreateWindowExW,0x080800A8,rsi,0,0x80000000,0,0,0,0,[rip+hwnd],0,[rip+hinst],0 # LAYERED TRANSPARENT TOOLWINDOW TOPMOST NOACTIVATE; popup
 mov [rip+dk_wnd],rax
 test rax,rax
 jz 9f
 inv SetLayeredWindowAttributes,rax,0,96,2 # LWA_ALPHA
9: LEAVE_
PROC dock_hide
 mov rcx,[rip+dk_wnd]
 test rcx,rcx
 jz 9f
 inv ShowWindow,rcx,0
9: mov dword ptr [rip+dk_zone],DK_NONE
 LEAVE_
PROC dock_show             # the box where dk_zone says
 mov eax,[rip+dk_zone]
 cmp eax,DK_CENTER
 jb 8f
 cmp eax,DK_BOTTOM
 ja 8f
 call dock_init
 mov rbx,[rip+dk_wnd]
 test rbx,rbx
 jz 9f
 lea rax,[rip+dk_rc]
 mov esi,[rax]
 mov edi,[rax+4]
 mov r12d,[rax+8]
 sub r12d,esi
 mov r13d,[rax+12]
 sub r13d,edi
 inv SetWindowPos,rbx,~0,rsi,rdi,r12,r13,0x50 # TOPMOST; NOACTIVATE SHOWWINDOW
 LEAVE_
8: mov rcx,[rip+dk_wnd]
 test rcx,rcx
 jz 9f
 inv ShowWindow,rcx,0
9: LEAVE_

# dock_under: ecx, edx = screen point -> rax = the window there, deepest child, leaving out this
#  window when it is a window of its own (it may be following the pointer) and the box
PROC dock_under,48
 LOC _pt,0
 LOC _r,8
 LOC _c,24
 mov [rbp+_pt],ecx
 mov [rbp+_pt+4],edx
 inv GetTopWindow,0
 mov rbx,rax
2: test rbx,rbx
 jz 9f
 cmp rbx,[rip+dk_wnd]
 je 3f
 cmp rbx,[rip+hwnd]
 jne 21f
 cmp dword ptr [rip+tab_n],2 # itself only while it follows the pointer
 jb 3f
21: inv IsWindowVisible,rbx
 test eax,eax
 jz 3f
 mov dword ptr [rbp+_c],0  # hidden by the system (an app that is not shown)
 inv DwmGetWindowAttribute,rbx,14,_c,4
 cmp dword ptr [rbp+_c],0
 jne 3f
 inv GetWindowRect,rbx,_r
 mov eax,[rbp+_pt]
 cmp eax,[rbp+_r]
 jl 3f
 cmp eax,[rbp+_r+8]
 jge 3f
 mov eax,[rbp+_pt+4]
 cmp eax,[rbp+_r+4]
 jl 3f
 cmp eax,[rbp+_r+12]
 jl 5f
3: inv GetWindow,rbx,2     # GW_HWNDNEXT
 mov rbx,rax
 jmp 2b
5: mov esi,8               # down to the deepest child there
6: mov rax,[rbp+_pt]
 mov [rbp+_c],rax
 inv ScreenToClient,rbx,_c
 inv ChildWindowFromPointEx,rbx,[rbp+_c],5 # SKIPINVISIBLE SKIPTRANSPARENT
 test rax,rax
 jz 9f
 cmp rax,rbx
 je 9f
 mov rbx,rax
 dec esi
 jnz 6b
9: mov rax,rbx
 LEAVE_
# dk_ask: rcx = window, edx = what, r8 = lParam -> rax = its answer to 0x801E (0 when it hangs)
PROC dk_ask,16
 LOC _r,0
 mov qword ptr [rbp+_r],0
 mov rbx,rcx
 mov esi,edx
 mov rdi,r8
 inv SendMessageTimeoutW,rbx,0x801E,rsi,rdi,2,300,_r # SMTO_ABORTIFHUNG
 mov rax,[rbp+_r]
 LEAVE_

# dock_eval: ecx, edx = screen point -> eax = dk_zone, with dk_tgt, dk_host, dk_pos, dk_rc
PROC dock_eval,64
 LOC _pt,0
 LOC _o,8
 LOC _pl,16
 LOC _n,20
 LOC _d,24
 LOC _h,32
 LOC _cr,40
 mov [rbp+_pt],ecx
 mov [rbp+_pt+4],edx
 inv dock_under,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]"
 mov rbx,rax
 inv GetDesktopWindow
 mov r12,rax
 mov esi,8
2: test rbx,rbx            # the nearest viewer: a pane or a window
 jz 80f
 cmp rbx,r12
 je 80f
 cmp rbx,[rip+hwnd]
 je 3f
 inv same_viewer,rbx
 test eax,eax
 jnz 3f
 inv GetAncestor,rbx,1     # GA_PARENT
 mov rbx,rax
 dec esi
 jnz 2b
 jmp 80f
3: mov [rip+dk_tgt],rbx
 inv dk_ask,rbx,0,0        # its pane: toolbar height, width, height
 test rax,rax
 jz 86f
 mov r13,rax
 inv dk_ask,rbx,1,0        # the window it is in
 test rax,rax
 jz 86f
 mov [rip+dk_host],rax
 mov r14,rax
 inv dk_ask,r14,2,rbx      # its place there
 mov [rbp+_pl],eax
 inv SendMessageW,r14,0x8017,0,0
 mov [rbp+_n],eax
 inv dk_ask,r14,3,0        # the way they go
 mov [rbp+_d],eax
 inv dk_ask,r14,0,0        # the window: its toolbar's height (its own pane may be narrower)
 movzx eax,ax
 mov [rbp+_h],rax
 inv GetClientRect,r14,_cr # and all of it
 mov eax,[rbp+_cr+8]
 shl eax,16
 or [rbp+_h],rax
 mov eax,[rbp+_cr+12]
 mov [rbp+_h+4],eax
 movzx eax,r13w            # the pane on the screen
 mov dword ptr [rbp+_o],0
 mov [rbp+_o+4],eax
 inv ClientToScreen,rbx,_o
 mov eax,[rbp+_o]
 mov [rip+dk_rc],eax
 mov ecx,r13d
 shr ecx,16
 add eax,ecx
 mov [rip+dk_rc+8],eax
 mov eax,[rbp+_o+4]
 mov [rip+dk_rc+4],eax
 mov rcx,r13
 shr rcx,32
 movzx edx,r13w
 sub ecx,edx
 add eax,ecx
 mov [rip+dk_rc+12],eax
 mov r8d,[rip+dk_rc+8]     # width, height
 sub r8d,[rip+dk_rc]
 mov r9d,[rip+dk_rc+12]
 sub r9d,[rip+dk_rc+4]
 cmp r8d,8
 jl 86f
 cmp r9d,8
 jl 86f
 # how far along, in thousandths: left, right, top, bottom
 mov eax,[rbp+_pt]
 sub eax,[rip+dk_rc]
 imul eax,eax,1000
 cdq
 idiv r8d
 mov r10d,eax              # from the left
 mov eax,[rbp+_pt+4]
 sub eax,[rip+dk_rc+4]
 imul eax,eax,1000
 cdq
 idiv r9d
 mov r11d,eax              # from the top
 mov edi,DK_LEFT           # the nearest edge
 mov esi,r10d
 mov eax,1000
 sub eax,r10d
 cmp eax,esi
 jge 41f
 mov esi,eax
 mov edi,DK_RIGHT
41: cmp r11d,esi
 jge 42f
 mov esi,r11d
 mov edi,DK_TOP
42: mov eax,1000
 sub eax,r11d
 cmp eax,esi
 jge 43f
 mov esi,eax
 mov edi,DK_BOTTOM
43: cmp esi,250            # near an edge: a new pane on that side
 jl 44f
 mov edi,DK_CENTER
44: cmp edi,DK_CENTER
 je 5f
 cmp dword ptr [rbp+_n],PN_MAX # no room for another pane
 jge 45f
 cmp dword ptr [rbp+_n],2  # panes already go one way: only along it
 jl 441f
 mov eax,edi
 sub eax,DK_LEFT
 shr eax,1
 cmp eax,[rbp+_d]
 jne 45f
441:
 cmp dword ptr [rbp+_pl],0  # the first pane keeps its place: nothing before it
 jne 46f
 cmp edi,DK_LEFT
 je 45f
 cmp edi,DK_TOP
 jne 46f
45: mov edi,DK_CENTER
46:
5: cmp rbx,[rip+hwnd]      # over itself
 jne 6f
 cmp dword ptr [rip+tab_n],2 # a window with its one tab: it goes where that is let go
 jae 51f
 cmp qword ptr [rip+pn_host],0
 je 80f
51: cmp edi,DK_CENTER
 je 86f
 cmp dword ptr [rip+tab_n],2
 jb 86f
6: mov eax,edi             # direction and place of a new pane
 sub eax,DK_LEFT
 shr eax,1                 # 0 side by side, 1 one above the other
 mov ecx,[rbp+_pl]
 cmp edi,DK_RIGHT
 je 61f
 cmp edi,DK_BOTTOM
 jne 62f
61: inc ecx
62: mov r12d,ecx           # the place it gets
 shl ecx,1
 or eax,ecx
 mov [rip+dk_pos],eax
 cmp edi,DK_CENTER         # the box: the whole pane, or the share the new pane will have
 je 74f
 mov rax,[rbp+_h]          # the window's panes, on the screen
 movzx ecx,ax
 mov dword ptr [rbp+_o],0
 mov [rbp+_o+4],ecx
 inv ClientToScreen,r14,_o
 mov rax,[rbp+_h]
 shr eax,16
 mov r8d,eax               # width
 mov rax,[rbp+_h]
 shr rax,32
 movzx ecx,word ptr [rbp+_h]
 sub eax,ecx
 mov r9d,eax               # height
 mov r10d,[rbp+_n]         # in n + 1 equal shares, the one at its place
 inc r10d
 lea rsi,[rip+dk_rc]
 mov eax,[rbp+_o]
 mov [rsi],eax
 add eax,r8d
 mov [rsi+8],eax
 mov eax,[rbp+_o+4]
 mov [rsi+4],eax
 add eax,r9d
 mov [rsi+12],eax
 mov r11d,r8d              # along: x for side by side
 xor ecx,ecx
 cmp edi,DK_TOP
 jb 75f
 mov r11d,r9d
 mov ecx,4
75: mov eax,r11d
 imul eax,r12d
 cdq
 idiv r10d
 add eax,[rsi+rcx]
 mov r13d,eax              # start of the share
 lea eax,[r12d+1]
 imul eax,r11d
 cdq
 idiv r10d
 add eax,[rsi+rcx]
 mov [rsi+rcx+8],eax
 mov [rsi+rcx],r13d
74: mov [rip+dk_zone],edi
 mov eax,edi
 LEAVE_
80: mov dword ptr [rip+dk_zone],DK_NONE # no viewer: a window of its own
 mov eax,DK_NONE
 LEAVE_
86: mov dword ptr [rip+dk_zone],DK_STAY
 mov eax,DK_STAY
 LEAVE_

# tab_gone: the open tab went to another window or pane: it closes here, and when it was
#  the last one the window (or pane) goes too
PROC tab_gone
 mov dword ptr [rip+tab_noask],1
 cmp dword ptr [rip+tab_n],2
 jae 5f
 cmp qword ptr [rip+pn_host],0 # the window's own pane, with others beside it: it stays, empty
 jne 3f
 cmp dword ptr [rip+pn_n],1
 ja 5f
3: mov dword ptr [rip+tab_noask],0
 inv DestroyWindow,[rip+hwnd]
 LEAVE_
5: inv tab_close,"dword ptr [rip+tab_cur]"
 LEAVE_
