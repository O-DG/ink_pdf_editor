# ============================================================================
#  tabs.s - several documents in one window. Each tab owns a document buffer
#  reservation of its own, so switching only swaps pointers and the undo history;
#  the parser and the renderer then load the other buffer like a freshly opened file.
#  The strip of tabs sits under the toolbar and only shows with two tabs or more.
#  A tab dragged along the strip changes places; dragged away from it, it moves to a
#  window of its own (another start of the program, placed where it was let go) or into
#  the viewer window it was let go over. Unsaved edits go along through a temporary file.
#  Side by side: the open tab moves to a new window on the right half of the screen.
# ============================================================================
.set TABMAX,32
.set TB_BUF,0              # docbuf
.set TB_COMMIT,8
.set TB_LEN,16             # doclen
.set TB_ZOOM,24
.set TB_HISTI,32
.set TB_HISTN,36
.set TB_SAVED,40
.set TB_NEEDAS,44
.set TB_PAGE,48
.set TB_SX,52
.set TB_SY,56
.set TB_PATH,64
.set TB_HIST,TB_PATH+2080
.set TB_HISTK,TB_HIST+HISTMAX*24
.set TB_SIZE,TB_HISTK+HISTMAX

.data
 .p2align 3
 .globl tab_n
 .globl tab_cur
tabs: .fill TABMAX,8,0      # saved state of each tab (0 = not saved yet)
tab_n: .long 1
tab_cur: .long 0
tab_buf: .fill 260,2,0      # text of a tab
tab_path: .fill 1040,2,0
tab_tmp: .fill 260,2,0
 .globl tab_out
tab_x0: .long 0            # a tab held: where it was pressed, moved yet, away from the strip
tab_y0: .long 0
tab_moved: .long 0
tab_out: .long 0
tab_noask: .long 0         # closing without the question: the document went elsewhere
tab_mx: .quad 0            # held while a start of the program looks for a window to hand to
tab_pt: .long 0,0          # the pointer while a tab is held
 .globl tab_min
tab_min: .long 2           # tabs needed for the strip: 1 in panes and in windows split off
tab_solo: .long 0          # this window was split off from another
 .globl tab_sel
tab_sel: .long 0           # tabs chosen with Shift / Ctrl besides the open one (bit per tab)
 .globl win_on
win_on: .long 0            # started for a tab moved out: place, document
win_rc: .long 0,0,0,0
win_flags: .long 0
win_file: .quad 0
win_name: .quad 0
dq_w: .short 0x22,0
dqsp_w: .short 0x22,0x20,0x22,0
.bss
 .p2align 3
tab_xfer: .skip 4+2*2*1040  # a tab on the move: flags, file, name (1 temporary copy, 2 save as)
tab_xn: .skip 4
tab_args: .skip 2400*2

.text
# ---- state of a tab -------------------------------------------------------------------
PROC tab_stash             # keep the current document's state in its tab
 mov eax,[rip+tab_cur]
 lea rcx,[rip+tabs]
 lea r12,[rcx+rax*8]
 mov rbx,[r12]
 test rbx,rbx
 jnz 2f
 inv GetProcessHeap
 inv HeapAlloc,rax,8,TB_SIZE
 test rax,rax
 jz 9f
 mov rbx,rax
 mov [r12],rax
2: mov rax,[rip+docbuf]
 mov [rbx+TB_BUF],rax
 mov rax,[rip+doccommit]
 mov [rbx+TB_COMMIT],rax
 mov rax,[rip+doclen]
 mov [rbx+TB_LEN],rax
 mov rax,[rip+zoom]
 mov [rbx+TB_ZOOM],rax
 mov eax,[rip+hist_i]
 mov [rbx+TB_HISTI],eax
 mov eax,[rip+hist_n]
 mov [rbx+TB_HISTN],eax
 mov eax,[rip+saved_i]
 mov [rbx+TB_SAVED],eax
 mov eax,[rip+need_as]
 mov [rbx+TB_NEEDAS],eax
 mov eax,[rip+curpage]
 mov [rbx+TB_PAGE],eax
 mov eax,[rip+scrollx]
 mov [rbx+TB_SX],eax
 mov eax,[rip+scrolly]
 mov [rbx+TB_SY],eax
 lea rcx,[rbx+TB_PATH]
 inv lstrcpynW,rcx,+filepath,1040
 lea rdi,[rbx+TB_HIST]
 lea rsi,[rip+hist]
 mov ecx,(HISTMAX*24+HISTMAX)/8
 rep movsq                 # hist and histk are neighbours in both places
9: LEAVE_
# tab_restore: ecx = tab. Load its document as if it had just been opened
PROC tab_restore
 lea rax,[rip+tabs]
 mov rbx,[rax+rcx*8]
 test rbx,rbx
 jz 9f
 call close_doc
 mov rax,[rbx+TB_BUF]
 mov [rip+docbuf],rax
 mov rax,[rbx+TB_COMMIT]
 mov [rip+doccommit],rax
 mov rax,[rbx+TB_LEN]
 mov [rip+doclen],rax
 add rax,[rip+docbuf]
 mov [rip+wp],rax
 lea rsi,[rbx+TB_HIST]
 lea rdi,[rip+hist]
 mov ecx,(HISTMAX*24+HISTMAX)/8
 rep movsq
 mov eax,[rbx+TB_HISTI]
 mov [rip+hist_i],eax
 mov eax,[rbx+TB_HISTN]
 mov [rip+hist_n],eax
 mov eax,[rbx+TB_SAVED]
 mov [rip+saved_i],eax
 mov eax,[rbx+TB_NEEDAS]
 mov [rip+need_as],eax
 lea rdx,[rbx+TB_PATH]
 inv lstrcpynW,+filepath,rdx,1040
 call seal_doc
 call load_doc
 test eax,eax
 js 8f
 inv EnterCriticalSection,+g_lock
 call slots_clear
 mov eax,[rip+new_npages]
 mov [rip+npages],eax
 mov eax,[rbx+TB_PAGE]
 mov [rip+curpage],eax
 mov [rip+pv_cur],eax
 mov dword ptr [rip+pancur],-1
 call set_view
 mov rax,[rbx+TB_ZOOM]
 mov [rip+zoom],rax
 call relayout
 mov eax,[rbx+TB_SX]
 mov [rip+scrollx],eax
 mov eax,[rbx+TB_SY]
 mov [rip+scrolly],eax
 inv LeaveCriticalSection,+g_lock
