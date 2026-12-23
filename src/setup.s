# ============================================================================
#  setup.s - installing and removing the program
#
#  There is no separate installer: the same executable shows the setup dialog when
#  its file name contains "setup" or it is started with /install, and copies itself.
#  Everything is per user (HKCU, %LOCALAPPDATA%\Programs), no administrator needed.
#  /install /quiet and /uninstall /quiet ask and show nothing: the exit code tells (0 = done).
# ============================================================================
.set HKCU,0x7FFFFFFE        # used as ~HKCU = 0xFFFFFFFF80000001
.set O_ASSOC,101           # check boxes
.set O_DESK,102
.set O_MENU,103
.set O_AUTO,104

.section .rdata,"dr"
# registry values: key, name, text (%s = path of the installed program)
reg_base:
 .ascii "Software\\INK PDF\0InstallPath\0%s\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0DisplayName\0INK PDF\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0DisplayIcon\0%s\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0Publisher\0O-DG\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0URLInfoAbout\0https://github.com/O-DG/ink_pdf_editor\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0URLUpdateInfo\0https://github.com/O-DG/ink_pdf_editor/releases\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0HelpLink\0https://github.com/O-DG/ink_pdf_editor#readme\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0UninstallString\0\"%s\" /uninstall\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0QuietUninstallString\0\"%s\" /uninstall /quiet\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0ModifyPath\0\"%s\" /install\0"
 .ascii "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf\0DisplayVersion\0"
 VERSION
 .byte 0,0
reg_assoc:
 .ascii "Software\\Classes\\InkPdf.Document\0\0PDF 문서\0"
 .ascii "Software\\Classes\\InkPdf.Document\\DefaultIcon\0\0\"%s\",0\0"
 .ascii "Software\\Classes\\InkPdf.Document\\shell\\open\\command\0\0\"%s\" \"%%1\"\0"
 .ascii "Software\\Classes\\.pdf\\OpenWithProgids\0InkPdf.Document\0\0"
 .ascii "Software\\Classes\\Applications\\inkpdf.exe\0FriendlyAppName\0INK PDF\0"
 .ascii "Software\\Classes\\Applications\\inkpdf.exe\\shell\\open\\command\0\0\"%s\" \"%%1\"\0"
 .ascii "Software\\Classes\\Applications\\inkpdf.exe\\SupportedTypes\0.pdf\0\0"
 .ascii "Software\\INK PDF\\Capabilities\0ApplicationName\0INK PDF\0"
 .ascii "Software\\INK PDF\\Capabilities\0ApplicationDescription\0초경량 PDF 뷰어와 편집기\0"
 .ascii "Software\\INK PDF\\Capabilities\0ApplicationIcon\0\"%s\",0\0"
 .ascii "Software\\INK PDF\\Capabilities\\FileAssociations\0.pdf\0InkPdf.Document\0"
 .ascii "Software\\RegisteredApplications\0INK PDF\0Software\\INK PDF\\Capabilities\0"
 .byte 0
k_app: .asciz "Software\\INK PDF"
k_uninst: .asciz "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\InkPdf"
k_pdfcls: .asciz "Software\\Classes\\.pdf"
progid: .asciz "InkPdf.Document"
appname: .asciz "INK PDF"
curver: VERSION
 .byte 0
# a running program cannot delete its own file: a hidden shell does it afterwards
s_cleanup: .asciz "/d /s /c \"(for /l %%i in (1,1,15) do @if exist \"%s\" (ping -n 2 127.0.0.1 >nul & del /f /q \"%s\" \"%s.old\" \"%s.new\")) & rd \"%s\"\""
 .p2align 4
 GUID CLSID_ShellLink,0x00021401,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_IShellLinkW,0x000214F9,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID IID_IPersistFile,0x0000010B,0,0,0xC0,0,0,0,0,0,0,0x46
 GUID CLSID_FileOpenDialog,0xDC1C5A9C,0xE88A,0x4DDE,0xA5,0xA1,0x60,0xF8,0x2A,0x20,0xAE,0xF7
 GUID IID_IFileOpenDialog,0xD57C7288,0xD4AD,0x4768,0xBE,0x02,0x9D,0x96,0x95,0x32,0xD9,0x60
