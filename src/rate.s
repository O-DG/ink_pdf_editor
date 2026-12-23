# ============================================================================
#  rate.s - after an hour of use the card asks for a star on GitHub
#
#  Every RT_STEP seconds in which a window of this program is in front count (HKCU
#  "UseSeconds"; all windows add to the same number). At "RateAt" the card shows, and
#  not again before another RT_AGAIN of use. GitHub does not tell who gave a star: the
#  page opened from the card counts as rated. That is noted for the whole computer, in
#  %ProgramData%\INK PDF\rated, which stays when the program is removed: never asked again.
# ============================================================================
.set RT_STEP,15            # seconds
.set RT_FIRST,3600
.set RT_AGAIN,3600
.data
 .globl rt_dir,rt_url
rt_dir: .asciz "\\INK PDF"
rt_url: .asciz "https://github.com/O-DG/ink_pdf_editor"
.text
PROC rate_init             # the main window is there (a pane is looked after by its host)
 cmp qword ptr [rip+pn_arghost],0
 jne 9f
 call rate_done
 test eax,eax
 jnz 9f
 inv SetTimer,[rip+hwnd],RT_TIMER,RT_STEP*1000,0
9: LEAVE_
PROC rate_path             # ecx = 1: the file, 0: its folder -> [regbuf]; eax = 1 if there is such a place
 mov ebx,ecx
 inv SHGetFolderPathW,0,0x23,0,0,+regbuf # common application data
 test eax,eax
 js 8f
 lea rcx,[rip+rt_dir]
 call u8w
 inv lstrcatW,+regbuf,rax
 test ebx,ebx
 jz 2f
 STR rcx,"\\rated"
 call u8w
 inv lstrcatW,+regbuf,rax
2: mov eax,1
 LEAVE_
8: xor eax,eax
 LEAVE_
PROC rate_done             # eax = 1 when it was rated on this computer
 STR rdx,"Rated"
 inv reg_getd,+k_app,rdx,0
 test eax,eax
 jnz 2f
 inv rate_path,1
 test eax,eax
 jz 9f
 inv GetFileAttributesW,+regbuf
 cmp eax,-1
 jne 2f
 xor eax,eax
9: LEAVE_
2: mov eax,1
 LEAVE_
PROC rate_mark             # rated: for this user, and for everybody on this computer
 STR rdx,"Rated"
 inv reg_setd,+k_app,rdx,1
 inv rate_path,0
 test eax,eax
 jz 9f
 inv CreateDirectoryW,+regbuf,0
 inv rate_path,1
 inv CreateFileW,+regbuf,0x40000000,7,0,4,0x80,0
 cmp rax,-1
 je 9f
 inv CloseHandle,rax
9: LEAVE_
PROC rate_tick,16          # RT_STEP seconds went by
 LOC _pid,0
 inv GetForegroundWindow   # none while the screen is locked
 mov r12,rax
 test rax,rax
 jz 9f
 mov dword ptr [rbp+_pid],0
 inv GetWindowThreadProcessId,r12,_pid
 inv GetCurrentProcessId
 cmp eax,[rbp+_pid]
 jne 9f
 STR rdx,"UseSeconds"
 inv reg_getd,+k_app,rdx,0
 lea ebx,[rax+RT_STEP]
 STR rdx,"UseSeconds"
 inv reg_setd,+k_app,rdx,rbx
 STR rdx,"RateAt"
 inv reg_getd,+k_app,rdx,RT_FIRST
 cmp ebx,eax
 jb 9f
 cmp r12,[rip+hwnd]        # a dialog or the presentation is in front: at a better time
 jne 9f
 cmp dword ptr [rip+drag],0
 jne 9f
 cmp dword ptr [rip+uc_state],UC_NONE # the card tells something else
 jne 9f
 call rate_done            # meanwhile, from another window or by another user
 test eax,eax
 jz 2f
 inv KillTimer,[rip+hwnd],RT_TIMER
 LEAVE_
2: lea r8d,[rbx+RT_AGAIN]  # whatever comes of it: not before that
 STR rdx,"RateAt"
 inv reg_setd,+k_app,rdx,r8
 inv uc_show,UC_RATE
9: LEAVE_
PROC rate_go               # the button of the card: the page of the project
 call uc_hide
 lea rcx,[rip+rt_url]
 call u8w
 mov r8,rax
 inv ShellExecuteW,0,0,r8,0,0,1
 cmp rax,32
 jbe 9f                    # no browser: asked again later
 call rate_mark
 inv KillTimer,[rip+hwnd],RT_TIMER
9: LEAVE_