8: call set_title
 call view_changed
9: LEAVE_
tab_modified:              # rbx = saved state -> ZF clear when it has unsaved edits
 mov eax,[rbx+TB_HISTI]
 cmp eax,[rbx+TB_SAVED]
 ret
cur_modified:              # ZF clear when the open document has unsaved edits
 cmp dword ptr [rip+npages],0
 je 2f
 mov eax,[rip+hist_i]
 cmp eax,[rip+saved_i]
2: ret

# ---- switching, opening, closing ---------------------------------------------------------
PROC tab_leave             # before the open document is put away
 inv edit_end,1
 cmp dword ptr [rip+ov_on],0
 je 2f
 inv overview,~0
2: call tab_stash
 LEAVE_
PROC tab_switch            # ecx = tab
 mov ebx,ecx
 cmp ebx,[rip+tab_n]
 jae 9f
 cmp ebx,[rip+tab_cur]
 je 9f
 cmp dword ptr [rip+mg_on],0
 jne 9f
 call tab_leave
 mov [rip+tab_cur],ebx
 inv tab_restore,rbx
 call redraw
9: LEAVE_
PROC tab_step              # ecx = +1 / -1: the next or the previous tab
 mov eax,[rip+tab_cur]
 add eax,ecx
 mov edx,[rip+tab_n]
 test eax,eax
 jns 2f
 lea eax,[rdx-1]
2: cmp eax,edx
 jb 3f
 xor eax,eax
3: inv tab_switch,rax
 LEAVE_
# tab_open: rcx = path. In a new tab when a document is open. eax = 1 when opened
PROC tab_open
 mov rsi,rcx
 cmp dword ptr [rip+npages],0
 jne 2f
 inv open_path,rsi         # the window is empty: open here
 LEAVE_
2: cmp dword ptr [rip+tab_n],TABMAX
 jb 3f
 STR rcx,"탭은 32개까지 열 수 있습니다."
 call message
 xor eax,eax
 LEAVE_
3: mov rdx,DOCRESERVE
 inv VirtualAlloc,0,rdx,0x2000,4
 test rax,rax
 jz 9f
 mov r13,rax
 call tab_leave
 mov r12d,[rip+tab_cur]
 mov [rip+docbuf],r13
 cmp r13,[rip+cp_src]      # (the copied objects were of the one that lay here)
 jne 31f
 mov dword ptr [rip+cp_n],0
31:
 mov [rip+doccommit],r13
 mov eax,[rip+tab_n]
 mov [rip+tab_cur],eax
 lea rcx,[rip+tabs]
 mov qword ptr [rcx+rax*8],0
 inc dword ptr [rip+tab_n]
 inv open_path,rsi
 test eax,eax
 jz 5f
 call tab_layout
 mov eax,1
 LEAVE_
5: dec dword ptr [rip+tab_n] # it did not open: back to the tab before
 mov [rip+tab_cur],r12d
 inv tab_restore,r12
 inv VirtualFree,r13,0,0x8000
 call redraw
9: xor eax,eax
 LEAVE_
# tab_close: ecx = tab. Asks about unsaved edits first. eax = 1 when closed
PROC tab_close
 mov ebx,ecx
 cmp ebx,[rip+tab_n]
 jae 8f
 mov dword ptr [rip+tab_sel],0 # the places change
 cmp dword ptr [rip+mg_on],0
 jne 8f
 mov r14d,[rip+tab_cur]    # afterwards: back to the tab that was open
 inv tab_switch,rbx        # show the one that is closed
 inv edit_end,1
 cmp dword ptr [rip+tab_noask],0
 jne 15f
 call confirm_discard
 test eax,eax
 jz 9f
15: mov dword ptr [rip+tab_noask],0
 cmp dword ptr [rip+tab_n],1
 ja 3f
 call close_doc            # the last tab: an empty window
 mov rdx,[rip+doccommit]
 sub rdx,[rip+docbuf]
 jz 2f
 inv VirtualFree,[rip+docbuf],rdx,0x4000
 mov rax,[rip+docbuf]
 mov [rip+doccommit],rax
2: mov word ptr [rip+filepath],0
 call set_title
 call view_changed
 call redraw
 call tab_dissolve
 mov eax,1
 LEAVE_
# tab_dissolve: the last tab of a split is closed: the split goes. A pane closes; the first pane
#  takes the next pane's tabs (that pane closes)
PROC tab_dissolve
 cmp qword ptr [rip+pn_host],0
 je 2f
 inv DestroyWindow,[rip+hwnd]
 LEAVE_
2: cmp dword ptr [rip+pn_n],1
 jbe 9f
 mov rbx,[rip+pn_hw+8]
 inv PostMessageW,rbx,0x111,67,0
9: LEAVE_
# tab_close_set: ecx = tabs (bit per tab): closed from the right, so the others keep their places.
#  Stops when a question is answered with Cancel
PROC tab_close_set
 mov r12d,ecx
 mov r13d,TABMAX
