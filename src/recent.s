# ============================================================================
#  recent.s - the files opened last, on the empty window: one click opens one again.
#  HKCU\Software\INK PDF "Recent": UTF-16 paths, each ended by 0, the list by an empty one.
#  Copies made while moving a tab (inkpdf-*.pdf) are left out. A row's x takes it off.
# ============================================================================
.set RC_MAX,10
.set RC_BUF,RC_MAX*261+1    # characters

.data
 .p2align 3
 .globl rc_n,rc_hot,rc_thot,rc_view,rc_x,rc_w,rc_y,rc_cw,rc_ch,rc_gap,rc_cols,rc_vh,rc_sy,rc_max,rc_img
rc_ptr: .fill RC_MAX,8,0
rc_n: .long 0
rc_hot: .long -1           # the item under the pointer
rc_thot: .long 0           # the button of the layout under the pointer: 1 list, 2 gallery
rc_view: .long 0           # 0 a list with a small picture, 1 a gallery of whole pages
rc_x: .long 0              # the list in client pixels: left, width, top of the first item
rc_w: .long 0
rc_y: .long 0
rc_cw: .long 0             # an item: width, height, the gap between items
rc_ch: .long 0
rc_gap: .long 0
rc_cols: .long 1           # items in a row
rc_vh: .long 0             # the list shows down to here
rc_sy: .long 0             # how far it is moved up, and how far it can be
rc_max: .long 0
rc_cvseen: .long 0
 .p2align 3
rc_img: .fill RC_MAX,8,0   # the picture of each item (file as read, 0 none) and the hash it was read for
rc_imh: .fill RC_MAX,8,0
.bss
 .p2align 3
rc_buf: .skip RC_BUF*2
rc_tmp: .skip RC_BUF*2
rc_one: .skip 262*2
rc_f: .skip 1400           # the file of a cover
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
 call cv_sweep             # the covers of those that left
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
 inv cv_request,rbx       # its first page for the list
9: LEAVE_

# rc_init: at start: how the list is laid out
PROC rc_init
 STR rdx,"RecentView"
 inv reg_getd,+k_app,rdx,0
 cmp eax,1
 jbe 2f
 xor eax,eax
2: mov [rip+rc_view],eax
 LEAVE_

# rc_layout: the place of the list and of its items in this window
PROC rc_layout
 mov r12d,[rip+clientw]
 SCALE r13d,40
 cmp dword ptr [rip+rc_view],0
 jne 5f
 SCALE ebx,640             # a list: one item to a row
 mov eax,r12d
 sub eax,r13d
 cmp ebx,eax
 cmovg ebx,eax
 mov [rip+rc_w],ebx
 mov [rip+rc_cw],ebx
 SCALE eax,68
 mov [rip+rc_ch],eax
 SCALE eax,4
 mov [rip+rc_gap],eax
 mov dword ptr [rip+rc_cols],1
 jmp 6f
5: SCALE esi,180           # a gallery: as many to a row as there is room for
 SCALE edi,12
 mov [rip+rc_gap],edi
 SCALE ebx,1100
 mov eax,r12d
 sub eax,r13d
 cmp ebx,eax
 cmovg ebx,eax
 add ebx,edi
 mov eax,ebx
 lea ecx,[rsi+rdi]
 xor edx,edx
 div ecx
 test eax,eax
 jnz 51f
 mov eax,1
51: mov [rip+rc_cols],eax
 imul eax,ecx
 sub eax,edi
 mov [rip+rc_w],eax
 mov [rip+rc_cw],esi
 SCALE eax,272
 mov [rip+rc_ch],eax
