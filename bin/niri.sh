#!/usr/bin/sh
until [ -w /dev/dri/renderD128 ]; do :; done

# Update niri's completion in the background and only if required.
{
    niri_completion_file="${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/niri"
    if [ ! -e "$niri_completion_file" ] || [ "$(command -v niri)" -nt "$niri_completion_file" ]; then
        mkdir -p "${niri_completion_file%/*}"
        niri completions bash > "$niri_completion_file.new" 2>/dev/null &&
            mv -f "$niri_completion_file.new" "$niri_completion_file"
    fi
} &

user_path="$HOME/bin"
user_path="$user_path:$HOME/bin/python/bin"
user_path="$user_path:$HOME/bin/cargo/bin"
user_path="$user_path:$HOME/bin/node/bin"
user_path="$user_path:$HOME/bin/node/node_modules/.bin"
user_path="$user_path:$HOME/.fzf/bin"
PATH="$user_path:$PATH:/sbin"
LANG=en_US.UTF-8
EDITOR=vim
BROWSER=brows
QT_QPA_PLATFORM=wayland
FZF_DEFAULT_OPTS='--exact --no-sort --bind=ctrl-u:page-up,ctrl-d:page-down,alt-o:print-query,ctrl-o:replace-query'
export PATH LANG EDITOR BROWSER QT_QPA_PLATFORM FZF_DEFAULT_OPTS

log_dir="$HOME/.local/share/niri/logs"
mkdir -p "$log_dir"
find "$log_dir" -type f -name "*.log" -printf '%T@ %p\n' | sort -nr | tail -n +3 | cut -d' ' -f2- | xargs rm -f

exec niri --session 2>&1 | tee -a "$log_dir/$(date +%Y-%m-%d-%H-%M-%S).log"