2: dec r13d
 js 9f
 bt r12d,r13d
 jnc 2b
 cmp r13d,[rip+tab_n]
 jae 2b
 inv tab_close,r13
 test eax,eax
 jnz 2b
9: LEAVE_
# tab_chosen: -> eax = the chosen tabs with the open one, ecx = how many
tab_chosen:
 mov eax,[rip+tab_sel]
 mov ecx,[rip+tab_cur]
 bts eax,ecx
 popcnt ecx,eax
 ret
3: mov r12,[rip+docbuf]   # released once the next document no longer reads it
 mov eax,[rip+tab_cur]
 lea rdi,[rip+tabs]
 mov rcx,[rdi+rax*8]
 test rcx,rcx
 jz 4f
 mov rsi,rcx
 inv GetProcessHeap
 inv HeapFree,rax,0,rsi
4: mov eax,[rip+tab_cur]   # close the gap
 lea rdi,[rip+tabs]
5: lea ecx,[rax+1]
 cmp ecx,[rip+tab_n]
 jae 6f
 mov rdx,[rdi+rcx*8]
 mov [rdi+rax*8],rdx
 mov eax,ecx
 jmp 5b
6: mov qword ptr [rdi+rax*8],0
 dec dword ptr [rip+tab_n]
 mov eax,r14d
 cmp eax,ebx
 jb 65f
 je 62f
 dec eax                   # it was further right: one place to the left now
 jmp 65f
62: mov eax,ebx            # the open one was closed: its neighbour
 cmp eax,[rip+tab_n]
 jb 65f
 dec eax
65: mov [rip+tab_cur],eax
7: inv tab_restore,"dword ptr [rip+tab_cur]"
 inv VirtualFree,r12,0,0x8000
 call tab_layout
 mov eax,1
 LEAVE_
8: xor eax,eax
9: LEAVE_
PROC tab_quit              # closing the window: every tab with edits asks. eax = 1 to quit
 inv edit_end,1
 xor r12d,r12d
2: cmp r12d,[rip+tab_n]
 jae 8f
 cmp r12d,[rip+tab_cur]
 jne 3f
 call cur_modified
 je 5f
 jmp 4f
3: lea rax,[rip+tabs]
 mov rbx,[rax+r12*8]
 test rbx,rbx
 jz 5f
 call tab_modified
 je 5f
4: inv tab_switch,r12
 call confirm_discard
 test eax,eax
 jz 9f
5: inc r12d
 jmp 2b
8: mov eax,1
9: LEAVE_
# open_list: after file_dialog 2: every chosen file in a tab of its own
PROC open_list
 lea rsi,[rip+mselbuf]
 cmp word ptr [rsi],0
 je 9f
 inv lstrlenW,rsi
 lea rbx,[rsi+rax*2+2]     # the first name, or the end
 cmp word ptr [rbx],0
 jne 2f
 inv tab_open,rsi          # one file: its full path
 jmp 9f
2: cmp word ptr [rbx],0
 je 9f
 inv lstrcpynW,+tab_path,rsi,1000
 inv lstrlenW,+tab_path
 lea rcx,[rip+tab_path]
 cmp word ptr [rcx+rax*2-2],0x5C
 je 3f
 mov dword ptr [rcx+rax*2],0x5C
3: inv lstrcatW,+tab_path,rbx
 inv tab_open,+tab_path
 inv lstrlenW,rbx
 lea rbx,[rbx+rax*2+2]
 jmp 2b
9: LEAVE_

# ---- the strip -------------------------------------------------------------------------------
PROC tab_layout            # the number of tabs changed: the strip may come or go
 inv on_size,"dword ptr [rip+clientw]","dword ptr [rip+clienth]"
 call redraw
 LEAVE_
tab_w:                     # -> eax = width of one tab, ecx = left edge of the first
 push rbx
 sub rsp,32
 SCALE ebx,44              # the "+" and the margins
 mov eax,[rip+clientw]
 sub eax,ebx
 xor edx,edx
 div dword ptr [rip+tab_n]
 mov ebx,eax
 SCALE ecx,220
 cmp ebx,ecx
 cmovg ebx,ecx
 SCALE ecx,6
 mov eax,ebx
 add rsp,32
 pop rbx
 ret
# tab_hit: ecx, edx = client point -> eax = tab (-1 the "+", -2 nothing), edx = 1 on its x
PROC tab_hit
 mov esi,ecx
 mov eax,-2
 mov ecx,[rip+tab_min]
 cmp [rip+tab_n],ecx
 jb 9f
 cmp edx,[rip+tbh]
 jl 9f
 cmp edx,[rip+barh]
 jge 9f
 call tab_w
 mov ebx,eax
 sub esi,ecx
 mov eax,-2
 js 9f
 mov eax,esi
 xor edx,edx
 div ebx
 cmp eax,[rip+tab_n]
 jae 5f
 mov edi,eax               # on the x?
 sub ebx,edx
 SCALE ecx,28
 xor edx,edx
 cmp ebx,ecx
 setle dl
 mov eax,edi
 LEAVE_
5: mov eax,[rip+tab_n]      # past the tabs: the "+"
 imul eax,ebx
 sub esi,eax
 SCALE ecx,34
 mov eax,-1
 cmp esi,ecx
 jl 9f
 mov eax,-2
9: xor edx,edx
 LEAVE_
PROC tab_down              # ecx, edx = pointer pressed in the strip, r8d = MK_ flags
 mov r12d,ecx
 mov r13d,edx
 mov r14d,r8d
 inv tab_hit,rcx,rdx
 cmp eax,-1
 jne 2f
 inv command,1             # "+": open files
 LEAVE_
2: test eax,eax
 js 9f
 test edx,edx
 jz 3f
 inv tab_close,rax
 LEAVE_
