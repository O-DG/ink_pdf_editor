# ============================================================================
#  rsrc.s - resource section: version information and the manifest that selects the
#  themed common controls. The icon images are in icon.s (made by tools/make_icon.py)
# ============================================================================
.section .rsrc,"dr"
 .p2align 4
.macro RDIR n                  # IMAGE_RESOURCE_DIRECTORY with n id entries
 .long 0,0,0
 .short 0,\n
.endm
.macro RSUB id,lbl             # entry -> subdirectory
 .long \id,0x80000000+(\lbl-rs_root)
.endm
.macro RLEAF id,lbl            # entry -> data
 .long \id,\lbl-rs_root
.endm
.macro RDATA lbl,from,to
\lbl: .rva \from
 .long \to-\from,0,0
.endm
rs_root:
 RDIR 4
 RSUB 3,rs_icons
 RSUB 14,rs_groups
 RSUB 16,rs_versions
 RSUB 24,rs_manifests
rs_groups: RDIR 1
 RSUB 1,rs_g1
rs_versions: RDIR 1
 RSUB 1,rs_v1
rs_manifests: RDIR 1
 RSUB 1,rs_m1
rs_g1: RDIR 1
 RLEAF 1033,rs_dg
rs_v1: RDIR 1
 RLEAF 1033,rs_dv
rs_m1: RDIR 1
 RLEAF 1033,rs_dm
 RDATA rs_dg,icgrp,icgrp_end
 RDATA rs_dv,verinfo,verinfo_end
 RDATA rs_dm,manif,manif_end
# version information, shown by Explorer and by "open with". Tools that find no FileVersion text
# (PowerShell, .NET) take all of it for missing, so the numbers of version.s are there as text too
.macro VDIGITS n               # up to 999, as UTF-16 digits
 .if \n>=100
 .short '0'+(\n)/100
 .endif
 .if \n>=10
 .short '0'+((\n)/10)%10
 .endif
 .short '0'+(\n)%10
.endm
 .p2align 2
 .p2align 2
verinfo: .short verinfo_end-verinfo,52,0
 .short 'V','S','_','V','E','R','S','I','O','N','_','I','N','F','O',0
 .p2align 2
 .long 0xFEEF04BD,0x10000
 .short VER_MINOR,VER_MAJOR,0,VER_PATCH
 .short VER_MINOR,VER_MAJOR,0,VER_PATCH
 .long 0x3F,0,0x40004,1,0,0,0
 .p2align 2
vi_sfi: .short vi_sfi_end-vi_sfi,0,1
 .short 'S','t','r','i','n','g','F','i','l','e','I','n','f','o',0
 .p2align 2
 .p2align 2
vi_tab: .short vi_tab_end-vi_tab,0,1
 .short '0','4','0','9','0','4','B','0',0
 .p2align 2
 .p2align 2
vi_a: .short vi_a_end-vi_a,(vi_a_z-vi_a_v)/2,1
 .short 'C','o','m','p','a','n','y','N','a','m','e',0
 .p2align 2
vi_a_v:
 .short 'O','-','D','G',0
vi_a_z:
vi_a_end:
 .p2align 2
vi_b: .short vi_b_end-vi_b,(vi_b_z-vi_b_v)/2,1
 .short 'F','i','l','e','D','e','s','c','r','i','p','t','i','o','n',0
 .p2align 2
vi_b_v:
 .short 'I','N','K',' ','P','D','F',0
vi_b_z:
vi_b_end:
 .p2align 2
vi_c: .short vi_c_end-vi_c,(vi_c_z-vi_c_v)/2,1
 .short 'F','i','l','e','V','e','r','s','i','o','n',0
 .p2align 2
vi_c_v:
 VDIGITS VER_MAJOR
 .short '.'
 VDIGITS VER_MINOR
 .short '.'
 VDIGITS VER_PATCH
 .short 0
vi_c_z:
vi_c_end:
 .p2align 2
vi_d: .short vi_d_end-vi_d,(vi_d_z-vi_d_v)/2,1
 .short 'I','n','t','e','r','n','a','l','N','a','m','e',0
 .p2align 2
vi_d_v:
 .short 'i','n','k','p','d','f',0
vi_d_z:
vi_d_end:
 .p2align 2
vi_e: .short vi_e_end-vi_e,(vi_e_z-vi_e_v)/2,1
 .short 'L','e','g','a','l','C','o','p','y','r','i','g','h','t',0
 .p2align 2
vi_e_v:
 .short 'O','-','D','G',',',' ','A','p','a','c','h','e',' ','L','i','c','e','n','s','e',' ','2','.','0',0
vi_e_z:
vi_e_end:
 .p2align 2
vi_f: .short vi_f_end-vi_f,(vi_f_z-vi_f_v)/2,1
 .short 'O','r','i','g','i','n','a','l','F','i','l','e','n','a','m','e',0
 .p2align 2
vi_f_v:
 .short 'i','n','k','p','d','f','.','e','x','e',0
vi_f_z:
vi_f_end:
 .p2align 2
vi_g: .short vi_g_end-vi_g,(vi_g_z-vi_g_v)/2,1
 .short 'P','r','o','d','u','c','t','N','a','m','e',0
 .p2align 2
vi_g_v:
 .short 'I','N','K',' ','P','D','F',0
vi_g_z:
vi_g_end:
 .p2align 2
vi_h: .short vi_h_end-vi_h,(vi_h_z-vi_h_v)/2,1
 .short 'P','r','o','d','u','c','t','V','e','r','s','i','o','n',0
 .p2align 2
vi_h_v:
 VDIGITS VER_MAJOR
 .short '.'
 VDIGITS VER_MINOR
 .short '.'
 VDIGITS VER_PATCH
 .short 0
vi_h_z:
vi_h_end:
vi_tab_end:
vi_sfi_end:
 .p2align 2
vi_vfi: .short vi_vfi_end-vi_vfi,0,1
 .short 'V','a','r','F','i','l','e','I','n','f','o',0
 .p2align 2
 .p2align 2
vi_tr: .short vi_tr_end-vi_tr,4,0
 .short 'T','r','a','n','s','l','a','t','i','o','n',0
 .p2align 2
 .short 0x409,0x4B0
vi_tr_end:
vi_vfi_end:
verinfo_end:
manif: .ascii "<?xml version=\"1.0\" encoding=\"UTF-8\"?><assembly xmlns=\"urn:schemas-microsoft-com:asm.v1\" manifestVersion=\"1.0\"><trustInfo xmlns=\"urn:schemas-microsoft-com:asm.v3\"><security><requestedPrivileges><requestedExecutionLevel level=\"asInvoker\" uiAccess=\"false\"/></requestedPrivileges></security></trustInfo><dependency><dependentAssembly><assemblyIdentity type=\"win32\" name=\"Microsoft.Windows.Common-Controls\" version=\"6.0.0.0\" processorArchitecture=\"*\" publicKeyToken=\"6595b64144ccf1df\" language=\"*\"/></dependentAssembly></dependency><compatibility xmlns=\"urn:schemas-microsoft-com:compatibility.v1\"><application><supportedOS Id=\"{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}\"/></application></compatibility></assembly>"
manif_end:
 .p2align 4
