@echo off
rem Builds "ACX Raid Macro.exe" with the C# compiler that ships with Windows. Nothing to install.
cd /d "%~dp0"
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
"%CSC%" /nologo /target:winexe /optimize+ /platform:anycpu /out:"..\ACX Raid Macro.exe" /win32icon:logo.ico /resource:logo.png,AcxRaidMacro.logo.png /r:System.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll Core.cs DefaultProfile.cs MainForm.cs HelpForm.cs
if errorlevel 1 (echo BUILD FAILED) else (echo Built "ACX Raid Macro.exe")
