# ============================================================================
#  recent.s - the files opened last, on the empty window: one click opens one again.
#  HKCU\Software\INK PDF "Recent": UTF-16 paths, each ended by 0, the list by an empty one.
#  Copies made while moving a tab (inkpdf-*.pdf) are left out. A row's x takes it off.
# ============================================================================
.set RC_MAX,10
.set RC_BUF,RC_MAX*261+1    # characters

.data
 .p2align 3
 .globl rc_n,rc_hot
rc_ptr: .fill RC_MAX,8,0
rc_n: .long 0
rc_hot: .long -1           # the row under the pointer
rc_x: .long 0              # the list in client pixels: left, width, top of the first row, row height
rc_w: .long 0
rc_y: .long 0
rc_rh: .long 0
.bss
 .p2align 3
rc_buf: .skip RC_BUF*2
rc_tmp: .skip RC_BUF*2
rc_one: .skip 262*2
.text

# rc_load: the list from the registry -> rc_ptr, rc_n
PROC rc_load
 lea rdi,[rip+rc_buf]
 xor eax,eax
 mov ecx,RC_BUF
 rep stosw
 STR rcx,"Recent"
 inv reg_getb,rcx,+rc_buf,(RC_BUF-1)*2
 mov word ptr [rip+rc_buf+(RC_BUF-1)*2],0
 lea rbx,[rip+rc_buf]      # each path after the one before
 xor r12d,r12d
2: cmp r12d,RC_MAX
 jae 8f
 cmp word ptr [rbx],0
 je 8f
 lea rax,[rip+rc_ptr]
 mov [rax+r12*8],rbx
 inc r12d
 inv lstrlenW,rbx
 lea rbx,[rbx+rax*2+2]
 jmp 2b
8: mov [rip+rc_n],r12d
 LEAVE_

# rc_put: rcx = path first (0: none), edx = row left out (-1: none): the list written again
PROC rc_put
 mov r13,rcx
 mov r14d,edx
 lea rdi,[rip+rc_tmp]
 xor r15d,r15d             # paths written
 test r13,r13
 jz 2f
 inv lstrcpynW,rdi,r13,261
 inv lstrlenW,rdi
 lea rdi,[rdi+rax*2+2]
 inc r15d
2: xor r12d,r12d
3: cmp r12d,[rip+rc_n]
 jae 7f
 cmp r15d,RC_MAX
 jae 7f
 cmp r12d,r14d
 je 6f
 lea rax,[rip+rc_ptr]
 mov rbx,[rax+r12*8]
 test r13,r13              # the same file as the first: once
 jz 4f
 inv lstrcmpiW,rbx,r13
 test eax,eax
 jz 6f
4: inv lstrcpynW,rdi,rbx,261
 inv lstrlenW,rdi
 lea rdi,[rdi+rax*2+2]
 inc r15d
6: inc r12d
 jmp 3b
7: mov word ptr [rdi],0
 lea rsi,[rip+rc_tmp]
 mov r8,rdi
 sub r8,rsi
 add r8d,2
 mov ebx,r8d
 STR rcx,"Recent"
 inv reg_setb,rcx,+rc_tmp,rbx
 call rc_load
 LEAVE_

# rc_add: rcx = path of a file just opened or saved
PROC rc_add
 mov rbx,rcx
 cmp word ptr [rbx],0
 je 9f
 mov rcx,rbx
 call base_name            # not the copies a moved tab travels in
 mov rsi,rax
 STR rcx,"inkpdf-"
 call u8w
 mov rdi,rax
 inv lstrcpynW,+rc_tmp,rsi,8
 inv lstrcmpiW,+rc_tmp,rdi
 test eax,eax
 jz 9f
 call rc_load
 inv lstrcpynW,+rc_one,rbx,261
 inv rc_put,+rc_one,~0
9: LEAVE_

# rc_layout: the place of the list in this window
PROC rc_layout
 SCALE ebx,560
 SCALE esi,40
 SCALE edi,96
 SCALE r12d,50
 mov eax,[rip+clientw]
 sub eax,esi
 cmp ebx,eax
 cmovg ebx,eax
 mov [rip+rc_w],ebx
 mov eax,[rip+clientw]
 sub eax,ebx
 sar eax,1
 mov [rip+rc_x],eax
 mov eax,[rip+barh]
 add eax,edi
 mov [rip+rc_y],eax
 mov [rip+rc_rh],r12d
 LEAVE_

# rc_hit: ecx, edx = client point -> eax = row or -1, edx = 1 on its x
PROC rc_hit
 mov r12d,ecx
 mov r13d,edx
 call rc_layout
 mov eax,-1
 xor edx,edx
 mov ecx,r12d
 sub ecx,[rip+rc_x]
 js 9f
 cmp ecx,[rip+rc_w]
 jge 9f
 mov ebx,ecx
 mov eax,r13d
 sub eax,[rip+rc_y]
 js 8f
 xor edx,edx
 div dword ptr [rip+rc_rh]
 cmp eax,[rip+rc_n]
 jae 8f
 mov esi,eax
 SCALE ecx,36              # the x at the right end
 mov eax,[rip+rc_w]
 sub eax,ecx
 xor edx,edx
 cmp ebx,eax
 setge dl
 mov eax,esi
 LEAVE_
