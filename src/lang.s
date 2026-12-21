# lang.s: Korean or English on the screen. Texts are written in Korean in the program; with English
#  chosen, u8w looks a text up in the table of lang_tab.s (made by tools/gen_lang.py) and uses the
#  English one. A text without an entry (a file name, a font name, plain ASCII) is used as it is.
.data
 .globl lang
lang: .long 0              # 0 Korean, 1 English
lang_ready: .long 0        # the hashes of the table are made
.text
# tr: rcx = UTF-8 text -> rax = the text to show (rcx or its English). Keeps every register but rax.
tr:
 xor eax,eax
 cmp dword ptr [rip+lang],0
 je 8f
 push rdx
 push r8
 push r9
 push r10
 mov r8,rcx
 mov edx,0x811C9DC5        # FNV-1a over the text, and whether it has a Korean (non-ASCII) byte
 xor r9d,r9d
1: movzx eax,byte ptr [r8]
 test eax,eax
 jz 2f
 or r9d,eax
 xor edx,eax
 imul edx,edx,0x01000193
 inc r8
 jmp 1b
2: test r9d,0x80
 jz 7f
 lea r8,[rip+tr_tab]
3: mov eax,[r8+4]
 test eax,eax
 jz 7f
 cmp edx,[r8]
 jne 5f
 lea r9,[r8+12]
 xor r10d,r10d
4: movzx eax,byte ptr [r9+r10]
 cmp al,[rcx+r10]
 jne 5f
 inc r10d
 test eax,eax
 jnz 4b
 mov eax,[r8+8]
 lea rcx,[r8+rax]
 jmp 7f
5: mov eax,[r8+4]
 add r8,rax
 jmp 3b
7: pop r10
 pop r9
 pop r8
 pop rdx
8: mov rax,rcx
 ret
# lang_prep: the hash of every Korean text of the table
lang_prep:
 cmp dword ptr [rip+lang_ready],0
 jne 9f
 mov dword ptr [rip+lang_ready],1
 lea r8,[rip+tr_tab]
1: mov eax,[r8+4]
 test eax,eax
 jz 9f
 mov edx,0x811C9DC5
 lea r9,[r8+12]
2: movzx eax,byte ptr [r9]
 test eax,eax
 jz 3f
 xor edx,eax
 imul edx,edx,0x01000193
 inc r9
 jmp 2b
3: mov [r8],edx
 mov eax,[r8+4]
 add r8,rax
 jmp 1b
9: ret
# lang_init: at start: the choice kept, or else the language of Windows
PROC lang_init
 STR rdx,"Lang"
 inv reg_getd,+k_app,rdx,-1
 cmp eax,1
 jbe 2f
 inv GetUserDefaultUILanguage
 and eax,0x3FF
 xor edx,edx
 cmp eax,0x12              # Korean
 setne dl
 mov eax,edx
2: mov [rip+lang],eax
 call lang_prep
 LEAVE_
# lang_enum: every window of this thread is drawn again
lang_enum:
 sub rsp,40
 xor edx,edx
 xor r8d,r8d
 mov r9d,0x185             # INVALIDATE | ERASE | ALLCHILDREN | UPDATENOW
 call RedrawWindow
 mov eax,1
 add rsp,40
 ret
# lang_set: ecx = 0 or 1: the language chosen
PROC lang_set
 mov ebx,ecx
 mov [rip+lang],ebx
 call lang_prep
 STR rdx,"Lang"
 inv reg_setd,+k_app,rdx,rbx
 call tip_reset
 inv EnumThreadWindows,"dword ptr [rip+uithread]",+lang_enum,0
 LEAVE_
# lang_menu: the toolbar button: a menu of the two languages at the pointer
PROC lang_menu,16
 LOC _pt,0
 inv CreatePopupMenu
 mov rbx,rax
 mov esi,[rip+lang]
 xor edi,edi
 test esi,esi
 jnz 1f
 mov edi,8                 # checked
1: STR rcx,"한국어"
 call u8w
 inv AppendMenuW,rbx,rdi,91,rax
 xor edi,edi
 test esi,esi
 jz 2f
 mov edi,8
2: STR rcx,"English"
 call u8w
 inv AppendMenuW,rbx,rdi,92,rax
 inv GetCursorPos,_pt
 inv TrackPopupMenu,rbx,0x102,"dword ptr [rbp+_pt]","dword ptr [rbp+_pt+4]",0,[rip+hwnd],0
 mov r12d,eax
 inv DestroyMenu,rbx
 test r12d,r12d
 jz 9f
 inv command,r12
9: LEAVE_
