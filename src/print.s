# ============================================================================
#  print.s - printing (Ctrl+P), and the small window long work shows itself in
#  Every page is drawn by the renderer at up to 300 dots an inch and put on the paper as a
#  picture: at its own size, made smaller when the printer cannot reach that far, in the middle,
#  and turned when page and paper lie differently.
# ============================================================================
.section .rdata,"dr"
 .p2align 2
dlg_job:
 .long 0x90C808C0,0
 .short 2,0,0,190,56
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 ITEM 201,0x82,1,8,12,174,12              # what is being done, in the middle
 ITEM 2,0x80,0x10000,70,32,50,15
.data
 .p2align 3
 .globl jb_wnd,pr_done
jb_wnd: .quad 0
jb_root: .quad 0
jb_stop: .long 0
pr_all: .long 0            # pages this print has, with every copy
pr_done: .long 0           # pages of the last print (the tests look at it)
.bss
 .p2align 3
pr_rng: .skip 32*8         # ranges of pages: from, to (counted from 1)
pr_path: .skip 2080
.text
# ---- long work ------------------------------------------------------------------------------
PROC jb_proc
 cmp edx,0x111
 jne 8f
 movzx eax,r8w
 cmp eax,2
 jne 8f
 mov dword ptr [rip+jb_stop],1
 mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
# jb_begin: rcx = what is done (UTF-8): the window opens, the viewer takes no input meanwhile
PROC jb_begin
 mov rsi,rcx
 mov dword ptr [rip+jb_stop],0
 inv GetAncestor,[rip+hwnd],2
 mov [rip+jb_root],rax
 inv CreateDialogIndirectParamW,[rip+hinst],+dlg_job,rax,+jb_proc,0
 mov [rip+jb_wnd],rax
 mov rbx,rax
 inv u8w,rsi
 inv SetWindowTextW,rbx,rax
 STR rcx,"취소"
 call u8w
 inv SetDlgItemTextW,rbx,2,rax
 inv EnableWindow,[rip+jb_root],0
 LEAVE_
# jb_step: rcx = UTF-8 format, edx, r8d = its numbers -> eax = 0 when the user gave up
PROC jb_step,48
 LOC _msg,0
 mov esi,edx
 mov edi,r8d
 call u8w
 inv wsprintfW,+statbuf,rax,rsi,rdi
 inv SetDlgItemTextW,[rip+jb_wnd],201,+statbuf
2: inv PeekMessageW,_msg,[rip+jb_wnd],0,0,1
 test eax,eax
 jz 3f
 inv IsDialogMessageW,[rip+jb_wnd],_msg
 test eax,eax
 jnz 2b
 inv TranslateMessage,_msg
 inv DispatchMessageW,_msg
 jmp 2b
3: mov eax,1
 sub eax,[rip+jb_stop]
 LEAVE_
PROC jb_end
 inv EnableWindow,[rip+jb_root],1
 mov rcx,[rip+jb_wnd]
 mov qword ptr [rip+jb_wnd],0
 call DestroyWindow
 inv SetForegroundWindow,[rip+jb_root]
 inv SetFocus,[rip+hwnd]
 call set_cursor
 LEAVE_

# ---- printing -------------------------------------------------------------------------------
# pr_turn: the picture in shot_px a quarter to the right. eax = 1
PROC pr_turn
 mov esi,[rip+shot_w]
 mov edi,[rip+shot_h]
 mov eax,esi
 imul eax,edi
 shl rax,2
 inv VirtualAlloc,0,rax,0x3000,4
 test rax,rax
 jz 9f
 mov rbx,rax
 mov r8,[rip+shot_px]
 xor r9d,r9d               # row y -> column h-1-y
2: mov r10d,edi
 dec r10d
 sub r10d,r9d
 lea r10,[rbx+r10*4]
 mov ecx,esi
3: mov eax,[r8]
 mov [r10],eax
 add r8,4
 lea r10,[r10+rdi*4]
 dec ecx
 jnz 3b
 inc r9d
 cmp r9d,edi
 jb 2b
 call shot_drop
 mov [rip+shot_px],rbx
 mov [rip+shot_w],edi
 mov [rip+shot_h],esi
 mov eax,1
9: LEAVE_
# pr_page: rcx = printer dc, edx = page -> eax = 1
PROC pr_page
 mov r12,rcx
 mov ebx,edx
 mov eax,[rip+pr_cap+24]
 mov ecx,300
 cmp eax,ecx
 cmova eax,ecx
 mov [rip+shot_dpi],eax
 call shot_whole
 inv shot_page,rbx
 test eax,eax
 jz 9f
 inv pr_place,rbx
 cmp dword ptr [rip+pl_turn],0
 je 3f
 call pr_turn
 test eax,eax
 jz 9f