6: mov eax,r12d
 sub eax,[rip+rc_w]
 sar eax,1
 mov [rip+rc_x],eax
 SCALE ecx,96
 mov eax,[rip+barh]
 add eax,ecx
 mov [rip+rc_y],eax
 SCALE ecx,64              # room under it for the hint
 mov eax,[rip+clienth]
 sub eax,ecx
 mov [rip+rc_vh],eax
 mov eax,[rip+rc_n]        # how far it can be moved
 add eax,[rip+rc_cols]
 dec eax
 xor edx,edx
 div dword ptr [rip+rc_cols]
 mov ecx,[rip+rc_ch]
 add ecx,[rip+rc_gap]
 imul eax,ecx
 sub eax,[rip+rc_gap]
 mov ecx,[rip+rc_vh]
 sub ecx,[rip+rc_y]
 sub eax,ecx
 xor edx,edx
 test eax,eax
 cmovs eax,edx
 mov [rip+rc_max],eax
 mov ecx,[rip+rc_sy]
 cmp ecx,eax
 cmovg ecx,eax
 test ecx,ecx
 cmovs ecx,edx
 mov [rip+rc_sy],ecx
 LEAVE_

# rc_cell: ecx = item -> r8d, r9d = its left and top in the window (eax, edx lost)
rc_cell:
 mov eax,ecx
 xor edx,edx
 div dword ptr [rip+rc_cols]
 mov r9d,[rip+rc_ch]
 add r9d,[rip+rc_gap]
 imul eax,r9d
 add eax,[rip+rc_y]
 sub eax,[rip+rc_sy]
 mov r9d,eax
 mov r8d,[rip+rc_cw]
 add r8d,[rip+rc_gap]
 imul edx,r8d
 add edx,[rip+rc_x]
 mov r8d,edx
 ret

# rc_hit: ecx, edx = client point -> eax = item or -1, edx = 1 on its x
PROC rc_hit
 mov r12d,ecx
 mov r13d,edx
 call rc_layout
 cmp r13d,[rip+rc_y]
 jl 8f
 cmp r13d,[rip+rc_vh]
 jge 8f
 mov eax,r12d
 sub eax,[rip+rc_x]
 js 8f
 cmp eax,[rip+rc_w]
 jge 8f
 mov ecx,[rip+rc_cw]
 add ecx,[rip+rc_gap]
 xor edx,edx
 div ecx
 mov esi,eax               # column
 cmp edx,[rip+rc_cw]
 jge 8f
 mov ebx,edx               # across the item
 mov eax,r13d
 sub eax,[rip+rc_y]
 add eax,[rip+rc_sy]
 mov ecx,[rip+rc_ch]
 add ecx,[rip+rc_gap]
 xor edx,edx
 div ecx
 mov edi,eax               # row
 cmp edx,[rip+rc_ch]
 jge 8f
 mov r14d,edx              # down the item
 mov eax,edi
 imul eax,[rip+rc_cols]
 add eax,esi
 cmp eax,[rip+rc_n]
 jae 8f
 mov r15d,eax
 SCALE ecx,36              # the x: at the right end of a row, in the corner of a picture
 cmp dword ptr [rip+rc_view],0
 je 3f
 SCALE ecx,30
 cmp r14d,ecx
 jge 7f
3: mov eax,[rip+rc_cw]
 sub eax,ecx
 cmp ebx,eax
 jl 7f
 mov eax,r15d
 mov edx,1
 LEAVE_
7: mov eax,r15d
 xor edx,edx
 LEAVE_
8: mov eax,-1
 xor edx,edx
 LEAVE_

# rc_thit: ecx, edx = client point -> eax = the layout button there (1 list, 2 gallery), 0 none
PROC rc_thit
 mov r12d,ecx
 mov r13d,edx
 xor eax,eax
 cmp dword ptr [rip+rc_n],0
 je 9f
 call rc_layout
 SCALE esi,36              # the buttons: just over the right end of the list
 mov eax,[rip+rc_y]
 sub eax,esi
 cmp r13d,eax
 jl 8f
 SCALE esi,8
 mov eax,[rip+rc_y]
 sub eax,esi
 cmp r13d,eax
 jge 8f
 SCALE ebx,34
 mov eax,[rip+rc_x]
 add eax,[rip+rc_w]
 lea ecx,[rbx+rbx]
 sub eax,ecx
 mov ecx,r12d
 sub ecx,eax
 js 8f
 mov eax,ecx
 xor edx,edx
 div ebx
 cmp eax,1
 ja 8f
 inc eax
 LEAVE_
