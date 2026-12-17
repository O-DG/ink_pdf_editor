# ============================================================================
#  update.s - updates from the GitHub releases of the project
#
#  update.txt of the latest release holds "version sha256"; InkPdfSetup.exe of the same
#  release is this very program. It is downloaded over HTTPS, checked against the
#  SHA-256 and takes the place of the running file. Network access happens on a thread.
# ============================================================================
.section .rdata,"dr"
upd_host: .asciz "github.com"
upd_txt: .asciz "/O-DG/ink_pdf_viewer/releases/latest/download/update.txt"
upd_exe: .asciz "/O-DG/ink_pdf_viewer/releases/latest/download/InkPdfSetup.exe"
s_quoted: .asciz "\"%s\""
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
 inv VirtualAlloc,0,MAXDL,0x3000,4
 mov r13,rax
 test rax,rax
 jz 9f
2: mov r8d,MAXDL-64
 sub r8d,r14d
 jz 9f                     # far too big for this program
 lea rdx,[r13+r14]
 mov dword ptr [rbp+_n],0
 inv WinHttpReadData,[rbp+_req],rdx,r8,_n
 test eax,eax
 jz 9f
 mov eax,[rbp+_n]
 add r14d,eax
 test eax,eax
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
 cmp eax,U_NEW
 jne 9f
 inv http_get,+upd_exe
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
 call is_installed
 test eax,eax
 jz 9f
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
 STR rdx,"LastCheck"
 inv reg_setd,+k_app,rdx,rbx
 lea rcx,[rip+upd_check]
 xor edx,edx
 call upd_thread
9: LEAVE_
PROC upd_command           # toolbar button
 cmp dword ptr [rip+upd_busy],0
 jne 9f
 cmp dword ptr [rip+upd_new],0
 jne 2f
 lea rcx,[rip+upd_check]
 mov edx,1
 call upd_thread
 call redraw
 LEAVE_
2: call upd_offer
9: LEAVE_
PROC upd_offer             # a new version is known: install it?
 inv u8w,+upd_ver
 mov rbx,rax
 inv u8w,+curver
 mov rsi,rax
 STR rcx,"새 버전 %s이(가) 있습니다. (현재 %s)\n\n지금 업데이트할까요?"
 call u8w
 mov rdx,rax
 inv wsprintfW,+regbuf,rdx,rbx,rsi
 inv u8w,+appname
 mov r8,rax
 inv MessageBoxW,[rip+hwnd],+regbuf,r8,0x24
 cmp eax,6
 jne 9f
 lea rcx,[rip+upd_fetch]
 xor edx,edx
 call upd_thread
 call redraw
9: LEAVE_
PROC upd_result            # ecx = U_*, edx = 1 when the user is waiting for it
 mov ebx,ecx
 mov esi,edx
 mov dword ptr [rip+upd_busy],0
 call redraw
 cmp ebx,U_NEW
 jne 2f
 mov dword ptr [rip+upd_new],1
 test esi,esi              # found by the daily check: the button lights up
 jz 9f
 call upd_offer
 jmp 9f
2: test esi,esi
 jz 9f
 cmp ebx,U_READY
 je 4f
 mov esi,0x40
 STR rcx,"최신 버전을 사용하고 있습니다."
 cmp ebx,U_NONE
 je 3f
 mov esi,0x30
 STR rcx,"업데이트를 확인하거나 받지 못했습니다. 인터넷 연결을 확인하고 나중에 다시 시도하세요."
3: call ask
 jmp 9f
4: inv swap_in,+upd_path,0
 test eax,eax
 jnz 5f
 inv DeleteFileW,+upd_path
 mov esi,0x30
 STR rcx,"프로그램 파일을 바꾸지 못했습니다. 다른 INK PDF 창을 닫고 다시 시도하세요."
 call ask
 jmp 9f
5: mov dword ptr [rip+upd_new],0
 call is_installed
 test eax,eax
 jz 6f
 inv u8w,+upd_ver
 mov r8,rax
 STR rdx,"DisplayVersion"
 inv reg_set,+k_uninst,rdx,r8
6: mov esi,0x24
 STR rcx,"업데이트했습니다. 지금 다시 시작할까요?"
 call ask
 cmp eax,6
 jne 9f
 inv edit_end,1
 call confirm_discard
 test eax,eax
 jz 9f
 mov word ptr [rip+regbuf],0
 cmp dword ptr [rip+npages],0
 je 7f
 inv u8w,+s_quoted
 mov rdx,rax
 inv wsprintfW,+regbuf,rdx,+filepath
7: inv ShellExecuteW,0,0,+self_path,+regbuf,0,1
 inv DestroyWindow,[rip+hwnd]
9: LEAVE_