3: mov ebx,eax
 test r14d,4               # Shift: the tabs from the open one to this one
 jz 31f
 mov ecx,[rip+tab_cur]
 mov edx,ebx
 cmp ecx,edx
 jbe 32f
 xchg ecx,edx
32: xor eax,eax
33: bts eax,ecx
 inc ecx
 cmp ecx,edx
 jbe 33b
 mov [rip+tab_sel],eax
 call redraw
 LEAVE_
31: test r14d,8           # Ctrl: this one in or out
 jz 34f
 cmp ebx,[rip+tab_cur]
 je 9f
 btc dword ptr [rip+tab_sel],ebx
 call redraw
 LEAVE_
34: mov dword ptr [rip+tab_sel],0
 call redraw
 inv tab_switch,rbx
 cmp dword ptr [rip+mg_on],0
 jne 9f
 mov [rip+tab_x0],r12d     # held: it may be dragged
 mov [rip+tab_y0],r13d
 xor eax,eax
 mov [rip+tab_moved],eax
 mov [rip+tab_out],eax
 mov dword ptr [rip+drag],D_TAB
 inv SetCapture,[rip+hwnd]
9: LEAVE_
PROC tab_draw,64           # rcx = dc
 LOC _rc,0
 LOC _w,16
 LOC _x,20
 LOC _g,24
 mov r12,rcx
 mov eax,[rip+tab_min]
 cmp [rip+tab_n],eax
 jb 9f
 xor eax,eax
 mov [rbp+_rc],eax
 mov eax,[rip+tbh]
 mov [rbp+_rc+4],eax
 mov eax,[rip+clientw]
 mov [rbp+_rc+8],eax
 mov eax,[rip+barh]
 mov [rbp+_rc+12],eax
 inv fill,r12,_rc,0xE8E4E1
 call tab_w
 mov [rbp+_w],eax
 mov [rbp+_x],ecx
 inv SetBkMode,r12,1
 xor r13d,r13d
2: cmp r13d,[rip+tab_n]
 jae 7f
 mov eax,r13d
 imul eax,[rbp+_w]
 add eax,[rbp+_x]
 mov [rbp+_rc],eax
 SCALE ecx,3
 mov eax,[rbp+_rc]
 add eax,[rbp+_w]
 sub eax,ecx
 mov [rbp+_rc+8],eax
 SCALE ecx,4
 add ecx,[rip+tbh]
 mov [rbp+_rc+4],ecx
 mov eax,[rip+barh]
 mov [rbp+_rc+12],eax
 mov r14d,0xF4F2F0         # the open one is white and joins the page area
 bt dword ptr [rip+tab_sel],r13d # chosen with Shift / Ctrl: light blue
 jnc 21f
 mov r14d,0xF7E3CC
21: cmp r13d,[rip+tab_cur]
 jne 3f
 mov r14d,0xFFFFFF
 cmp dword ptr [rip+tab_out],0 # pulled away: it is leaving
 je 3f
 mov r14d,0xF7E3CC
3: inv fill,r12,_rc,r14
 cmp r13d,[rip+tab_cur]    # its name, with * for unsaved edits
 jne 4f
 lea rcx,[rip+filepath]
 call base_name
 mov rsi,rax
 call cur_modified
 setne bl
 jmp 5f
4: lea rax,[rip+tabs]
 mov r15,[rax+r13*8]
 lea rcx,[r15+TB_PATH]
 call base_name
 mov rsi,rax
 mov rbx,r15
 call tab_modified
 setne bl
5: inv lstrcpynW,+tab_buf,rsi,200
 test bl,bl
 jz 55f
 STR rcx,"● "
 call u8w
 mov rsi,rax
 inv lstrcpynW,+tab_tmp,+tab_buf,200
 inv lstrcpynW,+tab_buf,rsi,8
 inv lstrcatW,+tab_buf,+tab_tmp
55: SCALE eax,10
 add [rbp+_rc],eax
 SCALE eax,30
 sub [rbp+_rc+8],eax
 inv SelectObject,r12,[rip+font_ui]
 mov edx,0x6A625C
 cmp r13d,[rip+tab_cur]
 jne 6f
 mov edx,0x2A2420
6: inv SetTextColor,r12,rdx
 inv DrawTextW,r12,+tab_buf,~0,_rc,0x8824 # one line, centred, "..." at the end
 SCALE ecx,24              # the x
 mov eax,[rbp+_rc+8]
 mov [rbp+_rc],eax
 add eax,ecx
 mov [rbp+_rc+8],eax
 inv SetTextColor,r12,0x8A827C
 STR rcx,"✕"
 call u8w
 inv DrawTextW,r12,rax,~0,_rc,0x825
 inc r13d
 jmp 2b
7: mov eax,[rbp+_w]        # the "+"
 imul eax,[rip+tab_n]
 add eax,[rbp+_x]
 mov [rbp+_rc],eax
 SCALE ecx,34
 mov eax,[rbp+_rc]
 add eax,ecx
 mov [rbp+_rc+8],eax
 inv SelectObject,r12,[rip+font_ico]
 inv SetTextColor,r12,0x5A524C
 mov dword ptr [rbp+_g],0xE710
 inv DrawTextW,r12,_g,1,_rc,0x825
9: LEAVE_

# ---- another start of the program hands its files over -------------------------------------------
.set COPY_TAG,0x494E4B
.set COPY_TAG2,0x494E4D
# fwd_files: rcx = argv, edx = argc. When the viewer already runs from the same file, it
#            opens the files in tabs and this process ends
PROC fwd_files,48
 LOC _pid,0
 LOC _n,4
 LOC _cds,8
 mov rsi,rcx
 mov edi,edx
 cmp edi,2
 jb 9f
 mov rax,[rsi+8]
 cmp word ptr [rax],0x2F   # options are not files
 je 9f
 STR rcx,"INKPDF_NO_HANDOFF"  # a window of its own (tests)
 call u8w
 inv GetEnvironmentVariableW,rax,0,0
 test eax,eax
 jnz 9f
 xor ebx,ebx                # every viewer window: one started from this file?
