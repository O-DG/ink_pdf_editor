# ============================================================================
#  tabs.s - several documents in one window. Each tab owns a document buffer
#  reservation of its own, so switching only swaps pointers and the undo history;
#  the parser and the renderer then load the other buffer like a freshly opened file.
#  The strip of tabs sits under the toolbar and only shows with two tabs or more.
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
 cmp dword ptr [rip+mg_on],0
 jne 8f
 mov r14d,[rip+tab_cur]    # afterwards: back to the tab that was open
 inv tab_switch,rbx        # show the one that is closed
 inv edit_end,1
 call confirm_discard
 test eax,eax
 jz 9f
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
 mov eax,1
 LEAVE_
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
 cmp dword ptr [rip+tab_n],2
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
PROC tab_down              # ecx, edx = pointer pressed in the strip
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
3: inv tab_switch,rax
9: LEAVE_
PROC tab_draw,64           # rcx = dc
 LOC _rc,0
 LOC _w,16
 LOC _x,20
 LOC _g,24
 mov r12,rcx
 cmp dword ptr [rip+tab_n],2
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
 cmp r13d,[rip+tab_cur]
 jne 3f
 mov r14d,0xFFFFFF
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
2: mov rax,[rsi+r12*8]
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
 cmp qword ptr [rbx],COPY_TAG
 jne 9f
 mov esi,[rbx+8]
 cmp esi,2080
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
 inv PostMessageW,[rip+hwnd],0x8011,0,r12
8: mov eax,1
9: LEAVE_
PROC on_handed             # rcx = path from on_copydata
 mov rbx,rcx
 inv tab_open,rbx
 inv GetProcessHeap
 inv HeapFree,rax,0,rbx
 LEAVE_
