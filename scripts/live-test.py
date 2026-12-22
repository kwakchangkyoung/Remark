#!/usr/bin/env python3
import os
import re
import statistics
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'build/Remark.app/Contents/MacOS/Remark'
BUILD = ROOT / 'build'
SMALL = BUILD / 'live-test.md'
LARGE = BUILD / 'live-test-large.md'
LOG = BUILD / 'live-test.log'
LARGE_LOG = BUILD / 'live-test-large.log'


def read_log(path):
    return path.read_text(errors='replace') if path.exists() else ''


def update_entries(path):
    return re.findall(r'\[remark\] update (\d+)ms .*?anchorDelta=(-?\d+(?:\.\d+)?)px', read_log(path))


def wait_update(path, count, timeout=4):
    deadline = time.time() + timeout
    while time.time() < deadline:
        entries = update_entries(path)
        if len(entries) > count:
            return entries
        time.sleep(0.05)
    raise RuntimeError(f'갱신 로그가 늘지 않았습니다: {path}')


def launch(path, log, env=None):
    log.unlink(missing_ok=True)
    output = log.open('w')
    process = subprocess.Popen([str(APP), str(path)], stdout=output, stderr=subprocess.STDOUT, env=env)
    deadline = time.time() + 6
    while time.time() < deadline and 'first-paint' not in read_log(log):
        time.sleep(0.05)
    if 'first-paint' not in read_log(log):
        process.kill()
        raise RuntimeError('앱이 준비되지 않았습니다')
    time.sleep(0.5)
    return process, output


def stop(process, output):
    process.terminate()
    try:
        process.wait(timeout=2)
    except subprocess.TimeoutExpired:
        process.kill()
    output.close()


def make_large():
    parts = ['# 실시간 성능 문서\n']
    for index in range(360):
        parts.append(f'## 섹션 {index}\n\n성능 확인 문단 {index}입니다. Korean text and English words are mixed here. ' * 2)
    LARGE.write_text('\n\n'.join(parts) + '\n')


def replace_once(text, replacement):
    content = LARGE.read_text()
    if text not in content:
        raise RuntimeError('성능 문서 표식을 찾지 못했습니다')
    LARGE.write_text(content.replace(text, replacement, 1))


def scenario_tests():
    SMALL.write_text('# 실시간 테스트\n\n초기 문단입니다.\n')
    process, output = launch(SMALL, LOG, env=os.environ.copy())
    results = []
    try:
        count = len(update_entries(LOG))

        with SMALL.open('a') as file:
            file.write('\n일반 저장 반영입니다.\n')
        entries = wait_update(LOG, count)
        count = len(entries)
        results.append(('일반 저장', True, entries[-1][0]))

        atomic = SMALL.with_suffix('.tmp')
        atomic.write_text(SMALL.read_text() + '\n원자적 저장 반영입니다.\n')
        os.replace(atomic, SMALL)
        entries = wait_update(LOG, count)
        count = len(entries)
        results.append(('원자적 교체', True, entries[-1][0]))

        for index in range(10):
            with SMALL.open('a') as file:
                file.write(f'\n빠른 저장 {index}\n')
            time.sleep(0.015)
        entries = wait_update(LOG, count)
        count = len(entries)
        results.append(('빠른 연속 저장 10회', True, entries[-1][0]))

        SMALL.write_text('')
        entries = wait_update(LOG, count)
        count = len(entries)
        empty_ok = 'removed=' in read_log(LOG)
        results.append(('빈 파일 반영', empty_ok, entries[-1][0]))

        SMALL.write_text('# 복구\n\n빈 파일 뒤 복구입니다.\n')
        entries = wait_update(LOG, count)
        count = len(entries)
        results.append(('빈 파일 복구', True, entries[-1][0]))

        SMALL.unlink()
        time.sleep(0.2)
        SMALL.write_text('# 재생성\n\n삭제 뒤 1초 안에 다시 만들었습니다.\n')
        entries = wait_update(LOG, count)
        results.append(('삭제 후 재생성', True, entries[-1][0]))
    finally:
        stop(process, output)
    return results


def performance_tests():
    make_large()
    env = os.environ.copy()
    env['REMARK_LIVE_SCROLL'] = '1'
    process, output = launch(LARGE, LARGE_LOG, env=env)
    try:
        count = len(update_entries(LARGE_LOG))
        times = []
        for index in range(10):
            marker = f'성능 확인 문단 180입니다.{index - 1}' if index else '성능 확인 문단 180입니다.'
            replacement = f'성능 확인 문단 180입니다.{index}'
            if index == 0:
                content = LARGE.read_text()
                LARGE.write_text(content.replace('성능 확인 문단 180입니다.', '성능 확인 문단 180입니다.0', 1))
            else:
                replace_once(marker, replacement)
            entries = wait_update(LARGE_LOG, count)
            count = len(entries)
            times.append(int(entries[-1][0]))

        content = LARGE.read_text()
        LARGE.write_text(content.replace('## 섹션 3', '위쪽에 삽입한 문단입니다.\n\n## 섹션 3', 1))
        entries = wait_update(LARGE_LOG, count)
        anchor = float(entries[-1][1])
    finally:
        stop(process, output)
    return times, statistics.median(times), anchor


def main():
    results = scenario_tests()
    times, median, anchor = performance_tests()
    print('저장 방식 검증')
    for name, ok, elapsed in results:
        print(f'{name}: {"성공" if ok else "실패"} ({elapsed}ms)')
    print('100KB update 횟수별 시간:', ', '.join(map(str, times)))
    print(f'100KB update 중앙값: {median}ms')
    print(f'anchorDelta: {anchor}px')
    failed = [name for name, ok, _ in results if not ok]
    if failed or median > 150 or abs(anchor) > 1:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