# the setup dialog; its texts are filled in by the dialog procedure
.macro ITEM id,cls,style,x,y,cx,cy
 .p2align 2
 .long 0x50000000+\style,0
 .short \x,\y,\cx,\cy,\id,0xFFFF,\cls,0,0
.endm
 .p2align 2
dlg_setup:
 .long 0x80C808C0,0x40000
 .short 13,0,0,250,186
 .short 0,0,0
 .short 9
 .short 'M','a','l','g','u','n',' ','G','o','t','h','i','c',0
 ITEM 200,0x82,3,14,12,21,20            # icon
 ITEM 201,0x82,0x80,44,11,196,10
 ITEM 205,0x82,0x80,44,23,196,10       # one line under the title
 ITEM 206,0x82,0,14,42,226,10           # "install to"
 ITEM 202,0x81,0x810080,14,53,174,14    # path (edit, scrolls)
 ITEM 204,0x80,0x10000,192,52,50,15     # browse
 ITEM O_ASSOC,0x80,0x10003,14,76,226,12
 ITEM O_DESK,0x80,0x10003,14,92,226,12
 ITEM O_MENU,0x80,0x10003,14,108,226,12
 ITEM O_AUTO,0x80,0x10003,14,124,226,12
 ITEM 203,0x82,0x80,14,144,226,10
 ITEM 1,0x80,0x10001,134,164,52,15
 ITEM 2,0x80,0x10000,190,164,52,15
# load configuration: DLLs are only taken from System32, never from the folder
# (Downloads, say) the setup was started in
 .p2align 4
 .globl _load_config_used
_load_config_used:
 .long 0x100
 .skip 0x4A
 .short 0x0800              # DependentLoadFlags
 .skip 0xB0
.text

# ---- registry helpers -------------------------------------------------------------
PROC reg_set               # rcx = key, rdx = name (UTF-8), r8 = UTF-16 text
 mov rsi,rdx
 mov rdi,r8
 call u8w
 mov rbx,rax
 inv u8w,rsi
 mov rsi,rax
 inv lstrlenW,rdi
 lea eax,[rax+rax+2]
 inv RegSetKeyValueW,~HKCU,rbx,rsi,1,rdi,rax
 LEAVE_
PROC reg_setd,16           # rcx = key, rdx = name, r8d = number
 LOC _v,0
 mov rsi,rdx
 mov [rbp+_v],r8d
 call u8w
 mov rbx,rax
 inv u8w,rsi
 mov rsi,rax
 inv RegSetKeyValueW,~HKCU,rbx,rsi,4,_v,4
 LEAVE_
PROC reg_getd,16           # rcx = key, rdx = name -> eax = number, or r8d when missing
 LOC _v,0
 LOC _n,8
 mov rsi,rdx
 mov edi,r8d
 mov dword ptr [rbp+_n],4
 call u8w
 mov rbx,rax
 inv u8w,rsi
 mov rsi,rax
 inv RegGetValueW,~HKCU,rbx,rsi,0x10,0,_v,_n
 test eax,eax
 mov eax,[rbp+_v]
 cmovnz eax,edi
 LEAVE_
PROC reg_get,16            # rcx = key, rdx = name, r8 = buffer of 1024 characters -> eax = 1 if found
 LOC _n,0
 mov rsi,rdx
 mov rdi,r8
 mov dword ptr [rbp+_n],2048
 mov word ptr [rdi],0
 call u8w
 mov rbx,rax
 inv u8w,rsi
 mov rsi,rax
 inv RegGetValueW,~HKCU,rbx,rsi,2,0,rdi,_n
 test eax,eax
 sete al
 movzx eax,al
 LEAVE_
PROC reg_kill              # rcx = key: delete it with everything below
 call u8w
 mov rbx,rax
 inv RegDeleteTreeW,~HKCU,rbx
 LEAVE_
PROC reg_drop              # rcx = key, rdx = value name: delete one value
 mov rsi,rdx
 call u8w
 mov rbx,rax
 inv u8w,rsi
 mov rsi,rax
 inv RegDeleteKeyValueW,~HKCU,rbx,rsi
 LEAVE_