8: xor eax,eax
9: LEAVE_

# rc_move: ecx, edx = pointer over the empty window
PROC rc_move
 mov r12d,ecx
 mov r13d,edx
 inv rc_hit,r12,r13
 mov ebx,eax
 inv rc_thit,r12,r13
 mov esi,eax
 cmp ebx,[rip+rc_hot]
 jne 2f
 cmp esi,[rip+rc_thot]
 je 9f
2: mov [rip+rc_hot],ebx
 mov [rip+rc_thot],esi
 call track_leave
 call redraw
9: LEAVE_

# rc_wheel: ecx = wheel turn (120 a notch): the list moves
PROC rc_wheel
 mov ebx,ecx
 cmp dword ptr [rip+rc_n],0
 je 9f
 call rc_layout
 SCALE eax,70
 imul eax,ebx
 cdq
 mov ecx,120
 idiv ecx
 mov ecx,[rip+rc_sy]
 sub ecx,eax
 mov eax,[rip+rc_max]
 cmp ecx,eax
 cmovg ecx,eax
 xor edx,edx
 test ecx,ecx
 cmovs ecx,edx
 cmp ecx,[rip+rc_sy]
 je 9f
 mov [rip+rc_sy],ecx
 inv rc_move,"dword ptr [rip+curx]","dword ptr [rip+cury]"
 call redraw
9: LEAVE_

# rc_click: ecx, edx = left button on the empty window -> eax = 1 when it was the list
PROC rc_click
 mov r12d,ecx
 mov r13d,edx
 inv rc_thit,r12,r13
 test eax,eax
 jz 1f
 dec eax                   # a layout button
 mov [rip+rc_view],eax
 mov dword ptr [rip+rc_sy],0
 STR rdx,"RecentView"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+rc_view]"
 call rc_layout
 inv rc_move,r12,r13
 call redraw
 mov eax,1
 LEAVE_
1: inv rc_hit,r12,r13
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
 STR rcx,"파일을 찾는 중"     # (a place in the network that is gone takes its time)
 inv bz_begin,rcx,BZ_CAN
 lea rax,[rip+rc_tmp]
 mov [rip+io_path],rax
 inv io_run,+io_attr
 call bz_end
 cmp dword ptr [rip+bz_stop],0
 jne 4f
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
4: mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
PROC rc_clear              # the list emptied
 mov dword ptr [rip+rc_n],0
 inv rc_put,0,~0
 call redraw
 LEAVE_

# ---- the pictures -------------------------------------------------------------------------
# rc_imgflush: every picture is read again (a cover was written)
PROC rc_imgflush
 xor ebx,ebx
2: lea rax,[rip+rc_img]
 mov rcx,[rax+rbx*8]
 test rcx,rcx
 jz 3f
 mov qword ptr [rax+rbx*8],0
 mov rsi,rcx
 inv GetProcessHeap
 inv HeapFree,rax,0,rsi
3: lea rax,[rip+rc_imh]
 mov qword ptr [rax+rbx*8],0
 inc ebx
 cmp ebx,RC_MAX
 jb 2b
 LEAVE_
# rc_getimg: ecx = item -> rax = its cover (the file as read: BMP), 0 when there is none
PROC rc_getimg,32
 LOC _sz,0
 mov ebx,ecx
 lea rax,[rip+rc_ptr]
 mov rcx,[rax+rbx*8]
 call cv_hash
 mov r12,rax
 lea rax,[rip+rc_imh]
 lea rsi,[rip+rc_img]
 cmp [rax+rbx*8],r12
 jne 3f
 mov rax,[rsi+rbx*8]
 test rax,rax
 jnz 9f                    # read, and still the one for this file
 jmp 4f                    # none so far: the file may be there by now
