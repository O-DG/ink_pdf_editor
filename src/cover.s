# ============================================================================
#  cover.s - the first page of the files opened last, kept small beside the list on the empty
#  window. When a file is opened or saved the worker draws its page 1 once more (render.s, job
#  kind 3) and that picture is kept as %LOCALAPPDATA%\INK PDF\thumbs\<hash of the path>.bmp.
#  The empty window only reads these files: no other document is opened for it.
#  A cover whose file is not on the list any more is deleted (cv_sweep).
# ============================================================================

.section .rdata,"dr"
 .p2align 1
cv_thumbs: .short 0x5C,'t','h','u','m','b','s',0
.text
.data
 .p2align 3
 .globl cv_want,cv_gen,cv_done,cv_dir
cv_want: .long 0           # the page of the open document is to be kept (set by rc_add)
cv_gen: .long 0            # ... of the document of this generation
cv_done: .long 0           # counts the covers written: the list reads them again
cv_n: .long 0
cv_ok: .long 0
 .p2align 3
cv_jhash: .quad 0          # hash of the path the job in hand is for
.bss
 .p2align 3
cv_dir: .skip 1400
cv_path: .skip 262*2       # the path of the file whose cover is wanted
cv_p1: .skip 1400          # worker
cv_p2: .skip 1400
cv_q1: .skip 1400          # UI thread
cv_q2: .skip 1400
cv_fd: .skip 600
.text

# cv_init: the folder of the covers (once)
PROC cv_init
 cmp dword ptr [rip+cv_ok],0
 jne 9f
 mov dword ptr [rip+cv_ok],1
 mov word ptr [rip+cv_dir],0
 inv SHGetFolderPathW,0,0x801C,0,0,+cv_dir # local application data
 test eax,eax
 jnz 8f
 inv lstrcatW,+cv_dir,+appdir
 inv lstrcatW,+cv_dir,+cv_thumbs
 LEAVE_
8: mov word ptr [rip+cv_dir],0   # no place: no covers
9: LEAVE_

# cv_hash: rcx = path -> rax = 64 bit FNV-1a of it in lower case
cv_hash:
 mov rax,0xCBF29CE484222325
 mov r8,0x100000001B3
2: movzx edx,word ptr [rcx]
 add rcx,2
 test edx,edx
 jz 9f
 lea r9d,[rdx-65]
 cmp r9d,25
 ja 3f
 or edx,32
3: xor rax,rdx
 imul rax,r8
 jmp 2b
9: ret

# cv_file: rcx = buffer of 700 characters, rdx = hash -> eax = 1, the buffer holds its file
PROC cv_file
 mov rbx,rcx
 mov r12,rdx
 xor eax,eax
 cmp word ptr [rip+cv_dir],0
 je 9f
 STR rcx,"%s\\%08X%08X.bmp"
 call u8w
 mov esi,r12d
 mov rdi,r12
 shr rdi,32
 inv wsprintfW,rbx,rax,+cv_dir,rdi,rsi
 mov eax,1
9: LEAVE_

# cv_request: rcx = path of a file just opened or saved: its page 1 is to be kept
PROC cv_request
 mov rbx,rcx
 call cv_init
 cmp word ptr [rip+cv_dir],0
 je 9f
 inv EnterCriticalSection,+g_lock
 inv lstrcpynW,+cv_path,rbx,261
 mov eax,[rip+docgen]
 mov [rip+cv_gen],eax
 mov dword ptr [rip+cv_want],1
 inv LeaveCriticalSection,+g_lock
 inv SetEvent,[rip+ev_work]
9: LEAVE_

# cv_save: (worker) rcx = hash, rdx = HGLOBAL of the bitmap: written to its file
PROC cv_save
 mov r12,rcx
 mov r13,rdx
 inv GlobalLock,r13
 test rax,rax
 jz 9f
 mov r14,rax
 cmp word ptr [r14],0x4D42
 jne 8f
 inv GlobalSize,r13
 mov r15,rax
 inv cv_file,+cv_p1,r12
 test eax,eax
 jz 8f
 inv SHCreateDirectoryExW,0,+cv_dir,0
 inv GetCurrentProcessId
 mov esi,eax
 STR rcx,"%s.%X"            # written under another name first: a reader never sees half of it
 call u8w
 inv wsprintfW,+cv_p2,rax,+cv_p1,rsi
 inv CreateFileW,+cv_p2,0x40000000,0,0,2,0x80,0
 cmp rax,-1
 je 8f
 mov rbx,rax
 mov dword ptr [rip+cv_n],0
 inv WriteFile,rbx,r14,r15,+cv_n,0
 mov esi,eax
 inv CloseHandle,rbx
 test esi,esi
 jz 7f
 cmp [rip+cv_n],r15d
 jne 7f
 inv MoveFileExW,+cv_p2,+cv_p1,1 # MOVEFILE_REPLACE_EXISTING
 test eax,eax
 jnz 8f
7: inv DeleteFileW,+cv_p2
8: inv GlobalUnlock,r13
9: LEAVE_

# cv_sweep: the covers of files that are not on the list any more are deleted
PROC cv_sweep
 call cv_init
 cmp word ptr [rip+cv_dir],0
 je 9f
 STR rcx,"%s\\*.bmp"
 call u8w
 inv wsprintfW,+cv_q1,rax,+cv_dir
 inv FindFirstFileW,+cv_q1,+cv_fd
 cmp rax,-1
 je 9f
 mov rbx,rax
2: STR rcx,"%s\\%s"        # the file found
 call u8w
 inv wsprintfW,+cv_q1,rax,+cv_dir,+cv_fd+44
 xor r12d,r12d
3: cmp r12d,[rip+rc_n]     # is it the cover of one on the list?
 jae 5f
 lea rax,[rip+rc_ptr]
 mov rcx,[rax+r12*8]
 call cv_hash
 inv cv_file,+cv_q2,rax
 inv lstrcmpiW,+cv_q1,+cv_q2
 test eax,eax
 jz 6f
 inc r12d
 jmp 3b
5: inv DeleteFileW,+cv_q1
6: inv FindNextFileW,rbx,+cv_fd
 test eax,eax
 jnz 2b
 inv FindClose,rbx
9: LEAVE_
