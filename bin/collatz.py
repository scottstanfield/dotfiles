#!/usr/bin/env python3
"""collatz.py — hunt for long Collatz chains, and load the CPUs while doing it.

Searches upward from START for the number whose Collatz chain (halve if even,
3n+1 if odd, until 1) is the longest seen so far, printing each new record.
Every worker is one busy process, so this doubles as a load generator:

    collatz.py                 1 worker for 10 seconds
    collatz.py -w 7 -s 300     7 workers for 5 minutes
    collatz.py -w 0            one worker per core
    collatz.py -s 0            run until Ctrl-C
"""
import argparse
import multiprocessing as mp
import os
import signal
import time


def longest(span):
    """Longest chain starting in [lo, hi): returns (steps, n)."""
    lo, hi = span
    best = (0, 0)
    for n in range(lo, hi):
        steps, x = 0, n
        while x != 1:
            x = 3 * x + 1 if x & 1 else x >> 1
            steps += 1
        if steps > best[0]:
            best = (steps, n)
    return best


def spans(start, chunk):
    while True:
        yield (start, start + chunk)
        start += chunk


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-w", "--workers", type=int, default=1,
                    help=f"worker processes; 0 = all {os.cpu_count()} cores (default: %(default)s)")
    ap.add_argument("-s", "--seconds", type=float, default=10,
                    help="how long to run; 0 = until Ctrl-C (default: %(default)g)")
    ap.add_argument("-n", "--start", type=int, default=1,
                    help="first number to test (default: %(default)s)")
    ap.add_argument("-c", "--chunk", type=int, default=200_000,
                    help="numbers per unit of work (default: %(default)s)")
    ap.add_argument("-q", "--quiet", action="store_true", help="print only the final summary")
    a = ap.parse_args()
    if a.workers == 0:
        a.workers = os.cpu_count()
    if a.workers < 1 or a.start < 1 or a.chunk < 1:
        ap.error("--start and --chunk must be at least 1, --workers 0 or more")

    began = time.time()
    end = began + a.seconds if a.seconds > 0 else float("inf")
    record, tested = (0, 0), 0
    # Workers ignore Ctrl-C so only the parent handles it and shuts the pool down.
    pool = mp.Pool(a.workers, initializer=signal.signal, initargs=(signal.SIGINT, signal.SIG_IGN))
    try:
        for steps, n in pool.imap(longest, spans(a.start, a.chunk)):
            tested += a.chunk
            if steps > record[0]:
                record = (steps, n)
                if not a.quiet:
                    print(f"{n:>15,} takes {steps} steps to reach 1", flush=True)
            if time.time() > end:
                break
    except KeyboardInterrupt:
        print()
    finally:
        signal.signal(signal.SIGINT, signal.SIG_IGN)   # a second Ctrl-C must not interrupt cleanup
        pool.terminate()
        pool.join()

    secs = time.time() - began
    print(f"tested {tested:,} numbers in {secs:.0f}s with {a.workers} worker{'s' * (a.workers != 1)}; "
          f"longest chain: {record[1]:,} ({record[0]} steps)")


if __name__ == "__main__":
    main()