3: mov [rax+rbx*8],r12
 mov rcx,[rsi+rbx*8]
 mov qword ptr [rsi+rbx*8],0
 test rcx,rcx
 jz 4f
 mov rdi,rcx
 inv GetProcessHeap
 inv HeapFree,rax,0,rdi
4: inv cv_file,+rc_f,r12
 test eax,eax
 jz 8f
 inv CreateFileW,+rc_f,0x80000000,1,0,3,0x80,0
 cmp rax,-1
 je 8f
 mov r13,rax
 mov qword ptr [rbp+_sz],0
 inv GetFileSizeEx,r13,_sz
 mov r14,[rbp+_sz]
 cmp r14,64
 jb 7f
 cmp r14,0x400000
 ja 7f
 inv GetProcessHeap
 inv HeapAlloc,rax,0,r14
 test rax,rax
 jz 7f
 mov r15,rax
 mov dword ptr [rbp+_sz],0
 inv ReadFile,r13,r15,r14,_sz,0
 test eax,eax
 jz 6f
 cmp [rbp+_sz],r14d
 jne 6f
 cmp word ptr [r15],0x4D42
 jne 6f
 inv CloseHandle,r13
 lea rax,[rip+rc_img]
 mov [rax+rbx*8],r15
 mov rax,r15
 LEAVE_
6: inv GetProcessHeap
 inv HeapFree,rax,0,r15
7: inv CloseHandle,r13
8: xor eax,eax
9: LEAVE_

# ---- drawing ------------------------------------------------------------------------------
# rc_paint: rcx = dc, rdx = RECT of the window -> the list; eax = where the hint goes (0 without a list)
PROC rc_paint,160
 LOC _rc,0                 # the item
 LOC _r2,16
 LOC _bx,32                # the box of the picture
 LOC _f,48
 LOC _ch,56
 LOC _bits,64
 LOC _dw,72
 LOC _dh,76
 mov r12,rcx
 call cv_init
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
 SCALE ecx,8
 mov eax,[rip+rc_y]
 sub eax,ecx
 mov [rbp+_rc+12],eax
 inv SelectObject,r12,[rip+font_ui]
 inv SetTextColor,r12,0x5A524C
 STR rcx,"최근 파일"
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x28 # left, bottom... one line
 xor ebx,ebx               # its two buttons, the layout in use lit
.Lrc_tb:
 call .Lrc_tog
 inc ebx
 cmp ebx,2
 jb .Lrc_tb
 mov eax,[rip+cv_done]     # covers came: read them again
 cmp eax,[rip+rc_cvseen]
 je 1f
 mov [rip+rc_cvseen],eax
 call rc_imgflush
1: inv SaveDC,r12
 inv IntersectClipRect,r12,0,"dword ptr [rip+rc_y]","dword ptr [rip+clientw]","dword ptr [rip+rc_vh]"
 STR rcx,"Malgun Gothic"
 call u8w
 mov rsi,rax
 SCALE edx,12
 inv mkfont,rsi,edx,700
 mov [rbp+_f],rax
 xor r13d,r13d
2: cmp r13d,[rip+rc_n]
 jae 8f
 mov ecx,r13d
 call rc_cell
 mov eax,r9d               # not in sight: not drawn
 add eax,[rip+rc_ch]
 cmp eax,[rip+rc_y]
 jle 7f
 cmp r9d,[rip+rc_vh]
 jge 7f
 mov [rbp+_rc],r8d
 mov [rbp+_rc+4],r9d
 add r8d,[rip+rc_cw]
 mov [rbp+_rc+8],r8d
 add r9d,[rip+rc_ch]
 mov [rbp+_rc+12],r9d
 mov r14d,0xF6F4F2
 cmp r13d,[rip+rc_hot]
 jne 3f
 mov r14d,0xFFFFFF
3: inv fill,r12,_rc,r14
 call .Lrc_item
7: inc r13d
 jmp 2b
