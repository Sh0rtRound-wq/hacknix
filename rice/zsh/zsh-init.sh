setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY

qcopy() {
    if ! command -v wl-copy &> /dev/null; then
        echo "Error: 'wl-copy' is not installed. Please install wl-clipboard."
        return 1
    fi

    if ! command -v fzf &> /dev/null; then
        echo "Error: 'fzf' is not installed. Please install fzf."
        return 1
    fi

    local PREVIEW_CMD="cat {}"
    if command -v bat &> /dev/null; then
        PREVIEW_CMD="bat --style=numbers --color=always {}"
    elif command -v batcat &> /dev/null; then
        PREVIEW_CMD="batcat --style=numbers --color=always {}"
    fi

    local selected_files
    selected_files=$(find . -type f -not -path "*/\.git/*" 2>/dev/null | fzf --multi \
        --layout=reverse \
        --preview="$PREVIEW_CMD" \
        --preview-window=right:60%:wrap \
        --prompt="Select files > " \
        --header="Use ARROW KEYS to navigate. Press TAB to select files, ENTER to copy to clipboard, ESC to cancel.")

    if [[ -z "$selected_files" ]]; then
        echo "No files selected. Exited qcopy."
        return 0
    fi

    local temp_file
    temp_file=$(mktemp)

    while IFS= read -r file; do
        local clean_file="${file#./}"
        echo "file name: $clean_file" >> "$temp_file"
        echo "file contents:" >> "$temp_file"
        cat "$file" >> "$temp_file"
        echo -e "\n----------------------------------------\n" >> "$temp_file"
    done <<< "$selected_files"

    cat "$temp_file" | wl-copy

    local file_count=$(echo "$selected_files" | wc -l)
    echo "Success! Copied $file_count file(s) to your Wayland clipboard."

    rm -f "$temp_file"
}