4: STR rcx,"InkPdfViewer"
 call u8w
 inv FindWindowExW,0,rbx,rax,0
 test rax,rax
 jz 9f
 mov rbx,rax
 inv GetWindowThreadProcessId,rbx,_pid
 inv OpenProcess,0x1000,0,"dword ptr [rbp+_pid]"
 test rax,rax
 jz 4b
 mov r12,rax
 mov dword ptr [rbp+_n],1040
 inv QueryFullProcessImageNameW,r12,0,+tab_path,_n
 mov r13d,eax
 inv CloseHandle,r12
 test r13d,r13d
 jz 4b
 inv lstrcmpiW,+tab_path,+self_path
 test eax,eax
 jnz 4b
 mov r12d,1
2: mov rax,[rsi+r12*8]     # its full name: the window may have another current folder
 inv GetFullPathNameW,rax,1040,+tab_path,0
 lea rax,[rip+tab_path]
 mov qword ptr [rbp+_cds],COPY_TAG
 mov [rbp+_cds+16],rax
 inv lstrlenW,rax
 lea eax,[rax*2+2]
 mov [rbp+_cds+8],eax
 lea r9,[rbp+_cds]
 inv SendMessageW,rbx,0x4A,0,r9
 inc r12d
 cmp r12d,edi
 jb 2b
 inv IsIconic,rbx
 test eax,eax
 jz 3f
 inv ShowWindow,rbx,9
3: inv SetForegroundWindow,rbx
 inv ExitProcess,0
9: LEAVE_
PROC on_copydata           # rcx = COPYDATASTRUCT* -> eax = 1 when taken. The file opens
 mov rbx,rcx               #  once the sender has its answer
 xor eax,eax
 mov r13d,0x8011
 cmp qword ptr [rbx],COPY_TAG
 je 2f
 mov r13d,0x8012           # a tab with its state
 cmp qword ptr [rbx],COPY_TAG2
 jne 9f
2: mov esi,[rbx+8]
 cmp esi,4+2*2*1040
 ja 8f
 inv GetProcessHeap
 lea r8,[rsi+2]
 inv HeapAlloc,rax,8,r8
 test rax,rax
 jz 8f
 mov rdi,rax
 mov r12,rax
 mov rsi,[rbx+16]
 mov ecx,[rbx+8]
 rep movsb
 inv PostMessageW,[rip+hwnd],r13,0,r12
8: mov eax,1
9: LEAVE_
PROC on_handed             # rcx = path from on_copydata
 mov rbx,rcx
 inv tab_open,rbx
 inv GetProcessHeap
 inv HeapFree,rax,0,rbx
 LEAVE_
PROC on_handed2            # rcx = flags, file, name from on_copydata
 mov rbx,rcx
 lea rsi,[rbx+4]
 inv lstrlenW,rsi
 lea rdx,[rsi+rax*2+2]
 inv tab_adopt,rsi,rdx,"dword ptr [rbx]"
 inv GetProcessHeap
 inv HeapFree,rax,0,rbx
 LEAVE_
# tab_adopt: rcx = file, rdx = its name, r8d = flags -> a tab that came from elsewhere
PROC tab_adopt
 mov rsi,rcx
 mov rdi,rdx
 mov ebx,r8d
 inv tab_open,rsi
 test ebx,1
 jz 9f
 test eax,eax
 jz 9f                     # not opened: the copy stays in the temporary folder
 inv lstrcpynW,+filepath,rdi,1024 # a copy with unsaved edits: they stay unsaved
 mov dword ptr [rip+saved_i],-1
 shr ebx,1
 and ebx,1
 mov [rip+need_as],ebx
 call set_title
 call redraw
8: inv DeleteFileW,rsi
9: LEAVE_

# ---- dragging tabs, other windows -------------------------------------------------------------
PROC tab_move              # ecx = new place of the open tab
 mov dword ptr [rip+tab_sel],0
 mov eax,[rip+tab_cur]
 cmp ecx,eax
 je 9f
 lea rdx,[rip+tabs]
 mov r8,[rdx+rax*8]
 jb 3f
2: mov r9,[rdx+rax*8+8]    # to the right
 mov [rdx+rax*8],r9
 inc eax
 cmp eax,ecx
 jb 2b
 jmp 4f
3: mov r9,[rdx+rax*8-8]    # to the left
 mov [rdx+rax*8],r9
 dec eax
 cmp eax,ecx
 ja 3b
4: mov [rdx+rcx*8],r8
 mov [rip+tab_cur],ecx
 call redraw
9: LEAVE_
PROC tab_dmove,16          # ecx, edx = pointer while a tab is held
 LOC _r,0
 mov r12d,ecx
 mov r13d,edx
 cmp dword ptr [rip+tab_moved],0
 jne 2f
 SCALE esi,6               # a click until it really moves
 mov eax,r12d
 sub eax,[rip+tab_x0]
 mov ecx,eax
 neg ecx
 cmovns eax,ecx
 mov edx,r13d
 sub edx,[rip+tab_y0]
 mov ecx,edx
 neg ecx
 cmovns edx,ecx
 cmp eax,edx
 cmovl eax,edx
 cmp eax,esi
 jl 9f
 mov dword ptr [rip+tab_moved],1
2: mov [rip+tab_pt],r12d
 mov [rip+tab_pt+4],r13d
 cmp dword ptr [rip+tab_n],2 # a window with its one tab: it follows the pointer
 jae 21f
 cmp qword ptr [rip+pn_host],0
 jne 21f
 inv ClientToScreen,[rip+hwnd],+tab_pt
 inv IsZoomed,[rip+hwnd]
 test eax,eax
 jz 22f
 inv ShowWindow,[rip+hwnd],9 # from a full screen window: its normal size first
