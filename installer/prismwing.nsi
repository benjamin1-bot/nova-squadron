; Prismwing – Windows-Installer (NSIS). Installiert ohne Adminrechte nach %LOCALAPPDATA%\Prismwing,
; legt Desktop- und Startmenü-Verknüpfung an und registriert einen Deinstaller.
Unicode true
!include "MUI2.nsh"
Name "Prismwing"
OutFile "../Prismwing-Setup.exe"
InstallDir "$LOCALAPPDATA\Prismwing"
RequestExecutionLevel user
SetCompressor /SOLID lzma
!define MUI_ICON "prismwing.ico"
!define MUI_UNICON "prismwing.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\Prismwing.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Prismwing jetzt starten"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "German"

Section "Prismwing"
  SetOutPath "$INSTDIR"
  File "../win/Prismwing.exe"
  File "../win/LIESMICH.txt"
  File "prismwing.ico"
  CreateShortcut "$DESKTOP\Prismwing.lnk" "$INSTDIR\Prismwing.exe" "" "$INSTDIR\prismwing.ico"
  CreateDirectory "$SMPROGRAMS\Prismwing"
  CreateShortcut "$SMPROGRAMS\Prismwing\Prismwing.lnk" "$INSTDIR\Prismwing.exe" "" "$INSTDIR\prismwing.ico"
  CreateShortcut "$SMPROGRAMS\Prismwing\Prismwing deinstallieren.lnk" "$INSTDIR\Uninstall.exe"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Prismwing" "DisplayName" "Prismwing"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Prismwing" "UninstallString" "$\"$INSTDIR\Uninstall.exe$\""
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Prismwing" "DisplayIcon" "$INSTDIR\prismwing.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Prismwing" "Publisher" "benjamin1-bot"
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Prismwing.lnk"
  RMDir /r "$SMPROGRAMS\Prismwing"
  Delete "$INSTDIR\Prismwing.exe"
  Delete "$INSTDIR\LIESMICH.txt"
  Delete "$INSTDIR\prismwing.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Prismwing"
SectionEnd
