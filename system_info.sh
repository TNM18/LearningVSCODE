#!/usr/bin/env bash

# Read-only Linux/macOS system inventory. Optional utilities are skipped gracefully.

section() {
    printf '\n== %s ==\n' "$1"
}

show_command() {
    local description=$1
    shift

    if command -v "$1" >/dev/null 2>&1; then
        printf '%s\n' "$description"
        "$@" 2>&1 || printf '[Unable to collect this information]\n'
    else
        printf '%s\n' "$description" '[Command unavailable]'
    fi
}

show_file() {
    local description=$1
    local file=$2

    printf '%s\n' "$description"
    if [[ -r "$file" ]]; then
        cat "$file"
    else
        printf '[Not available]\n'
    fi
}

OS_NAME=$(uname -s 2>/dev/null || printf 'Unknown')
printf '%s System Information\nCollected: %s\n' "$OS_NAME" "$(date 2>/dev/null || printf 'unknown')"

section 'Host'
show_command 'Hostname:' hostname
show_command 'Current user:' id
show_command 'System and kernel:' uname -a
show_command 'Uptime:' uptime

section 'Operating System'
if [[ -r /etc/os-release ]]; then
    show_file 'Distribution details (/etc/os-release):' /etc/os-release
elif [[ "$OS_NAME" == 'Darwin' ]]; then
    show_command 'macOS version:' sw_vers
else
    printf '[Operating system details unavailable]\n'
fi

section 'CPU'
case "$OS_NAME" in
    Darwin)
        show_command 'CPU model:' sysctl -n machdep.cpu.brand_string
        show_command 'Logical CPU count:' sysctl -n hw.logicalcpu
        ;;
    *)
        if command -v lscpu >/dev/null 2>&1; then
            lscpu
        elif [[ -r /proc/cpuinfo ]]; then
            awk -F: '/^(model name|Hardware|Processor|cpu cores)[[:space:]]*:/ {
                sub(/^[[:space:]]+/, "", $2)
                print $1 ": " $2
            }' /proc/cpuinfo
        else
            cpu_model=''
            if command -v sysctl >/dev/null 2>&1; then
                cpu_model=$(sysctl -n machdep.cpu.brand_string 2>/dev/null) ||
                    cpu_model=$(sysctl -n hw.model 2>/dev/null) || true
            fi
            if [[ -n "$cpu_model" ]]; then
                printf 'CPU model: %s\n' "$cpu_model"
            else
                processor_arch=$(uname -p 2>/dev/null || printf 'unknown')
                if [[ -n "$processor_arch" && "$processor_arch" != 'unknown' ]]; then
                    printf 'Processor architecture: %s\n' "$processor_arch"
                fi
            fi
            if command -v getconf >/dev/null 2>&1; then
                show_command 'Logical CPU count:' getconf _NPROCESSORS_ONLN
            elif command -v sysctl >/dev/null 2>&1; then
                show_command 'Logical CPU count:' sysctl -n hw.ncpu
            elif [[ -z "$cpu_model" ]]; then
                printf '[CPU details unavailable]\n'
            fi
        fi
        ;;
esac

section 'Memory'
case "$OS_NAME" in
    Darwin)
        memory_bytes=$(sysctl -n hw.memsize 2>/dev/null) || memory_bytes=''
        if [[ "$memory_bytes" =~ ^[0-9]+$ ]]; then
            awk -v bytes="$memory_bytes" \
                'BEGIN { printf "Physical memory: %.2f GiB\n", bytes / 1073741824 }'
        else
            show_command 'Physical memory:' sysctl -n hw.memsize
        fi

        if command -v vm_stat >/dev/null 2>&1; then
            vm_stat | awk '
                function human(bytes) {
                    if (bytes >= 1073741824) {
                        return sprintf("%.2f GiB", bytes / 1073741824)
                    }
                    return sprintf("%.0f MiB", bytes / 1048576)
                }
                /page size of/ {
                    sub(/^.*page size of /, "")
                    sub(/ bytes.*$/, "")
                    page_size = $0 + 0
                    next
                }
                /^Pages (free|active|inactive|speculative|throttled|wired down|purgeable|stored in compressor|occupied by compressor):/ &&
                    page_size > 0 {
                    label = $0
                    sub(/:.*/, "", label)
                    value = $NF
                    gsub(/\./, "", value)
                    if (value ~ /^[0-9]+$/) {
                        printf "%s: %s\n", label, human(value * page_size)
                    }
                }
            '
        else
            printf '[vm_stat unavailable]\n'
        fi
        ;;
    *)
        if command -v free >/dev/null 2>&1; then
            free -h
        elif [[ -r /proc/meminfo ]]; then
            awk '
                function human(bytes) {
                    if (bytes >= 1073741824) {
                        return sprintf("%.2f GiB", bytes / 1073741824)
                    }
                    return sprintf("%.0f MiB", bytes / 1048576)
                }
                /^(MemTotal|MemFree|MemAvailable|SwapTotal|SwapFree):/ {
                    label = $1
                    sub(/:$/, "", label)
                    printf "%s: %s\n", label, human($2 * 1024)
                }
            ' /proc/meminfo
        else
            printf '[Memory details unavailable]\n'
        fi
        ;;
esac

section 'Storage'
case "$OS_NAME" in
    Darwin)
        show_command 'Disk devices:' diskutil list
        ;;
    *)
        if command -v lsblk >/dev/null 2>&1; then
            lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS 2>&1 || lsblk 2>&1
        else
            printf '[lsblk unavailable]\n'
        fi
        ;;
esac
show_command 'Mounted filesystems:' df -h

section 'Network'
if command -v ip >/dev/null 2>&1; then
    ip -brief address 2>&1 || ip address 2>&1
elif command -v ifconfig >/dev/null 2>&1; then
    ifconfig -a 2>&1
else
    printf '[No supported network inspection command found]\n'
fi

section 'Environment'
show_command 'Shell:' sh -c 'printf "%s\n" "${SHELL:-unknown}"'
show_command 'Process count:' sh -c 'ps -e | awk "NR > 1 { count++ } END { print count+0 }"'

printf '\nCollection complete.\n'