function fetch() {
    local color_file="/tmp/qs_colors.json"
    local config_path="/tmp/qs_fastfetch.jsonc"

    # Print a random Yu-Gi-Oh card and capture to file for sizing.
    # Some art files store the ESC byte as the U+241B placeholder instead of a
    # real 0x1b; normalize it so both rendering and the width-measure work.
    art_file=$(find "@YUGIOH_ASCII@" -name '*.txt' | shuf -n1)
    sed 's/\xe2\x90\x9b/\x1b/g' "$art_file" | tee /tmp/art_sprite.txt
    local art_height art_width art_col
    art_height=$(wc -l < /tmp/art_sprite.txt)
    art_width=$(sed 's/\x1b\[[0-9;]*[mGKHFJlh]//g' /tmp/art_sprite.txt \
                 | awk '{print length}' | sort -n | tail -1)
    art_col=$(( art_width + 4 ))

    if [ "$color_file" -nt "$config_path" ] || [ ! -f "$config_path" ] \
       || ! grep -q 'yugioh-fetch v3' "$config_path" 2>/dev/null; then
        local c_blue=$(grep -E '"blue"\s*:\s*"[^"]+"' "$color_file" 2>/dev/null | cut -d '"' -f 4)
        c_blue=${c_blue:-"#89b4fa"}

        local c_sapphire=$(grep -E '"sapphire"\s*:\s*"[^"]+"' "$color_file" 2>/dev/null | cut -d '"' -f 4)
        c_sapphire=${c_sapphire:-"#74c7ec"}

        local c_teal=$(grep -E '"teal"\s*:\s*"[^"]+"' "$color_file" 2>/dev/null | cut -d '"' -f 4)
        c_teal=${c_teal:-"#94e2d5"}

        local c_mauve=$(grep -E '"mauve"\s*:\s*"[^"]+"' "$color_file" 2>/dev/null | cut -d '"' -f 4)
        c_mauve=${c_mauve:-"#cba6f7"}

        local c_text=$(grep -E '"text"\s*:\s*"[^"]+"' "$color_file" 2>/dev/null | cut -d '"' -f 4)
        c_text=${c_text:-"#cdd6f4"}

        local palette_hexes=()
        for col in red peach yellow green sapphire mauve pink; do
            local val=$(grep -E "\"$col\"\s*:\s*\"[^\"]+\"" "$color_file" 2>/dev/null | cut -d '"' -f 4)
            case $col in
                red)     val=${val:-"#f38ba8"} ;;
                peach)   val=${val:-"#fab387"} ;;
                yellow)  val=${val:-"#f9e2af"} ;;
                green)   val=${val:-"#a6e3a1"} ;;
                sapphire) val=${val:-"#74c7ec"} ;;
                mauve)   val=${val:-"#cba6f7"} ;;
                pink)    val=${val:-"#f5c2e7"} ;;
            esac
            palette_hexes+=("$val")
        done

        local palette_str=""
        for hex in "${palette_hexes[@]}"; do
            hex="${hex//\#/}"
            local r=$((16#${hex:0:2}))
            local g=$((16#${hex:2:2}))
            local b=$((16#${hex:4:2}))
            palette_str+="\\\\e[38;2;${r};${g};${b}m● \\\\e[0m"
        done

        cat > "$config_path" <<EOF
// yugioh-fetch v3
{
  "\$schema": "https://github.com/fastfetch-cli/fastfetch/raw/master/doc/json_schema.json",
  "display": {
    "separator": "  ",
    "color": { "separator": "$c_text" }
  },
  "modules": [
    "break",
    { "type": "title", "format": "{1}", "color": { "user": "$c_blue" } },
    "break",
    { "type": "command", "key": "󱄅 os ", "keyColor": "$c_blue", "text": ". /etc/os-release; printf '%s %s' \$NAME \$VERSION_ID" },
    { "type": "command", "key": " cpu", "keyColor": "$c_sapphire", "text": "awk -F': ' '/model name/{print \$2; exit}' /proc/cpuinfo | sed 's/Intel(R) Core(TM) //'" },
    { "type": "command", "key": "󰘚 ram", "keyColor": "$c_teal", "text": "free -b | awk '/Mem:/{printf \"%.1f/%.1fG (%d%%)\", \$3/1073741824, \$2/1073741824, \$3*100/\$2}'" },
    { "type": "command", "key": " sh ", "keyColor": "$c_mauve", "text": "basename \$SHELL" },
    { "type": "command", "key": " kern", "keyColor": "$c_blue",     "text": "uname -r" },
    { "type": "uptime",  "key": " up  ", "keyColor": "$c_sapphire", "format": "{days}d {hours}h {minutes}m" },
    { "type": "packages","key": " pkgs", "keyColor": "$c_teal",     "format": "{nix-system}+{nix-user} nix" },
    { "type": "terminal","key": " term", "keyColor": "$c_mauve" },
    { "type": "de",      "key": " wm  ", "keyColor": "$c_blue" },
    { "type": "gpu",     "key": " gpu ", "keyColor": "$c_sapphire", "format": "{name}" },
    { "type": "command", "key": " disk", "keyColor": "$c_teal",     "text": "df -h / | awk 'NR==2{print \$3\"/\"\$2\" (\"\$5\")\"}'" },
    { "type": "command", "key": " ip  ", "keyColor": "$c_mauve",    "text": "ip -4 -o addr show scope global | awk '{print \$4}' | cut -d/ -f1 | head -n1" },
    "break",
    { "type": "command", "key": " ", "text": "echo -e '$palette_str'" }
  ]
}
EOF
    fi

    # Run fastfetch in a PTY so it sees a real terminal and outputs colors.
    # The card is already on screen; the stats are written to its right, wrapped
    # to the free column band so they never run past the right edge. Only if the
    # window is too narrow to hold a usable band do they go below the card.
    # Either way the card only ever occupies columns 0..art_width, so card
    # colour can never land to the right of the stats text.
    local term_cols="${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}"
    python3 - "$config_path" "$art_height" "$art_col" "$term_cols" <<'PYEOF'
import pty, os, sys, re, shutil

config_path = sys.argv[1]
art_height  = int(sys.argv[2])
art_col     = int(sys.argv[3])
try:
    term_width = int(sys.argv[4])
except (IndexError, ValueError):
    term_width = shutil.get_terminal_size((80, 24)).columns

master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.close(master)
    os.dup2(slave, 1)
    os.close(slave)
    os.execvp('fastfetch', ['fastfetch', '-c', config_path, '--logo', 'none'])
    os._exit(1)

os.close(slave)
buf = b''
while True:
    try:
        chunk = os.read(master, 4096)
        if not chunk:
            break
        buf += chunk
    except OSError:
        break
os.close(master)
os.waitpid(pid, 0)

ff_lines = [l.rstrip(b'\r').decode('utf-8', 'replace') for l in buf.split(b'\n')]

sgr   = re.compile('\x1b\\[[0-9;]*m')
avail = term_width - art_col

out = sys.stdout.buffer

if avail >= 20:
    # Wrap each stats line into rows of at most `avail` columns, carrying the
    # active SGR colour across the wrap, then lay the rows beside the card.
    rows = []
    for line in ff_lines:
        cur, width, prefix = [], 0, ''
        for m in re.finditer('\x1b\\[[0-9;]*m|.', line):
            tok = m.group(0)
            if sgr.fullmatch(tok):
                prefix = '' if tok in ('\x1b[0m', '\x1b[m') else tok
                cur.append(tok)
            else:
                if width >= avail:
                    rows.append(''.join(cur) + '\x1b[0m')
                    cur = [prefix] if prefix else []
                    width = 0
                cur.append(tok)
                width += 1
        rows.append(''.join(cur) + '\x1b[0m')

    out.write(f'\x1b[{art_height}A'.encode())
    for row in rows:
        out.write(f'\x1b[{art_col}G'.encode() + row.encode() + b'\n')
    remaining = art_height - len(rows)
    if remaining > 0:
        out.write(f'\x1b[{remaining}B'.encode())
else:
    # Window too narrow for a usable stats column: print below the card.
    out.write(('\n'.join(ff_lines)).encode())
out.flush()
PYEOF
}

pasteimg() {
    local name="${1:-clipboard.png}"
    [[ "$name" != *.png ]] && name="$name.png"
    wl-paste --type image/png | sudo tee "$name" > /dev/null
}

fetch