asciz_next:                # rsi -> behind the string
 cmp byte ptr [rsi],0
 lea rsi,[rsi+1]
 jne asciz_next
 ret
PROC reg_table             # rcx = table: write all its values for [inst_exe]
 mov rsi,rcx
2: cmp byte ptr [rsi],0
 je 9f
 mov rbx,rsi
 call asciz_next
 mov rdi,rsi
 call asciz_next
 inv u8w,rsi
 mov r12,rax
 inv wsprintfW,+regbuf,r12,+inst_exe
 inv reg_set,rbx,rdi,+regbuf
 call asciz_next
 jmp 2b
9: LEAVE_

# reg_about: what Windows shows of the program under "installed apps", for [inst_exe]
PROC reg_about,32
 LOC _sz,0
 LOC _now,16
 inv reg_table,+reg_base
 mov qword ptr [rbp+_sz],0
 inv CreateFileW,+inst_exe,0,7,0,3,0x80,0
 mov rbx,rax
 cmp rax,-1
 je 2f
 inv GetFileSizeEx,rbx,_sz
 inv CloseHandle,rbx
2: mov rsi,[rbp+_sz]
 add rsi,1023
 shr rsi,10                # in KB
 STR rdx,"EstimatedSize"
 inv reg_setd,+k_uninst,rdx,rsi
 STR rdx,"VersionMajor"
 inv reg_setd,+k_uninst,rdx,VER_MAJOR
 STR rdx,"VersionMinor"
 inv reg_setd,+k_uninst,rdx,VER_MINOR
 STR rdx,"NoRepair"
 inv reg_setd,+k_uninst,rdx,1
 inv GetLocalTime,_now
 STR rcx,"%04d%02d%02d"
 call u8w
 mov rsi,rax
 movzx r8d,word ptr [rbp+_now]
 movzx r9d,word ptr [rbp+_now+2]
 movzx r10d,word ptr [rbp+_now+6]
 inv wsprintfW,+regbuf,rsi,r8,r9,r10
 STR rdx,"InstallDate"
 inv reg_set,+k_uninst,rdx,+regbuf
 inv lstrcpynW,+regbuf,+inst_exe,1000
 lea rcx,[rip+regbuf]
 call base_name
 mov word ptr [rax-2],0
 STR rdx,"InstallLocation"
 inv reg_set,+k_uninst,rdx,+regbuf
 inv u8w,+curver           # last: all of it is there
 mov r8,rax
 STR rdx,"RegVersion"
 inv reg_set,+k_app,rdx,r8
 LEAVE_
# reg_fresh: the first start after an update: the program that was replaced only wrote the version
PROC reg_fresh
 STR rdx,"RegVersion"
 inv reg_get,+k_app,rdx,+regbuf
 inv u8w,+curver
 inv lstrcmpiW,+regbuf,rax
 test eax,eax
 jz 9f
 call reg_about
9: LEAVE_
# inst_state: is it installed? -> eax = 0 no, 1 an older version, 2 this one, 3 a newer one;
#  [regbuf] = that version
PROC inst_state,32
 LOC _v,0
 cmp word ptr [rip+old_exe],0
 je 8f
 inv GetFileAttributesW,+old_exe
 cmp eax,-1
 je 8f
 STR rdx,"DisplayVersion"
 inv reg_get,+k_uninst,rdx,+regbuf
 test eax,eax
 jz 8f
 lea rsi,[rip+regbuf]
 xor ecx,ecx
2: movzx eax,word ptr [rsi+rcx*2]
 mov [rbp+rcx+_v],al
 test eax,eax
 jz 3f
 inc ecx
 cmp ecx,15
 jb 2b
 mov byte ptr [rbp+rcx+_v],0
 mov word ptr [rsi+rcx*2],0
3: lea rsi,[rbp+_v]
 call getver
 mov ebx,eax
 lea rsi,[rip+curver]
 call getver
 cmp ebx,eax
 mov eax,1
 jb 9f
 mov eax,2
 je 9f
 mov eax,3
9: LEAVE_
8: xor eax,eax
 LEAVE_

