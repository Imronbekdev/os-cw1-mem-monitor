# mem_monitor.sh – Memory and Swap Monitor

Operating Systems (5COSC041C) – CW1
Student ID: 00020184
GitHub: https://github.com/Imronbekdev/os-cw1-mem-monitor

## What is this?

This is a small Bash script that keeps an eye on a Linux server's memory.
It checks RAM and swap usage a few times, saves every reading to a log file,
and shows a WARNING if usage goes above the limit you choose. When that
happens, it also lists the 5 programs using the most memory, so you can see
what is causing the problem.

I made it for my Speako server (a small Eskiz VPS with 2 GB RAM), but it
works on any normal Linux system.

## What you need

- **Linux.** I tested it on Ubuntu (WSL2 on Windows). It should work on
  any Ubuntu/Debian server too.
- **Bash.** It comes with Linux.
- **These commands:** `free`, `ps`, `awk`, `sort`, `head`, `date`, `sleep`.
  They are already installed on Ubuntu/Debian. The script checks for them
  and tells you if one is missing.
- **Permissions:** a normal user is enough, no `sudo` needed. You only need
  permission to run the script and to write in the folder you run it from,
  because the log file is created there.

## How to run it

1. Open a terminal in the folder with the script.
2. If you copied the file from Windows, fix the line endings first
   (Windows adds hidden characters that Bash doesn't like):
   ```bash
   sed -i 's/\r$//' mem_monitor.sh
   ```
3. Make the script runnable (only needed once):
   ```bash
   chmod +x mem_monitor.sh
   ```
4. Run it:
   ```bash
   ./mem_monitor.sh THRESHOLD [SAMPLES] [INTERVAL]
   ```

| What you type | Meaning                        | Allowed  | If you leave it out |
|---------------|--------------------------------|----------|---------------------|
| THRESHOLD     | Warning level in %             | 1–100    | required            |
| SAMPLES       | How many times to check        | 1–100    | 5                   |
| INTERVAL      | Seconds to wait between checks | 1–60     | 2                   |

**Example:**
```bash
./mem_monitor.sh 80 5 2
```
This checks memory 5 times, every 2 seconds, and warns if RAM or swap reaches 80%.

## Where the results go

- On the screen, while it runs.
- In `mem_monitor.log`, in the same folder. New runs are added to the end,
  so you keep a history.

## What the exit codes mean

You can check the exit code after it finishes with `echo $?`.

| Code | Meaning |
|------|---------|
| 0 | Everything fine, no warnings |
| 1 | Wrong input (wrong number, letters, or out of range) |
| 2 | Problem with the system (missing command or can't write the log) |
| 3 | Finished, but at least one warning was raised |

## Testing

I ran 9 tests (normal, invalid and edge cases, plus the swap-warning and
environment-error paths). Tests 1-6 ran on my laptop (Ubuntu WSL2) and
tests 7-9 on the real Speako server. All of them passed.
- `test_evidence.txt` has the results table and the full terminal output.
- The `evidence` folder has screenshots of every test and of the server.

## Known limitation

The swap warning looks at how full swap is, not at how much swapping is
happening right now. On the Speako server swap was 35% full while `vmstat`
showed no live swapping (si/so = 0), so this warning can be a false alarm.
A better version would also check the si/so columns from `vmstat`.