3: call shot_dib
 mov r13,rax
 test rax,rax
 jz 9f
 inv GlobalLock,r13
 mov r14,rax
 xor esi,esi
 inv StartPage,r12
 test eax,eax
 jle 4f
 inv SetStretchBltMode,r12,4
 lea r15,[r14+40]
 inv StretchDIBits,r12,"dword ptr [rip+pl_x]","dword ptr [rip+pl_y]","dword ptr [rip+pl_w]","dword ptr [rip+pl_h]",0,0,"dword ptr [rip+shot_w]","dword ptr [rip+shot_h]",r15,r14,0,0xCC0020
 mov edi,eax
 inv EndPage,r12
 test eax,eax
 jle 4f
 test edi,edi
 jle 4f
 mov esi,1
4: inv GlobalUnlock,r13
 inv GlobalFree,r13
 call shot_drop
 mov eax,esi
 LEAVE_
9: call shot_drop
 xor eax,eax
 LEAVE_
.section .rdata,"dr"
pr_caps: .byte 8,10,110,111,112,113,88,90,0
.text
# pr_cmd: Ctrl+P: the window with the preview, then the pages
PROC pr_cmd,64
 LOC _pd,0                 # DOCINFOW
 LOC _at,40
 mov dword ptr [rip+pr_done],0
 STR rcx,"INKPDF_PRINTOUT" # the tests: into this file by the printer Windows has for that
 call u8w
 inv GetEnvironmentVariableW,rax,+pr_path,1000
 mov [rip+pp_auto],eax
 test eax,eax
 jnz 1f
 mov word ptr [rip+pr_path],0
1: call pp_ask
 test eax,eax
 jz 9f
 call pr_dc
 mov r12,rax
 test rax,rax
 jz 81f
 inv pr_capread,r12
 mov eax,[rip+pr_tot]
 imul eax,[rip+pr_cp]
 mov [rip+pr_all],eax
 lea rdi,[rbp+_pd]         # DOCINFOW
 xor eax,eax
 mov ecx,5
 rep stosq
 mov dword ptr [rbp+_pd],40
 lea rcx,[rip+filepath]
 call pr_name
 mov [rbp+_pd+8],rax
 cmp word ptr [rip+pr_path],0
 je 54f
 lea rax,[rip+pr_path]
 mov [rbp+_pd+16],rax
54: inv StartDocW,r12,_pd
 test eax,eax
 jle 8f
 STR rcx,"인쇄"
 call jb_begin
 mov dword ptr [rbp+_at],0
6: xor r13d,r13d           # range
61: lea rsi,[rip+pr_rng]
 mov ebx,[rsi+r13*8]
62: lea rsi,[rip+pr_rng]
 cmp ebx,[rsi+r13*8+4]
 ja 64f
 inc dword ptr [rbp+_at]
 STR rcx,"%u / %u쪽을 인쇄하는 중"
 inv jb_step,rcx,"dword ptr [rbp+_at]","dword ptr [rip+pr_all]"
 test eax,eax
 jz 7f
 lea edx,[rbx-1]
 mov rcx,r12
 call pr_page
 test eax,eax
 jz 71f
 inc dword ptr [rip+pr_done]
 inc ebx
 jmp 62b
64: inc r13d
 cmp r13d,[rip+pr_n]
 jb 61b
 dec dword ptr [rip+pr_cp]
 jg 6b
 inv EndDoc,r12
 mov ebx,eax
 inv DeleteDC,r12
 call jb_end
 test ebx,ebx
 jle 82f
 STR rcx,"%u쪽을 프린터로 보냈습니다"
 inv toast,rcx,"dword ptr [rip+pr_done]",0
 jmp 9f
7: inv AbortDoc,r12        # given up
 inv DeleteDC,r12
 call jb_end
 STR rcx,"인쇄를 취소했습니다"
 inv toast,rcx,0,0
 jmp 9f
71: inv AbortDoc,r12
 inv DeleteDC,r12
 call jb_end
 jmp 82f
8: call GetLastError       # the driver asked for a file name and got none
 mov ebx,eax
 inv DeleteDC,r12
 cmp ebx,1223
 je 9f
 jmp 82f
81: STR rcx,"프린터를 열지 못했습니다. Windows 설정에서 프린터를 확인하세요."
 call message
 jmp 9f
82: STR rcx,"인쇄하지 못했습니다. 프린터의 상태를 확인하세요."
 call message
9: LEAVE_
pr_name:                   # rcx = path -> rax = the name in it
 mov rax,rcx
1: movzx edx,word ptr [rcx]
 test edx,edx
 jz 3f
 add rcx,2
 cmp edx,'\\'
 je 2f
 cmp edx,'/'
 jne 1b
2: mov rax,rcx
 jmp 1b
3: ret
