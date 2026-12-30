# Your folder, branch and anything worth knowing, in blocks. You type underneath.
# To go back to the prompt you had, delete this file.
function fish_prompt
    set -l code $status
    set -l took $CMD_DURATION

    # Pure, which comes with CachyOS, adds an empty line of its own
    functions --erase _pure_prompt_new_line 2>/dev/null

    # A gap above, but not at the top of a new window
    set -q __unfold_prompted; and echo
    set -g __unfold_prompted

    set -l folder (prompt_pwd --dir-length=0)
    if test (string length -- $folder) -gt (math "floor($COLUMNS / 2)")
        set folder (prompt_pwd --dir-length=1 --full-length-dirs=1)
    end
    __unfold_block B08CFF $folder

    # On another machine
    set -q SSH_TTY; and __unfold_block FF6B97 (prompt_hostname)

    # Green when there's nothing to commit, yellow with how many files have changed
    if command -q git
        set -l changes (command git --no-optional-locks status --porcelain 2>/dev/null)
        if test $status -eq 0
            set -l branch (command git symbolic-ref --short HEAD 2>/dev/null; or command git rev-parse --short HEAD 2>/dev/null)
            if set -q changes[1]
                __unfold_block FFD23F "$branch +"(count $changes)
            else
                __unfold_block 4FE0A0 "$branch"
            end
        end
    end

    set -q VIRTUAL_ENV; and __unfold_block FF8F4A (basename $VIRTUAL_ENV)

    # Anything over three seconds
    if test -n "$took" -a "$took" -gt 3000
        set -l seconds (math "round($took / 1000)")
        if test $seconds -lt 60
            __unfold_block 58B4FF $seconds"s"
        else if test $seconds -lt 3600
            __unfold_block 58B4FF (math "floor($seconds / 60)")"m "(math "$seconds % 60")"s"
        else
            __unfold_block 58B4FF (math "floor($seconds / 3600)")"h "(math "floor($seconds % 3600 / 60)")"m"
        end
    end

    test $code -ne 0; and __unfold_block FF5A5A $code

    echo
    set_color (test $code -eq 0; and echo magenta; or echo red)
    echo -n '❯ '
    set_color normal
end

function __unfold_block --argument-names colour words
    set_color --bold --background $colour 120C20
    echo -n " $words "
    set_color normal
    echo -n ' '
end

# Pure's is off to the side, and this doesn't need one
function fish_right_prompt
end

# Python environments would print their name in front otherwise
set -g VIRTUAL_ENV_DISABLE_PROMPT 1