# ---- paths and shortcuts --------------------------------------------------------------
PROC install_paths         # fills inst_dir, inst_exe: where it is installed, or the default
 STR rdx,"InstallPath"
 inv reg_get,+k_app,rdx,+old_exe
 test eax,eax
 jz 2f
 inv lstrcpynW,+inst_dir,+old_exe,1000
 lea rcx,[rip+inst_dir]
 call base_name
 mov word ptr [rax-2],0    # cut "\inkpdf.exe"
 jmp 3f
2: inv SHGetFolderPathW,0,0x801C,0,0,+inst_dir # local application data
 STR rcx,"\\Programs\\INK PDF"
 call u8w
 inv lstrcatW,+inst_dir,rax
3: call exe_path
 LEAVE_
PROC exe_path              # inst_exe = inst_dir + "\inkpdf.exe"
 inv lstrcpynW,+inst_exe,+inst_dir,1000
 STR rcx,"\\inkpdf.exe"
 call u8w
 inv lstrcatW,+inst_exe,rax
 LEAVE_
# take_path: rcx = dialog. The typed folder becomes inst_dir, inst_exe -> eax = 1 if usable
PROC take_path
 mov rbx,rcx
 inv GetDlgItemTextW,rbx,202,+regbuf,900
 lea rsi,[rip+regbuf]
2: cmp word ptr [rsi],' '    # leading blanks
 jne 3f
 add rsi,2
 jmp 2b
3: movzx eax,word ptr [rsi]   # "X:\..." or "\\server\..."
 movzx ecx,word ptr [rsi+2]
 movzx edx,word ptr [rsi+4]
 cmp ecx,':'
 jne 4f
 or eax,0x20
 sub eax,'a'
 cmp eax,25
 ja 8f
 cmp edx,'\\'
 je 5f
 cmp edx,'/'
 je 5f
 jmp 8f
4: cmp eax,'\\'
 jne 8f
 cmp ecx,'\\'
 jne 8f
5: inv GetFullPathNameW,rsi,1000,+inst_dir,0 # resolves ".." and "/"
 test eax,eax
 jz 8f
 cmp eax,1000
 jae 8f
 lea rcx,[rip+inst_dir]
6: lea rdx,[rcx+rax*2]      # no trailing "\" or blanks
 movzx r8d,word ptr [rdx-2]
 cmp r8d,'\\'
 je 7f
 cmp r8d,' '
 jne 75f
7: mov word ptr [rdx-2],0
 dec eax
 jnz 6b
75: cmp eax,4               # at least "C:\x": not a drive itself
 jb 8f
 call exe_path
 mov eax,1
 LEAVE_
8: STR rcx,"설치 위치는 C:\\폴더 같은 전체 경로로 입력하세요. 드라이브 자체에는 설치할 수 없습니다."
 call message
 xor eax,eax
 LEAVE_
PROC pick_folder,48        # rcx = dialog: choose where the "INK PDF" folder goes
 LOC _fd,0
 LOC _it,8
 LOC _p,16
 mov r12,rcx
 inv CoCreateInstance,+CLSID_FileOpenDialog,0,1,+IID_IFileOpenDialog,_fd
 test eax,eax
 js 9f
 com [rbp+_fd],9,0x60      # SetOptions: folders, file system only
 STR rcx,"설치할 위치 선택"
 call u8w
 mov rsi,rax
 com [rbp+_fd],17,rsi      # SetTitle
 com [rbp+_fd],3,r12       # Show
 test eax,eax
 js 8f
 com [rbp+_fd],20,_it      # GetResult
 test eax,eax
 js 8f
 com [rbp+_it],5,0x80058000,_p # GetDisplayName(SIGDN_FILESYSPATH)
 mov esi,eax
 mov rcx,[rbp+_it]
 call release
 test esi,esi
 js 8f
 inv lstrcpynW,+regbuf,[rbp+_p],900
 inv CoTaskMemFree,[rbp+_p]
 lea rcx,[rip+regbuf]      # the folder "INK PDF" itself was chosen: keep it
 call base_name
 mov rdi,rax
 inv u8w,+appname
 inv lstrcmpiW,rdi,rax
 test eax,eax
 jz 7f
 inv lstrlenW,+regbuf
 lea rcx,[rip+regbuf]
 cmp word ptr [rcx+rax*2-2],'\\' # a drive: "D:\"
 je 6f
 mov dword ptr [rcx+rax*2],0x5C # "\"
