Set WshShell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

' Dynamically detect the directory where this script is located
projectDir = fso.GetParentFolderName(WScript.ScriptFullName)
WshShell.CurrentDirectory = projectDir

targetPort = 8080
targetUrl = "http://localhost:" & targetPort

' Check if Tally server is already responding on port 8080
serverRunning = False
On Error Resume Next
Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
http.Open "GET", targetUrl, False
http.setTimeouts 800, 800, 800, 800
http.Send
If Err.Number = 0 Then
    serverRunning = True
End If
On Error GoTo 0

' If server is not running, start Node.js server in the background (hidden window)
If Not serverRunning Then
    WshShell.Run "cmd /c node server.js", 0, False
    
    ' Active polling loop: Wait until web server responds (max 5 seconds)
    For i = 1 To 20
        WScript.Sleep 250
        On Error Resume Next
        Set httpCheck = CreateObject("MSXML2.ServerXMLHTTP.6.0")
        httpCheck.Open "GET", targetUrl, False
        httpCheck.setTimeouts 500, 500, 500, 500
        httpCheck.Send
        If Err.Number = 0 Then
            Exit For
        End If
        On Error GoTo 0
    Next
End If

' Launch in standalone desktop application window mode (no browser address bar)
chromePath = "C:\Program Files\Google\Chrome\Application\chrome.exe"
chromeUserPath = WshShell.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Google\Chrome\Application\chrome.exe"
edgePath = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

If fso.FileExists(chromePath) Then
    WshShell.Run """" & chromePath & """ --app=" & targetUrl, 1, False
ElseIf fso.FileExists(chromeUserPath) Then
    WshShell.Run """" & chromeUserPath & """ --app=" & targetUrl, 1, False
ElseIf fso.FileExists(edgePath) Then
    WshShell.Run """" & edgePath & """ --app=" & targetUrl, 1, False
Else
    WshShell.Run targetUrl, 1, False
End If