8: mov eax,-1
 xor edx,edx
9: LEAVE_

# rc_move: ecx, edx = pointer over the empty window
PROC rc_move
 inv rc_hit,rcx,rdx
 cmp eax,[rip+rc_hot]
 je 9f
 mov [rip+rc_hot],eax
 call track_leave
 call redraw
9: LEAVE_

# rc_click: ecx, edx = left button on the empty window -> eax = 1 when it was the list
PROC rc_click
 inv rc_hit,rcx,rdx
 test eax,eax
 js 8f
 mov ebx,eax
 test edx,edx
 jz 2f
 inv rc_put,0,rbx          # off the list
 mov dword ptr [rip+rc_hot],-1
 call redraw
 mov eax,1
 LEAVE_
2: lea rax,[rip+rc_ptr]
 mov rsi,[rax+rbx*8]
 inv lstrcpynW,+rc_tmp,rsi,1024
 inv GetFileAttributesW,+rc_tmp
 cmp eax,-1
 jne 3f
 inv rc_put,0,rbx          # gone: off the list
 call redraw
 STR rcx,"그 파일을 찾을 수 없어 최근 파일 목록에서 뺐습니다."
 call message
 mov eax,1
 LEAVE_
3: mov dword ptr [rip+rc_hot],-1
 inv tab_open,+rc_tmp
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
PROC rc_clear              # the list emptied
 mov dword ptr [rip+rc_n],0
 inv rc_put,0,~0
 call redraw
 LEAVE_

# rc_paint: rcx = dc, rdx = RECT of the window -> the list; eax = its bottom (0 without a list)
PROC rc_paint,64
 LOC _rc,0
 LOC _r2,16
 mov r12,rcx
 call rc_load
 xor eax,eax
 cmp dword ptr [rip+rc_n],0
 je 99f
 call rc_layout
 mov eax,[rip+rc_x]        # the heading
 mov [rbp+_rc],eax
 add eax,[rip+rc_w]
 mov [rbp+_rc+8],eax
 SCALE ecx,40
 mov eax,[rip+rc_y]
 sub eax,ecx
 mov [rbp+_rc+4],eax
 mov eax,[rip+rc_y]
 mov [rbp+_rc+12],eax
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x5A524C
 STR rcx,"최근 파일"
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x28 # left, bottom... one line
 xor r13d,r13d
2: cmp r13d,[rip+rc_n]
 jae 8f
 SCALE ecx,4               # the row
 mov eax,[rip+rc_rh]
 imul eax,r13d
 add eax,[rip+rc_y]
 mov [rbp+_rc+4],eax
 add eax,[rip+rc_rh]
 sub eax,ecx
 mov [rbp+_rc+12],eax
 mov eax,[rip+rc_x]
 mov [rbp+_rc],eax
 add eax,[rip+rc_w]
 mov [rbp+_rc+8],eax
 mov r14d,0xF6F4F2
 cmp r13d,[rip+rc_hot]
 jne 3f
 mov r14d,0xFFFFFF
3: inv fill,r12,_rc,r14
 lea rax,[rip+rc_ptr]
 mov rsi,[rax+r13*8]
 SCALE ecx,14              # the name
 add [rbp+_rc],ecx
 SCALE ecx,44
 sub [rbp+_rc+8],ecx
 movups xmm0,[rbp+_rc]
 movups [rbp+_r2],xmm0
 SCALE ecx,6
 add [rbp+_r2+4],ecx
 mov rcx,rsi
 call base_name
 mov rdi,rax
 inv SetTextColor,r12,0x2A2420
 inv DrawTextW,r12,rdi,~0,_r2,0x8820 # one line, "..." at the end
 SCALE ecx,24              # the folder under it
 add [rbp+_r2+4],ecx
 mov rax,rdi
 sub rax,rsi
 shr eax,1
 test eax,eax
 jz 4f
 dec eax                   # without the last backslash
4: mov ebx,eax
 inv SetTextColor,r12,0x8A827C
 inv DrawTextW,r12,rsi,rbx,_r2,0x4820 # "..." in the middle of the path
 cmp r13d,[rip+rc_hot]     # the x of the row under the pointer
 jne 5f
 SCALE ecx,8
 SCALE edx,28
 mov eax,[rbp+_rc+8]
 add eax,ecx
 mov [rbp+_rc],eax
 add eax,edx
 mov [rbp+_rc+8],eax
 inv SetTextColor,r12,0x8A827C
 STR rcx,"✕"
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x25
5: inc r13d
 jmp 2b
8: mov eax,[rip+rc_rh]
 imul eax,[rip+rc_n]
 add eax,[rip+rc_y]
99: LEAVE_