6: inv u8w,+appname
 inv lstrcatW,+regbuf,rax
7: inv SetDlgItemTextW,r12,202,+regbuf
8: mov rcx,[rbp+_fd]
 call release
9: LEAVE_
# cleanup: rcx = program file, rdx = its folder: a hidden shell deletes them once they are free
PROC cleanup
 mov rsi,rcx
 mov rdi,rdx
 inv u8w,+s_cleanup
 mov rbx,rax
 inv wsprintfW,+regbuf,rbx,rsi,rsi,rsi,rsi,rdi
 inv SHGetFolderPathW,0,0x25,0,0,+tmppath # System32
 inv lstrcpynW,+titlebuf,+tmppath,400
 STR rcx,"\\cmd.exe"
 call u8w
 inv lstrcatW,+titlebuf,rax
 inv ShellExecuteW,0,0,+titlebuf,+regbuf,+tmppath,0
 LEAVE_
PROC link_path             # ecx = CSIDL of a folder -> [regbuf] = path of our shortcut there
 mov ebx,ecx
 inv SHGetFolderPathW,0,rbx,0,0,+regbuf
 mov esi,eax
 STR rcx,"\\INK PDF.lnk"
 call u8w
 inv lstrcatW,+regbuf,rax
 mov eax,esi
 LEAVE_
PROC shortcut,32           # ecx = CSIDL, edx = 1 create / 0 remove -> eax = HRESULT
 LOC _sl,0
 LOC _pf,8
 mov esi,edx
 call link_path
 test eax,eax
 js 9f
 test esi,esi
 jnz 2f
 inv DeleteFileW,+regbuf
 xor eax,eax
 LEAVE_
2: inv CoCreateInstance,+CLSID_ShellLink,0,1,+IID_IShellLinkW,_sl
 test eax,eax
 js 9f
 com [rbp+_sl],20,+inst_exe # SetPath
 com [rbp+_sl],9,+inst_dir
 com [rbp+_sl],17,+inst_exe,0
 STR rcx,"PDF 보기, 편집, 병합"
 call u8w
 mov rdi,rax
 com [rbp+_sl],7,rdi
 com [rbp+_sl],0,+IID_IPersistFile,_pf
 mov ebx,eax
 test eax,eax
 js 3f
 com [rbp+_pf],6,+regbuf,1
 mov ebx,eax
 mov rcx,[rbp+_pf]
 call release
3: mov rcx,[rbp+_sl]
 call release
 mov eax,ebx
9: LEAVE_

# ---- file association -----------------------------------------------------------------
PROC assoc                 # ecx = 1 register / 0 remove
 mov ebx,ecx
 inv reg_get,+k_pdfcls,+emptystr,+regbuf # the per-user default of .pdf
 mov esi,eax
 inv u8w,+progid
 inv lstrcmpiW,+regbuf,rax
 mov edi,eax               # 0 = it is ours
 test ebx,ebx
 jz 5f
 test edi,edi
 jz 3f
 test esi,esi              # remember what was there
 jz 2f
 STR rdx,"PreviousPdf"
 inv reg_set,+k_app,rdx,+regbuf
2: inv u8w,+progid
 inv reg_set,+k_pdfcls,+emptystr,rax
3: inv reg_table,+reg_assoc
 jmp 8f
5: test edi,edi
 jnz 7f
 STR rdx,"PreviousPdf"
 inv reg_get,+k_app,rdx,+regbuf
 test eax,eax
 jz 6f
 inv reg_set,+k_pdfcls,+emptystr,+regbuf
 jmp 7f
6: inv reg_drop,+k_pdfcls,+emptystr
7: STR rdx,"PreviousPdf"
 inv reg_drop,+k_app,rdx
 STR rcx,"Software\\Classes\\.pdf\\OpenWithProgids"
 inv reg_drop,rcx,+progid
 STR rcx,"Software\\Classes\\InkPdf.Document"
 call reg_kill
 STR rcx,"Software\\Classes\\Applications\\inkpdf.exe"
 call reg_kill
 STR rcx,"Software\\INK PDF\\Capabilities"
 call reg_kill
 STR rcx,"Software\\RegisteredApplications"
 inv reg_drop,rcx,+appname
