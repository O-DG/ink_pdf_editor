# ============================================================================
#  update.s - updates from the GitHub releases of the project
#
#  update.txt of the latest release holds "version sha256"; InkPdfSetup.exe of the same
#  release is this very program. It is downloaded over HTTPS, checked against the
#  SHA-256 and takes the place of the running file. Network access happens on a thread.
# ============================================================================
.set UPD_ARGMAX,32000
.section .rdata,"dr"
upd_host: .asciz "github.com"
upd_txt: .asciz "/O-DG/ink_pdf_editor/releases/latest/download/update.txt"
upd_exe: .asciz "/O-DG/ink_pdf_editor/releases/latest/download/InkPdfSetup.exe"
s_quoted: .asciz "\"%s\" "
upd_one: .asciz "1"
.text

PROC u8to                  # rcx = UTF-8, rdx = buffer of 512 characters (any thread)
 mov rbx,rcx
 mov rsi,rdx
 inv MultiByteToWideChar,65001,0,rbx,~0,rsi,512
 LEAVE_
PROC http_get,0x440        # rcx = path on [upd_host] -> rax = data (free with VirtualFree) or 0, rdx = size
 LOC _w,0
 LOC _ses,0x400
 LOC _con,0x408
 LOC _req,0x410
 LOC _n,0x418
 LOC _st,0x420
 LOC _len,0x428
 mov r12,rcx
 xor eax,eax
 mov [rbp+_ses],rax
 mov [rbp+_con],rax
 mov [rbp+_req],rax
 mov [rbp+_st],rax
 xor r13d,r13d             # buffer
 xor r14d,r14d             # bytes
 xor r15d,r15d             # success
 STR rcx,"INK-PDF"
 lea rdx,[rbp+_w]
 call u8to
 inv WinHttpOpen,_w,4,0,0,0
 mov [rbp+_ses],rax
 test rax,rax
 jz 9f
 inv WinHttpSetTimeouts,rax,8000,8000,8000,15000
 inv u8to,+upd_host,_w
 inv WinHttpConnect,[rbp+_ses],_w,UPD_PORT,0
 mov [rbp+_con],rax
 test rax,rax
 jz 9f
 inv u8to,r12,_w
 inv WinHttpOpenRequest,[rbp+_con],0,_w,0,0,0,UPD_FLAGS
 mov [rbp+_req],rax
 test rax,rax
 jz 9f
 inv WinHttpSendRequest,rax,0,0,0,0,0,0
 test eax,eax
 jz 9f
 inv WinHttpReceiveResponse,[rbp+_req],0
 test eax,eax
 jz 9f
 mov dword ptr [rbp+_n],4
 inv WinHttpQueryHeaders,[rbp+_req],0x20000013,0,_st,_n,0 # status as a number
 cmp dword ptr [rbp+_st],200
 jne 9f
 cmp dword ptr [rip+upd_prog],0 # the program: how long it is, for the bar
 je 1f
 mov dword ptr [rbp+_n],4
 mov dword ptr [rbp+_len],0
 inv WinHttpQueryHeaders,[rbp+_req],0x20000005,0,_len,_n,0
 test eax,eax
 jz 1f
 mov eax,[rbp+_len]
 mov [rip+upd_total],eax
1: inv VirtualAlloc,0,MAXDL,0x3000,4
 mov r13,rax
 test rax,rax
 jz 9f
2: mov r8d,MAXDL-64
 sub r8d,r14d
 jz 9f                     # far too big for this program
 cmp dword ptr [rip+upd_cancel],0
 jne 9f
 mov eax,8192              # in pieces: the bar follows
 cmp r8d,eax
 cmova r8d,eax
 lea rdx,[r13+r14]
 mov dword ptr [rbp+_n],0
 inv WinHttpReadData,[rbp+_req],rdx,r8,_n
 test eax,eax
 jz 9f
 mov eax,[rbp+_n]
 add r14d,eax
 cmp dword ptr [rip+upd_prog],0
 je 21f
 mov [rip+upd_got],r14d
21: test eax,eax
 jnz 2b
 mov r15d,1
9:
 .irp h,_req,_con,_ses
 mov rcx,[rbp+\h]
 test rcx,rcx
 jz 3f
 call WinHttpCloseHandle
3:
 .endr
 test r15d,r15d
 jnz 4f
 test r13,r13
 jz 4f
 inv VirtualFree,r13,0,0x8000
 xor r13d,r13d
4: mov rax,r13
 mov rdx,r14
 LEAVE_
getver:                    # rsi -> "a.b.c" -> eax = a << 20 | b << 10 | c, rsi behind
 xor eax,eax
 mov r8d,3