22: inv GetWindowRect,[rip+hwnd],_r
 mov esi,r12d
 sub esi,[rip+tab_x0]
 mov edi,r13d
 sub edi,[rip+tab_y0]
 mov eax,esi
 or eax,edi
 jz 23f
 add esi,[rbp+_r]
 add edi,[rbp+_r+4]
 inv SetWindowPos,[rip+hwnd],0,rsi,rdi,0,0,0x15 # NOSIZE NOZORDER NOACTIVATE
23: mov dword ptr [rip+tab_out],1
 inv dock_eval,"dword ptr [rip+tab_pt]","dword ptr [rip+tab_pt+4]"
 call dock_show
 inv LoadCursorW,0,32512
 inv SetCursor,rax
 LEAVE_
21: SCALE esi,48            # away from the strip?
 xor edi,edi
 mov eax,[rip+tbh]
 sub eax,esi
 cmp r13d,eax
 jl 3f
 mov eax,[rip+barh]
 add eax,esi
 cmp r13d,eax
 jg 3f
 mov eax,esi
 neg eax
 cmp r12d,eax
 jl 3f
 mov eax,[rip+clientw]
 add eax,esi
 cmp r12d,eax
 jg 3f
 jmp 4f
3: mov edi,1
4: cmp edi,[rip+tab_out]
 je 5f
 mov [rip+tab_out],edi
 call redraw
5: test edi,edi
 jz 51f
 inv ClientToScreen,[rip+hwnd],+tab_pt # away from the strip: where it would go, shown
 inv dock_eval,"dword ptr [rip+tab_pt]","dword ptr [rip+tab_pt+4]"
 call dock_show
 mov edx,32512
 cmp dword ptr [rip+dk_zone],DK_NONE
 jne 6f
 mov edx,32646             # a window of its own when let go here
 jmp 6f
51: call dock_hide
 mov edx,32512
6: inv LoadCursorW,0,rdx
 inv SetCursor,rax
 test edi,edi
 jnz 9f
 call tab_w                # along the strip: the place under the pointer
 mov ebx,eax
 mov eax,r12d
 sub eax,ecx
 jns 7f
 xor eax,eax
7: xor edx,edx
 div ebx
 mov ecx,[rip+tab_n]
 dec ecx
 cmp eax,ecx
 cmova eax,ecx
 inv tab_move,rax
9: LEAVE_
PROC tab_dup,24            # ecx, edx = where a held tab was let go
 LOC _pt,0
 mov [rbp+_pt],ecx
 mov [rbp+_pt+4],edx
 call dock_hide
 mov eax,[rip+tab_out]
 mov dword ptr [rip+tab_out],0
 test eax,eax
 jz 8f
 inv ClientToScreen,[rip+hwnd],_pt
 inv dock_eval,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]"
 mov dword ptr [rip+dk_zone],DK_NONE
 cmp eax,DK_STAY
 je 8f
 cmp eax,DK_NONE
 jne 3f
 cmp dword ptr [rip+tab_n],2 # nowhere: a window of its own
 jb 2f
 inv tab_newwin,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]"
 jmp 8f
2: cmp qword ptr [rip+pn_host],0 # the last tab: a pane floats there (a window is already there)
 je 8f
 call pn_float
 call tab_layout
 inv tab_place,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]"
 jmp 8f
3: cmp eax,DK_CENTER
 jne 5f
 mov rbx,[rip+dk_tgt]      # into that pane's tabs
 inv tab_send,rbx
 test eax,eax
 jz 8f
 inv GetAncestor,rbx,2
 mov rbx,rax
 call tab_gone
 inv SetForegroundWindow,rbx
 jmp 8f
5: inv GetAncestor,[rip+dk_host],2 # a new pane on that side
 mov rbx,rax
 inv pn_spawn_at,[rip+dk_host],"dword ptr [rip+dk_pos]",1
 inv SetForegroundWindow,rbx
8: call redraw
 LEAVE_
# same_viewer: rcx = window -> eax = 1 when it is a viewer window of this same program file
PROC same_viewer,16
 LOC _pid,0
 LOC _n,4
 mov rbx,rcx
 inv GetClassNameW,rbx,+tab_tmp,64
 STR rcx,"InkPdfViewer"
 call u8w
 inv lstrcmpiW,+tab_tmp,rax
 test eax,eax
 jnz 8f
 inv GetWindowThreadProcessId,rbx,_pid
 inv OpenProcess,0x1000,0,"dword ptr [rbp+_pid]"
 test rax,rax
 jz 8f
 mov r12,rax
 mov dword ptr [rbp+_n],1040
 inv QueryFullProcessImageNameW,r12,0,+tab_path,_n
 mov r13d,eax
 inv CloseHandle,r12
 test r13d,r13d
 jz 8f
 inv lstrcmpiW,+tab_path,+self_path
 test eax,eax
 jnz 8f
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# tab_payload: the open tab for another window -> tab_xfer = flags, file, name; eax = bytes,
#  0 on failure. Unsaved edits are written to a temporary file first
PROC tab_payload,48
 LOC _got,0
 LOC _q,8
 inv edit_end,1
 cmp dword ptr [rip+ov_on],0
 je 2f
 inv overview,~0
2: xor ebx,ebx             # flags
 call cur_modified
 jne 3f
 cmp dword ptr [rip+need_as],0
 jne 3f
 lea rdx,[rip+filepath]    # as it is on disk: the file itself
 inv lstrcpynW,+tab_xfer+4,rdx,1040
 jmp 6f