8: inv DeleteObject,[rbp+_f]
 inv RestoreDC,r12,~0
 mov eax,[rip+rc_max]      # a bar when it can be moved
 test eax,eax
 jz 81f
 SCALE esi,8
 mov edi,[rip+rc_vh]
 sub edi,[rip+rc_y]        # what is in sight
 mov eax,edi
 imul eax,edi
 mov ecx,[rip+rc_max]
 add ecx,edi
 xor edx,edx
 div ecx                   # the length of the bar
 mov ebx,eax
 SCALE ecx,24
 cmp ebx,ecx
 cmovl ebx,ecx
 mov eax,edi
 sub eax,ebx
 imul eax,[rip+rc_sy]
 xor edx,edx
 div dword ptr [rip+rc_max]
 add eax,[rip+rc_y]
 mov [rbp+_rc+4],eax
 add eax,ebx
 mov [rbp+_rc+12],eax
 SCALE ecx,6
 mov eax,[rip+rc_x]
 add eax,[rip+rc_w]
 add eax,esi
 mov [rbp+_rc],eax
 add eax,ecx
 mov [rbp+_rc+8],eax
 inv fill,r12,_rc,0xC8C0B8
81: SCALE ecx,10
 mov eax,[rip+rc_vh]
 add eax,ecx
99: LEAVE_

# .Lrc_tog: ebx = 0, 1: a button of the layout
.Lrc_tog:
 push rbx
 sub rsp,48
 SCALE esi,34
 SCALE edi,28
 mov eax,[rip+rc_x]
 add eax,[rip+rc_w]
 lea ecx,[rsi+rsi]
 sub eax,ecx
 imul ecx,ebx,1
 imul ecx,esi
 add eax,ecx
 mov [rbp+_rc],eax
 add eax,esi
 mov [rbp+_rc+8],eax
 SCALE ecx,36
 mov eax,[rip+rc_y]
 sub eax,ecx
 mov [rbp+_rc+4],eax
 add eax,edi
 mov [rbp+_rc+12],eax
 xor esi,esi               # lit when it is the layout in use
 cmp ebx,[rip+rc_view]
 sete sil
 lea eax,[rbx+1]
 cmp eax,[rip+rc_thot]
 jne 1f
 or esi,2
1: mov r8d,0xDDD9D6        # frame
 test esi,1
 jz 2f
 mov r8d,0xE8B48A
2: inv fill,r12,_rc,r8
 inc dword ptr [rbp+_rc]
 inc dword ptr [rbp+_rc+4]
 dec dword ptr [rbp+_rc+8]
 dec dword ptr [rbp+_rc+12]
 mov r8d,0xFFFFFF
 test esi,1
 jz 3f
 mov r8d,0xFBEBDD
 jmp 4f
3: test esi,2
 jz 4f
 mov r8d,0xF4F1EF
4: inv fill,r12,_rc,r8
 mov eax,0xE8FD            # a list
 test ebx,ebx
 jz 5f
 mov eax,0xE80A            # a gallery of pages
5: mov [rbp+_ch],ax
 mov r8d,0x8A827C
 test esi,1
 jz 6f
 mov r8d,ACCENT
6: inv SetTextColor,r12,r8
 inv SelectObject,r12,[rip+font_ico]
 inv DrawTextW,r12,_ch,1,_rc,0x25
 inv SelectObject,r12,[rip+font_ui]
 add rsp,48
 pop rbx
 ret