2: xor ecx,ecx
3: movzx edx,byte ptr [rsi]
 sub edx,'0'
 cmp edx,9
 ja 4f
 inc rsi
 lea ecx,[rcx+rcx*4]
 lea ecx,[rdx+rcx*2]
 and ecx,1023
 jmp 3b
4: shl eax,10
 or eax,ecx
 dec r8d
 jz 5f
 cmp byte ptr [rsi],'.'
 jne 2b
 inc rsi
 jmp 2b
5: ret
PROC upd_info              # ask for the newest version -> eax = U_NONE/NEW/FAIL; upd_ver, upd_sha
 inv http_get,+upd_txt
 test rax,rax
 jz 8f
 mov rbx,rax
 mov r15,rdx
 mov edi,U_FAIL
 cmp r15,70
 jb 7f
 mov rsi,rbx
 lea rdx,[rip+upd_ver]     # keep the text for the messages
 xor ecx,ecx
2: mov al,[rsi+rcx]
 cmp al,' '
 jbe 3f
 mov [rdx+rcx],al
 inc ecx
 cmp ecx,15
 jb 2b
3: mov byte ptr [rdx+rcx],0
 call getver
 mov r12d,eax
 cmp byte ptr [rsi],' '
 jne 7f
 inc rsi
 lea rcx,[rbx+r15]
 sub rcx,rsi
 cmp rcx,64
 jb 7f
 lea rdx,[rip+upd_sha]
 mov r13d,32
4: mov al,[rsi]
 call hexval
 test eax,eax
 js 7f
 mov r8d,eax
 mov al,[rsi+1]
 call hexval
 test eax,eax
 js 7f
 shl r8d,4
 or eax,r8d
 mov [rdx],al
 inc rdx
 add rsi,2
 dec r13d
 jnz 4b
 lea rsi,[rip+curver]
 call getver
 xor edi,edi               # U_NONE
 cmp r12d,eax
 jbe 7f
 mov edi,U_NEW
7: inv VirtualFree,rbx,0,0x8000
 mov eax,edi
 LEAVE_
8: mov eax,U_FAIL
 LEAVE_
PROC upd_check             # thread: parameter 1 = the user asked
 mov rsi,rcx
 call upd_info
 mov edi,eax
 inv PostMessageW,[rip+hwnd],WM_UPDATE,rdi,rsi
 xor eax,eax
 LEAVE_
PROC upd_fetch,48          # thread: download, verify, store beside the program
 LOC _sha,0
 LOC _n,32
 mov edi,U_FAIL
 call upd_info             # version and checksum that belong together
 mov edi,eax               # none (taken back meanwhile), or failed
 cmp eax,U_NEW
 jne 9f
 mov edi,U_FAIL
 mov dword ptr [rip+upd_prog],1
 inv http_get,+upd_exe
 mov dword ptr [rip+upd_prog],0
 test rax,rax
 jz 9f
 mov rbx,rax
 mov r12,rdx
 inv BCryptHash,0x41,0,0,rbx,r12,_sha,32 # 0x41 = SHA-256 pseudo handle
 test eax,eax
 js 8f
 movups xmm0,[rbp+_sha]
 movups xmm1,[rip+upd_sha]
 pcmpeqb xmm0,xmm1
 movups xmm2,[rbp+_sha+16]
 movups xmm1,[rip+upd_sha+16]
 pcmpeqb xmm2,xmm1
 pand xmm0,xmm2
 pmovmskb eax,xmm0
 cmp eax,0xFFFF
 jne 8f
 inv CreateFileW,+upd_path,0x40000000,0,0,2,0x80,0
 mov r13,rax
 cmp rax,-1
 je 8f
 mov dword ptr [rbp+_n],0
 inv WriteFile,r13,rbx,r12,_n,0
 mov esi,eax
 inv CloseHandle,r13
 test esi,esi
 jz 7f
 cmp [rbp+_n],r12d
 jne 7f
 mov edi,U_READY
 jmp 8f
7: inv DeleteFileW,+upd_path
8: inv VirtualFree,rbx,0,0x8000
9: inv PostMessageW,[rip+hwnd],WM_UPDATE,rdi,1
 xor eax,eax
 LEAVE_
PROC upd_thread            # rcx = thread function, rdx = parameter
 mov rbx,rcx
 mov rsi,rdx
 cmp dword ptr [rip+upd_busy],0
 jne 9f
 mov dword ptr [rip+upd_busy],1
 inv CreateThread,0,0,rbx,rsi,0,0
 test rax,rax
 jz 8f
 inv CloseHandle,rax
 LEAVE_