3: mov ebx,1
 cmp dword ptr [rip+need_as],0
 je 31f
 or ebx,2
31: inv GetTempPathW,1000,+tab_xfer+4
 test eax,eax
 jz 8f
 inv QueryPerformanceCounter,_q
 STR rcx,"inkpdf-%08X.pdf"
 call u8w
 mov rsi,rax
 inv lstrlenW,+tab_xfer+4
 lea rcx,[rip+tab_xfer+4]
 lea rcx,[rcx+rax*2]
 inv wsprintfW,rcx,rsi,"dword ptr [rbp+_q]"
 inv CreateFileW,+tab_xfer+4,0x40000000,0,0,2,0x80,0
 cmp rax,-1
 je 8f
 mov r12,rax
 xor r13d,r13d
4: mov r8,[rip+doclen]
 sub r8,r13
 jz 5f
 mov eax,0x10000000
 cmp r8,rax
 cmova r8,rax
 mov r14,r8
 mov rdx,[rip+docbuf]
 add rdx,r13
 inv WriteFile,r12,rdx,r8,_got,0
 test eax,eax
 jz 7f
 mov eax,[rbp+_got]
 cmp rax,r14
 jne 7f
 add r13,rax
 jmp 4b
5: inv CloseHandle,r12
6: mov [rip+tab_xfer],ebx
 inv lstrlenW,+tab_xfer+4
 lea rcx,[rip+tab_xfer+4]
 lea rsi,[rcx+rax*2+2]
 inv lstrcpynW,rsi,+filepath,1040
 inv lstrlenW,rsi
 lea rax,[rsi+rax*2+2]
 lea rcx,[rip+tab_xfer]
 sub rax,rcx
 mov [rip+tab_xn],eax
 LEAVE_
7: inv CloseHandle,r12
 inv DeleteFileW,+tab_xfer+4
8: xor eax,eax
 LEAVE_
tab_unpay:                 # the move failed: the temporary copy goes
 sub rsp,40
 test dword ptr [rip+tab_xfer],1
 jz 2f
 lea rcx,[rip+tab_xfer+4]
 call DeleteFileW
2: add rsp,40
 ret
# tab_send: rcx = viewer window -> eax = 1 when it took the open tab
PROC tab_send,32
 LOC _cds,0
 mov rbx,rcx
 call tab_payload
 test eax,eax
 jz 9f
 mov qword ptr [rbp+_cds],COPY_TAG2
 mov [rbp+_cds+8],eax
 lea rax,[rip+tab_xfer]
 mov [rbp+_cds+16],rax
 lea r9,[rbp+_cds]
 inv SendMessageW,rbx,0x4A,0,r9
 test eax,eax
 jnz 8f
 call tab_unpay
 xor eax,eax
 jmp 9f
8: mov eax,1
9: LEAVE_
# tab_spawn: ecx, edx, r8d, r9d = window rectangle on the screen -> eax = 1 when the open tab
#  went to a new start of the program there (and was closed here)
PROC tab_spawn,48
 LOC _rc,0
 mov [rbp+_rc],ecx
 mov [rbp+_rc+4],edx
 mov [rbp+_rc+8],r8d
 mov [rbp+_rc+12],r9d
 cmp dword ptr [rip+tab_n],2
 jb 8f
 call tab_payload
 test eax,eax
 jz 8f
 STR rcx,"/win %d %d %d %d %u "
 call u8w
 mov rsi,rax
 inv wsprintfW,+tab_args,rsi,"dword ptr [rbp+_rc]","dword ptr [rbp+_rc+4]","dword ptr [rbp+_rc+8]","dword ptr [rbp+_rc+12]","dword ptr [rip+tab_xfer]"
 inv lstrcatW,+tab_args,+dq_w   # "file" "name"
 inv lstrcatW,+tab_args,+tab_xfer+4
 inv lstrcatW,+tab_args,+dqsp_w
 lea rsi,[rip+tab_xfer+4]
 inv lstrlenW,rsi
 lea rsi,[rsi+rax*2+2]
 inv lstrcatW,+tab_args,rsi
 inv lstrcatW,+tab_args,+dq_w
 inv ShellExecuteW,[rip+hwnd],0,+self_path,+tab_args,0,1
 cmp rax,32
 jbe 7f
 mov dword ptr [rip+tab_noask],1
 inv tab_close,"dword ptr [rip+tab_cur]"
 mov eax,1
 LEAVE_
7: call tab_unpay
 STR rcx,"새 창을 열지 못했습니다."
 call message
8: xor eax,eax
 LEAVE_
# tab_newwin: ecx, edx = screen point: the open tab in a window of its own, its tab there
# tab_place: ecx, edx = screen point: this window goes there, the tab under the pointer as it was held
PROC tab_place,48
 LOC _w,0
 mov r12d,ecx
 mov r13d,edx
 inv GetAncestor,[rip+hwnd],2
 mov rbx,rax
 inv IsZoomed,rbx
 test eax,eax
 jz 2f
 inv ShowWindow,rbx,9      # SW_RESTORE
2: inv GetWindowRect,rbx,_w # where the strip is, from the window's corner
 mov dword ptr [rbp+_w+16],0
 mov dword ptr [rbp+_w+20],0
 inv ClientToScreen,rbx,_w+16
 mov eax,[rbp+_w+16]
 sub eax,[rbp+_w]
 sub r12d,eax
 mov eax,[rbp+_w+20]
 sub eax,[rbp+_w+4]
 sub r13d,eax
 SCALE eax,120
 sub r12d,eax
 SCALE eax,12
 sub r13d,eax
 sub r13d,[rip+tbh]
 inv SetWindowPos,rbx,0,r12,r13,0,0,0x15 # NOSIZE NOZORDER NOACTIVATE
 inv SetForegroundWindow,rbx
 LEAVE_