8: inv SHChangeNotify,0x08000000,0,0,0
 LEAVE_
PROC is_default,16         # eax = 1 when .pdf already opens with this program
 LOC _n,0
 mov dword ptr [rbp+_n],1000
 STR rcx,".pdf"
 call u8w
 mov rbx,rax
 mov word ptr [rip+regbuf],0
 inv AssocQueryStringW,0,20,rbx,0,+regbuf,_n # ASSOCSTR_PROGID
 inv u8w,+progid
 inv lstrcmpiW,+regbuf,rax
 test eax,eax
 sete al
 movzx eax,al
 LEAVE_

# ---- installing ---------------------------------------------------------------------------
# swap_in: rcx = new file, edx = 1 copy / 0 move: it becomes [inst_exe], which may be
#          running and is therefore renamed, not overwritten. eax = 1 on success
PROC swap_in
 mov rbx,rcx
 mov esi,edx
 inv lstrcpynW,+regbuf,+inst_exe,1000
 STR rcx,".old"
 call u8w
 inv lstrcatW,+regbuf,rax
 inv MoveFileExW,+inst_exe,+regbuf,1
 mov edi,eax               # 0: nothing there yet, or it cannot be moved
 test esi,esi
 jz 2f
 inv CopyFileW,rbx,+inst_exe,0
 jmp 3f
2: inv MoveFileExW,rbx,+inst_exe,1
3: test eax,eax
 jnz 4f
 test edi,edi
 jz 8f
 inv MoveFileExW,+regbuf,+inst_exe,1 # put the old one back
8: xor eax,eax
 LEAVE_
4: inv DeleteFileW,+regbuf # fails while it is running; removed at the next start
 mov eax,1
 LEAVE_
PROC do_install            # [opt_*] hold the choices -> eax = 1 on success
 inv SHCreateDirectoryExW,0,+inst_dir,0 # with every folder above it
 test eax,eax
 jz 15f
 cmp eax,183               # exists already
 je 15f
 cmp eax,80
 je 15f
 STR rcx,"이 위치에 폴더를 만들 수 없습니다. 권한이 없는 위치일 수 있습니다(예: Program Files). 다른 위치를 고르세요."
 jmp 85f
15: inv lstrcmpiW,+self_path,+inst_exe
 test eax,eax
 jz 2f
 inv swap_in,+self_path,1
 test eax,eax
 jnz 2f
 STR rcx,"프로그램 파일을 복사하지 못했습니다. 실행 중인 INK PDF를 모두 닫거나, 쓰기 권한이 있는 다른 위치를 고르세요."
85: call message
 xor eax,eax
 LEAVE_
2: call reg_about
 .irp o,assoc,desk,menu,auto
 STR rdx,"opt_\o"
 inv reg_setd,+k_app,rdx,"dword ptr [rip+opt_\o]"
 .endr
 inv assoc,"dword ptr [rip+opt_assoc]"
 inv shortcut,0x10,"dword ptr [rip+opt_desk]"
 mov ebx,eax
 inv shortcut,2,"dword ptr [rip+opt_menu]"
 or ebx,eax
 jns 3f
 STR rcx,"설치는 끝났지만 바로가기를 만들지 못했습니다."
 call message
3: cmp word ptr [rip+old_exe],0 # it moved: remove the copy at the old place
 je 4f
 inv lstrcmpiW,+old_exe,+inst_exe
 test eax,eax
 jz 4f
 inv lstrcpynW,+old_dir,+old_exe,1000
 lea rcx,[rip+old_dir]
 call base_name
 mov word ptr [rax-2],0
 inv cleanup,+old_exe,+old_dir
 inv lstrcpynW,+old_exe,+inst_exe,1000
4: mov eax,1
 LEAVE_
.macro DTEXT id,s
 STR rcx,"\s"
 call u8w
 inv SetDlgItemTextW,rbx,\id,rax
.endm
.macro CHKSET id,o         # show the earlier choice; everything is on at first
 STR rdx,"opt_\o"
 inv reg_getd,+k_app,rdx,1
 inv CheckDlgButton,rbx,\id,rax