8: mov dword ptr [rip+upd_busy],0
9: LEAVE_
PROC is_installed          # eax = 1 when this is the installed copy, not a portable one
 STR rdx,"InstallPath"
 inv reg_get,+k_app,rdx,+regbuf
 inv lstrcmpiW,+regbuf,+self_path
 test eax,eax
 sete al
 movzx eax,al
 LEAVE_
PROC upd_startup,16        # normal start: tidy up, check once a day if the user wants it
 LOC _t,0
 inv lstrcpynW,+inst_exe,+self_path,1000 # from here on: the file to be updated
 inv lstrcpynW,+upd_path,+self_path,1000
 STR rcx,".old"
 call u8w
 inv lstrcatW,+upd_path,rax
 inv DeleteFileW,+upd_path
 inv lstrcpynW,+upd_path,+self_path,1000
 STR rcx,".new"
 call u8w
 inv lstrcatW,+upd_path,rax
 cmp qword ptr [rip+pn_arghost],0 # a pane: its window looks after this
 jne 9f
 call is_installed
 test eax,eax
 jz 9f
 call reg_fresh
 STR rdx,"opt_auto"
 inv reg_getd,+k_app,rdx,0
 test eax,eax
 jz 9f
 inv GetSystemTimeAsFileTime,_t
 mov rax,[rbp+_t]
 xor edx,edx
 mov rcx,864000000000      # days
 div rcx
 mov ebx,eax
 STR rdx,"LastCheck"
 inv reg_getd,+k_app,rdx,0
 cmp eax,ebx
 je 9f
 mov [rip+upd_day],ebx     # noted when there is an answer
 lea rcx,[rip+upd_check]
 xor edx,edx
 call upd_thread
9: LEAVE_
PROC upd_command           # toolbar button
 cmp dword ptr [rip+upd_done],0 # replaced already: it only has to start again
 jne 3f
 cmp dword ptr [rip+upd_busy],0
 jne 4f
 cmp dword ptr [rip+upd_new],0
 jne 2f
 call upd_ask
 LEAVE_
2: inv uc_show,UC_NEW
 LEAVE_
3: cmp dword ptr [rip+uc_state],UC_LOAD # the bar is just filling up
 je 9f
 inv uc_show,UC_DONE
 LEAVE_
4: cmp dword ptr [rip+uc_state],UC_NONE # a check under way, not shown so far
 jne 9f
 cmp dword ptr [rip+upd_cancel],0
 jne 9f
 inv uc_show,UC_CHECK
9: LEAVE_
PROC upd_ask               # is there a new version? the card says so
 inv uc_show,UC_CHECK
 lea rcx,[rip+upd_check]
 mov edx,1
 call upd_thread
 call redraw
 LEAVE_
PROC upd_start             # download it, with the card showing how far
 cmp dword ptr [rip+upd_busy],0
 jne 9f
 mov dword ptr [rip+upd_got],0
 mov dword ptr [rip+upd_total],0
 inv uc_show,UC_LOAD
 lea rcx,[rip+upd_fetch]
 xor edx,edx
 call upd_thread
 call redraw
9: LEAVE_
PROC upd_result            # ecx = U_*: what a thread came back with
 mov ebx,ecx
 mov dword ptr [rip+upd_busy],0
 call redraw
 cmp dword ptr [rip+upd_cancel],0
 je 1f
 mov dword ptr [rip+upd_cancel],0 # given up
 cmp ebx,U_READY
 jne 9f
 inv DeleteFileW,+upd_path
 jmp 9f
1: mov r12d,[rip+uc_state]
 xor eax,eax
 cmp r12d,UC_RATE          # that card does not wait for this
 cmove r12d,eax
 cmp ebx,U_FAIL
 je 11f
 cmp dword ptr [rip+upd_day],0 # the daily check had its answer
 je 11f
 STR rdx,"LastCheck"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+upd_day]"
 mov dword ptr [rip+upd_day],0
11: cmp ebx,U_NEW
 jne 2f
 mov dword ptr [rip+upd_new],1 # the button lights up, the card tells
 inv uc_show,UC_NEW
 jmp 9f
2: cmp ebx,U_READY
 je 4f
 mov ecx,UC_LATEST
 cmp ebx,U_NONE
 jne 21f
 mov dword ptr [rip+upd_new],0
 jmp 22f
21: mov ecx,UC_NOCHECK
 cmp r12d,UC_LOAD
 jne 22f
 mov ecx,UC_NOLOAD
22: test r12d,r12d            # nobody is waiting for it
 jz 9f
 call uc_show
 jmp 9f
4: inv swap_in,+upd_path,0
 test eax,eax
 jnz 5f
 inv DeleteFileW,+upd_path
 inv uc_show,UC_NOSWAP
 jmp 9f
