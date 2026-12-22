"""Compute V16-compatible pin delays or review Quartus timing coverage."""
import argparse
import json
import math
import re
from pathlib import Path


def bounds(spec):
    def interval(name):
        lo, hi = spec[name]
        if not all(type(x) in (int, float) and math.isfinite(x) for x in (lo, hi)):
            raise ValueError(name)
        if lo < 0 or hi < lo:
            raise ValueError(name)
        return lo, hi

    for name in ('part', 'source'):
        if not isinstance(spec[name], str) or not spec[name].strip():
            raise ValueError(name)
    c0, c1 = interval('clock_flight')
    r0, r1 = interval('read_flight')
    w0, w1 = interval('write_flight')
    t0, t1 = interval('output_change')
    setup, hold = spec['setup'], spec['hold']
    if not all(type(x) in (int, float) and math.isfinite(x) and x > 0
               for x in (setup, hold, c1, r1, w1, t1)):
        raise ValueError('Expected positive setup, hold and maximum delays')
    return dict(read_min=c0+t0+r0, read_max=c1+t1+r1,
                write_min=w0-c1-hold, write_max=w1-c0+setup)


def audit(prefix):
    report = Path(str(prefix)+'.sta.rpt').read_text(errors='replace')
    summary = Path(str(prefix)+'.sta.summary').read_text()
    missing = set()
    for direction in ('Input', 'Output'):
        match = re.search(r'Unconstrained '+direction+r' Ports\s*;\s*(\d+)\s*;\s*(\d+)', report)
        if not match:
            raise ValueError('Missing port coverage table')
        ports = set(re.findall(r';\s*(DRAM_\S+)\s*;\s*No '+direction.lower()+' delay', report))
        print(direction, 'unconstrained counts', match.groups(), 'SDRAM pins', len(ports))
        missing.update(ports)
        if any(map(int, match.groups())) and not ports:
            print('Check remaining unconstrained ports manually.')
    slacks = [float(x) for x in re.findall(r'Slack\s*:\s*(-?[0-9.]+)', summary)]
    for check in ('Setup', 'Hold'):
        values = re.findall(check+r" 'clk50'\s+Slack\s*:\s*(-?[0-9.]+)", summary)
        if len(values) < 3:
            raise ValueError('Incomplete clk50 '+check+' coverage')
        print(check, 'clk50 worst ns', min(map(float, values)))
    if missing:
        print("Unconstrained memory pins:", ", ".join(sorted(missing)))
    if missing or min(slacks) < 0 or 'dram50' not in summary:
        print('BLOCKED: missing SDRAM constraints, missing forwarded clock or negative slack')
        return 1
    print('Manual review required. Check both directions, all corners and exceptions.')
    return 0


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['audit', 'derive'])
    parser.add_argument('path', type=Path)
    args = parser.parse_args()
    try:
        if args.action == 'audit':
            raise SystemExit(audit(args.path))
        for key, value in bounds(json.loads(args.path.read_text())).items():
            print('set', key, value)
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.error(str(exc))
