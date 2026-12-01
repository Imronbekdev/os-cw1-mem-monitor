#!/usr/bin/env bash
# =====================================================================
# mem_monitor.sh - Memory and swap usage monitor
# Module : Operating Systems (5COSC041C) - CW1
# Purpose: Takes several samples of RAM and swap usage, logs each one,
#          and warns when usage goes over a threshold the user sets.
#          When a warning happens it also records the top memory-using
#          processes, so an admin can see WHAT is using the memory.
# Usage  : ./mem_monitor.sh THRESHOLD [SAMPLES] [INTERVAL]
#          THRESHOLD = warning level in percent (1-100), required
#          SAMPLES   = how many checks to take (1-100), default 5
#          INTERVAL  = seconds between checks (1-60), default 2
# Exit codes:
#          0 = finished, no threshold exceeded
#          1 = invalid input (wrong arguments)
#          2 = environment problem (missing command / cannot write log)
#          3 = finished, but at least one threshold was exceeded
# =====================================================================

# ---------- Settings (variables) -------------------------------------
LOG_FILE="./mem_monitor.log"     # where results are saved
DEFAULT_SAMPLES=5                # used if the user gives no SAMPLES
DEFAULT_INTERVAL=2               # used if the user gives no INTERVAL
REQUIRED_CMDS=(free awk ps sort head date sleep)   # OS tools we rely on
alert_count=0                    # counts how many warnings happened

# ---------- Functions -------------------------------------------------

# Prints how to use the script. Called when input is wrong.
usage() {
    echo "Usage: $0 THRESHOLD [SAMPLES] [INTERVAL]"
    echo "  THRESHOLD  warning level in % (1-100), e.g. 80"
    echo "  SAMPLES    number of checks (1-100), default $DEFAULT_SAMPLES"
    echo "  INTERVAL   seconds between checks (1-60), default $DEFAULT_INTERVAL"
    echo "Example: $0 80 5 2"
}

# Writes a message with a timestamp to the screen AND the log file.
# $1 = level (INFO / WARNING / ERROR), $2 = message text
log_message() {
    local level="$1"
    local text="$2"
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$level] $text"
    echo "$line"
    echo "$line" >> "$LOG_FILE"
}

# Checks that a value is a whole number inside a range.
# $1 = value, $2 = name (for the error message), $3 = min, $4 = max
# Returns 0 if valid, 1 if not.
validate_number() {
    local value="$1" name="$2" min="$3" max="$4"
    # Regular expression: only digits allowed (rejects "abc", "-5", "8.5")
    if ! [[ "$value" =~ ^[0-9]+$ ]]; then
        echo "ERROR: $name must be a whole number, got '$value'." >&2
        return 1
    fi
    # 10# forces base 10, so "08" is not read as an octal number
    if (( 10#$value < min || 10#$value > max )); then
        echo "ERROR: $name must be between $min and $max, got '$value'." >&2
        return 1
    fi
    return 0
}

# Makes sure every OS command the script needs is installed.
check_dependencies() {
    local cmd
    for cmd in "${REQUIRED_CMDS[@]}"; do
        if ! command -v "$cmd" > /dev/null 2>&1; then
            echo "ERROR: required command '$cmd' not found. Install it first." >&2
            exit 2
        fi
    done
}

# Returns RAM usage in %. Uses the "available" column of `free`, not
# "free", because Linux uses spare RAM as page cache, which the kernel
# can give back at any time. (total - available) is the real pressure.
get_ram_usage() {
    free -m | awk '/^Mem:/ { printf "%d", ($2 - $7) * 100 / $2 }'
}

# Returns swap usage in %, or "none" if the system has no swap space.
# Checking total = 0 first avoids a divide-by-zero error.
get_swap_usage() {
    free -m | awk '/^Swap:/ { if ($2 == 0) print "none"; else printf "%d", $3 * 100 / $2 }'
}

# Logs the 5 processes using the most memory (%MEM), so the warning
# says which programs are responsible.
log_top_processes() {
    log_message "INFO" "Top 5 processes by memory use:"
    ps -eo pid,comm,%mem --sort=-%mem | head -n 6 | while read -r line; do
        log_message "INFO" "    $line"
    done
}

# ---------- Main program ----------------------------------------------

# 1) Validate the input BEFORE doing anything else
if [[ $# -lt 1 || $# -gt 3 ]]; then
    echo "ERROR: expected 1 to 3 arguments, got $#." >&2
    usage
    exit 1
fi

THRESHOLD="$1"
SAMPLES="${2:-$DEFAULT_SAMPLES}"     # use default if not given
INTERVAL="${3:-$DEFAULT_INTERVAL}"

validate_number "$THRESHOLD" "THRESHOLD" 1 100 || { usage; exit 1; }
validate_number "$SAMPLES"   "SAMPLES"   1 100 || { usage; exit 1; }
validate_number "$INTERVAL"  "INTERVAL"  1 60  || { usage; exit 1; }
# Remove leading zeros (e.g. "080" -> 80) so later maths is safe
THRESHOLD=$((10#$THRESHOLD)); SAMPLES=$((10#$SAMPLES)); INTERVAL=$((10#$INTERVAL))

# 2) Check the environment
check_dependencies
if ! touch "$LOG_FILE" 2> /dev/null; then
    echo "ERROR: cannot write to log file '$LOG_FILE'. Check folder permissions." >&2
    exit 2
fi

log_message "INFO" "Monitoring started: threshold=${THRESHOLD}%, samples=$SAMPLES, interval=${INTERVAL}s"

# 3) Main loop: take SAMPLES readings
for (( i = 1; i <= SAMPLES; i++ )); do
    ram=$(get_ram_usage)
    swap=$(get_swap_usage)

    # Stop safely if `free` gave us nothing useful
    if [[ -z "$ram" ]]; then
        log_message "ERROR" "Could not read memory information."
        exit 2
    fi

    log_message "INFO" "Sample $i/$SAMPLES: RAM=${ram}% Swap=${swap}$([[ $swap != none ]] && echo %)"

    # Compare RAM with the threshold
    if (( ram >= THRESHOLD )); then
        log_message "WARNING" "RAM usage ${ram}% has reached the ${THRESHOLD}% threshold!"
        log_top_processes
        alert_count=$((alert_count + 1))
    fi

    # Compare swap with the threshold (only if swap exists)
    if [[ "$swap" == "none" ]]; then
        : # no swap configured, nothing to compare
    elif (( swap >= THRESHOLD )); then
        log_message "WARNING" "Swap usage ${swap}% has reached the ${THRESHOLD}% threshold - possible thrashing risk!"
        alert_count=$((alert_count + 1))
    fi

    # Wait before the next sample (but not after the last one)
    if (( i < SAMPLES )); then
        sleep "$INTERVAL"
    fi
done

# 4) Summary and exit status
if (( alert_count > 0 )); then
    log_message "WARNING" "Finished: $alert_count warning(s) raised. See $LOG_FILE"
    exit 3
else
    log_message "INFO" "Finished: memory stayed below ${THRESHOLD}%. No warnings."
    exit 0
fi
