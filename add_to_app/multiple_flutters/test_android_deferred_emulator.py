import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET

APP = 'dev.flutter.multipleflutters'
PANES = ('A / top', 'B / bottom')
RESULTS = Path(os.environ['RESULTS'])
APK = Path(os.environ['SAMPLE']) / 'multiple_flutters_android/app/build/outputs/apk/release/app-release.apk'


def adb(*args, timeout=30):
    return subprocess.check_output(['adb', *args], timeout=timeout, stderr=subprocess.STDOUT).decode(errors='replace')


def buttons():
    for _ in range(8):
        try:
            adb('shell', 'uiautomator', 'dump', '/sdcard/deferred-window.xml', timeout=15)
            raw = adb('shell', 'cat', '/sdcard/deferred-window.xml')
            nodes = list(ET.fromstring(raw).iter('node'))
            labels = [n.get('text', '') + '\n' + n.get('content-desc', '') for n in nodes]
            points = set()
            for node, label in zip(nodes, labels):
                if 'Load deferred code' in label.splitlines():
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.attrib['bounds']))
                    if x1 < x2 and y1 < y2:
                        points.add(((x1 + x2) // 2, (y1 + y2) // 2))
            if len(points) == 2 and all(any(p in label.splitlines() for label in labels) for p in PANES):
                return sorted(points, key=lambda point: point[1]), raw
        except (ET.ParseError, subprocess.SubprocessError):
            pass
        time.sleep(1)
    raise RuntimeError('Both panes and load buttons were not visible')


def wait_for_load(pid, pane):
    for _ in range(20):
        logs = adb('logcat', '-d', '--pid=' + pid, '-v', 'threadtime')
        for kind in ('success', 'error'):
            if f'[DeferredRepro] {pane} loadLibrary {kind}:' in logs:
                return kind
        time.sleep(1)
    if f'[DeferredRepro] {pane} still pending after 5s' in logs:
        return 'pending'
    if f'[DeferredRepro] {pane} loadLibrary start' in logs:
        return 'started but no result'
    return 'tap did not reach Dart'


def run_order(order):
    name = '-then-'.join('AB'[i] for i in order)
    adb('shell', 'am', 'force-stop', APP)
    adb('logcat', '-c')
    statuses = []
    try:
        launch = adb('shell', 'am', 'start', '-W', '-n', APP + '/.DoubleFlutterActivity')
        (RESULTS / f'{name}-launch.txt').write_text(launch)
        pid = adb('shell', 'pidof', APP).strip()
        positions, xml = buttons()
        (RESULTS / f'{name}-before.xml').write_text(xml)
        for i in order:
            adb('shell', 'input', 'tap', *map(str, positions[i]))
            status = wait_for_load(pid, PANES[i])
            print(f'{name}: {PANES[i]} = {status}', flush=True)
            statuses.append(f'{PANES[i]}: {status}')
    except (RuntimeError, subprocess.SubprocessError) as exc:
        statuses.append(f'Test setup or device failed: {exc}')
    finally:
        (RESULTS / f'{name}.log').write_text(adb('logcat', '-d', '-v', 'threadtime'))
    return name, statuses


def main():
    RESULTS.mkdir(parents=True, exist_ok=True)
    abi = adb('shell', 'getprop', 'ro.product.cpu.abi').strip()
    (RESULTS / 'guest-abi.txt').write_text(abi + '\n')
    if abi != 'arm64-v8a':
        raise SystemExit(f'Unexpected emulator ABI: {abi}')
    print(adb('install', '-r', str(APK), timeout=120))
    adb('shell', 'wm', 'size', '1080x2400')
    adb('shell', 'wm', 'density', '320')
    runs = [run_order(order) for order in ((0, 1), (1, 0))]
    result = '\n'.join(f'- {name}: {", ".join(statuses)}' for name, statuses in runs)
    (RESULTS / 'summary.txt').write_text(result + '\n')
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as summary:
            summary.write('### ARM64 deferred loading\n' + result + '\n')
    if any(len(statuses) != 2 or not all(s.endswith(': success') for s in statuses)
           for _, statuses in runs):
        raise SystemExit('Expected both engines to finish; see captured evidence.')


if __name__ == '__main__':
    main()