PROC tab_newwin,32
 LOC _w,0
 mov r12d,ecx
 mov r13d,edx
 inv GetAncestor,[rip+hwnd],2 # the whole window, also from a pane
 mov rbx,rax
 inv GetWindowRect,rbx,_w
 mov r14d,[rbp+_w+8]
 sub r14d,[rbp+_w]
 mov r15d,[rbp+_w+12]
 sub r15d,[rbp+_w+4]
 inv IsZoomed,rbx
 test eax,eax
 jz 2f
 imul r14d,r14d,3          # from a full screen window: a smaller one
 shr r14d,2
 imul r15d,r15d,3
 shr r15d,2
2: SCALE eax,120
 sub r12d,eax
 SCALE eax,12
 sub r13d,eax
 sub r13d,[rip+tbh]
 inv tab_spawn,r12,r13,r14,r15
 LEAVE_
PROC tab_detach            # the open tab in a new window, a little lower and to the right
 cmp dword ptr [rip+tab_n],2
 jae 2f
 STR rcx,"새 창으로 옮기려면 탭이 두 개 이상 열려 있어야 합니다."
 call message
 LEAVE_
2: inv GetWindowRect,[rip+hwnd],+tab_tmp
 lea rbx,[rip+tab_tmp]
 SCALE esi,140
 add esi,[rbx]
 SCALE edi,120
 add edi,[rbx+4]
 inv tab_newwin,rsi,rdi
 LEAVE_
# win_args: rcx = argv, edx = argc. "/win x y w h flags file name": started for a tab moved out
PROC win_args
 mov rsi,rcx
 cmp edx,9
 jb 9f
 STR rcx,"/win"
 call u8w
 inv lstrcmpiW,[rsi+8],rax
 test eax,eax
 jnz 9f
 lea rbx,[rip+win_rc]
 xor edi,edi
2: mov rcx,[rsi+rdi*8+16]
 call wtoi
 mov [rbx+rdi*4],eax
 inc edi
 cmp edi,5                 # four numbers, then the flags
 jb 2b
 mov rax,[rsi+56]
 mov [rip+win_file],rax
 mov rax,[rsi+64]
 mov [rip+win_name],rax
 mov dword ptr [rip+win_on],1
9: LEAVE_
wtoi:                      # rcx = UTF-16 decimal, maybe with "-" -> eax
 xor eax,eax
 xor r8d,r8d
 cmp word ptr [rcx],0x2D
 jne 2f
 inc r8d
 add rcx,2
2: movzx edx,word ptr [rcx]
 sub edx,0x30
 cmp edx,9
 ja 3f
 imul eax,eax,10
 add eax,edx
 add rcx,2
 jmp 2b
3: test r8d,r8d
 jz 4f
 neg eax
4: ret
# tab_lock: rcx = argv, edx = argc. With files to open, one start at a time looks for a window
PROC tab_lock
 cmp edx,2
 jb 9f
 mov rax,[rcx+8]
 cmp word ptr [rax],0x2F
 je 9f
 STR rcx,"Local\\InkPdfOpen"
 call u8w
 inv CreateMutexW,0,0,rax
 mov [rip+tab_mx],rax
 test rax,rax
 jz 9f
 inv WaitForSingleObject,rax,10000
9: LEAVE_
PROC tab_unlock            # the window is there: the next start may hand its files to it
 mov rcx,[rip+tab_mx]
 test rcx,rcx
 jz 9f
 mov qword ptr [rip+tab_mx],0
 mov rbx,rcx
 call ReleaseMutex
 inv CloseHandle,rbx
9: LEAVE_
# tab_menu: ecx, edx = pointer let go with the right button in the strip
PROC tab_menu,24
 LOC _pt,0
 mov [rbp+_pt],ecx
 mov [rbp+_pt+4],edx
 inv tab_hit,rcx,rdx
 test eax,eax
 js 9f
 mov ebx,eax
 call tab_chosen           # outside the chosen ones: just this one
 bt eax,ebx
 jc 2f
 mov dword ptr [rip+tab_sel],0
2: btr dword ptr [rip+tab_sel],ebx # it opens, the rest stay chosen
 mov eax,[rip+tab_cur]
 cmp eax,ebx
 je 3f
 bts dword ptr [rip+tab_sel],eax
3: inv tab_switch,rbx
 inv CreatePopupMenu
 test rax,rax
 jz 9f
 mov rbx,rax
 STR rcx,"새 창으로 분리(&W)\tCtrl+Shift+N"
 call u8w
 inv AppendMenuW,rbx,0,39,rax
 inv AppendMenuW,rbx,0x800,0,0
 call pn_menu
 inv AppendMenuW,rbx,0x800,0,0
 call tab_chosen
 cmp ecx,2
 jb 4f
 mov esi,ecx
 STR rcx,"선택한 탭 %u개 닫기(&C)\tCtrl+W"
 call u8w
 inv wsprintfW,+tab_tmp,rax,rsi
 inv AppendMenuW,rbx,0,36,+tab_tmp
 jmp 5f
4: STR rcx,"탭 닫기(&C)\tCtrl+W"
 call u8w
 inv AppendMenuW,rbx,0,36,rax
5: STR rcx,"다른 탭 모두 닫기(&O)"
 call u8w
 mov edx,1                 # MF_GRAYED with one tab
 cmp dword ptr [rip+tab_n],2
 jb 6f
 xor edx,edx
6: inv AppendMenuW,rbx,rdx,72,rax
 inv ClientToScreen,[rip+hwnd],_pt
 inv TrackPopupMenu,rbx,0x102,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",0,[rip+hwnd],0
 mov esi,eax
 inv DestroyMenu,rbx
 test esi,esi
 jz 9f
 inv command,rsi
9: LEAVE_