5: mov dword ptr [rip+upd_new],0
 mov dword ptr [rip+upd_done],1 # the bar fills up, then the card asks (uc_tick)
 call is_installed
 test eax,eax
 jz 9f
 inv u8w,+upd_ver
 mov r8,rax
 STR rdx,"DisplayVersion"
 inv reg_set,+k_uninst,rdx,r8
9: LEAVE_
PROC upd_restart           # the new program with these documents in place of this one
 mov r13d,[rip+tab_cur]
 call tab_quit             # as when the window is closed: every tab, every pane may ask
 test eax,eax
 jz 9f
 call pn_close
 test eax,eax
 jz 9f
 mov word ptr [rip+upd_args],0
 cmp dword ptr [rip+npages],0
 je 7f
 call tab_stash
 xor r12d,r12d
2: cmp r12d,r13d            # the open one last: the last one opened shows
 je 3f
 inv upd_arg,r12
3: inc r12d
 cmp r12d,[rip+tab_n]
 jb 2b
 inv upd_arg,r13
7: STR rcx,"INKPDF_NO_HANDOFF" # it must not hand the documents to this window
 call u8w
 mov rbx,rax
 inv u8w,+upd_one
 inv SetEnvironmentVariableW,rbx,rax
 inv ShellExecuteW,0,0,+self_path,+upd_args,0,1
 inv DestroyWindow,[rip+hwnd]
9: LEAVE_
PROC upd_arg               # ecx = tab: its file, quoted, behind upd_args
 lea rax,[rip+tabs]
 mov rbx,[rax+rcx*8]
 test rbx,rbx
 jz 9f
 cmp dword ptr [rbx+TB_NEEDAS],0 # never saved: there is no file
 jne 9f
 inv lstrlenW,+upd_args
 cmp eax,UPD_ARGMAX-1050
 ja 9f
 lea rdi,[rip+upd_args]
 lea rdi,[rdi+rax*2]
 inv u8w,+s_quoted
 lea r8,[rbx+TB_PATH]
 inv wsprintfW,rdi,rax,r8  # (it stops at 1024 characters)
9: LEAVE_
.bss
 .p2align 3
upd_args: .skip UPD_ARGMAX*2
.text
# setup_latest: the installer asks for the newest version first; when there is one, that one is
#  downloaded (checked as for an update), put in the temporary folder and started in place of this
#  one -> eax = 1 when it was handed over. Without a connection, or with anything amiss, this
#  installer goes on by itself. The one it starts is not asked again (it is named -new).
PROC setup_latest,1200
 LOC _sha,0
 LOC _n,32
 LOC _tmp,48
 xor eax,eax
 STR rcx,"InkPdfSetup-new.exe"
 call u8w
 mov rsi,rax
 lea rcx,[rip+self_path]
 call base_name
 inv lstrcmpiW,rax,rsi
 test eax,eax
 jz 8f                     # this is the newest one itself
 mov dword ptr [rip+upd_prog],0
 call upd_info
 cmp eax,U_NEW
 jne 8f
 inv http_get,+upd_exe
 test rax,rax
 jz 8f
 mov rbx,rax
 mov r12,rdx
 inv BCryptHash,0x41,0,0,rbx,r12,_sha,32
 test eax,eax
 js 7f
 movups xmm0,[rbp+_sha]
 movups xmm1,[rip+upd_sha]
 pcmpeqb xmm0,xmm1
 movups xmm2,[rbp+_sha+16]
 movups xmm1,[rip+upd_sha+16]
 pcmpeqb xmm2,xmm1
 pand xmm0,xmm2
 pmovmskb eax,xmm0
 cmp eax,0xFFFF
 jne 7f
 inv GetTempPathW,500,_tmp
 STR rcx,"InkPdfSetup-new.exe"
 call u8w
 inv lstrcatW,_tmp,rax
 inv CreateFileW,_tmp,0x40000000,0,0,2,0x80,0
 mov r13,rax
 cmp rax,-1
 je 7f
 mov dword ptr [rbp+_n],0
 inv WriteFile,r13,rbx,r12,_n,0
 mov esi,eax
 inv CloseHandle,r13
 test esi,esi
 jz 6f
 cmp [rbp+_n],r12d
 jne 6f
 inv VirtualFree,rbx,0,0x8000
 inv ShellExecuteW,0,0,_tmp,0,0,1
 xor ecx,ecx
 cmp rax,32
 seta cl
 mov eax,ecx
 LEAVE_
6: inv DeleteFileW,_tmp
7: inv VirtualFree,rbx,0,0x8000
8: xor eax,eax
 LEAVE_