# .Lrc_item: r13d = item, _rc = its box: the picture and the words
.Lrc_item:
 push rbx
 sub rsp,48
 cmp dword ptr [rip+rc_view],0
 jne 5f
 SCALE esi,10              # a list: a small picture at the left
 SCALE edi,44
 SCALE ecx,56
 mov eax,[rbp+_rc]
 add eax,esi
 mov [rbp+_bx],eax
 add eax,edi
 mov [rbp+_bx+8],eax
 mov eax,[rbp+_rc+12]
 sub eax,[rbp+_rc+4]
 sub eax,ecx
 sar eax,1
 add eax,[rbp+_rc+4]
 mov [rbp+_bx+4],eax
 add eax,ecx
 mov [rbp+_bx+12],eax
 call .Lrc_pic
 lea rax,[rip+rc_ptr]      # the name over the folder
 mov rsi,[rax+r13*8]
 SCALE ecx,68
 mov eax,[rbp+_rc]
 add eax,ecx
 mov [rbp+_r2],eax
 SCALE ecx,44
 mov eax,[rbp+_rc+8]
 sub eax,ecx
 mov [rbp+_r2+8],eax
 SCALE ecx,12
 SCALE edx,22
 mov eax,[rbp+_rc+4]
 add eax,ecx
 mov [rbp+_r2+4],eax
 add eax,edx
 mov [rbp+_r2+12],eax
 inv SelectObject,r12,[rbp+_f]
 inv SetTextColor,r12,0x2A2420
 mov rcx,rsi
 call base_name
 mov rdi,rax
 inv DrawTextW,r12,rdi,~0,_r2,0x8820 # one line, "..." at the end
 inv SelectObject,r12,[rip+font_ui]
 SCALE ecx,26              # the folder under it
 add [rbp+_r2+4],ecx
 add [rbp+_r2+12],ecx
 mov rax,rdi
 sub rax,rsi
 shr eax,1
 test eax,eax
 jz 1f
 dec eax                   # without the last backslash
1: mov ebx,eax
 inv SetTextColor,r12,0x8A827C
 inv DrawTextW,r12,rsi,rbx,_r2,0x4820 # "..." in the middle of the path
 cmp r13d,[rip+rc_hot]     # the x of the item under the pointer
 jne 9f
 SCALE ecx,36
 mov eax,[rbp+_rc+8]
 sub eax,ecx
 mov [rbp+_r2],eax
 SCALE ecx,6
 mov eax,[rbp+_rc+8]
 sub eax,ecx
 mov [rbp+_r2+8],eax
 jmp 8f
5: SCALE esi,156           # a gallery: the whole page, big, and the name under it
 SCALE edi,206
 mov eax,[rip+rc_cw]
 sub eax,esi
 sar eax,1
 add eax,[rbp+_rc]
 mov [rbp+_bx],eax
 add eax,esi
 mov [rbp+_bx+8],eax
 SCALE ecx,12
 mov eax,[rbp+_rc+4]
 add eax,ecx
 mov [rbp+_bx+4],eax
 add eax,edi
 mov [rbp+_bx+12],eax
 call .Lrc_pic
 lea rax,[rip+rc_ptr]
 mov rsi,[rax+r13*8]
 SCALE ecx,10
 mov eax,[rbp+_rc]
 add eax,ecx
 mov [rbp+_r2],eax
 mov eax,[rbp+_rc+8]
 sub eax,ecx
 mov [rbp+_r2+8],eax
 SCALE ecx,6
 SCALE edx,40
 mov eax,[rbp+_bx+12]
 add eax,ecx
 mov [rbp+_r2+4],eax
 add eax,edx
 mov [rbp+_r2+12],eax
 inv SelectObject,r12,[rbp+_f]
 inv SetTextColor,r12,0x2A2420
 mov rcx,rsi
 call base_name
 inv DrawTextW,r12,rax,~0,_r2,0x8811 # centred, two lines, "..." at the end
 inv SelectObject,r12,[rip+font_ui]
 cmp r13d,[rip+rc_hot]     # the x in the corner, on a little paper of its own
 jne 9f
 SCALE ecx,28
 SCALE esi,4
 mov eax,[rbp+_rc+8]
 sub eax,esi
 mov [rbp+_r2+8],eax
 sub eax,ecx
 mov [rbp+_r2],eax
 mov eax,[rbp+_rc+4]
 add eax,esi
 mov [rbp+_r2+4],eax
 add eax,ecx
 mov [rbp+_r2+12],eax
 inv fill,r12,_r2,0xC8C0B8
 inc dword ptr [rbp+_r2]
 inc dword ptr [rbp+_r2+4]
 dec dword ptr [rbp+_r2+8]
 dec dword ptr [rbp+_r2+12]
 inv fill,r12,_r2,0xFFFFFF
