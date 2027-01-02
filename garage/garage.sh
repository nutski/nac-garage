#!/bin/bash
cd "$(dirname "$0")" || exit 1
tool=tools/garage.py
check='import sys; sys.exit(sys.version_info < (3, 10))'
if [[ $1 == --window ]]; then
    shift
    tool=tools/window.py
    check="import tkinter; $check"
elif [[ $1 == --mods ]]; then
    shift
    tool=../tools/nac-mods/mods.py
fi

# Finder may omit both Homebrew and python.org from PATH.
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
launch() {
    local python=$1
    shift
    if "$python" -I -c "$check" >/dev/null 2>&1; then
        exec "$python" -I -X utf8 "$tool" "$@"
    fi
}

for python in python3 /Library/Frameworks/Python.framework/Versions/{Current,3.*}/bin/python3 /opt/homebrew/bin/python3 /usr/local/bin/python3; do
    launch "$python" "$@"
done

if [[ $tool == tools/window.py && -t 0 ]] && command -v brew >/dev/null 2>&1; then
    echo 'Garage needs Python 3.10 or later with Tkinter. Installation requires internet access.'
    if read -r -p 'Install Python and Tkinter with Homebrew now? [y/N] ' answer; then
        case "$answer" in
            y|Y|[Yy][Ee][Ss])
                if brew install python python-tk; then
                    launch "$(brew --prefix python)/bin/python3" "$@"
                    echo 'The Homebrew Python could not load Tkinter.' >&2
                else
                    echo 'Homebrew installation failed.' >&2
                fi
                ;;
        esac
    fi
fi

echo 'Install Python 3.10 or later from https://www.python.org/downloads/macos/ and try again.' >&2
if [[ $tool == tools/window.py ]]; then
    echo 'The installer window also needs Tkinter, included with the python.org installer.' >&2
    if [[ -t 0 ]]; then read -r -p 'Press Return to close.'; fi
fi
exit 1
