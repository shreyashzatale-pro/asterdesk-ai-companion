on run
    try
        do shell script "/usr/bin/pgrep -x AsterDesk >/dev/null 2>&1"
        do shell script "/usr/bin/open -g 'asterdesk://toggle'"
    on error
        set appPath to (POSIX path of (path to home folder)) & "Applications/AsterDesk.app"
        do shell script "/usr/bin/open -a " & quoted form of appPath
        delay 1
        do shell script "/usr/bin/open -g 'asterdesk://wake'"
    end try
end run