8: inv SetTextColor,r12,0x8A827C
 STR rcx,"✕"
 call u8w
 inv DrawTextW,r12,rax,~0,_r2,0x25
9: add rsp,48
 pop rbx
 ret

# .Lrc_pic: r13d = item, _bx = the box: its first page as big as it gets in the box, framed
.Lrc_pic:
 push rbx
 sub rsp,128
 mov ecx,r13d
 call rc_getimg
 mov r14,rax
 mov esi,210               # no cover: the shape of a sheet of paper
 mov edi,297
 xor r15d,r15d
 test r14,r14
 jz 1f
 lea r15,[r14+14]
 mov esi,[r15+4]
 mov edi,[r15+8]
 mov eax,edi               # a bitmap from the bottom up has its height negative
 neg eax
 cmovns edi,eax
 test esi,esi
 jle 7f
 test edi,edi
 jle 7f
1: mov ebx,[rbp+_bx+8]     # the box
 sub ebx,[rbp+_bx]
 mov ecx,[rbp+_bx+12]
 sub ecx,[rbp+_bx+4]
 mov eax,ebx               # wide: the width of the box, else its height
 imul eax,edi
 mov edx,ecx
 imul edx,esi
 cmp eax,edx
 jle 2f
 mov eax,ecx               # taller than the box allows: all of its height
 imul eax,esi
 cdq
 idiv edi
 mov ebx,eax
 jmp 3f
2: mov eax,ebx
 imul eax,edi
 cdq
 idiv esi
 mov ecx,eax
3: cmp ebx,1
 adc ebx,0
 cmp ecx,1
 adc ecx,0
 mov eax,[rbp+_bx+8]       # centred in the box: the sheet
 sub eax,[rbp+_bx]
 sub eax,ebx
 sar eax,1
 add eax,[rbp+_bx]
 mov [rbp+_r2],eax
 add eax,ebx
 mov [rbp+_r2+8],eax
 mov eax,[rbp+_bx+12]
 sub eax,[rbp+_bx+4]
 sub eax,ecx
 sar eax,1
 add eax,[rbp+_bx+4]
 mov [rbp+_r2+4],eax
 add eax,ecx
 mov [rbp+_r2+12],eax
 dec dword ptr [rbp+_r2]
 dec dword ptr [rbp+_r2+4]
 inc dword ptr [rbp+_r2+8]
 inc dword ptr [rbp+_r2+12]
 inv fill,r12,_r2,0xC8C0B8
 inc dword ptr [rbp+_r2]
 inc dword ptr [rbp+_r2+4]
 dec dword ptr [rbp+_r2+8]
 dec dword ptr [rbp+_r2+12]
 test r14,r14
 jnz 4f
 inv fill,r12,_r2,0xFFFFFF  # no cover: a white sheet with the sign of one
 mov eax,0xE7C3
 mov [rbp+_ch],ax
 inv SetTextColor,r12,0xC8C0B8
 inv SelectObject,r12,[rip+font_ico]
 inv DrawTextW,r12,_ch,1,_r2,0x25
 inv SelectObject,r12,[rip+font_ui]
 jmp 7f
4: mov eax,[r14+10]
 add rax,r14
 mov [rbp+_bits],rax
 mov eax,[rbp+_r2+8]
 sub eax,[rbp+_r2]
 mov [rbp+_dw],eax
 mov eax,[rbp+_r2+12]
 sub eax,[rbp+_r2+4]
 mov [rbp+_dh],eax
 inv SetStretchBltMode,r12,4 # HALFTONE: smooth when it is made smaller
 inv StretchDIBits,r12,"dword ptr [rbp+_r2]","dword ptr [rbp+_r2+4]","dword ptr [rbp+_dw]","dword ptr [rbp+_dh]",0,0,rsi,rdi,[rbp+_bits],r15,0,0xCC0020
7: add rsp,128
 pop rbx
 ret