.endm
.macro CHKGET id,o
 inv IsDlgButtonChecked,rbx,\id
 mov [rip+opt_\o],eax
.endm
PROC setup_proc            # dialog procedure
 mov rbx,rcx
 mov edi,r8d
 cmp edx,0x110             # WM_INITDIALOG
 je 2f
 cmp edx,0x111             # WM_COMMAND
 je 5f
 xor eax,eax
 LEAVE_
2: mov [rip+hwnd],rbx
 STR rcx,"INK PDF 설치"
 call u8w
 inv SetWindowTextW,rbx,rax
 inv LoadIconW,[rip+hinst],1
 mov rsi,rax
 inv SendDlgItemMessageW,rbx,200,0x170,rsi,0
 inv SendMessageW,rbx,0x80,0,rsi
 inv SendMessageW,rbx,0x80,1,rsi
 DTEXT O_ASSOC,"PDF 파일을 INK PDF에 연결(&P)"
 DTEXT O_DESK,"바탕화면에 바로가기 만들기(&D)"
 DTEXT O_MENU,"시작 메뉴에 바로가기 만들기(&M)"
 DTEXT O_AUTO,"새 버전이 있는지 하루에 한 번 확인(&U)"
 DTEXT 203,"현재 사용자에게만 설치하며 관리자 권한이 필요 없습니다."
 DTEXT 205,"설치할 위치와 항목을 고르세요."
 DTEXT 206,"설치 위치(&L)"
 DTEXT 204,"찾아보기(&B)..."
 inv SendDlgItemMessageW,rbx,202,0xC5,900,0 # EM_LIMITTEXT
 DTEXT 1,"설치"
 DTEXT 2,"취소"
 inv u8w,+curver
 mov rsi,rax
 STR rcx,"INK PDF %s  ·  초경량 PDF 뷰어와 편집기"
 call u8w
 mov rdx,rax
 inv wsprintfW,+regbuf,rdx,rsi
 inv SetDlgItemTextW,rbx,201,+regbuf
 inv SetDlgItemTextW,rbx,202,+inst_dir
 CHKSET O_ASSOC,assoc
 CHKSET O_DESK,desk
 CHKSET O_MENU,menu
 CHKSET O_AUTO,auto
 call inst_state           # there already: say what this will do
 mov esi,eax
 test eax,eax
 jz 7f
 cmp eax,2
 je 6f
 inv u8w,+curver
 mov r12,rax
 STR rcx,"설치된 버전 %s → 새 버전 %s"
 cmp esi,1
 je 3f
 STR rcx,"설치된 버전 %s → 이전 버전 %s"
3: call u8w
 inv wsprintfW,+titlebuf,rax,+regbuf,r12
 inv SetDlgItemTextW,rbx,205,+titlebuf
 cmp esi,1
 jne 7f
 DTEXT 1,"업데이트"
 jmp 7f
6: DTEXT 205,"이미 설치되어 있습니다. 바꿀 항목을 고르세요."
 DTEXT 1,"적용"
7: mov eax,1
 LEAVE_
5: cmp edi,2
 je 8f
 cmp edi,204
 jne 55f
 inv pick_folder,rbx
 jmp 9f
55: cmp edi,1
 jne 9f
 inv take_path,rbx
 test eax,eax
 jz 9f
 CHKGET O_ASSOC,assoc
 CHKGET O_DESK,desk
 CHKGET O_MENU,menu
 CHKGET O_AUTO,auto
 call do_install
 test eax,eax
 jz 9f                     # do_install said why
 inv EndDialog,rbx,1
 jmp 9f
8: inv EndDialog,rbx,0
9: mov eax,1
 LEAVE_
PROC run_setup
 call install_paths
 cmp dword ptr [rip+su_quiet],0
 je 1f
 .irp o,assoc,desk,menu,auto # as chosen before; everything at first
 STR rdx,"opt_\o"
 inv reg_getd,+k_app,rdx,1
 mov [rip+opt_\o],eax
 .endr
 call do_install
 xor eax,1
 inv ExitProcess,rax
1:
 call InitCommonControls
 inv DialogBoxIndirectParamW,[rip+hinst],+dlg_setup,0,+setup_proc,0
 mov qword ptr [rip+hwnd],0
 cmp eax,1
 jne 9f
 inv ShellExecuteW,0,0,+inst_exe,0,+inst_dir,1
 cmp dword ptr [rip+opt_assoc],0
 je 9f
 call is_default
 test eax,eax
 jnz 9f
 # only the user may change the default program: show where
 STR rcx,"설치했습니다.\n\nWindows에서는 기본 PDF 앱을 사용자가 직접 골라야 합니다.\n확인을 누르면 설정 화면이 열립니다. 여기서 .pdf의 기본 앱을 INK PDF로 선택하세요."
 mov esi,0x10041
 call ask
 cmp eax,1
 jne 9f
 STR rcx,"ms-settings:defaultapps?registeredAppUser=INK%20PDF"
 call u8w
 mov r8,rax
 inv ShellExecuteW,0,0,r8,0,0,1
9: LEAVE_
PROC run_uninstall
 call install_paths
 cmp dword ptr [rip+su_quiet],0
 je 2f
 cmp word ptr [rip+old_exe],0 # not installed
 je 7f
2: STR rcx,"InkPdfViewer"
 call u8w
 inv FindWindowW,rax,0
 test rax,rax
 jz 3f
 cmp dword ptr [rip+su_quiet],0
 jne 7f
 STR rcx,"실행 중인 INK PDF 창을 모두 닫은 다음 다시 시도를 누르세요."
 mov esi,0x10035            # retry / cancel
 call ask
 cmp eax,4
 je 2b
 LEAVE_
7: inv ExitProcess,1
3: cmp dword ptr [rip+su_quiet],0
 jne 4f
 STR rcx,"INK PDF를 제거할까요?\n\nPDF 문서는 지워지지 않습니다."
 mov esi,0x10024
 call ask
 cmp eax,6
 jne 9f
4: inv assoc,0
 inv shortcut,0x10,0
 inv shortcut,2,0
 inv reg_kill,+k_uninst
 inv reg_kill,+k_app
 inv cleanup,+inst_exe,+inst_dir
 STR rcx,"INK PDF를 제거했습니다."
 mov esi,0x10040
 call ask
9: LEAVE_
PROC ask                   # rcx = UTF-8 text, esi = MessageBox flags -> eax (0 when quiet)
 xor eax,eax
 cmp dword ptr [rip+su_quiet],0
 jne 9f
 call u8w
 mov rbx,rax
 inv u8w,+appname
 mov r8,rax
 inv MessageBoxW,[rip+hwnd],rbx,r8,rsi
9: LEAVE_
# setup_main: rcx = argv, edx = argc. eax = 1 when the process did setup work only
PROC setup_main
 mov rbx,rcx
 mov edi,edx
 inv GetModuleFileNameW,0,+self_path,1000
 cmp edi,2
 jb 4f
 je 1f
 STR rcx,"/quiet"           # behind /install or /uninstall
 call u8w
 inv lstrcmpiW,[rbx+16],rax
 test eax,eax
 jnz 1f
 mov dword ptr [rip+su_quiet],1
1: STR rcx,"/uninstall"
 call u8w
 mov rdx,rax
 inv lstrcmpiW,[rbx+8],rdx
 test eax,eax
 jnz 2f
 call run_uninstall
 jmp 8f
2: STR rcx,"/install"
 call u8w
 mov rdx,rax
 inv lstrcmpiW,[rbx+8],rdx
 test eax,eax
 jz 7f
 jmp 9f
4: lea rcx,[rip+self_path]  # "...setup..." as file name
 call base_name
5: xor ecx,ecx
 mov rdx,0x7075746573       # "setup"
6: movzx r8d,word ptr [rax+rcx*2]
 or r8d,0x20
 movzx r9d,dl
 shr rdx,8
 cmp r8d,r9d
 jne 65f
 inc ecx
 cmp ecx,5
 jb 6b
 call setup_latest         # a newer installer is there: that one takes over
 test eax,eax
 jnz 8f
7: call run_setup
8: mov eax,1
 LEAVE_
65: add rax,2
 cmp word ptr [rax-2],0
 jne 5b
9: mov dword ptr [rip+su_quiet],0 # the viewer shows its messages
 xor eax,eax
 LEAVE_
